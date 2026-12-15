#!/usr/bin/env python3
"""Offline regressions for the R66 full-product authorization route."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock


ROOT = Path(__file__).resolve().parents[1]
VALIDATION_DIR = ROOT / "validation/ch01_return_exit_explicit_token_consumer_recovery"
TOOLS_DIR = ROOT / "tools/godot_validation"
sys.path.insert(0, str(TOOLS_DIR))
sys.path.insert(0, str(VALIDATION_DIR))
import capture_cold_import  # noqa: E402
import output_layout  # noqa: E402
import pre_spec_compatibility_product_authorized_chain_spec_builder as chain  # noqa: E402
import pre_spec_compatibility_product_spec_builder as product  # noqa: E402
import qualify_harness  # noqa: E402
import run_pre_spec_compatibility_product_matrix as product_runner  # noqa: E402
import spec_builder  # noqa: E402


FROZEN_ROUTE_HASHES = {
    "authorized_qualification_capture_recovery_route.json": "a9c78b7385d0abe458c9836063777ce148db5f4af255529ce509763f89e316a7",
    "blocking_modal_priority_recovery_route.json": "8d0f2d0341b56d75807823776df4d6255430c4d7fee505865bbf50b1ea6b905a",
    "control_flow_totality_recovery_route.json": "4bd08e694f0b7bc55af081d585e9cffb85ed1fa8308fcd90f67f77efa4f7717a",
    "hit_path_diagnostic_recovery_route.json": "bbe5bfbc2a8b6519fa0baf3eb92627ec1272a71b19bd6a2166920af217b7cab0",
    "hit_test_runtime_qualification_recovery_route.json": "03bd923c75d5e145378857dd2b0dc1eda5d3cdc4437464f49402e91097914ffb",
    "pause_cancel_oracle_recovery_route.json": "e361ce8352af312e4a0f32a5597a53968102dadb53791c8c2a96dd83ba9f8e75",
    "pre_pause_quiescence_recovery_route.json": "4eb976143443d872bda56a8a2bd477e6decac8cf33c5798a9861bc273ad6af1d",
    "qualification_lifecycle_successor_authorization_route_v2.json": "6f5dc6e0a078d771e40481fe5f75d52b6ef883b39742b384af8e7b23ddcfa148",
    "qualification_tool_list_compatibility_route.json": "6e3d390b793047e57ba5343c524d893d99b3e53edbc897ef7d4f64b6e8cb64a6",
    "qualified_product_recovery_route.json": "0f70f3444f8a30f71a2aded734bef4111e2652231e9f74e1a36b7be342cde51c",
}
FROZEN_PRODUCT_AGGREGATE = "e4b5ab653155de3aff80ac83b5ec060fe6922e4faab5c100634d0331302a23c1"
EXPECTED_CASE_IDS = (
    "no_token_rejected",
    "duplicate_token_rejected",
    "wrong_token_rejected",
    "unknown_outcome_rejected",
    "uninitialized_rejected",
    "paused_rejected",
    "tower_deployment_preview_rejected",
    "hero_deployment_preview_rejected",
    "wave_started_rejected",
    "repeated_terminal_rejected",
    "pause_return_cancel",
    "pause_return_cancel_960",
    "pause_return_two_cycles",
    "victory_result_return",
    "victory_result_return_960",
    "defeat_result_return",
    "defeat_result_return_1536",
    "lobby_exit_cancel",
    "lobby_exit_confirm",
    "battle_has_no_exit",
)
EXPECTED_SCREENSHOTS = (
    "pause-return-confirmation-1536x864.png",
    "pause-return-confirmation-960x540.png",
    "victory-return-1536x864.png",
    "victory-return-960x540.png",
    "defeat-return-1536x864.png",
    "defeat-return-960x540.png",
    "lobby-exit-confirmation-1536x864.png",
    "lobby-exit-confirmation-960x540.png",
)
EXPECTED_CLEANUP_FIELDS = (
    "return_to_lobby_requested",
    "runtime_initialized",
    "wave_in_progress",
    "current_wave_index",
    "enemy_count",
    "tower_count",
    "active_hero_count",
    "economy_balance",
    "economy_transaction_count",
    "game_paused",
    "lifecycle_generation",
    "scene_owned_timer_count",
    "minimum_feedback_tween_count",
    "active_dynamic_audio_player_count",
    "test_music_playing",
    "projectile_count",
    "impact_vfx_count",
    "registered_status_target_count",
    "registered_status_effect_count",
)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class PreSpecCompatibilityProductAuthorizationRouteTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory()
        self.project = (Path(self.temporary.name) / "offline-fixture-project").resolve()
        self.project.mkdir()
        self.route = json.loads((ROOT / chain.ROUTE_MANIFEST_REL).read_text(encoding="utf-8"))

        copied: set[str] = set()

        def copy_exact(relative: str) -> None:
            if relative in copied:
                return
            source = ROOT / relative
            destination = self.project / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, destination)
            copied.add(relative)

        copy_exact(chain.ROUTE_MANIFEST_REL)
        for filename in self.route["historical_routes"]:
            copy_exact(
                "validation/ch01_return_exit_explicit_token_consumer_recovery/" + filename
            )
        for binding_name in ("contract_evidence", "predecessor_stop", "compatibility_fix"):
            copy_exact(self.route[binding_name]["path"])
        for relative in chain.route_bound_paths(self.route):
            copy_exact(relative)

        product_paths = set(chain.legacy.PRODUCT_TRACKED_PATHS)
        product_paths.update(product.legacy.PRODUCT_PATHS)
        product_paths.update(chain.legacy.EXPECTED_GLOBAL_CLASSES.values())
        for relative in product_paths:
            destination = self.project / relative
            if not destination.exists():
                destination.parent.mkdir(parents=True, exist_ok=True)
                destination.write_text(f"offline fixture product: {relative}\n", encoding="utf-8")

        self.validation_root = self.project / "docs/validation"
        self.validation_root.mkdir(parents=True, exist_ok=True)
        self.evidence = self.validation_root / str(chain.EXPECTED_IDENTITY["task_id"]).lower().replace(
            "-", "_"
        )
        self.evidence.mkdir()
        marker = {
            "schema_version": 1,
            "identity": {
                field: chain.EXPECTED_IDENTITY[field]
                for field in chain.AUTHORIZATION_BASE_FIELDS
            },
            "leaf_name": self.evidence.name,
        }
        (self.evidence / chain.EVIDENCE_MARKER).write_text(
            json.dumps(marker, sort_keys=True), encoding="utf-8"
        )

        lock = json.loads((TOOLS_DIR / "engine_identity_lock.json").read_text(encoding="utf-8"))
        self.godot = Path("/Applications/Godot.app/Contents/MacOS/Godot")
        self.assertTrue(self.godot.is_file(), "locked Godot executable is missing")
        self.assertEqual(sha256(self.godot), lock["godot_executable_sha256"])
        self.lock = lock
        self.candidate_head = "offline-fixture-candidate"
        self.canonical_baseline = "offline-fixture-canonical"

    def tearDown(self) -> None:
        self.temporary.cleanup()

    def _write_cold_result(self, built: spec_builder.BuiltSpec) -> Path:
        cold_spec = spec_builder.write_built_spec(built)
        normalized, _raw = capture_cold_import.read_and_normalize_spec(cold_spec)
        authorization = {
            **{
                field: str(chain.EXPECTED_IDENTITY[field])
                for field in chain.AUTHORIZATION_BASE_FIELDS
            },
            "stage": "environment_readiness",
        }
        engine_identity = {
            "actual_executable_sha256": self.lock["godot_executable_sha256"],
            "actual_version": self.lock["godot_version"],
            "binary_matches": True,
            "version_matches": True,
        }
        tracked = {
            str(item["relative_path"]): str(item["sha256"])
            for item in normalized["tracked_products"]
        }
        payload = {
            "qualified": True,
            "failure_codes": [],
            "product_hashes_unchanged": True,
            "project_process_count": 1,
            "authorization": authorization,
            "tracked_products_before": tracked,
            "tracked_products_after": tracked,
            "version_probe": {"engine_identity": engine_identity},
            "fingerprint": {
                "identity": {
                    "command_spec_sha256": sha256(cold_spec),
                    "authorization": authorization,
                    "engine_identity_actual": engine_identity,
                }
            },
        }
        destination = self.evidence / "cold_import_result.json"
        destination.write_text(json.dumps(payload, sort_keys=True), encoding="utf-8")
        return destination

    def _build_qualification(self) -> tuple[Path, Path]:
        built = chain.build_cold_import(
            project_root_value=self.project,
            evidence_root_value=self.evidence,
            godot_executable=self.godot,
            candidate_head=self.candidate_head,
        )
        cold_result = self._write_cold_result(built)
        qualification = chain.build_qualification(
            project_root_value=self.project,
            evidence_root_value=self.evidence,
            cold_spec_value=built.spec_path,
            cold_result_value=cold_result,
            canonical_baseline=self.canonical_baseline,
            candidate_head=self.candidate_head,
        )
        qualification_spec = chain.legacy.write_once(
            self.evidence / chain.QUALIFICATION_SPEC_FILENAME, qualification
        )
        parsed = qualify_harness.read_spec(qualification_spec)
        validated = qualify_harness.validate_authorized_qualification_spec(
            parsed,
            qualification_spec,
            project_root_value=str(self.project),
            evidence_root_value=str(self.evidence),
        )
        self.assertEqual(validated, qualification["authorization"])
        return cold_result, qualification_spec

    def _write_qualification_result(
        self, cold_result: Path, qualification_spec: Path
    ) -> Path:
        qualification = json.loads(qualification_spec.read_text(encoding="utf-8"))
        authorization = qualification["authorization"]
        engine_identity = {
            "actual_executable_sha256": self.lock["godot_executable_sha256"],
            "actual_version": self.lock["godot_version"],
        }
        sources = [
            {
                "path": str((self.project / relative).resolve()),
                "sha256": sha256(self.project / relative),
            }
            for relative in self.route["qualification_profiles"][chain.IDENTITY_KIND][
                "harness_sources"
            ]
        ]
        payload = {
            "qualified": True,
            "failures": [],
            "return_code": 0,
            "terminal_marker_count": 1,
            "project_load_process_count": 1,
            "environment_preflight": {
                "cold_import_result": str(cold_result),
                "cold_import_result_sha256": sha256(cold_result),
            },
            "fingerprint": {
                "engine_identity": engine_identity,
                "project_baseline": self.candidate_head,
                "sources": sources,
            },
            "authorization": authorization,
            "authorization_key": output_layout.authorization_key(authorization),
            "canonical_baseline": self.canonical_baseline,
            "candidate_head": self.candidate_head,
            "cold_import_spec_sha256": qualification["cold_import_spec_sha256"],
            "cold_import_result_sha256": sha256(cold_result),
            "engine_identity": engine_identity,
            "environment_result_sha256": sha256(cold_result),
            "execution_tool_hashes": qualification["execution_tool_hashes"],
            "authorization_route": qualification["authorization_route"],
            "godot_project_process_count": 1,
            "stage_terminal_state": "completed",
            "failure_classification": "none",
            "terminal_marker": qualification["terminal_marker"],
        }
        qualification_key = output_layout.authorization_key(authorization)
        run_root = self.evidence / "runs" / qualification_key
        run_root.mkdir(parents=True)
        destination = run_root / "qualification_result.json"
        destination.write_text(json.dumps(payload, sort_keys=True), encoding="utf-8")
        authorization_root = self.evidence / "authorization"
        authorization_root.mkdir()
        stage_record = {
            "schema_version": 1,
            "authorization": authorization,
            "authorization_key": qualification_key,
            "run_id_label": "offline-fixture",
            "state": "completed",
            "history": [
                {"state": "reserved"},
                {"state": "started", "spec_sha256": sha256(qualification_spec)},
                {
                    "state": "completed",
                    "outcome": "qualified",
                    "result_path": str(destination),
                    "result_sha256": sha256(destination),
                    "godot_project_process_count": 1,
                },
            ],
        }
        (authorization_root / f"{qualification_key}.json").write_text(
            json.dumps(stage_record, sort_keys=True), encoding="utf-8"
        )
        return destination

    def _build_full_product_spec(self) -> tuple[Path, Path, dict[str, object]]:
        cold_result, qualification_spec = self._build_qualification()
        qualification_result = self._write_qualification_result(
            cold_result, qualification_spec
        )
        payload = product.build_product_matrix_spec(
            project_root_value=self.project,
            evidence_root_value=self.evidence,
            godot_executable=self.godot,
            environment_result=cold_result,
            qualification_result=qualification_result,
        )
        destination = product.write_product_matrix_spec(self.evidence, payload)
        roundtrip = product.validate_product_matrix_spec(
            destination, self.project, self.evidence
        )
        self.assertEqual(roundtrip, payload)
        return cold_result, qualification_result, payload

    def test_route_is_hash_locked_and_authorizes_only_the_new_three_stage_identity(self) -> None:
        route_path, loaded = chain.load_route(ROOT)
        self.assertEqual(sha256(route_path), chain.ROUTE_MANIFEST_SHA256)
        self.assertEqual(loaded, self.route)
        self.assertEqual(self.route["authorization_identities"], [chain.EXPECTED_IDENTITY])
        self.assertEqual(
            self.route["authorization_identities"][0]["allowed_stages"],
            ["environment_readiness", "harness_qualification", "product_validation"],
        )
        self.assertEqual(self.route["run_budget"], chain.EXPECTED_BUDGET)

    def test_real_three_stage_construction_roundtrips_without_any_subprocess(self) -> None:
        with mock.patch.object(
            subprocess, "run", side_effect=AssertionError("offline fixture launched a process")
        ):
            _cold, _qualification, payload = self._build_full_product_spec()
        self.assertEqual(
            tuple(item["case_id"] for item in payload["case_contracts"]),
            EXPECTED_CASE_IDS,
        )
        self.assertEqual(tuple(payload["expected_screenshots"]), EXPECTED_SCREENSHOTS)
        self.assertEqual(tuple(payload["cleanup_snapshot_fields"]), EXPECTED_CLEANUP_FIELDS)
        self.assertFalse(payload["case_manifest"]["authorization_source"])
        self.assertEqual(
            set(payload["harness_files"]), set(chain.route_bound_paths(self.route))
        )
        self.assertEqual(
            set(json.loads((self.evidence / chain.QUALIFICATION_SPEC_FILENAME).read_text())["execution_tool_hashes"]),
            set(qualify_harness.resolve_qualification_execution_tools(self.route)),
        )

    def test_old_arbitrary_identity_wrong_stage_and_symlink_root_fail_closed(self) -> None:
        marker_path = self.evidence / chain.EVIDENCE_MARKER
        marker = json.loads(marker_path.read_text(encoding="utf-8"))
        marker["identity"]["task_id"] = "CH01-RETURN-EXIT-FIRST-VERSION-BLOCKING-MODAL-PRODUCT-RECOVERY-01"
        marker_path.write_text(json.dumps(marker), encoding="utf-8")
        with self.assertRaises(chain.PreSpecCompatibilityRouteError) as old:
            chain.authorized_identity(self.project, self.evidence, "product_validation")
        self.assertEqual(old.exception.code, "evidence_identity_mismatch")

        marker["identity"]["task_id"] = chain.EXPECTED_IDENTITY["task_id"]
        marker_path.write_text(json.dumps(marker), encoding="utf-8")
        with self.assertRaises(chain.PreSpecCompatibilityRouteError) as stage:
            chain.authorized_identity(self.project, self.evidence, "blocking_modal_validation")
        self.assertEqual(stage.exception.code, "authorization_stage_forbidden")

        for field, value in (
            ("acceptance_target_id", "arbitrary_target"),
            ("authorization_revision", "2"),
        ):
            changed = json.loads(marker_path.read_text(encoding="utf-8"))
            changed["identity"][field] = value
            marker_path.write_text(json.dumps(changed), encoding="utf-8")
            with self.assertRaises(chain.PreSpecCompatibilityRouteError) as wrong:
                chain.authorized_identity(self.project, self.evidence, "product_validation")
            self.assertEqual(wrong.exception.code, "authorization_not_routed")
            marker_path.write_text(json.dumps(marker), encoding="utf-8")

        outside = Path(self.temporary.name) / "outside-evidence"
        outside.mkdir()
        with self.assertRaises(chain.PreSpecCompatibilityRouteError) as escaped:
            chain.authorized_identity(self.project, outside, "product_validation")
        self.assertEqual(escaped.exception.code, "evidence_root_escape")

        escaped = Path(self.temporary.name) / "escaped"
        escaped.mkdir()
        link = self.validation_root / "linked-evidence"
        link.symlink_to(escaped, target_is_directory=True)
        with self.assertRaises(chain.PreSpecCompatibilityRouteError) as unsafe:
            chain.authorized_identity(self.project, link, "product_validation")
        self.assertIn(unsafe.exception.code, {"evidence_root_unsafe", "evidence_root_escape"})

    def test_prerequisite_tool_and_field_drift_are_rejected(self) -> None:
        cold_result, qualification_spec = self._build_qualification()
        qualification_result = self._write_qualification_result(
            cold_result, qualification_spec
        )
        value = json.loads(qualification_result.read_text(encoding="utf-8"))
        value["execution_tool_hashes"].pop(next(iter(value["execution_tool_hashes"])))
        qualification_result.write_text(json.dumps(value), encoding="utf-8")
        with self.assertRaises(product.ProductMatrixSpecError) as tool_drift:
            product.build_product_matrix_spec(
                project_root_value=self.project,
                evidence_root_value=self.evidence,
                godot_executable=self.godot,
                environment_result=cold_result,
                qualification_result=qualification_result,
            )
        self.assertEqual(tool_drift.exception.code, "qualification_stage_record_invalid")

        cold = json.loads(cold_result.read_text(encoding="utf-8"))
        cold.pop("tracked_products_after")
        cold_result.write_text(json.dumps(cold), encoding="utf-8")
        with self.assertRaises(product.ProductMatrixSpecError) as missing:
            product.build_product_matrix_spec(
                project_root_value=self.project,
                evidence_root_value=self.evidence,
                godot_executable=self.godot,
                environment_result=cold_result,
                qualification_result=qualification_result,
            )
        self.assertEqual(missing.exception.code, "environment_candidate_drift")

    def test_qualification_spec_terminal_and_required_baselines_are_externally_bound(self) -> None:
        cold_result, qualification_spec = self._build_qualification()
        qualification_result = self._write_qualification_result(
            cold_result, qualification_spec
        )
        authorization = json.loads(
            qualification_spec.read_text(encoding="utf-8")
        )["authorization"]
        key = output_layout.authorization_key(authorization)
        stage_record = self.evidence / "authorization" / f"{key}.json"

        stage_record.unlink()
        with self.assertRaises(product.ProductMatrixSpecError) as no_terminal:
            product.build_product_matrix_spec(
                project_root_value=self.project,
                evidence_root_value=self.evidence,
                godot_executable=self.godot,
                environment_result=cold_result,
                qualification_result=qualification_result,
            )
        self.assertEqual(no_terminal.exception.code, "qualification_stage_record_invalid")

        self._write_stage_record_for_result(qualification_spec, qualification_result)
        qualification_spec.write_bytes(qualification_spec.read_bytes() + b"\n")
        with self.assertRaises(product.ProductMatrixSpecError) as spec_drift:
            product.build_product_matrix_spec(
                project_root_value=self.project,
                evidence_root_value=self.evidence,
                godot_executable=self.godot,
                environment_result=cold_result,
                qualification_result=qualification_result,
            )
        self.assertEqual(spec_drift.exception.code, "qualification_stage_record_invalid")

        qualification_spec.write_bytes(qualification_spec.read_bytes().rstrip() + b"\n")
        result = json.loads(qualification_result.read_text(encoding="utf-8"))
        result.pop("candidate_head")
        result["fingerprint"].pop("project_baseline")
        qualification_result.write_text(json.dumps(result), encoding="utf-8")
        self._write_stage_record_for_result(qualification_spec, qualification_result)
        with self.assertRaises(product.ProductMatrixSpecError) as missing_baselines:
            product.build_product_matrix_spec(
                project_root_value=self.project,
                evidence_root_value=self.evidence,
                godot_executable=self.godot,
                environment_result=cold_result,
                qualification_result=qualification_result,
            )
        self.assertEqual(missing_baselines.exception.code, "qualification_not_ready")

    def _write_stage_record_for_result(
        self, qualification_spec: Path, qualification_result: Path
    ) -> Path:
        qualification = json.loads(qualification_spec.read_text(encoding="utf-8"))
        authorization = qualification["authorization"]
        key = output_layout.authorization_key(authorization)
        authorization_root = self.evidence / "authorization"
        authorization_root.mkdir(exist_ok=True)
        record_path = authorization_root / f"{key}.json"
        record_path.write_text(
            json.dumps(
                {
                    "schema_version": 1,
                    "authorization": authorization,
                    "authorization_key": key,
                    "run_id_label": "offline-fixture",
                    "state": "completed",
                    "history": [
                        {"state": "reserved"},
                        {"state": "started", "spec_sha256": sha256(qualification_spec)},
                        {
                            "state": "completed",
                            "outcome": "qualified",
                            "result_path": str(qualification_result),
                            "result_sha256": sha256(qualification_result),
                            "godot_project_process_count": 1,
                        },
                    ],
                },
                sort_keys=True,
            ),
            encoding="utf-8",
        )
        return record_path

    def test_duplicate_authorization_and_run_id_rename_do_not_create_a_second_chance(self) -> None:
        authorization = {
            **{
                field: str(chain.EXPECTED_IDENTITY[field])
                for field in chain.AUTHORIZATION_BASE_FIELDS
            },
            "stage": "product_validation",
        }
        layout = output_layout.reserve_authorized_run_layout(
            self.project, self.evidence, authorization, run_id="first-label"
        )
        output_layout.complete_stage(layout, "fixture_complete")
        record = output_layout.read_stage_record(layout)
        self.assertEqual(record["state"], "completed")
        self.assertEqual(
            [item["state"] for item in record["history"]], ["reserved", "completed"]
        )
        with self.assertRaises(output_layout.OutputLayoutError) as duplicate:
            output_layout.reserve_authorized_run_layout(
                self.project, self.evidence, authorization, run_id="renamed-label"
            )
        self.assertEqual(duplicate.exception.code, "authorization_already_reserved")

    def test_all_old_routes_and_frozen_product_surface_remain_unchanged(self) -> None:
        self.assertEqual(self.route["historical_routes"], FROZEN_ROUTE_HASHES)
        for filename, expected in FROZEN_ROUTE_HASHES.items():
            self.assertEqual(sha256(VALIDATION_DIR / filename), expected, filename)
        product_paths = product.legacy.discover_product_paths(ROOT)
        product_hashes = product.legacy._file_hashes(ROOT, product_paths, "product")
        self.assertEqual(product.legacy._aggregate_hash(product_hashes), FROZEN_PRODUCT_AGGREGATE)
        recovery = self.route["full_product_recovery"]
        for path_key, hash_key in (
            ("case_manifest", "case_manifest_sha256"),
            ("consumer", "consumer_sha256"),
            ("minimum_loader", "minimum_loader_sha256"),
            ("geometry_observer", "geometry_observer_sha256"),
        ):
            self.assertEqual(sha256(ROOT / recovery[path_key]), recovery[hash_key])

    def test_runner_validates_before_reservation_revalidates_and_always_closes(self) -> None:
        source = (
            VALIDATION_DIR / "run_pre_spec_compatibility_product_matrix.py"
        ).read_text(encoding="utf-8")
        first_validation = source.index("validated_inputs")
        reservation = source.index("reserve_authorized_run_layout")
        second_validation = source.index("validate_product_matrix_spec", reservation)
        terminal = source.index("complete_stage", second_validation)
        self.assertLess(first_validation, reservation)
        self.assertLess(reservation, second_validation)
        self.assertLess(second_validation, terminal)
        self.assertNotIn("frozen_runner.spec_builder = r66_spec_builder\n\n", source)

    def test_runner_invalid_input_never_reserves_and_post_reservation_exception_closes_once(self) -> None:
        original_builder = product_runner.frozen_runner.spec_builder
        missing_spec = self.evidence / "missing-product-spec.json"
        argv = [
            "runner",
            "--spec",
            str(missing_spec),
            "--project-root",
            str(self.project),
            "--evidence-root",
            str(self.evidence),
            "--run-id",
            "invalid-preflight",
        ]
        try:
            with mock.patch.object(sys, "argv", argv), mock.patch.object(
                subprocess, "run", side_effect=AssertionError("runner launched a process")
            ):
                self.assertEqual(product_runner.main(), 2)
            self.assertFalse((self.evidence / "authorization").exists())

            with mock.patch.object(
                subprocess, "run", side_effect=AssertionError("offline fixture launched a process")
            ):
                self._build_full_product_spec()
            spec_path = self.evidence / product.SPEC_FILENAME
            argv[2] = str(spec_path)
            argv[-1] = "post-reservation-exception"
            with mock.patch.object(sys, "argv", argv), mock.patch.object(
                product_runner.frozen_runner,
                "_run_matrix",
                side_effect=RuntimeError("fixture execution failure"),
            ), mock.patch.object(
                subprocess, "run", side_effect=AssertionError("runner launched a process")
            ):
                self.assertEqual(product_runner.main(), 1)
            authorization = {
                **{
                    field: str(chain.EXPECTED_IDENTITY[field])
                    for field in chain.AUTHORIZATION_BASE_FIELDS
                },
                "stage": "product_validation",
            }
            key = output_layout.authorization_key(authorization)
            record = json.loads(
                (self.evidence / "authorization" / f"{key}.json").read_text(
                    encoding="utf-8"
                )
            )
            self.assertEqual(record["state"], "completed")
            self.assertEqual(
                [item["state"] for item in record["history"]],
                ["reserved", "started", "completed"],
            )
            self.assertEqual(record["history"][-1]["outcome"], "exception")
        finally:
            product_runner.frozen_runner.spec_builder = original_builder


if __name__ == "__main__":
    unittest.main(verbosity=2)

