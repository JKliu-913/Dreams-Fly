#!/usr/bin/env python3
"""Pure-tool tests for the fail-closed cold-import collector."""

from __future__ import annotations

import ast
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock


TOOLS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS_DIR))
import capture_cold_import as collector  # noqa: E402
import engine_identity  # noqa: E402
import output_layout  # noqa: E402


PRIOR_RELATIVE_PRODUCTS = (
    "ch01_demo_scene.gd",
    "hero_card_graybox_actor.gd",
    "rogue_status_run_draft_core.gd",
    "rogue_status_timed_effect_executor.gd",
    "rogue_status_timed_effect_executor.gd.uid",
)


class ColdImportCollectorTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.project = self.root / "project with space 中文"
        self.project.mkdir()
        self.evidence_root = self.project / "docs" / "validation" / "fixture_evidence"
        self.evidence_root.mkdir(parents=True)
        subprocess.run(
            ["git", "init", "-q"], cwd=self.project, shell=False, check=True
        )
        for relative in PRIOR_RELATIVE_PRODUCTS:
            (self.project / relative).write_text(f"# {relative}\n", encoding="utf-8")
        (self.project / "global_status_registry.gd").write_text(
            "class_name GlobalStatusRegistry\nextends RefCounted\n", encoding="utf-8"
        )
        (self.project / "rogue_status_definition.gd").write_text(
            "class_name RogueStatusDefinition\nextends Resource\n", encoding="utf-8"
        )
        subprocess.run(
            ["git", "add", "."], cwd=self.project, shell=False, check=True
        )
        self.fake_godot = self.root / "fake godot 中文"
        self.fake_godot.write_text(
            """#!/usr/bin/env python3
import json
from pathlib import Path
import sys
if sys.argv[1:] == [\"--version\"]:
    print(\"4.6.1.stable.official.test\")
    raise SystemExit(0)
args = sys.argv[1:]
project = Path(args[args.index(\"--path\") + 1])
calls = project / \"import_calls.json\"
prior = json.loads(calls.read_text()) if calls.exists() else []
prior.append(args)
calls.write_text(json.dumps(prior), encoding=\"utf-8\")
cache = project / \".godot\" / \"global_script_class_cache.cfg\"
cache.parent.mkdir(parents=True, exist_ok=True)
cache.write_text('list=Array[Dictionary]([{\\n\"base\": &\"RefCounted\",\\n\"class\": &\"GlobalStatusRegistry\",\\n\"path\": \"res://global_status_registry.gd\"\\n},{\\n\"base\": &\"Resource\",\\n\"class\": &\"RogueStatusDefinition\",\\n\"path\": \"res://rogue_status_definition.gd\"\\n}])\\n', encoding=\"utf-8\")
print(\"import complete\")
""",
            encoding="utf-8",
        )
        self.fake_godot.chmod(0o755)
        self.lock_path = self.root / "engine_identity_lock.json"
        self.lock_path.write_text(
            json.dumps(
                {
                    "schema_version": 1,
                    "godot_version": "4.6.1.stable.official.test",
                    "godot_executable_sha256": engine_identity.sha256_file(self.fake_godot),
                },
                sort_keys=True,
            ) + "\n",
            encoding="utf-8",
        )
        self.lock_patch = mock.patch.object(
            engine_identity, "default_lock_path", return_value=self.lock_path
        )
        self.lock_patch.start()
        self.spec_path = self.root / "cold_import_spec.json"
        self.write_spec()

    def tearDown(self) -> None:
        self.lock_patch.stop()
        self.temporary.cleanup()

    def spec_value(self) -> dict[str, object]:
        executable = str(self.fake_godot.resolve())
        project = str(self.project.resolve())
        return {
            "schema_version": 1,
            "case_id": "relative_path_replay",
            "project_root": project,
            "godot_executable": executable,
            "project_baseline": "opening-test-sha",
            "authorization": {
                "task_id": "CH01-VALIDATION-EXECUTION-COLD-IMPORT-VERTICAL-SLICE-P2A-01",
                "acceptance_target_id": "validation_execution_cold_import_vertical_slice",
                "authorization_revision": 1,
                "stage": "environment_readiness",
            },
            "timeout_seconds": 10,
            "tracked_products": list(PRIOR_RELATIVE_PRODUCTS),
            "expected_global_classes": {
                "GlobalStatusRegistry": "res://global_status_registry.gd",
                "RogueStatusDefinition": "rogue_status_definition.gd",
            },
            "argv": [
                executable,
                "--headless",
                "--rendering-method",
                "gl_compatibility",
                "--path",
                project,
                "--import",
            ],
        }

    def write_spec(self, mutate: object | None = None) -> None:
        value = self.spec_value()
        if callable(mutate):
            mutate(value)
        self.spec_path.write_text(
            json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )

    def run_qualification(self, name: str = "evidence") -> tuple[dict[str, object], int, Path]:
        output = self.root / name
        output.mkdir()
        result, code = collector._qualify_reserved(self.spec_path, output)
        return result, code, output

    def test_01_prior_five_relative_paths_normalize_and_qualify(self) -> None:
        result, code, output = self.run_qualification()
        self.assertEqual(code, 0)
        self.assertTrue(result["qualified"])
        effective = json.loads((output / collector.EFFECTIVE_SPEC_FILENAME).read_text())
        self.assertEqual(
            [item["relative_path"] for item in effective["tracked_products"]],
            list(PRIOR_RELATIVE_PRODUCTS),
        )
        self.assertEqual(result["project_process_count"], 1)
        self.assertEqual(result["metadata_probe_count"], 1)
        calls = json.loads((self.project / "import_calls.json").read_text())
        self.assertEqual(calls, [self.spec_value()["argv"][1:]])

    def test_02_fixed_argv_and_shell_false(self) -> None:
        real_run = subprocess.run
        observed_shell_values: list[object] = []

        def recording_run(*args: object, **kwargs: object) -> subprocess.CompletedProcess[bytes]:
            observed_shell_values.append(kwargs.get("shell"))
            return real_run(*args, **kwargs)

        with mock.patch.object(collector.subprocess, "run", side_effect=recording_run):
            result, code, _ = self.run_qualification()
        self.assertEqual(code, 0)
        self.assertEqual(result["command"]["argv"], self.spec_value()["argv"])
        self.assertTrue(observed_shell_values)
        self.assertEqual(set(observed_shell_values), {False})

    def test_03_caller_cwd_does_not_change_relative_resolution(self) -> None:
        run_id = "cwd-evidence"
        output = self.evidence_root / "runs" / output_layout.authorization_key(self.spec_value()["authorization"])
        arguments = [
            "capture_cold_import.py", "--spec", str(self.spec_path),
            "--project-root", str(self.project), "--evidence-root", str(self.evidence_root),
            "--run-id", run_id,
        ]
        with mock.patch.object(sys, "argv", arguments), mock.patch.object(Path, "cwd", return_value=Path("/")):
            self.assertEqual(collector.main(), 0)
        result = json.loads((output / collector.RESULT_FILENAME).read_text())
        self.assertTrue(result["qualified"])

    def test_04_invalid_product_contracts_archive_and_never_launch_import(self) -> None:
        (self.project / "a_directory").mkdir()
        cases = {
            "absolute": (str(self.project / PRIOR_RELATIVE_PRODUCTS[0]), "path_not_project_relative"),
            "escape": ("../outside.gd", "path_escape"),
            "missing": ("missing.gd", "missing_product"),
            "directory": ("a_directory", "product_is_directory"),
        }
        for name, (bad_value, expected_code) in cases.items():
            with self.subTest(name=name):
                self.write_spec(lambda value: value.update(tracked_products=[bad_value]))
                result, code, output = self.run_qualification(f"invalid-{name}")
                self.assertEqual(code, 2)
                self.assertEqual(result["failure_codes"], [expected_code])
                self.assertEqual(result["project_process_count"], 0)
                self.assertTrue((output / collector.RESULT_FILENAME).is_file())
                self.assertTrue((output / collector.LOG_FILENAME).is_file())
        self.write_spec(
            lambda value: value.update(
                tracked_products=[PRIOR_RELATIVE_PRODUCTS[0], f"res://{PRIOR_RELATIVE_PRODUCTS[0]}"]
            )
        )
        result, code, _ = self.run_qualification("invalid-duplicate")
        self.assertEqual(code, 2)
        self.assertEqual(result["failure_codes"], ["duplicate_product"])
        self.assertFalse((self.project / "import_calls.json").exists())

    def test_05_invalid_json_and_invalid_argv_archive_stable_evidence(self) -> None:
        self.spec_path.write_text("{ invalid", encoding="utf-8")
        result, code, output = self.run_qualification("invalid-json")
        self.assertEqual(code, 2)
        self.assertEqual(result["failure_codes"], ["invalid_json"])
        self.assertEqual((output / collector.LOG_FILENAME).read_bytes(), b"")
        self.write_spec(lambda value: value.update(argv=[str(self.fake_godot), "--import"]))
        result, code, _ = self.run_qualification("invalid-argv")
        self.assertEqual(code, 2)
        self.assertEqual(result["failure_codes"], ["invalid_argv"])

    def test_06_existing_output_directory_is_never_overwritten(self) -> None:
        run_id = "existing"
        output = self.evidence_root / "runs" / output_layout.authorization_key(self.spec_value()["authorization"])
        output.mkdir(parents=True)
        sentinel = output / "sentinel"
        sentinel.write_text("keep", encoding="utf-8")
        completed = subprocess.run(
            [
                sys.executable,
                str(TOOLS_DIR / "capture_cold_import.py"),
                "--spec",
                str(self.spec_path),
                "--project-root",
                str(self.project),
                "--evidence-root",
                str(self.evidence_root),
                "--run-id",
                run_id,
            ],
            shell=False,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(completed.returncode, 125)
        self.assertEqual(sentinel.read_text(), "keep")

    def test_07_untracked_import_sidecar_fails_before_project_process(self) -> None:
        (self.project / "unexpected.import").write_text("sidecar", encoding="utf-8")
        result, code, _ = self.run_qualification("sidecar")
        self.assertEqual(code, 2)
        self.assertEqual(result["failure_codes"], ["sidecar"])
        self.assertEqual(result["project_process_count"], 0)

    def test_08_postflight_failure_codes_are_fail_closed(self) -> None:
        base = {
            "return_code": 0,
            "timed_out": False,
            "launch_exception": None,
            "combined_log": "clean",
            "product_hashes_unchanged": True,
            "untracked_import_sidecars": [],
            "cache_exists": True,
            "cache_nonempty": True,
            "missing_classes": [],
            "mismatched_classes": [],
            "version_matches": True,
        }
        mutations = {
            "launch_exception": {"launch_exception": "boom"},
            "timeout": {"timed_out": True},
            "nonzero_exit": {"return_code": 7},
            "version_mismatch": {"version_matches": False},
            "failure_marker": {"combined_log": "Parse Error"},
            "product_hash_changed": {"product_hashes_unchanged": False},
            "sidecar": {"untracked_import_sidecars": ["x.import"]},
            "cache_missing": {"cache_exists": False, "cache_nonempty": False},
            "cache_empty": {"cache_nonempty": False},
            "class_mismatch": {"missing_classes": ["Missing"]},
        }
        for expected, change in mutations.items():
            with self.subTest(expected=expected):
                arguments = dict(base)
                arguments.update(change)
                self.assertIn(expected, collector.evaluate_postflight(**arguments))

    def test_09_verify_result_passes_without_import_and_rejects_spec_change(self) -> None:
        result, code, output = self.run_qualification()
        self.assertEqual(code, 0)
        before_calls = json.loads((self.project / "import_calls.json").read_text())
        verification, verify_code = collector.verify_result(
            self.spec_path, output / collector.RESULT_FILENAME
        )
        self.assertEqual(verify_code, 0)
        self.assertTrue(verification["verified"])
        self.assertEqual(verification["project_process_count"], 0)
        self.assertEqual(json.loads((self.project / "import_calls.json").read_text()), before_calls)
        self.write_spec(lambda value: value.update(case_id="changed"))
        verification, verify_code = collector.verify_result(
            self.spec_path, output / collector.RESULT_FILENAME
        )
        self.assertEqual(verify_code, 1)
        self.assertIn("fingerprint_changed", verification["failure_codes"])

    def test_10_verify_result_rejects_product_tool_policy_and_evidence_changes(self) -> None:
        _, code, output = self.run_qualification()
        self.assertEqual(code, 0)
        result_path = output / collector.RESULT_FILENAME
        product = self.project / PRIOR_RELATIVE_PRODUCTS[0]
        original_product = product.read_bytes()
        product.write_bytes(original_product + b"# changed\n")
        verification, _ = collector.verify_result(self.spec_path, result_path)
        self.assertIn("fingerprint_changed", verification["failure_codes"])
        product.write_bytes(original_product)
        with mock.patch.object(collector, "POLICY_VERSION", "changed-policy"):
            verification, _ = collector.verify_result(self.spec_path, result_path)
        self.assertIn("fingerprint_changed", verification["failure_codes"])
        tool_copy = self.root / "changed_tool.py"
        tool_copy.write_bytes(Path(collector.__file__).read_bytes() + b"\n# changed\n")
        with mock.patch.object(collector, "__file__", str(tool_copy)):
            verification, _ = collector.verify_result(self.spec_path, result_path)
        self.assertIn("fingerprint_changed", verification["failure_codes"])
        executable_bytes = self.fake_godot.read_bytes()
        self.fake_godot.write_bytes(executable_bytes + b"\n# executable changed\n")
        verification, _ = collector.verify_result(self.spec_path, result_path)
        self.assertIn("fingerprint_changed", verification["failure_codes"])
        self.fake_godot.write_bytes(executable_bytes)
        self.fake_godot.chmod(0o755)
        self.lock_path.write_text(
            json.dumps({
                "schema_version": 1,
                "godot_version": "4.6.1.stable.wrong",
                "godot_executable_sha256": engine_identity.sha256_file(self.fake_godot),
            }, sort_keys=True) + "\n",
            encoding="utf-8",
        )
        verification, _ = collector.verify_result(self.spec_path, result_path)
        self.assertIn("fingerprint_changed", verification["failure_codes"])
        self.lock_path.write_text(
            json.dumps({
                "schema_version": 1,
                "godot_version": "4.6.1.stable.official.test",
                "godot_executable_sha256": engine_identity.sha256_file(self.fake_godot),
            }, sort_keys=True) + "\n",
            encoding="utf-8",
        )
        (output / collector.LOG_FILENAME).write_text("changed evidence", encoding="utf-8")
        verification, _ = collector.verify_result(self.spec_path, result_path)
        self.assertIn("evidence_hash_changed", verification["failure_codes"])

    def test_13_legacy_and_double_identity_fields_are_rejected(self) -> None:
        legacy = "expected_" + "godot_version"
        self.write_spec(lambda value: value.update({legacy: "4.6.1.stable.official.test"}))
        result, code, _ = self.run_qualification("legacy-field")
        self.assertEqual(code, 2)
        self.assertIn("legacy", result["failure_codes"][0])

    def test_11_verify_result_rejects_archived_raw_spec_change_without_import(self) -> None:
        result, code, output = self.run_qualification()
        self.assertEqual(code, 0)
        archived_raw = output / collector.RAW_SPEC_FILENAME
        self.assertEqual(result["submitted_spec_sha256"], collector.sha256_file(archived_raw))
        before_calls = json.loads((self.project / "import_calls.json").read_text())
        archived_raw.write_bytes(archived_raw.read_bytes() + b"\n")
        verification, verify_code = collector.verify_result(
            self.spec_path, output / collector.RESULT_FILENAME
        )
        self.assertEqual(verify_code, 1)
        self.assertIn("evidence_hash_changed", verification["failure_codes"])
        self.assertEqual(verification["project_process_count"], 0)
        self.assertEqual(json.loads((self.project / "import_calls.json").read_text()), before_calls)

    def test_12_source_has_no_shell_true_and_compiles(self) -> None:
        source = Path(collector.__file__).read_text(encoding="utf-8")
        tree = ast.parse(source)
        shell_values: list[object] = []
        retry_names: list[str] = []
        for node in ast.walk(tree):
            if isinstance(node, ast.Call):
                for keyword in node.keywords:
                    if keyword.arg == "shell" and isinstance(keyword.value, ast.Constant):
                        shell_values.append(keyword.value.value)
            if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)) and "retry" in node.name:
                retry_names.append(node.name)
        self.assertTrue(shell_values)
        self.assertEqual(set(shell_values), {False})
        self.assertEqual(retry_names, [])

    def test_14_authorized_layout_uses_identity_and_completes_after_success(self) -> None:
        result, code = collector.qualify_with_layout(
            self.spec_path,
            project_root=str(self.project),
            evidence_root=str(self.evidence_root),
            run_id="display-only-label",
        )
        self.assertEqual(code, 0, result)
        self.assertTrue(result["qualified"])
        key = output_layout.authorization_key(self.spec_value()["authorization"])
        output = self.evidence_root / "runs" / key
        record = json.loads((self.evidence_root / "authorization" / (key + ".json")).read_text())
        self.assertEqual(record["run_id_label"], "display-only-label")
        self.assertEqual(record["state"], "completed")
        self.assertEqual([entry["state"] for entry in record["history"]].count("completed"), 1)
        self.assertEqual(result["authorization_key"], key)
        self.assertEqual((output / collector.LOG_FILENAME).read_bytes(), b"import complete\n")

    def test_15_invalid_pre_spec_never_reserves_authorization(self) -> None:
        self.write_spec(lambda value: value.pop("authorization"))
        result, code = collector.qualify_with_layout(
            self.spec_path,
            project_root=str(self.project),
            evidence_root=str(self.evidence_root),
            run_id="must-not-reserve",
        )
        self.assertEqual(code, 2)
        self.assertFalse(result["layout_created"])
        self.assertFalse((self.evidence_root / "authorization").exists())
        self.assertFalse((self.project / "import_calls.json").exists())

    def test_16_internal_exception_after_reservation_completes_once(self) -> None:
        with mock.patch.object(collector, "_qualify_reserved", side_effect=RuntimeError("fixture internal")):
            result, code = collector.qualify_with_layout(
                self.spec_path,
                project_root=str(self.project),
                evidence_root=str(self.evidence_root),
                run_id="internal",
            )
        self.assertEqual(code, 125)
        self.assertFalse(result["qualified"])
        key = output_layout.authorization_key(self.spec_value()["authorization"])
        record = json.loads((self.evidence_root / "authorization" / (key + ".json")).read_text())
        self.assertEqual(record["state"], "completed")
        self.assertEqual(record["history"][-1]["outcome"], "internal_exception")
        self.assertTrue((self.evidence_root / "runs" / key / collector.LOG_FILENAME).is_file())

    def test_17_timeout_and_write_error_complete_authorized_stage(self) -> None:
        timeout_capture = output_layout.ProcessCapture(None, True, None, False)
        with mock.patch.object(output_layout, "run_argv_to_raw_log", return_value=timeout_capture):
            result, code = collector.qualify_with_layout(
                self.spec_path,
                project_root=str(self.project),
                evidence_root=str(self.evidence_root),
                run_id="timeout",
            )
        self.assertEqual(code, 1)
        self.assertIn("timeout", result["failure_codes"])
        key = output_layout.authorization_key(self.spec_value()["authorization"])
        timeout_record = json.loads((self.evidence_root / "authorization" / (key + ".json")).read_text())
        self.assertEqual(timeout_record["history"][-1]["outcome"], "rejected")

        self.write_spec(lambda value: value["authorization"].update(authorization_revision=2))
        with mock.patch.object(collector, "atomic_write_json", side_effect=OSError("disk full")):
            result, code = collector.qualify_with_layout(
                self.spec_path,
                project_root=str(self.project),
                evidence_root=str(self.evidence_root),
                run_id="write-error",
            )
        self.assertEqual(code, 125)
        self.assertIn("evidence_write_failed", result["failure_codes"])
        write_key = output_layout.authorization_key(
            json.loads(self.spec_path.read_text(encoding="utf-8"))["authorization"]
        )
        write_record = json.loads((self.evidence_root / "authorization" / (write_key + ".json")).read_text())
        self.assertEqual(write_record["history"][-1]["outcome"], "internal_exception")


if __name__ == "__main__":
    unittest.main(verbosity=2)

