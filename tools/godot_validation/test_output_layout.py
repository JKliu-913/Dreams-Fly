#!/usr/bin/env python3
"""Pure-Python contract tests for shared Godot validation evidence layout."""

from __future__ import annotations

import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


TOOLS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS_DIR))
import output_layout  # noqa: E402


class OutputLayoutTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.project = self.root / "project 中文 space"
        self.evidence_root = self.project / "docs" / "validation" / "task_evidence"
        self.evidence_root.mkdir(parents=True)

    def tearDown(self) -> None:
        self.temporary.cleanup()

    def _authorization(self) -> dict[str, object]:
        return {
            "task_id": "CH01-VALIDATION-EXECUTION-COLD-IMPORT-VERTICAL-SLICE-P2A-01",
            "acceptance_target_id": "validation_execution_cold_import_vertical_slice",
            "authorization_revision": 1,
            "stage": "environment_readiness",
        }

    def test_valid_layout_is_deterministic_and_fresh(self) -> None:
        layout = output_layout.create_fresh_run_layout(
            self.project, self.evidence_root, "cold-import-01"
        )
        self.assertEqual(layout.output_dir, (self.evidence_root / "runs" / "cold-import-01").resolve())
        self.assertTrue(layout.output_dir.is_dir())
        self.assertTrue(layout.output_dir.is_relative_to(self.evidence_root.resolve()))

    def test_relative_roots_and_root_escape_are_rejected(self) -> None:
        with self.assertRaises(output_layout.OutputLayoutError) as relative:
            output_layout.create_fresh_run_layout("relative", self.evidence_root, "one")
        self.assertEqual(relative.exception.code, "layout_relative_path")
        with self.assertRaises(output_layout.OutputLayoutError) as relative_evidence:
            output_layout.create_fresh_run_layout(self.project, "relative", "one")
        self.assertEqual(relative_evidence.exception.code, "layout_relative_path")
        with self.assertRaises(output_layout.OutputLayoutError) as escape:
            output_layout.create_fresh_run_layout(self.project, self.root, "one")
        self.assertEqual(escape.exception.code, "layout_evidence_root_escape")

    def test_unsafe_and_duplicate_run_ids_are_rejected_without_overwrite(self) -> None:
        for run_id in ("", ".", "..", "../escape", "nested/run", "nested\\run", "/absolute"):
            with self.subTest(run_id=run_id), self.assertRaises(output_layout.OutputLayoutError):
                output_layout.create_fresh_run_layout(self.project, self.evidence_root, run_id)
        existing = self.evidence_root / "runs" / "duplicate"
        existing.mkdir(parents=True)
        sentinel = existing / "sentinel.txt"
        sentinel.write_text("unchanged", encoding="utf-8")
        with self.assertRaises(output_layout.OutputLayoutError) as duplicate:
            output_layout.create_fresh_run_layout(self.project, self.evidence_root, "duplicate")
        self.assertEqual(duplicate.exception.code, "layout_output_exists")
        self.assertEqual(sentinel.read_text(encoding="utf-8"), "unchanged")

    def test_authorization_requires_all_identity_fields(self) -> None:
        for missing in output_layout.AUTHORIZATION_FIELDS:
            with self.subTest(missing=missing):
                authorization = self._authorization()
                authorization.pop(missing)
                with self.assertRaises(output_layout.OutputLayoutError) as error:
                    output_layout.authorization_identity(authorization)
                self.assertEqual(error.exception.code, "authorization_missing")

    def test_authorization_key_ignores_run_label_and_reserves_once(self) -> None:
        first = output_layout.reserve_authorized_run_layout(
            self.project, self.evidence_root, self._authorization(), run_id="label-a"
        )
        self.assertEqual(first.output_dir.name, output_layout.authorization_key(self._authorization()))
        self.assertEqual(first.run_id, "label-a")
        self.assertEqual(output_layout.read_stage_record(first)["state"], "reserved")
        with self.assertRaises(output_layout.OutputLayoutError) as duplicate:
            output_layout.reserve_authorized_run_layout(
                self.project, self.evidence_root, self._authorization(), run_id="label-b"
            )
        self.assertEqual(duplicate.exception.code, "authorization_already_reserved")

    def test_authorized_stage_completes_once_for_rejected_execution(self) -> None:
        layout = output_layout.reserve_authorized_run_layout(
            self.project, self.evidence_root, self._authorization(), run_id="rejected"
        )
        output_layout.update_stage_record(layout, "started", execution_attempted=True)
        output_layout.complete_stage(layout, "rejected", return_code=2)
        record = output_layout.read_stage_record(layout)
        self.assertEqual(record["state"], "completed")
        self.assertEqual([entry["state"] for entry in record["history"]], ["reserved", "started", "completed"])
        self.assertEqual(record["history"][-1]["outcome"], "rejected")
        with self.assertRaises(output_layout.OutputLayoutError) as duplicate:
            output_layout.complete_stage(layout, "rejected")
        self.assertEqual(duplicate.exception.code, "stage_transition_invalid")

    def _invalid_layout_command(self, tool: str) -> subprocess.CompletedProcess[str]:
        sentinel = self.root / "engine_started.txt"
        spec = self.root / (tool + ".json")
        spec.write_text(json.dumps({"argv": [sys.executable, "-c", "open(%r, 'w').write('started')" % str(sentinel)]}), encoding="utf-8")
        return subprocess.run(
            [
                sys.executable,
                str(TOOLS_DIR / tool),
                "--spec", str(spec),
                "--project-root", str(self.project),
                "--evidence-root", str(self.root),
                "--run-id", "invalid-layout",
            ],
            shell=False,
            capture_output=True,
            text=True,
            check=False,
        )

    def test_collectors_fail_structurally_before_any_engine_process_for_invalid_layout(self) -> None:
        capture = self._invalid_layout_command("capture_cold_import.py")
        self.assertEqual(capture.returncode, 2, capture.stderr)
        capture_payload = json.loads(capture.stdout)
        self.assertFalse(capture_payload["qualified"])
        self.assertEqual(capture_payload["project_process_count"], 0)
        self.assertIn("invalid_spec", capture_payload["failure_codes"])
        self.assertFalse((self.root / "engine_started.txt").exists())

        qualifier = self._invalid_layout_command("qualify_harness.py")
        self.assertEqual(qualifier.returncode, 2, qualifier.stderr)
        self.assertIn("HARNESS_FATAL: missing required fields", qualifier.stderr)
        self.assertFalse((self.project / "docs" / "validation" / "fixture" / "authorization").exists())
        self.assertFalse((self.project / "docs" / "validation" / "fixture" / "runs").exists())
        self.assertFalse((self.root / "engine_started.txt").exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)

