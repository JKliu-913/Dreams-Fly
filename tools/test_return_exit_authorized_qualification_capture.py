#!/usr/bin/env python3
"""Offline R60 authorization, qualification-layout, and capture regressions."""

from __future__ import annotations

import json
import io
from pathlib import Path
import shutil
import sys
import tempfile
from typing import Any, Callable
import unittest
from unittest import mock
from contextlib import redirect_stdout


ROOT = Path(__file__).resolve().parents[1]
TOOLS_DIR = ROOT / "tools" / "godot_validation"
VALIDATION_DIR = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
sys.path.insert(0, str(TOOLS_DIR))
sys.path.insert(0, str(VALIDATION_DIR))
import authorized_chain_spec_builder as chain  # noqa: E402
import output_layout  # noqa: E402
import qualify_harness as qualifier  # noqa: E402


class AuthorizedQualificationCaptureTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory()
        self.project = Path(self.temporary.name) / "project 中文"
        self.evidence = (
            self.project
            / "docs"
            / "validation"
            / "ch01_return_exit_harness_control_flow_totality_qualification_01"
        )
        self.evidence.mkdir(parents=True)
        self.authorization = {
            "task_id": "CH01-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-QUALIFICATION-01",
            "acceptance_target_id": "return_exit_harness_control_flow_totality_qualification",
            "authorization_revision": "1",
            "stage": "harness_qualification",
        }
        marker = {
            "schema_version": 1,
            "identity": {key: self.authorization[key] for key in chain.AUTHORIZATION_BASE_FIELDS},
            "leaf_name": self.evidence.name,
        }
        (self.evidence / chain.EVIDENCE_MARKER).write_text(json.dumps(marker), encoding="utf-8")
        route = json.loads((ROOT / chain.ROUTE_MANIFEST_REL).read_text(encoding="utf-8"))
        self.route_template = route
        bound = set(route["qualification"]["execution_tools"])
        bound.update(route["qualification"]["harness_sources"])
        bound.update(route["qualification"]["declared_dependencies"])
        bound.add(chain.ROUTE_MANIFEST_REL)
        for relative in sorted(bound):
            source = ROOT / relative
            target = self.project / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            if source.is_file():
                shutil.copyfile(source, target)
            else:
                target.write_text("fixture\n", encoding="utf-8")
        for relative in chain.PRODUCT_TRACKED_PATHS:
            target = self.project / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            if not target.exists():
                target.write_text(f"fixture:{relative}\n", encoding="utf-8")
        self.cold_spec = self.evidence / chain.COLD_SPEC_FILENAME
        self.cold_result = self.evidence / "cold_import_result.json"
        self.cold_spec.write_text("{}\n", encoding="utf-8")
        self.cold_result.write_text("{}\n", encoding="utf-8")
        self.source = self.project / route["qualification"]["minimum_loader"]
        self.spec_path = self.evidence / chain.QUALIFICATION_SPEC_FILENAME
        route_path = self.project / chain.ROUTE_MANIFEST_REL
        self.spec = {
            "schema_version": 1,
            "case_id": route["qualification"]["case_id"],
            "cwd": str(self.project.resolve()),
            "argv": [sys.executable, "--path", str(self.project.resolve())],
            "timeout_seconds": 1,
            "terminal_marker": route["qualification"]["terminal_marker"],
            "godot_executable": sys.executable,
            "project_baseline": "candidate-head",
            "harness_sources": [str(self.source.resolve())],
            "declared_dependencies": [],
            "additional_log_paths": [],
            "environment_preflight": {
                "cold_import_spec": str(self.cold_spec.resolve()),
                "cold_import_result": str(self.cold_result.resolve()),
            },
            "authorization": self.authorization,
            "authorization_key": output_layout.authorization_key(self.authorization),
            "evidence_root": str(self.evidence.resolve()),
            "canonical_baseline": "canonical-baseline",
            "candidate_head": "candidate-head",
            "authorization_route": {
                "path": str(route_path.resolve()),
                "sha256": chain.sha256_file(route_path),
                "route_id": route["route_id"],
                "identity_kind": "qualification_task",
            },
            "cold_import_spec_sha256": chain.sha256_file(self.cold_spec),
            "cold_import_result_sha256": chain.sha256_file(self.cold_result),
            "environment_result_sha256": chain.sha256_file(self.cold_result),
            "execution_tool_hashes": chain.execution_tool_hashes(self.project.resolve(), route),
        }
        self.spec_path.write_text(json.dumps(self.spec), encoding="utf-8")
        self.environment_preflight = mock.patch.object(
            qualifier, "validate_environment_preflight", return_value={"mode": "offline-fixture"}
        )
        self.environment_preflight.start()

    def tearDown(self) -> None:
        self.environment_preflight.stop()
        self.temporary.cleanup()

    def _read_spec(self) -> dict[str, object]:
        return dict(self.spec)

    def _write_route_variant(
        self, transform: Callable[[dict[str, Any]], None]
    ) -> tuple[Path, dict[str, object]]:
        route_path = self.project / chain.ROUTE_MANIFEST_REL
        route = json.loads(json.dumps(self.route_template))
        transform(route)
        route_path.write_text(json.dumps(route, sort_keys=True) + "\n", encoding="utf-8")
        spec = self._read_spec()
        spec["authorization_route"] = {
            **dict(spec["authorization_route"]),
            "sha256": chain.sha256_file(route_path),
        }
        return route_path, spec

    def _successful_qualify(self, _spec: Path, output: Path, **_kwargs: object) -> int:
        (output / qualifier.LOG_FILENAME).write_text(str(self.spec["terminal_marker"]) + "\n", encoding="utf-8")
        lint = {"passed": True}
        qualifier.write_json_atomic(output / qualifier.LINT_REPORT_FILENAME, lint)
        qualifier.write_json_atomic(output / qualifier.RESULT_FILENAME, {
            "qualified": True,
            "failures": [],
            "return_code": 0,
            "terminal_marker": self.spec["terminal_marker"],
            "terminal_marker_count": 1,
            "project_load_process_count": 1,
            "fingerprint": {"engine_identity": {"actual_version": "fixture"}},
            "raw_log": qualifier.LOG_FILENAME,
            "raw_log_sha256": qualifier.sha256_file(output / qualifier.LOG_FILENAME),
            "additional_logs": [],
            "signal_observer_lint": {
                "report_path": qualifier.LINT_REPORT_FILENAME,
                "report_sha256": qualifier.sha256_file(output / qualifier.LINT_REPORT_FILENAME),
            },
        })
        return 0

    def test_route_selects_three_legal_identities_without_history_reset(self) -> None:
        _root, _route_path, route, authorization, kind = chain.authorized_identity(
            self.project.resolve(), self.evidence.resolve(), "harness_qualification"
        )
        self.assertEqual(authorization, self.authorization)
        self.assertEqual(kind, "qualification_task")
        self.assertEqual(route["predecessor"]["original_nonconvergent_attempt_count"], 2)
        self.assertEqual(route["predecessor"]["r56_zero_run_stop_count"], 1)
        self.assertEqual(route["predecessor"]["r59_qualification_stop_count"], 1)
        self.assertEqual(len(route["authorization_identities"]), 3)

    def test_cold_spec_is_derived_from_marker_route_and_locked_executable(self) -> None:
        executable = Path(sys.executable).resolve()
        lock = {
            "schema_version": 1,
            "godot_version": "fixture",
            "godot_executable_sha256": chain.sha256_file(executable),
        }
        with mock.patch.object(chain.spec_builder.engine_identity, "read_lock", return_value=lock):
            built = chain.build_cold_import(
                project_root_value=self.project.resolve(),
                evidence_root_value=self.evidence.resolve(),
                godot_executable=executable,
                candidate_head="candidate-head",
            )
        self.assertEqual(built.spec_path, (self.evidence / chain.COLD_SPEC_FILENAME).resolve())
        self.assertEqual(built.payload["authorization"], {**self.authorization, "stage": "environment_readiness"})
        self.assertIn(chain.ROUTE_MANIFEST_REL, built.payload["tracked_products"])
        for relative in self.spec["execution_tool_hashes"]:
            self.assertIn(relative, built.payload["tracked_products"])
        self.assertEqual(built.payload["argv"][0], str(executable))
        self.assertEqual(built.payload["project_baseline"], "candidate-head")

    def test_qualification_spec_derives_only_from_verified_cold_result(self) -> None:
        self.cold_result.write_text(json.dumps({"qualified": True, "project_process_count": 1}), encoding="utf-8")
        environment_authorization = {**self.authorization, "stage": "environment_readiness"}
        normalized = {
            "authorization": environment_authorization,
            "project_root": str(self.project.resolve()),
            "project_baseline": "candidate-head",
            "godot_executable": str(Path(sys.executable).resolve()),
        }
        with mock.patch.object(
            chain.capture_cold_import, "read_and_normalize_spec", return_value=(normalized, b"{}")
        ), mock.patch.object(
            chain.capture_cold_import, "verify_result", return_value=({"verified": True}, 0)
        ):
            payload = chain.build_qualification(
                project_root_value=self.project.resolve(),
                evidence_root_value=self.evidence.resolve(),
                cold_spec_value=self.cold_spec.resolve(),
                cold_result_value=self.cold_result.resolve(),
                canonical_baseline="canonical-baseline",
                candidate_head="candidate-head",
            )
        self.assertEqual(payload["authorization"], self.authorization)
        self.assertEqual(payload["environment_result_sha256"], chain.sha256_file(self.cold_result))
        self.assertEqual(payload["execution_tool_hashes"], self.spec["execution_tool_hashes"])
        self.assertEqual(payload["argv"][-2:], ["--script", "res://validation/ch01_return_exit_explicit_token_consumer_recovery/minimum_loader.gd"])

    def test_invalid_spec_fails_before_authorization_reservation(self) -> None:
        invalid = dict(self.spec)
        invalid.pop("execution_tool_hashes")
        with mock.patch.object(qualifier, "read_spec", return_value=invalid), self.assertRaises(qualifier.SpecError):
            qualifier.qualify_with_layout(
                self.spec_path,
                project_root=str(self.project),
                evidence_root=str(self.evidence),
                run_id="label-one",
            )
        self.assertFalse((self.evidence / "authorization").exists())
        self.assertFalse((self.evidence / "runs").exists())

    def test_authorized_qualification_accepts_shared_and_equal_dual_tool_fields(self) -> None:
        for mode in ("shared", "dual"):
            with self.subTest(mode=mode):
                def transform(route: dict[str, object]) -> None:
                    qualification = dict(route["qualification"])
                    tools = list(qualification["execution_tools"])
                    if mode == "shared":
                        qualification.pop("execution_tools")
                    route["qualification"] = qualification
                    route["shared_qualification"] = {"execution_tools": tools}

                _route_path, spec = self._write_route_variant(transform)
                authorization = qualifier.validate_authorized_qualification_spec(
                    spec,
                    self.spec_path,
                    project_root_value=str(self.project),
                    evidence_root_value=str(self.evidence),
                )
                self.assertEqual(authorization, self.authorization)

    def test_conflicting_dual_tool_fields_fail_before_reservation_or_launch(self) -> None:
        def transform(route: dict[str, object]) -> None:
            tools = list(route["qualification"]["execution_tools"])
            route["shared_qualification"] = {"execution_tools": list(reversed(tools))}

        _route_path, spec = self._write_route_variant(transform)
        with mock.patch.object(qualifier, "read_spec", return_value=spec), mock.patch.object(
            qualifier, "qualify"
        ) as execute, self.assertRaises(qualifier.SpecError) as raised:
            qualifier.qualify_with_layout(
                self.spec_path,
                project_root=str(self.project),
                evidence_root=str(self.evidence),
                run_id="conflicting-fields",
            )
        self.assertEqual(str(raised.exception), "qualification_tool_list_conflict")
        execute.assert_not_called()
        self.assertFalse((self.evidence / "authorization").exists())
        self.assertFalse((self.evidence / "runs").exists())

    def test_tool_hash_drift_fails_before_authorization_reservation(self) -> None:
        relative = next(iter(self.spec["execution_tool_hashes"]))
        (self.project / relative).write_text("drift\n", encoding="utf-8")
        with mock.patch.object(qualifier, "read_spec", return_value=self._read_spec()), self.assertRaises(qualifier.SpecError):
            qualifier.qualify_with_layout(
                self.spec_path,
                project_root=str(self.project),
                evidence_root=str(self.evidence),
                run_id="label-two",
            )
        self.assertFalse((self.evidence / "authorization").exists())

    def test_environment_preflight_failure_does_not_reserve_or_launch(self) -> None:
        with mock.patch.object(qualifier, "read_spec", return_value=self._read_spec()), mock.patch.object(
            qualifier, "validate_environment_preflight", side_effect=qualifier.SpecError("environment_result_drift")
        ), mock.patch.object(qualifier, "qualify") as execute, self.assertRaises(qualifier.SpecError):
            qualifier.qualify_with_layout(
                self.spec_path,
                project_root=str(self.project),
                evidence_root=str(self.evidence),
                run_id="environment-failure",
            )
        execute.assert_not_called()
        self.assertFalse((self.evidence / "authorization").exists())
        self.assertFalse((self.evidence / "runs").exists())

    def test_wrong_identity_and_symlink_marker_are_rejected_offline(self) -> None:
        marker_path = self.evidence / chain.EVIDENCE_MARKER
        marker = json.loads(marker_path.read_text(encoding="utf-8"))
        marker["identity"]["acceptance_target_id"] = "retired_target"
        marker_path.write_text(json.dumps(marker), encoding="utf-8")
        with self.assertRaises(chain.AuthorizedChainSpecError) as raised:
            chain.authorized_identity(self.project.resolve(), self.evidence.resolve(), "harness_qualification")
        self.assertEqual(raised.exception.code, "authorization_not_routed")
        outside = Path(self.temporary.name) / "outside-marker.json"
        outside.write_text(json.dumps(marker), encoding="utf-8")
        marker_path.unlink()
        marker_path.symlink_to(outside)
        with self.assertRaises(chain.AuthorizedChainSpecError) as raised:
            chain.authorized_identity(self.project.resolve(), self.evidence.resolve(), "harness_qualification")
        self.assertEqual(raised.exception.code, "evidence_marker_invalid")

    def test_success_and_duplicate_run_id_share_one_authorized_terminal(self) -> None:
        with mock.patch.object(qualifier, "read_spec", return_value=self._read_spec()), mock.patch.object(
            qualifier, "qualify", side_effect=self._successful_qualify
        ) as execute:
            code = qualifier.qualify_with_layout(
                self.spec_path,
                project_root=str(self.project),
                evidence_root=str(self.evidence),
                run_id="first-label",
            )
            self.assertEqual(code, 0)
            with self.assertRaises(output_layout.OutputLayoutError):
                qualifier.qualify_with_layout(
                    self.spec_path,
                    project_root=str(self.project),
                    evidence_root=str(self.evidence),
                    run_id="different-label",
                )
        execute.assert_called_once()
        records = list((self.evidence / "authorization").glob("*.json"))
        self.assertEqual(len(records), 1)
        record = json.loads(records[0].read_text(encoding="utf-8"))
        self.assertEqual([item["state"] for item in record["history"]], ["reserved", "started", "completed"])
        self.assertEqual(record["history"][-1]["outcome"], "qualified")
        result = json.loads(next((self.evidence / "runs").glob("*/qualification_result.json")).read_text(encoding="utf-8"))
        self.assertEqual(result["authorization"], self.authorization)
        self.assertEqual(result["authorization_key"], output_layout.authorization_key(self.authorization))
        self.assertEqual(result["stage_terminal_state"], "completed")
        self.assertEqual(result["failure_classification"], "none")
        self.assertEqual(result["godot_project_process_count"], 1)

    def test_post_reservation_exception_writes_one_failed_terminal(self) -> None:
        with mock.patch.object(qualifier, "read_spec", return_value=self._read_spec()), mock.patch.object(
            qualifier, "qualify", side_effect=RuntimeError("fixture exception")
        ) as execute:
            code = qualifier.qualify_with_layout(
                self.spec_path,
                project_root=str(self.project),
                evidence_root=str(self.evidence),
                run_id="exception-label",
            )
        self.assertEqual(code, 1)
        execute.assert_called_once()
        records = list((self.evidence / "authorization").glob("*.json"))
        self.assertEqual(len(records), 1)
        record = json.loads(records[0].read_text(encoding="utf-8"))
        self.assertEqual([item["state"] for item in record["history"]], ["reserved", "started", "completed"])
        self.assertEqual(record["history"][-1]["outcome"], "exception")
        result = json.loads(next((self.evidence / "runs").glob("*/qualification_result.json")).read_text(encoding="utf-8"))
        self.assertEqual(result["stage_terminal_state"], "completed")
        self.assertEqual(result["failure_classification"], "harness_defect")
        self.assertEqual(result["godot_project_process_count"], 0)

    def test_legacy_unauthorized_spec_cannot_start_formal_qualification(self) -> None:
        legacy = {
            key: value for key, value in self.spec.items()
            if key not in qualifier.AUTHORIZED_REQUIRED_FIELDS
        }
        with mock.patch.object(qualifier, "read_spec", return_value=legacy), mock.patch.object(
            qualifier, "qualify"
        ) as execute, self.assertRaises(qualifier.SpecError):
            qualifier.qualify_with_layout(
                self.spec_path,
                project_root=str(self.project),
                evidence_root=str(self.evidence),
                run_id="legacy-label",
            )
        execute.assert_not_called()
        self.assertFalse((self.evidence / "authorization").exists())

    def test_verify_result_rejects_authorization_or_stage_record_tamper(self) -> None:
        with mock.patch.object(qualifier, "read_spec", return_value=self._read_spec()), mock.patch.object(
            qualifier, "qualify", side_effect=self._successful_qualify
        ):
            self.assertEqual(qualifier.qualify_with_layout(
                self.spec_path,
                project_root=str(self.project),
                evidence_root=str(self.evidence),
                run_id="verify-label",
            ), 0)
        result_path = next((self.evidence / "runs").glob("*/qualification_result.json"))
        result = json.loads(result_path.read_text(encoding="utf-8"))
        lint = {"passed": True}
        with mock.patch.object(qualifier, "read_spec", return_value=self._read_spec()), mock.patch.object(
            qualifier, "validate_environment_preflight", return_value={"mode": "fixture"}
        ), mock.patch.object(
            qualifier.signal_observer_lint, "lint_spec", return_value=lint
        ), mock.patch.object(
            qualifier, "build_fingerprint", return_value=result["fingerprint"]
        ), redirect_stdout(io.StringIO()):
            self.assertEqual(qualifier._verify_result(self.spec_path, result_path), 0)
        result["authorization"]["task_id"] = "OTHER-TASK"
        result_path.write_text(json.dumps(result), encoding="utf-8")
        with mock.patch.object(qualifier, "read_spec", return_value=self._read_spec()), mock.patch.object(
            qualifier, "validate_environment_preflight", return_value={"mode": "fixture"}
        ), mock.patch.object(
            qualifier.signal_observer_lint, "lint_spec", return_value=lint
        ), mock.patch.object(
            qualifier, "build_fingerprint", return_value=result["fingerprint"]
        ), redirect_stdout(io.StringIO()):
            self.assertEqual(qualifier._verify_result(self.spec_path, result_path), 1)


if __name__ == "__main__":
    unittest.main(verbosity=2)

