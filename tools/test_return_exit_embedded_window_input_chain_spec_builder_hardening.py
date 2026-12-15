#!/usr/bin/env python3
"""Offline regressions for the R70 embedded-window qualification spec chain."""

from __future__ import annotations

import ast
import hashlib
import json
from pathlib import Path
import shutil
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
VALIDATION = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
sys.path.insert(0, str(VALIDATION))
sys.path.insert(0, str(ROOT / "tools" / "godot_validation"))

import embedded_window_input_chain_qualification_recovery_v2_spec_builder as builder  # noqa: E402
import capture_cold_import  # noqa: E402
import engine_identity  # noqa: E402
import output_layout  # noqa: E402
import spec_builder  # noqa: E402


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class EmbeddedWindowInputChainSpecBuilderTests(unittest.TestCase):
    """Each case is filesystem-only and never invokes Godot."""

    def _copy(self, project: Path, relative: str) -> None:
        source = ROOT / relative
        destination = project / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, destination)

    def _fixture(self) -> tuple[Path, Path, str]:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        project = Path(temporary.name) / "project"
        project.mkdir()
        route = json.loads((ROOT / builder.ROUTE_MANIFEST_REL).read_text(encoding="utf-8"))
        copied = {
            builder.ROUTE_MANIFEST_REL,
            builder.HISTORICAL_ROUTE_REL,
            *route["qualification"]["harness_sources"],
            *route["qualification"]["declared_dependencies"],
            *route["qualification"]["execution_tools"],
        }
        copied.update(builder.legacy.EXPECTED_GLOBAL_CLASSES.values())
        for relative in copied:
            self._copy(project, relative)
        evidence = project / "docs" / "validation" / builder.EXPECTED_IDENTITY["task_id"].lower().replace("-", "_")
        evidence.mkdir(parents=True)
        marker = {
            "schema_version": 1,
            "identity": {
                field: builder.EXPECTED_IDENTITY[field]
                for field in builder.AUTHORIZATION_BASE_FIELDS
            },
            "leaf_name": evidence.name,
        }
        (evidence / ".evidence-root-identity.json").write_text(json.dumps(marker), encoding="utf-8")
        lock = engine_identity.read_lock()
        executable_path = Path("/Applications/Godot.app/Contents/MacOS/Godot")
        self.assertTrue(executable_path.is_file())
        self.assertEqual(sha256(executable_path), str(lock["godot_executable_sha256"]))
        executable = str(executable_path)
        return project, evidence, executable

    def _environment(self) -> tuple[Path, Path, str, Path]:
        project, evidence, executable = self._fixture()
        built = builder.build_environment(
            project_root_value=project,
            evidence_root_value=evidence,
            godot_executable=executable,
            canonical_baseline="canonical-test",
            candidate_head="candidate-test",
        )
        environment_spec = spec_builder.write_built_spec(built)
        self.assertEqual(json.loads(environment_spec.read_text(encoding="utf-8")), built.payload)
        return project, evidence, executable, environment_spec

    def _write_success_result(self, evidence: Path, spec_path: Path) -> Path:
        spec = json.loads(spec_path.read_text(encoding="utf-8"))
        authorization_key = spec["authorization_key"]
        output = evidence / "runs" / authorization_key
        output.mkdir(parents=True)
        raw = output / "submitted_spec.raw"
        raw.write_bytes(spec_path.read_bytes())
        effective = output / "effective_command_spec.json"
        effective.write_text(json.dumps({"valid": True}, sort_keys=True), encoding="utf-8")
        log = output / "stdout_stderr.log"
        log.write_text("", encoding="utf-8")
        normalized, raw_spec = capture_cold_import.read_and_normalize_spec(spec_path)
        lock = engine_identity.read_lock()
        version_probe = {
            "version": lock["godot_version"],
            "engine_identity": {
                "expected_version": lock["godot_version"],
                "actual_version": lock["godot_version"],
                "expected_executable_sha256": lock["godot_executable_sha256"],
                "actual_executable_sha256": lock["godot_executable_sha256"],
                "actual_executable_path": spec["godot_executable"],
                "version_matches": True,
                "binary_matches": True,
            },
        }
        result = {
            "qualified": True,
            "failure_codes": [],
            "project_process_count": 1,
            "authorization": spec["authorization"],
            "authorization_key": spec["authorization_key"],
            "submitted_spec_sha256": sha256(raw),
            "effective_spec_sha256": sha256(effective),
            "raw_log_sha256": sha256(log),
            "version_probe": version_probe,
            "fingerprint": capture_cold_import.compute_fingerprint(normalized, raw_spec, version_probe),
        }
        result_path = output / "cold_import_result.json"
        result_path.write_text(json.dumps(result, sort_keys=True), encoding="utf-8")
        stage_record = evidence / "authorization" / f"{authorization_key}.json"
        stage_record.parent.mkdir(parents=True, exist_ok=True)
        stage_record.write_text(json.dumps({
            "schema_version": 1,
            "authorization": spec["authorization"],
            "authorization_key": authorization_key,
            "run_id_label": "synthetic-environment",
            "state": "completed",
            "history": [
                {"state": "reserved"},
                {"state": "started", "execution_attempted": True},
                {
                    "state": "completed",
                    "outcome": "qualified",
                    "qualified": True,
                    "result_saved": True,
                    "raw_log_saved": True,
                    "return_code": 0,
                },
            ],
        }, sort_keys=True), encoding="utf-8")
        return result_path

    def test_exact_fixed_revision_two_identity_and_route_hash(self) -> None:
        route_path, route = builder.load_route(ROOT)
        self.assertEqual(sha256(route_path), builder.ROUTE_MANIFEST_SHA256)
        self.assertEqual(route["authorization_identities"], [builder.EXPECTED_IDENTITY])
        self.assertEqual(route["budget"]["godot_project_process_max"], 2)

    def test_closed_revision_one_and_wrong_identity_counterexamples_are_rejected(self) -> None:
        project, evidence, _executable = self._fixture()
        marker_path = evidence / ".evidence-root-identity.json"
        original = json.loads(marker_path.read_text(encoding="utf-8"))
        for field, value in (
            ("task_id", "CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-QUALIFICATION-01"),
            ("acceptance_target_id", "wrong_target"),
            ("authorization_revision", "1"),
        ):
            candidate = json.loads(json.dumps(original))
            candidate["identity"][field] = value
            marker_path.write_text(json.dumps(candidate), encoding="utf-8")
            with self.assertRaises(builder.EmbeddedWindowInputChainSpecError):
                builder._authorization(project, evidence, "environment_readiness")
        marker_path.write_text(json.dumps(original), encoding="utf-8")

    def test_wrong_stage_noncanonical_root_identity_drift_escape_and_symlink_are_rejected(self) -> None:
        project, evidence, _executable = self._fixture()
        with self.assertRaisesRegex(builder.EmbeddedWindowInputChainSpecError, "stage"):
            builder._authorization(project, evidence, "product_validation")
        outside = project / "outside"
        outside.mkdir()
        with self.assertRaises(builder.EmbeddedWindowInputChainSpecError):
            builder._authorization(project, outside, "environment_readiness")
        escaped = evidence / ".." / "outside"
        with self.assertRaises(builder.EmbeddedWindowInputChainSpecError):
            builder._authorization(project, escaped, "environment_readiness")
        linked = project / "docs" / "validation" / "linked"
        linked.symlink_to(evidence, target_is_directory=True)
        with self.assertRaises(builder.EmbeddedWindowInputChainSpecError):
            builder._authorization(project, linked, "environment_readiness")

    def test_environment_spec_is_complete_before_occupancy_and_has_no_future_hash(self) -> None:
        project, evidence, _executable, environment = self._environment()
        payload = json.loads(environment.read_text(encoding="utf-8"))
        self.assertEqual(payload["authorization"]["stage"], "environment_readiness")
        self.assertNotIn("environment_result_sha256", payload)
        self.assertNotIn("future_result_hashes", payload)
        self.assertEqual(payload["route_manifest"]["sha256"], builder.ROUTE_MANIFEST_SHA256)
        self.assertEqual(payload["evidence_root"], str(evidence.resolve()))
        self.assertTrue(builder.roundtrip_exact(payload))
        layout = output_layout.reserve_authorized_run_layout(project, evidence, payload["authorization"], run_id="first")
        output_layout.complete_stage(layout, "failed", godot_project_process_count=0)
        with self.assertRaises(output_layout.OutputLayoutError):
            output_layout.reserve_authorized_run_layout(project, evidence, payload["authorization"], run_id="changed-run-id")

    def test_qualification_derives_only_after_verified_environment_and_round_trips(self) -> None:
        project, evidence, _executable, environment = self._environment()
        result = self._write_success_result(evidence, environment)
        qualification = builder.build_qualification(
            project_root_value=project,
            evidence_root_value=evidence,
            environment_result_value=result,
            canonical_baseline="canonical-test",
            candidate_head="candidate-test",
        )
        self.assertEqual(qualification["authorization"]["stage"], "harness_qualification")
        self.assertEqual(qualification["cold_import_result_sha256"], sha256(result))
        self.assertTrue(builder.roundtrip_exact(qualification))
        self.assertEqual(
            builder.validate_qualification_spec(qualification, project_root_value=project, evidence_root_value=evidence),
            qualification,
        )

    def test_environment_candidate_engine_route_source_tool_and_future_drift_fail_closed(self) -> None:
        project, evidence, _executable, environment = self._environment()
        result = self._write_success_result(evidence, environment)
        payload = json.loads(environment.read_text(encoding="utf-8"))
        cases = (
            ("candidate_head", "drifted-candidate"),
            ("engine_binding", {"bad": "binding"}),
            ("route_manifest", {"bad": "binding"}),
            ("spec_builder_hash", "0" * 64),
            ("future_result_hashes", {"not": "allowed"}),
        )
        for key, value in cases:
            changed = json.loads(json.dumps(payload))
            changed[key] = value
            environment.write_text(json.dumps(changed, sort_keys=True), encoding="utf-8")
            with self.assertRaises(builder.EmbeddedWindowInputChainSpecError):
                builder.build_qualification(
                    project_root_value=project, evidence_root_value=evidence,
                    environment_result_value=result, canonical_baseline="canonical-test", candidate_head="candidate-test",
                )
        environment.write_text(json.dumps(payload, sort_keys=True), encoding="utf-8")
        source = project / "validation/ch01_return_exit_explicit_token_consumer_recovery/dialog_input_observer_v3.gd"
        source.write_text(source.read_text(encoding="utf-8") + "\n", encoding="utf-8")
        with self.assertRaises(builder.EmbeddedWindowInputChainSpecError):
            builder.build_qualification(
                project_root_value=project, evidence_root_value=evidence,
                environment_result_value=result, canonical_baseline="canonical-test", candidate_head="candidate-test",
            )

    def test_environment_result_drift_and_missing_terminal_evidence_fail_closed(self) -> None:
        project, evidence, _executable, environment = self._environment()
        result = self._write_success_result(evidence, environment)
        result_payload = json.loads(result.read_text(encoding="utf-8"))
        result_payload["qualified"] = False
        result.write_text(json.dumps(result_payload, sort_keys=True), encoding="utf-8")
        with self.assertRaises(builder.EmbeddedWindowInputChainSpecError):
            builder.build_qualification(
                project_root_value=project, evidence_root_value=evidence,
                environment_result_value=result, canonical_baseline="canonical-test", candidate_head="candidate-test",
            )
        result_payload["qualified"] = True
        result.write_text(json.dumps(result_payload, sort_keys=True), encoding="utf-8")
        (result.parent / "stdout_stderr.log").unlink()
        with self.assertRaises(builder.EmbeddedWindowInputChainSpecError):
            builder.build_qualification(
                project_root_value=project, evidence_root_value=evidence,
                environment_result_value=result, canonical_baseline="canonical-test", candidate_head="candidate-test",
            )

    def test_missing_or_rejected_environment_terminal_cannot_derive_qualification(self) -> None:
        project, evidence, _executable, environment = self._environment()
        result = self._write_success_result(evidence, environment)
        authorization_key = json.loads(environment.read_text(encoding="utf-8"))["authorization_key"]
        stage_record = evidence / "authorization" / f"{authorization_key}.json"
        original = json.loads(stage_record.read_text(encoding="utf-8"))
        cases = (
            ("started", original["history"][:-1]),
            ("completed", [
                *original["history"][:-1],
                {
                    "state": "completed",
                    "outcome": "rejected",
                    "qualified": False,
                    "result_saved": True,
                    "raw_log_saved": True,
                    "return_code": 1,
                },
            ]),
        )
        for state, history in cases:
            candidate = dict(original)
            candidate["state"] = state
            candidate["history"] = history
            stage_record.write_text(json.dumps(candidate, sort_keys=True), encoding="utf-8")
            with self.assertRaisesRegex(builder.EmbeddedWindowInputChainSpecError, "terminal"):
                builder.build_qualification(
                    project_root_value=project,
                    evidence_root_value=evidence,
                    environment_result_value=result,
                    canonical_baseline="canonical-test",
                    candidate_head="candidate-test",
                )
        stage_record.unlink()
        alternate_record = evidence / "authorization" / "alternate.json"
        alternate_record.write_text(json.dumps(original, sort_keys=True), encoding="utf-8")
        stage_record.symlink_to(alternate_record)
        with self.assertRaisesRegex(builder.EmbeddedWindowInputChainSpecError, "terminal"):
            builder.build_qualification(
                project_root_value=project,
                evidence_root_value=evidence,
                environment_result_value=result,
                canonical_baseline="canonical-test",
                candidate_head="candidate-test",
            )

    def test_implementation_does_not_claim_qualification_or_launch_engine(self) -> None:
        task = json.loads((ROOT / "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-SPEC-BUILDER-HARDENING-IMPLEMENTATION-01/task.json").read_text(encoding="utf-8"))
        self.assertEqual(task["task_id"], "CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-SPEC-BUILDER-HARDENING-IMPLEMENTATION-01")
        self.assertEqual(task["outcome_status"]["independently_verified"]["state"], "not_established")
        source = Path(builder.__file__).read_text(encoding="utf-8")
        self.assertNotIn("subprocess.run", source)
        self.assertNotIn("capture_cold_import.qualify", source)
        tree = ast.parse(source)
        calls = [
            node for node in ast.walk(tree)
            if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute)
            and isinstance(node.func.value, ast.Name) and node.func.value.id == "subprocess"
        ]
        self.assertEqual(calls, [])


if __name__ == "__main__":
    unittest.main()

