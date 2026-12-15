#!/usr/bin/env python3
"""Offline regressions for the R57 Return/Exit authorized recovery route."""

from __future__ import annotations

import argparse
import contextlib
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import struct
import sys
import tempfile
import unittest
from unittest import mock


ROOT = Path(__file__).resolve().parents[1]
VALIDATION_DIR = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
sys.path.insert(0, str(VALIDATION_DIR))
import product_matrix_spec_builder as builder  # noqa: E402
import oracle_diagnostic_spec_builder as diagnostic_builder  # noqa: E402

RUNNER_SPEC = importlib.util.spec_from_file_location("authorized_return_exit_runner", VALIDATION_DIR / "run_product_matrix.py")
assert RUNNER_SPEC is not None and RUNNER_SPEC.loader is not None
runner = importlib.util.module_from_spec(RUNNER_SPEC)
sys.modules[RUNNER_SPEC.name] = runner
RUNNER_SPEC.loader.exec_module(runner)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class AuthorizedProductMatrixTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.project = self.root / "project 中文 space"
        self.validation_root = self.project / "docs" / "validation"
        self.validation_root.mkdir(parents=True)
        route_source = ROOT / builder.ROUTE_MANIFEST_REL
        route = json.loads(route_source.read_text(encoding="utf-8"))
        self.route = route
        product_identity = next(
            value for value in route["authorization_identities"]
            if value["kind"] == "product_recovery_task"
        )
        self.authorization = {
            "task_id": product_identity["task_id"],
            "acceptance_target_id": product_identity["acceptance_target_id"],
            "authorization_revision": product_identity["authorization_revision"],
            "stage": "product_validation",
        }
        self.evidence = self.validation_root / self.authorization["task_id"].lower().replace("-", "_")
        self.evidence.mkdir()
        marker = {
            "schema_version": 1,
            "identity": {key: self.authorization[key] for key in builder.BASE_AUTHORIZATION_FIELDS},
            "leaf_name": self.evidence.name,
        }
        (self.evidence / builder.EVIDENCE_MARKER).write_text(json.dumps(marker), encoding="utf-8")
        for relative in set(builder.PRODUCT_PATHS + builder.HARNESS_PATHS):
            path = self.project / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(f"fixture:{relative}\n", encoding="utf-8")
        (self.project / builder.ROUTE_MANIFEST_REL).write_bytes(route_source.read_bytes())
        manifest = json.loads((ROOT / builder.CASE_MANIFEST_REL).read_text(encoding="utf-8"))
        (self.project / builder.CASE_MANIFEST_REL).write_text(json.dumps(manifest), encoding="utf-8")
        self.engine = self.root / "Godot"
        self.engine.write_bytes(b"fake-godot-4.6")
        lock = {
            "schema_version": 1,
            "godot_version": "4.6.fixture",
            "godot_executable_sha256": sha256(self.engine),
        }
        (self.project / "tools/godot_validation/engine_identity_lock.json").write_text(json.dumps(lock), encoding="utf-8")
        engine_identity = {
            "actual_executable_sha256": sha256(self.engine),
            "actual_version": "4.6.fixture",
        }
        self.environment = self.evidence / "environment_result.json"
        environment_payload = {
            "qualified": True,
            "failure_codes": [],
            "product_hashes_unchanged": True,
            "project_process_count": 1,
            "authorization": {**self.authorization, "stage": "environment_readiness"},
            "version_probe": {"engine_identity": engine_identity},
        }
        tracked = {
            relative: sha256(self.project / relative)
            for relative in set(builder.discover_product_paths(self.project) + builder.HARNESS_PATHS)
        }
        environment_payload["tracked_products_before"] = tracked
        environment_payload["tracked_products_after"] = tracked
        self.environment.write_text(json.dumps(environment_payload), encoding="utf-8")
        self.qualification = self.evidence / "qualification_result.json"
        cold_spec = self.evidence / "cold_import_pre_spec.json"
        cold_spec.write_text("{}\n", encoding="utf-8")
        qualification_authorization = {**self.authorization, "stage": "harness_qualification"}
        qualification_payload = {
            "qualified": True,
            "failures": [],
            "return_code": 0,
            "terminal_marker_count": 1,
            "project_load_process_count": 1,
            "environment_preflight": {
                "cold_import_result": str(self.environment.resolve()),
                "cold_import_result_sha256": sha256(self.environment),
            },
            "fingerprint": {
                "engine_identity": engine_identity,
                "project_baseline": "candidate-head",
                "sources": [
                    {
                        "path": str((self.project / relative).resolve()),
                        "sha256": sha256(self.project / relative),
                    }
                    for relative in builder.QUALIFIED_HARNESS_SOURCE_PATHS
                ],
            },
            "authorization": qualification_authorization,
            "authorization_key": builder._authorization_key(qualification_authorization),
            "canonical_baseline": "canonical-baseline",
            "candidate_head": "candidate-head",
            "cold_import_spec_sha256": sha256(cold_spec),
            "cold_import_result_sha256": sha256(self.environment),
            "engine_identity": engine_identity,
            "environment_result_sha256": sha256(self.environment),
            "execution_tool_hashes": builder.chain_builder.execution_tool_hashes(
                self.project.resolve(), route
            ),
            "godot_project_process_count": 1,
            "stage_terminal_state": "completed",
            "failure_classification": "none",
            "terminal_marker": route["qualification"]["terminal_marker"],
        }
        self.qualification.write_text(json.dumps(qualification_payload), encoding="utf-8")

    def tearDown(self) -> None:
        self.temporary.cleanup()

    def build(self) -> dict[str, object]:
        return builder.build_product_matrix_spec(
            project_root_value=self.project,
            evidence_root_value=self.evidence,
            godot_executable=self.engine,
            environment_result=self.environment,
            qualification_result=self.qualification,
        )

    def write_spec(self) -> Path:
        return builder.write_product_matrix_spec(self.evidence, self.build())

    def arguments(self, spec: Path) -> argparse.Namespace:
        return argparse.Namespace(
            spec=str(spec.resolve()),
            project_root=str(self.project.resolve()),
            evidence_root=str(self.evidence.resolve()),
            run_id="display-label",
        )

    @staticmethod
    def argument_value(argv: list[str], prefix: str) -> str:
        return next(item for item in argv if item.startswith(prefix)).split("=", 1)[1]

    def successful_process(
        self,
        mutate_result: object | None = None,
        *,
        log_marker: str | None = None,
        duplicate_log_marker: bool = False,
        raw_result: str | None = None,
    ):
        def success(argv: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
            case_id = self.argument_value(argv, "--return-exit-case=")
            result_path = Path(self.argument_value(argv, "--return-exit-result="))
            terminal_marker = f"{builder.RESULT_TERMINAL_MARKER_PREFIX}{case_id}"
            assertions = [
                {"assertion_id": "fixture_assertion", "passed": True, "actual": True, "expected": True}
            ]
            if case_id in {"pause_return_cancel", "pause_return_cancel_960"}:
                snapshot = {field: False for field in builder.PAUSE_CANCEL_SNAPSHOT_FIELDS}
                for field in set(builder.PAUSE_CANCEL_SNAPSHOT_FIELDS).difference({
                    "return_to_lobby_requested", "runtime_initialized", "wave_in_progress",
                    "game_paused", "test_music_playing",
                }):
                    snapshot[field] = 0
                snapshot["runtime_initialized"] = True
                snapshot["current_wave_index"] = -1
                assertions = [
                    {
                        "assertion_id": "pause_cancel_arrangement_quiescent",
                        "passed": True,
                        "actual": {
                            "ready": True,
                            "reason": "ok",
                            "snapshot": dict(snapshot),
                            "stable_frame_count": 2,
                            "elapsed_ms": 20,
                        },
                        "expected": {"ready": True, "reason": "ok", "stable_frame_count": 2},
                    },
                    {
                        "assertion_id": "cancel_cleanup_unchanged",
                        "passed": True,
                        "actual": dict(snapshot),
                        "expected": dict(snapshot),
                    },
                ]
            result = {
                "schema_version": builder.RESULT_SCHEMA_VERSION,
                "task_id": self.argument_value(argv, builder.CONSUMER_IDENTITY_ARGUMENT_PREFIXES["task_id"]),
                "acceptance_target_id": self.argument_value(
                    argv, builder.CONSUMER_IDENTITY_ARGUMENT_PREFIXES["acceptance_target_id"]
                ),
                "authorization_revision": int(
                    self.argument_value(argv, builder.CONSUMER_IDENTITY_ARGUMENT_PREFIXES["authorization_revision"])
                ),
                "stage": self.argument_value(argv, builder.CONSUMER_IDENTITY_ARGUMENT_PREFIXES["stage"]),
                "case_id": case_id,
                "passed": True,
                "reason": "ok",
                "assertion_count": len(assertions),
                "failed_assertion_count": 0,
                "assertions": assertions,
                "terminal_marker": terminal_marker,
            }
            if callable(mutate_result):
                mutate_result(result)
            result_path.write_text(raw_result if raw_result is not None else json.dumps(result) + "\n", encoding="utf-8")
            output = kwargs["stdout"]
            emitted_marker = log_marker if log_marker is not None else terminal_marker
            output.write(f"{emitted_marker}\n".encode("utf-8"))  # type: ignore[union-attr]
            if duplicate_log_marker:
                output.write(f"{emitted_marker}\n".encode("utf-8"))  # type: ignore[union-attr]
            captures = [item for item in argv if item.startswith("--return-exit-capture=")]
            resolution_text = argv[argv.index("--resolution") + 1]
            width_text, height_text = resolution_text.split("x", 1)
            png_header = (
                b"\x89PNG\r\n\x1a\n"
                + b"\x00\x00\x00\x0dIHDR"
                + struct.pack(">II", int(width_text), int(height_text))
            )
            for capture_argument in captures:
                Path(capture_argument.split("=", 1)[1]).write_bytes(png_header)
            return subprocess.CompletedProcess(argv, 0)

        return success

    def invoke(self, spec: Path, side_effect: object | None = None) -> tuple[int, mock.Mock]:
        process = mock.Mock()
        process.side_effect = self.successful_process() if side_effect is None else side_effect
        stdout = io.StringIO()
        stderr = io.StringIO()
        with mock.patch.object(runner, "parse_args", return_value=self.arguments(spec)), mock.patch.object(
            runner.subprocess, "run", process
        ), contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
            code = runner.main()
        return code, process

    def stage_record(self) -> dict[str, object]:
        records = list((self.evidence / "authorization").glob("*.json"))
        self.assertEqual(len(records), 1)
        return json.loads(records[0].read_text(encoding="utf-8"))

    def test_01_builder_binds_all_required_inputs_deterministically(self) -> None:
        first = self.build()
        second = self.build()
        self.assertEqual(first, second)
        self.assertEqual(first["authorization"], self.authorization)
        self.assertEqual(
            first["consumer_result_contract"],
            builder.build_consumer_result_contract(self.authorization),
        )
        self.assertEqual(first["authorization_route"]["sha256"], builder.ROUTE_MANIFEST_SHA256)  # type: ignore[index]
        self.assertEqual(first["authorization_route"]["predecessor"]["original_nonconvergent_attempt_count"], 2)  # type: ignore[index]
        self.assertEqual(first["case_manifest"]["role"], "case_and_screenshot_oracle_only")  # type: ignore[index]
        self.assertIs(first["case_manifest"]["authorization_source"], False)  # type: ignore[index]
        self.assertEqual(len(first["case_manifest"]["case_ids"]), 20)  # type: ignore[index]
        self.assertEqual(len(first["expected_screenshots"]), 8)
        self.assertEqual(first["pre_pause_quiescence_gate"], self.route["pre_pause_quiescence_gate"])
        self.assertEqual(first["product_hash"], builder._aggregate_hash(first["product_files"]))  # type: ignore[arg-type]
        self.assertEqual(first["harness_hash"], builder._aggregate_hash(first["harness_files"]))  # type: ignore[arg-type]

    def test_02_canonical_root_rejects_uppercase_symlink_and_escape(self) -> None:
        uppercase = self.validation_root / self.authorization["task_id"]
        uppercase.mkdir()
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            builder.validate_evidence_root(self.project.resolve(), uppercase)
        self.assertEqual(raised.exception.code, "evidence_marker_invalid")
        outside_result = self.root / "outside-result.json"
        outside_result.write_text("{}", encoding="utf-8")
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            builder.build_product_matrix_spec(
                project_root_value=self.project,
                evidence_root_value=self.evidence,
                godot_executable=self.engine,
                environment_result=outside_result,
                qualification_result=self.qualification,
            )
        self.assertEqual(raised.exception.code, "environment_result_invalid")
        outside = self.root / "outside"
        outside.mkdir()
        original = self.validation_root / (self.evidence.name + "_original")
        self.evidence.rename(original)
        self.evidence.symlink_to(outside, target_is_directory=True)
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            builder.validate_evidence_root(self.project.resolve(), self.evidence)
        self.assertEqual(raised.exception.code, "evidence_root_unsafe")
        with self.assertRaises(builder.ProductMatrixSpecError):
            builder.build_product_matrix_spec(
                project_root_value=self.project,
                evidence_root_value=self.evidence,
                godot_executable=self.engine,
                environment_result=self.root / "outside.json",
                qualification_result=self.qualification,
            )

    def test_03_validation_parent_symlink_is_rejected(self) -> None:
        original = self.project / "docs" / "validation-original"
        self.validation_root.rename(original)
        outside = self.root / "outside-validation"
        outside.mkdir()
        self.validation_root.symlink_to(outside, target_is_directory=True)
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            builder.validate_evidence_root(self.project.resolve(), self.evidence)
        self.assertEqual(raised.exception.code, "evidence_parent_unsafe")

    def test_04_identity_conflict_fails_without_stage_reservation(self) -> None:
        marker = self.evidence / builder.EVIDENCE_MARKER
        value = json.loads(marker.read_text(encoding="utf-8"))
        value["identity"]["authorization_revision"] = "3"
        marker.write_text(json.dumps(value), encoding="utf-8")
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            self.build()
        self.assertEqual(raised.exception.code, "evidence_identity_conflict")
        self.assertFalse((self.evidence / "authorization").exists())

    def test_05_prerequisite_or_file_drift_fails_before_process_and_reservation(self) -> None:
        spec = self.write_spec()
        (self.project / builder.PRODUCT_PATHS[0]).write_text("drift", encoding="utf-8")
        code, process = self.invoke(spec)
        self.assertEqual(code, 2)
        process.assert_not_called()
        self.assertFalse((self.evidence / "authorization").exists())

    def test_06_qualification_environment_drift_fails_before_reservation(self) -> None:
        qualification = json.loads(self.qualification.read_text(encoding="utf-8"))
        qualification["environment_preflight"]["cold_import_result_sha256"] = "0" * 64
        self.qualification.write_text(json.dumps(qualification), encoding="utf-8")
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            self.build()
        self.assertEqual(raised.exception.code, "qualification_environment_drift")
        self.assertFalse((self.evidence / "authorization").exists())

    def test_07_manifest_case_tamper_fails_before_reservation(self) -> None:
        manifest_path = self.project / builder.CASE_MANIFEST_REL
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        manifest["case_ids"][0] = "replacement_case"
        manifest_path.write_text(json.dumps(manifest), encoding="utf-8")
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            self.build()
        self.assertEqual(raised.exception.code, "case_manifest_invalid")
        self.assertFalse((self.evidence / "authorization").exists())

    def test_08_success_writes_twenty_case_receipts_and_eight_hashes(self) -> None:
        spec = self.write_spec()
        code, process = self.invoke(spec)
        self.assertEqual(code, 0)
        self.assertEqual(process.call_count, 20)
        for call in process.call_args_list:
            kwargs = call.kwargs
            self.assertIs(kwargs["shell"], False)
            argv = call.args[0]
            separator = argv.index("--")
            self.assertTrue(all(item.startswith("--") for item in argv[separator + 1 :]))
        record = self.stage_record()
        self.assertEqual(record["state"], "completed")
        self.assertEqual(record["history"][-1]["outcome"], "success")  # type: ignore[index]
        receipt_path = next((self.evidence / "runs").rglob("matrix_receipt.json"))
        receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
        self.assertEqual(receipt["matrix_case_attempt_count"], 20)
        self.assertEqual(receipt["godot_process_count"], 20)
        self.assertEqual(sum(len(item["screenshots"]) for item in receipt["cases"]), 8)
        self.assertTrue(all(item["result_validation"]["valid"] for item in receipt["cases"]))
        self.assertTrue(all(item["result_validation"]["assertion_count"] > 0 for item in receipt["cases"]))

    def test_09_duplicate_authorization_never_starts_another_process(self) -> None:
        spec = self.write_spec()
        first_code, _first = self.invoke(spec)
        self.assertEqual(first_code, 0)
        second_code, second = self.invoke(spec)
        self.assertEqual(second_code, 2)
        second.assert_not_called()
        self.assertEqual(self.stage_record()["history"][-1]["outcome"], "success")  # type: ignore[index]

    def test_10_case_failure_is_a_unique_completed_terminal(self) -> None:
        spec = self.write_spec()
        failure = subprocess.CompletedProcess(["fake"], 7)
        code, process = self.invoke(spec, lambda *_args, **_kwargs: failure)
        self.assertEqual(code, 1)
        self.assertEqual(process.call_count, 1)
        self.assertEqual(self.stage_record()["history"][-1]["outcome"], "case_failure")  # type: ignore[index]

    def test_11_timeout_and_launch_error_each_complete_the_stage(self) -> None:
        for name, error, expected in (
            ("timeout", subprocess.TimeoutExpired(["fake"], 1), "timeout"),
            ("launch", OSError("fixture"), "launch_error"),
        ):
            with self.subTest(name=name):
                if (self.evidence / "authorization").exists():
                    for path in sorted((self.evidence / "authorization").glob("*.json")):
                        path.unlink()
                    (self.evidence / "authorization").rmdir()
                    for path in sorted((self.evidence / "runs").rglob("*"), reverse=True):
                        path.rmdir() if path.is_dir() else path.unlink()
                    (self.evidence / "runs").rmdir()
                spec = self.evidence / builder.SPEC_FILENAME
                if not spec.exists():
                    spec = self.write_spec()
                code, process = self.invoke(spec, error)
                self.assertEqual(code, 1)
                self.assertEqual(process.call_count, 1)
                terminal = self.stage_record()["history"][-1]  # type: ignore[index]
                self.assertEqual(terminal["outcome"], expected)
                self.assertEqual(terminal["godot_process_count"], 1 if name == "timeout" else 0)
                receipt_path = next((self.evidence / "runs").rglob("matrix_receipt.json"))
                receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
                item = receipt["cases"][0]
                log_path = receipt_path.parent / item["raw_log_path"]
                self.assertTrue(log_path.is_file())
                self.assertEqual(item["raw_log_sha256"], sha256(log_path))

    def test_12_unexpected_exception_completes_without_retry(self) -> None:
        spec = self.write_spec()
        with mock.patch.object(runner, "parse_args", return_value=self.arguments(spec)), mock.patch.object(
            runner, "_run_matrix", side_effect=RuntimeError("fixture")
        ), mock.patch.object(runner.subprocess, "run") as process, contextlib.redirect_stdout(io.StringIO()):
            code = runner.main()
        self.assertEqual(code, 1)
        process.assert_not_called()
        self.assertEqual(self.stage_record()["history"][-1]["outcome"], "exception")  # type: ignore[index]

    def test_13_spec_publish_is_create_once(self) -> None:
        payload = self.build()
        path = builder.write_product_matrix_spec(self.evidence, payload)
        original = path.read_bytes()
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            builder.write_product_matrix_spec(self.evidence, payload)
        self.assertEqual(raised.exception.code, "spec_already_exists")
        self.assertEqual(path.read_bytes(), original)

    def test_14_consumer_identity_is_derived_from_the_validated_spec(self) -> None:
        spec = self.write_spec()
        code, process = self.invoke(spec)
        self.assertEqual(code, 0)
        first_argv = process.call_args_list[0].args[0]
        separator = first_argv.index("--")
        user_args = first_argv[separator + 1 :]
        expected = builder.consumer_identity_arguments(self.build()["consumer_result_contract"])
        for argument in expected:
            self.assertEqual(user_args.count(argument), 1)

    def assert_result_rejected(self, side_effect: object, expected_reason: str) -> None:
        spec = self.write_spec()
        code, process = self.invoke(spec, side_effect)
        self.assertEqual(code, 1)
        self.assertEqual(process.call_count, 1)
        self.assertEqual(self.stage_record()["history"][-1]["outcome"], "case_failure")  # type: ignore[index]
        receipt_path = next((self.evidence / "runs").rglob("matrix_receipt.json"))
        receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
        self.assertEqual(receipt["cases"][0]["result_validation"]["reason"], expected_reason)

    def test_15_result_authorization_identity_mismatch_fails_closed(self) -> None:
        self.assert_result_rejected(
            self.successful_process(lambda result: result.update({"authorization_revision": 2})),
            "result_identity_mismatch",
        )

    def test_15a_result_task_identity_mismatch_fails_closed(self) -> None:
        self.assert_result_rejected(
            self.successful_process(lambda result: result.update({"task_id": "another_task"})),
            "result_identity_mismatch",
        )

    def test_15b_result_acceptance_target_identity_mismatch_fails_closed(self) -> None:
        self.assert_result_rejected(
            self.successful_process(lambda result: result.update({"acceptance_target_id": "another_target"})),
            "result_identity_mismatch",
        )

    def test_15c_result_stage_identity_mismatch_fails_closed(self) -> None:
        self.assert_result_rejected(
            self.successful_process(lambda result: result.update({"stage": "harness_qualification"})),
            "result_identity_mismatch",
        )

    def test_16_result_case_id_mismatch_fails_closed(self) -> None:
        self.assert_result_rejected(
            self.successful_process(lambda result: result.update({"case_id": "another_case"})),
            "result_case_mismatch",
        )

    def test_17_result_assertion_count_mismatch_fails_closed(self) -> None:
        self.assert_result_rejected(
            self.successful_process(lambda result: result.update({"assertion_count": 2})),
            "result_assertion_count_mismatch",
        )

    def test_18_result_pass_status_must_be_explicit_success(self) -> None:
        self.assert_result_rejected(
            self.successful_process(lambda result: result.update({"passed": False, "reason": "assertion_failed"})),
            "result_not_passed",
        )

    def test_19_result_terminal_marker_must_match_case_and_log(self) -> None:
        self.assert_result_rejected(
            self.successful_process(lambda result: result.update({"terminal_marker": "wrong"})),
            "result_terminal_marker_mismatch",
        )

    def test_20_log_terminal_marker_must_be_unique_and_exact(self) -> None:
        self.assert_result_rejected(
            self.successful_process(log_marker=f"{builder.RESULT_TERMINAL_MARKER_PREFIX}wrong_case"),
            "result_terminal_marker_mismatch",
        )

    def test_21_malformed_result_json_fails_closed(self) -> None:
        self.assert_result_rejected(
            self.successful_process(raw_result="{not-json\n"),
            "result_json_invalid",
        )

    def test_22_consumer_uses_supported_path_api_and_has_no_frozen_identity(self) -> None:
        consumer = (VALIDATION_DIR / "return_exit_case_consumer.gd").read_text(encoding="utf-8")
        self.assertIn("path_text.is_absolute_path()", consumer)
        self.assertNotIn("path_text.is_absolute()", consumer)
        self.assertNotIn("CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01", consumer)
        for prefix in builder.CONSUMER_IDENTITY_ARGUMENT_PREFIXES.values():
            self.assertIn(prefix, consumer)

    def test_23_extra_result_field_fails_closed(self) -> None:
        self.assert_result_rejected(
            self.successful_process(lambda result: result.update({"unexpected": True})),
            "result_schema_invalid",
        )

    def test_24_duplicate_assertion_id_fails_closed(self) -> None:
        def duplicate_assertion(result: dict[str, object]) -> None:
            assertions = result["assertions"]
            assert isinstance(assertions, list)
            assertions.append(dict(assertions[0]))
            result["assertion_count"] = 2

        self.assert_result_rejected(
            self.successful_process(duplicate_assertion),
            "result_assertions_invalid",
        )

    def test_25_duplicate_log_terminal_marker_fails_closed(self) -> None:
        self.assert_result_rejected(
            self.successful_process(duplicate_log_marker=True),
            "result_terminal_marker_mismatch",
        )

    def test_26_route_manifest_is_the_only_frozen_authorization_source(self) -> None:
        route_path = self.project / builder.ROUTE_MANIFEST_REL
        route = json.loads(route_path.read_text(encoding="utf-8"))
        product_identity = next(value for value in route["authorization_identities"] if value["kind"] == "product_recovery_task")
        self.assertEqual({**{key: product_identity[key] for key in builder.BASE_AUTHORIZATION_FIELDS}, "stage": "product_validation"}, self.authorization)
        self.assertEqual(route["predecessor"]["original_acceptance_target_id"], "return_exit_first_version_explicit_token_consumer_recovery")
        self.assertEqual(route["predecessor"]["original_nonconvergent_attempt_count"], 2)
        self.assertEqual(route["predecessor"]["prohibited_original_authorization_revisions"], [3])
        self.assertTrue(route["predecessor"]["direct_original_matrix_rerun_prohibited"])
        self.assertTrue(route["predecessor"]["history_reset_by_new_identity_prohibited"])
        self.assertNotIn(
            "authorization_source",
            (self.project / builder.CASE_MANIFEST_REL).read_text(encoding="utf-8"),
        )

    def test_26a_case_manifest_legacy_identity_is_not_an_authorization_source(self) -> None:
        manifest_path = self.project / builder.CASE_MANIFEST_REL
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        manifest.update({"task_id": "arbitrary", "acceptance_target_id": "arbitrary", "authorization_revision": 99})
        manifest_path.write_text(json.dumps(manifest), encoding="utf-8")
        _path, route, authorization = builder._validated_route_manifest(self.project.resolve())
        builder._validated_manifest(self.project.resolve(), route)
        self.assertEqual(authorization, self.authorization)

    def test_26b_qualification_must_bind_current_consumer_sources(self) -> None:
        qualification = json.loads(self.qualification.read_text(encoding="utf-8"))
        qualification["fingerprint"]["sources"] = qualification["fingerprint"]["sources"][:-1]
        self.qualification.write_text(json.dumps(qualification), encoding="utf-8")
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            self.build()
        self.assertEqual(raised.exception.code, "qualification_source_missing")
        self.assertFalse((self.evidence / "authorization").exists())

    def test_26c_qualification_source_hash_drift_fails_closed(self) -> None:
        qualification = json.loads(self.qualification.read_text(encoding="utf-8"))
        qualification["fingerprint"]["sources"][0]["sha256"] = "0" * 64
        self.qualification.write_text(json.dumps(qualification), encoding="utf-8")
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            self.build()
        self.assertEqual(raised.exception.code, "qualification_source_drift")
        self.assertFalse((self.evidence / "authorization").exists())

    def test_26c2_malformed_qualification_fingerprint_fails_closed(self) -> None:
        qualification = json.loads(self.qualification.read_text(encoding="utf-8"))
        qualification["fingerprint"] = []
        self.qualification.write_text(json.dumps(qualification), encoding="utf-8")
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            self.build()
        self.assertEqual(raised.exception.code, "qualification_identity_mismatch")
        self.assertFalse((self.evidence / "authorization").exists())

    def test_26d_authorization_and_runs_symlinks_fail_before_reservation(self) -> None:
        for name in ("authorization", "runs"):
            with self.subTest(name=name):
                outside = self.root / f"outside-{name}"
                outside.mkdir()
                child = self.evidence / name
                child.symlink_to(outside, target_is_directory=True)
                with self.assertRaises(builder.ProductMatrixSpecError) as raised:
                    self.build()
                self.assertEqual(raised.exception.code, "evidence_output_unsafe")
                child.unlink()
                child.write_text("not-a-directory", encoding="utf-8")
                with self.assertRaises(builder.ProductMatrixSpecError) as raised:
                    self.build()
                self.assertEqual(raised.exception.code, "evidence_output_unsafe")
                child.unlink()

    def test_26e_qualification_source_escape_and_duplicate_fail_closed(self) -> None:
        original = json.loads(self.qualification.read_text(encoding="utf-8"))
        variants = []
        escaped = json.loads(json.dumps(original))
        outside = self.root / "outside.gd"
        outside.write_text("fixture", encoding="utf-8")
        escaped["fingerprint"]["sources"][0]["path"] = str(outside)
        variants.append((escaped, "qualification_sources_invalid"))
        duplicated = json.loads(json.dumps(original))
        duplicated["fingerprint"]["sources"].append(dict(duplicated["fingerprint"]["sources"][0]))
        variants.append((duplicated, "qualification_source_drift"))
        for payload, expected_code in variants:
            with self.subTest(expected_code=expected_code):
                self.qualification.write_text(json.dumps(payload), encoding="utf-8")
                with self.assertRaises(builder.ProductMatrixSpecError) as raised:
                    self.build()
                self.assertEqual(raised.exception.code, expected_code)
                self.assertFalse((self.evidence / "authorization").exists())

    def test_27_route_manifest_drift_fails_before_process_or_reservation(self) -> None:
        route_path = self.project / builder.ROUTE_MANIFEST_REL
        route = json.loads(route_path.read_text(encoding="utf-8"))
        route["authorization_identities"][1]["acceptance_target_id"] = "arbitrary_target"
        route_path.write_text(json.dumps(route), encoding="utf-8")
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            self.build()
        self.assertEqual(raised.exception.code, "route_manifest_drift")
        self.assertFalse((self.evidence / "authorization").exists())

    def test_28_old_target_and_missing_marker_identity_fail_closed(self) -> None:
        marker_path = self.evidence / builder.EVIDENCE_MARKER
        marker = json.loads(marker_path.read_text(encoding="utf-8"))
        marker["identity"]["acceptance_target_id"] = "return_exit_first_version_explicit_token_consumer_recovery"
        marker_path.write_text(json.dumps(marker), encoding="utf-8")
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            self.build()
        self.assertEqual(raised.exception.code, "evidence_identity_conflict")
        marker["identity"].pop("authorization_revision")
        marker_path.write_text(json.dumps(marker), encoding="utf-8")
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            self.build()
        self.assertEqual(raised.exception.code, "evidence_marker_invalid")
        self.assertFalse((self.evidence / "authorization").exists())

    def test_29_spec_identity_tamper_never_starts_or_reserves(self) -> None:
        spec_path = self.write_spec()
        spec = json.loads(spec_path.read_text(encoding="utf-8"))
        spec["authorization"]["authorization_revision"] = "2"
        spec_path.write_text(json.dumps(spec), encoding="utf-8")
        code, process = self.invoke(spec_path)
        self.assertEqual(code, 2)
        process.assert_not_called()
        self.assertFalse((self.evidence / "authorization").exists())

    def test_30_runner_matrix_drift_never_starts_or_reserves(self) -> None:
        spec_path = self.write_spec()
        first = runner.CASES[0]
        variants = (
            runner.CASES[:-1],
            (runner.Case(first.case_id, first.resolution, 1, first.capture_name, first.extra_user_args), *runner.CASES[1:]),
            (runner.Case(first.case_id, "960x540", first.token_count, first.capture_name, first.extra_user_args), *runner.CASES[1:]),
        )
        for cases in variants:
            with self.subTest(cases=len(cases)), mock.patch.object(runner, "CASES", cases):
                code, process = self.invoke(spec_path)
                self.assertEqual(code, 2)
                process.assert_not_called()
                self.assertFalse((self.evidence / "authorization").exists())

    def test_30a_post_reservation_drift_completes_once_without_process(self) -> None:
        spec_path = self.write_spec()
        valid = self.build()
        drift = builder.ProductMatrixSpecError("product_file_drift", "fixture drift")
        process = mock.Mock()
        with mock.patch.object(runner, "parse_args", return_value=self.arguments(spec_path)), mock.patch.object(
            runner.spec_builder, "validate_product_matrix_spec", side_effect=[valid, drift]
        ), mock.patch.object(runner.subprocess, "run", process), contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            code = runner.main()
        self.assertEqual(code, 1)
        process.assert_not_called()
        terminal = self.stage_record()["history"][-1]  # type: ignore[index]
        self.assertEqual(terminal["outcome"], "pre_execution_drift")
        self.assertEqual(terminal["godot_process_count"], 0)

    def test_31_python_sources_do_not_embed_retired_authorization_identity(self) -> None:
        sources = "\n".join(
            (VALIDATION_DIR / name).read_text(encoding="utf-8")
            for name in ("product_matrix_spec_builder.py", "run_product_matrix.py")
        )
        self.assertNotIn("CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-02", sources)
        self.assertNotIn('"authorization_revision": "2"', sources)
        self.assertNotIn("return-exit-product-matrix-revision-2", sources)

    def test_32_diagnostic_spec_uses_its_own_prerequisites_and_fixed_case(self) -> None:
        route = json.loads((self.project / builder.ROUTE_MANIFEST_REL).read_text(encoding="utf-8"))
        identity = next(
            value for value in route["authorization_identities"]
            if value["kind"] == "oracle_diagnostic_task"
        )
        authorization = {
            "task_id": identity["task_id"],
            "acceptance_target_id": identity["acceptance_target_id"],
            "authorization_revision": identity["authorization_revision"],
            "stage": "oracle_diagnostic",
        }
        evidence = self.validation_root / authorization["task_id"].lower().replace("-", "_")
        evidence.mkdir()
        (evidence / builder.EVIDENCE_MARKER).write_text(json.dumps({
            "schema_version": 1,
            "identity": {key: authorization[key] for key in builder.BASE_AUTHORIZATION_FIELDS},
            "leaf_name": evidence.name,
        }), encoding="utf-8")

        environment = evidence / "environment_result.json"
        environment_payload = json.loads(self.environment.read_text(encoding="utf-8"))
        environment_payload["authorization"] = {**authorization, "stage": "environment_readiness"}
        environment.write_text(json.dumps(environment_payload), encoding="utf-8")

        qualification = evidence / "qualification_result.json"
        qualification_payload = json.loads(self.qualification.read_text(encoding="utf-8"))
        qualification_authorization = {**authorization, "stage": "harness_qualification"}
        qualification_payload["authorization"] = qualification_authorization
        qualification_payload["authorization_key"] = builder._authorization_key(qualification_authorization)
        qualification_payload["cold_import_result_sha256"] = sha256(environment)
        qualification_payload["environment_result_sha256"] = sha256(environment)
        qualification_payload["environment_preflight"] = {
            "cold_import_result": str(environment.resolve()),
            "cold_import_result_sha256": sha256(environment),
        }
        qualification.write_text(json.dumps(qualification_payload), encoding="utf-8")

        payload = diagnostic_builder.build_oracle_diagnostic_spec(
            project_root_value=self.project,
            evidence_root_value=evidence,
            godot_executable=self.engine,
            environment_result=environment,
            qualification_result=qualification,
        )
        self.assertEqual(payload["authorization"], authorization)
        self.assertEqual(payload["case_contract"]["case_id"], "pause_return_cancel")  # type: ignore[index]
        self.assertEqual(payload["case_contract"]["resolution"], "1536x864")  # type: ignore[index]
        self.assertEqual(payload["expected_screenshots"], ["pause-return-confirmation-1536x864.png"])
        self.assertEqual(payload["pre_pause_quiescence_gate"], route["pre_pause_quiescence_gate"])
        with self.assertRaises(builder.ProductMatrixSpecError) as raised:
            builder.build_product_matrix_spec(
                project_root_value=self.project,
                evidence_root_value=evidence,
                godot_executable=self.engine,
                environment_result=environment,
                qualification_result=qualification,
            )
        self.assertEqual(raised.exception.code, "evidence_identity_conflict")


if __name__ == "__main__":
    unittest.main(verbosity=2)

