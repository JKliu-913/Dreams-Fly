#!/usr/bin/env python3
"""Offline tests for canonical Godot command-spec construction."""

from __future__ import annotations

import contextlib
import hashlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
import unittest
from unittest import mock


TOOLS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS_DIR))
import capture_cold_import as collector  # noqa: E402
import spec_builder  # noqa: E402


class SpecBuilderTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.project = self.root / "project 中文 with space"
        self.project.mkdir()
        self.spec_parent = self.project / "specs"
        self.spec_parent.mkdir()
        self.executable = self.root / "Godot.app" / "Contents" / "MacOS" / "Godot"
        self.executable.parent.mkdir(parents=True)
        self.executable.write_bytes(b"fake-godot-4.6.1")
        self.alias = self.root / "opt" / "homebrew" / "bin" / "godot"
        self.alias.parent.mkdir(parents=True)
        self.alias.symlink_to(self.executable)
        self.lock_path = self.root / "engine_identity_lock.json"
        self.lock_path.write_text(
            json.dumps(
                {
                    "schema_version": 1,
                    "godot_version": "4.6.1.stable.official",
                    "godot_executable_sha256": hashlib.sha256(self.executable.read_bytes()).hexdigest(),
                }, sort_keys=True,
            ) + "\n",
            encoding="utf-8",
        )
        (self.project / "tracked.gd").write_text("extends RefCounted\n", encoding="utf-8")
        (self.project / "fixture.gd").write_text("class_name Fixture\nextends RefCounted\n", encoding="utf-8")

    def tearDown(self) -> None:
        self.temporary.cleanup()

    def fields(self) -> dict[str, object]:
        return {
            "schema_version": 1,
            "case_id": "canonical_builder_fixture",
            "project_baseline": "opening-fixture",
            "timeout_seconds": 30,
            "tracked_products": ["tracked.gd"],
            "expected_global_classes": {"Fixture": "fixture.gd"},
            "authorization": {
                "task_id": "CH01-GODOT-VALIDATION-SPEC-CANONICAL-BUILDER-01",
                "acceptance_target_id": "canonical_builder_fixture",
                "authorization_revision": 1,
                "stage": "environment_readiness",
            },
        }

    def write_template(self, fields: object, name: str = "semantic_fields.json") -> Path:
        template = self.root / name
        if isinstance(fields, str):
            template.write_text(fields, encoding="utf-8")
        else:
            template.write_text(json.dumps(fields, ensure_ascii=False) + "\n", encoding="utf-8")
        return template

    def cli_arguments(self, template: Path, *, destination: str = "specs/cli_spec.json") -> list[str]:
        return [
            "build-cold-import",
            "--project-root", str(self.project),
            "--spec-destination", destination,
            "--godot-executable", str(self.alias),
            "--fields-template", str(template),
        ]

    def run_cli(self, arguments: list[str]) -> tuple[int, str, str]:
        stdout = io.StringIO()
        stderr = io.StringIO()
        with contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
            code = spec_builder.main(arguments, lock_path=self.lock_path)
        return code, stdout.getvalue(), stderr.getvalue()

    def build(self, **changes: object) -> spec_builder.BuiltSpec:
        arguments: dict[str, object] = {
            "project_root": self.project,
            "spec_destination": "specs/cold_import_spec.json",
            "requested_godot_executable": self.alias,
            "argv_suffix": ["--headless", "--rendering-method", "gl_compatibility", "--path", str(self.project.resolve()), "--import"],
            "fields": self.fields(),
            "lock_path": self.lock_path,
        }
        arguments.update(changes)
        return spec_builder.build_cold_import_spec(**arguments)  # type: ignore[arg-type]

    def test_01_symlink_identity_derives_both_engine_fields(self) -> None:
        built = self.build()
        expected = str(self.executable.resolve())
        self.assertEqual(built.payload["godot_executable"], expected)
        self.assertEqual(built.payload["argv"][0], expected)
        self.assertEqual(built.engine_identity_lock["godot_executable_sha256"], hashlib.sha256(self.executable.read_bytes()).hexdigest())

    def test_02_written_absolute_spec_is_compatible_with_collector_normalizer(self) -> None:
        built = self.build()
        spec_path = spec_builder.write_built_spec(built)
        self.assertTrue(spec_path.is_absolute())
        normalized, _raw = collector.read_and_normalize_spec(spec_path)
        self.assertEqual(normalized["godot_executable"], str(self.executable.resolve()))
        self.assertEqual(normalized["argv"][0], normalized["godot_executable"])

    def test_03_rejects_unsafe_destinations_and_missing_inputs_without_writes_or_processes(self) -> None:
        outside = self.root / "outside"
        outside.mkdir()
        (self.project / "escape_link").symlink_to(outside, target_is_directory=True)
        missing_root = self.root / "missing-project"
        cases = {
            "absolute": {"spec_destination": str(self.root / "outside.json")},
            "parent": {"spec_destination": "../outside.json"},
            "symlink": {"spec_destination": "escape_link/outside.json"},
            "missing_root": {"project_root": missing_root},
            "missing_executable": {"requested_godot_executable": self.root / "missing-godot"},
        }
        for name, changes in cases.items():
            with self.subTest(name=name), mock.patch.object(subprocess, "run") as run:
                with self.assertRaises(spec_builder.SpecBuilderError):
                    self.build(**changes)
                run.assert_not_called()
        self.assertFalse((outside / "outside.json").exists())
        self.assertFalse((missing_root / "specs").exists())

    def test_04_rejects_conflicting_argv0_and_non_array_suffix(self) -> None:
        other = self.root / "other-godot"
        other.write_bytes(b"not-the-locked-engine")
        fields = self.fields()
        fields["argv"] = [str(other), "--headless"]
        with self.assertRaisesRegex(spec_builder.SpecBuilderError, "conflicts"):
            self.build(fields=fields, argv_suffix=["--headless"])
        with self.assertRaisesRegex(spec_builder.SpecBuilderError, "string array"):
            self.build(argv_suffix="--headless")

    def test_05_deterministic_bytes_and_write_refuses_missing_parent_or_overwrite(self) -> None:
        first = self.build()
        second = self.build()
        self.assertEqual(first.encoded_json, second.encoded_json)
        with self.assertRaisesRegex(spec_builder.SpecBuilderError, "parent"):
            spec_builder.write_built_spec(self.build(spec_destination="missing/spec.json"))
        written = spec_builder.write_built_spec(first)
        self.assertEqual(written.read_bytes(), first.encoded_json)
        with self.assertRaisesRegex(spec_builder.SpecBuilderError, "must not already exist"):
            spec_builder.write_built_spec(first)

    def test_06_publish_race_rejects_without_overwriting_competitor(self) -> None:
        built = self.build()
        original_link = spec_builder.os.link

        def create_competing_destination(source: object, destination: object) -> None:
            Path(destination).write_bytes(b"competitor-spec-bytes")
            original_link(source, destination)

        with mock.patch.object(spec_builder.os, "link", side_effect=create_competing_destination):
            with self.assertRaises(spec_builder.SpecBuilderError) as raised:
                spec_builder.write_built_spec(built)
        self.assertEqual(raised.exception.code, "spec_destination_exists")
        self.assertEqual(built.spec_path.read_bytes(), b"competitor-spec-bytes")
        self.assertEqual([path.resolve() for path in self.spec_parent.iterdir()], [built.spec_path.resolve()])

    def test_07_publish_failure_cleans_temporary_file(self) -> None:
        built = self.build()
        with mock.patch.object(spec_builder.os, "link", side_effect=OSError("publish blocked")):
            with self.assertRaises(spec_builder.SpecBuilderError) as raised:
                spec_builder.write_built_spec(built)
        self.assertEqual(raised.exception.code, "spec_write_failed")
        self.assertEqual(list(self.spec_parent.iterdir()), [])

    def test_08_cli_derives_historical_semantic_fields_and_normalizes_without_running(self) -> None:
        fields = self.fields()
        fields["case_id"] = "d3_editor_import"
        fields["authorization"] = {
            "task_id": "CH01-ROGUE-STATUS-D3-TIMED-STATE-ATOMIC-INTEGRATION-01",
            "acceptance_target_id": "d3_timed_atomic_minimum_validation",
            "authorization_revision": "1",
            "stage": "environment_import",
        }
        template = self.write_template(fields)
        code, stdout, stderr = self.run_cli(self.cli_arguments(template))
        self.assertEqual(code, 0)
        self.assertEqual(stderr, "")
        report = json.loads(stdout)
        spec_path = Path(report["spec_path"])
        self.assertTrue(spec_path.is_absolute())
        generated = json.loads(spec_path.read_text(encoding="utf-8"))
        self.assertEqual(generated["project_root"], str(self.project.resolve()))
        self.assertEqual(generated["godot_executable"], str(self.executable.resolve()))
        self.assertEqual(generated["argv"][0], generated["godot_executable"])
        self.assertEqual(generated["argv"][5], str(self.project.resolve()))
        with mock.patch.object(collector.engine_identity, "read_lock", return_value=json.loads(self.lock_path.read_text(encoding="utf-8"))):
            normalized, _raw = collector.read_and_normalize_spec(spec_path)
        self.assertEqual(normalized["argv"], generated["argv"])
        self.assertEqual(report["spec_sha256"], hashlib.sha256(spec_path.read_bytes()).hexdigest())

    def test_09_cli_rejects_reserved_or_missing_or_invalid_template_without_target(self) -> None:
        prohibited = ("project_root", "godot_executable", "argv")
        for name in prohibited:
            fields = self.fields()
            fields[name] = "forbidden"
            template = self.write_template(fields, f"forbidden-{name}.json")
            code, _stdout, stderr = self.run_cli(self.cli_arguments(template, destination=f"specs/{name}.json"))
            self.assertEqual(code, spec_builder.CLI_BUILD_FAILURE_EXIT)
            self.assertIn("forbidden_template_field", stderr)
            self.assertFalse((self.spec_parent / f"{name}.json").exists())
        fields = self.fields()
        fields.pop("authorization")
        template = self.write_template(fields, "missing.json")
        code, _stdout, stderr = self.run_cli(self.cli_arguments(template, destination="specs/missing.json"))
        self.assertEqual(code, spec_builder.CLI_BUILD_FAILURE_EXIT)
        self.assertIn("invalid_template_fields", stderr)
        invalid = self.write_template("{not-json", "invalid.json")
        code, _stdout, stderr = self.run_cli(self.cli_arguments(invalid, destination="specs/invalid.json"))
        self.assertEqual(code, spec_builder.CLI_BUILD_FAILURE_EXIT)
        self.assertIn("invalid_template_json", stderr)

    def test_10_cli_rejects_invalid_roots_engine_destinations_and_existing_target(self) -> None:
        template = self.write_template(self.fields())
        relative_root = self.cli_arguments(template)
        relative_root[relative_root.index("--project-root") + 1] = "relative-project"
        cases = [
            ("relative-root", relative_root, spec_builder.CLI_BUILD_FAILURE_EXIT, "invalid_project_root"),
            ("missing-root", self.cli_arguments(template), spec_builder.CLI_BUILD_FAILURE_EXIT, "invalid_project_root"),
            ("escape", self.cli_arguments(template, destination="../outside.json"), spec_builder.CLI_BUILD_FAILURE_EXIT, "spec_destination_escape"),
            ("parent", self.cli_arguments(template, destination="missing/spec.json"), spec_builder.CLI_WRITE_FAILURE_EXIT, "spec_parent_missing"),
        ]
        missing_root = cases[1][1]
        missing_root[missing_root.index("--project-root") + 1] = str(self.root / "missing")
        mismatch = self.root / "mismatch-godot"
        mismatch.write_bytes(b"wrong-engine")
        mismatch_args = self.cli_arguments(template, destination="specs/mismatch.json")
        mismatch_args[mismatch_args.index("--godot-executable") + 1] = str(mismatch)
        cases.append(("engine", mismatch_args, spec_builder.CLI_BUILD_FAILURE_EXIT, "engine_identity_mismatch"))
        for name, arguments, expected_code, expected_error in cases:
            with self.subTest(name=name):
                code, _stdout, stderr = self.run_cli(arguments)
                self.assertEqual(code, expected_code)
                self.assertIn(expected_error, stderr)
        existing = self.spec_parent / "existing.json"
        existing.write_bytes(b"original")
        code, _stdout, stderr = self.run_cli(self.cli_arguments(template, destination="specs/existing.json"))
        self.assertEqual(code, spec_builder.CLI_WRITE_FAILURE_EXIT)
        self.assertIn("spec_destination_exists", stderr)
        self.assertEqual(existing.read_bytes(), b"original")

    def test_11_concurrent_publish_has_one_winner_without_overwrite(self) -> None:
        barrier = threading.Barrier(2)
        results: list[tuple[spec_builder.BuiltSpec | None, spec_builder.SpecBuilderError | None]] = []

        def invoke() -> None:
            barrier.wait()
            try:
                built = self.build(spec_destination="specs/race.json")
                spec_builder.write_built_spec(built)
                results.append((built, None))
            except spec_builder.SpecBuilderError as error:
                results.append((None, error))

        first = threading.Thread(target=invoke)
        second = threading.Thread(target=invoke)
        first.start()
        second.start()
        first.join()
        second.join()
        winners = [built for built, error in results if built is not None and error is None]
        failures = [error for built, error in results if built is None and error is not None]
        self.assertEqual(len(winners), 1)
        self.assertEqual(len(failures), 1)
        self.assertEqual(failures[0].code, "spec_destination_exists")
        winner = winners[0]
        self.assertEqual(winner.spec_path.read_bytes(), winner.encoded_json)


if __name__ == "__main__":
    unittest.main()

