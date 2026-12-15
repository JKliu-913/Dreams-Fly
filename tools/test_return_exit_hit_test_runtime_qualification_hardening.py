#!/usr/bin/env python3
"""Offline regressions for the R62 hit-test runtime qualification hardening."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
VALIDATION_DIR = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
sys.path.insert(0, str(VALIDATION_DIR))
import hit_test_runtime_authorized_chain_spec_builder as chain  # noqa: E402
import hit_test_runtime_diagnostic_spec_builder as diagnostic_spec  # noqa: E402
import run_hit_test_runtime_diagnostic as diagnostic_runner  # noqa: E402
sys.path.insert(0, str(ROOT / "tools" / "godot_validation"))
import output_layout  # noqa: E402


BASELINE = "b1277fc9c4cee4b6a9a54df77e4cc1442f868e68"
CONSUMER_PATH = VALIDATION_DIR / "return_exit_case_consumer.gd"
HELPER_PATH = VALIDATION_DIR / "hit_test_geometry_observer.gd"
LOADER_PATH = VALIDATION_DIR / "hit_test_runtime_minimum_loader.gd"
R61_ROUTE_PATH = VALIDATION_DIR / "hit_path_diagnostic_recovery_route.json"
R62_ROUTE_PATH = VALIDATION_DIR / "hit_test_runtime_qualification_recovery_route.json"
R61_LOCKED_PATHS = (
    "validation/ch01_return_exit_explicit_token_consumer_recovery/hit_path_diagnostic_recovery_route.json",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/hit_path_authorized_chain_spec_builder.py",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/hit_path_diagnostic_spec_builder.py",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/run_hit_path_diagnostic.py",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/minimum_loader.gd",
)
PRODUCT_PATHS = (
    "project.godot",
    "ch01_demo_scene.gd",
    "ch01_demo_scene.tscn",
    "lobby_test_scene.gd",
    "lobby_test_scene.tscn",
)


def baseline_bytes(relative: str) -> bytes:
    return subprocess.run(
        ["git", "show", f"{BASELINE}:{relative}"],
        cwd=ROOT,
        shell=False,
        check=True,
        capture_output=True,
    ).stdout


def function_block(source: str, name: str) -> str:
    marker = f"func {name}("
    start = source.index(marker)
    following = source.find("\nfunc ", start + len(marker))
    return source[start:] if following < 0 else source[start:following]


class HitTestRuntimeQualificationHardeningTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.consumer = CONSUMER_PATH.read_text(encoding="utf-8")
        cls.helper = HELPER_PATH.read_text(encoding="utf-8")
        cls.loader = LOADER_PATH.read_text(encoding="utf-8")
        cls.route = json.loads(R62_ROUTE_PATH.read_text(encoding="utf-8"))

    def test_r61_route_and_execution_files_remain_byte_identical(self) -> None:
        for relative in R61_LOCKED_PATHS:
            self.assertEqual((ROOT / relative).read_bytes(), baseline_bytes(relative), relative)
        self.assertEqual(hashlib.sha256(R61_ROUTE_PATH.read_bytes()).hexdigest(), chain.R61_ROUTE_SHA256)

    def test_r62_route_is_hash_locked_and_has_exactly_two_identities(self) -> None:
        self.assertEqual(hashlib.sha256(R62_ROUTE_PATH.read_bytes()).hexdigest(), chain.ROUTE_MANIFEST_SHA256)
        self.assertEqual(self.route["route_id"], "return_exit_hit_test_runtime_qualification_recovery_v1")
        self.assertEqual(self.route["authorization_identities"], list(chain.EXPECTED_AUTHORIZATION_IDENTITIES))
        self.assertEqual(len(self.route["authorization_identities"]), 2)
        self.assertEqual(
            {item["acceptance_target_id"] for item in self.route["authorization_identities"]},
            {
                "return_exit_hit_test_rect_observer_runtime_qualification",
                "return_exit_pause_return_cancel_960_rect_hit_observer_isolated_diagnostic",
            },
        )
        manifest = json.loads((VALIDATION_DIR / "case_manifest.json").read_text(encoding="utf-8"))
        self.assertEqual(len(manifest["case_ids"]), 20)
        self.assertEqual(len(manifest["viewport_evidence"]), 8)
        self.assertIn(
            "validation/ch01_return_exit_explicit_token_consumer_recovery/case_manifest.json",
            self.route["qualification"]["execution_tools"],
        )

    def test_shared_helper_uses_local_rect_and_never_calls_virtual_hit_api(self) -> None:
        gdscript = self.consumer + self.helper + self.loader
        self.assertNotIn("Control.has_point(", gdscript)
        self.assertNotIn("._has_point(", gdscript)
        self.assertIn("Rect2(Vector2.ZERO, control.size)", self.helper)
        self.assertIn("local_rect.has_point(local_point)", self.helper)
        self.assertIn('"hit_test_basis": "control_local_rect"', self.helper)
        self.assertIn("make_canvas_position_local(viewport_point)", self.helper)
        self.assertIn("ancestor_clip_chain", self.helper)
        self.assertIn("clip_ancestors_contain_click", self.helper)
        self.assertIn("effective_operable", self.helper)

    def test_global_rect_is_report_only_and_never_controls_classification(self) -> None:
        classifier = function_block(self.consumer, "_classify_hit_path_observation")
        self.assertNotIn("effective_rect_has_click", classifier)
        self.assertIn('target["clip_ancestors_contain_click"]', classifier)
        self.assertIn('target["inside_visible_viewport"]', classifier)

    def test_consumer_delegates_all_static_geometry_to_shared_helper(self) -> None:
        control = function_block(self.consumer, "_hit_path_control_facts")
        candidates = function_block(self.consumer, "_hit_path_static_candidates")
        self.assertEqual(control.count("HIT_TEST_GEOMETRY_OBSERVER.control_point_facts"), 1)
        self.assertEqual(candidates.count("HIT_TEST_GEOMETRY_OBSERVER.static_candidates"), 1)
        self.assertNotIn("get_global_rect", control)
        self.assertNotIn("make_canvas_position_local", control)
        self.assertNotIn("for control", candidates)

    def test_runtime_loader_executes_all_five_geometry_assertions(self) -> None:
        self.assertIn("GeometryObserverScript.control_point_facts", self.loader)
        self.assertIn("GeometryObserverScript.static_candidates", self.loader)
        for reason in (
            "inside_point_not_operable",
            "outside_point_hit",
            "clip_chain_missing",
            "clipped_child_operable",
            "static_candidate_filter_invalid",
        ):
            self.assertIn(reason, self.loader)
        terminal = self.route["qualification"]["terminal_marker"]
        self.assertIn(terminal, self.loader)
        self.assertLess(self.loader.rindex("static_candidate_filter_invalid"), self.loader.index("print(TERMINAL_MARKER)"))

    def test_real_mouse_chain_and_classification_priority_are_unchanged(self) -> None:
        before = baseline_bytes(
            "validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd"
        ).decode("utf-8")
        self.assertEqual(function_block(self.consumer, "_dispatch_click"), function_block(before, "_dispatch_click"))
        diagnostic = function_block(self.consumer, "_case_pause_return_cancel_960_hit_path_diagnostic")
        self.assertEqual(diagnostic.count("_dispatch_click(click_point)"), 1)
        self.assertIn('"actual_gui_recipient_trace": observer.gui_input_trace.duplicate(true)', diagnostic)
        classifier = function_block(self.consumer, "_classify_hit_path_observation")
        reasons = (
            "viewport_size_mismatch",
            "computed_point_outside_target",
            "target_clipped_or_outside_operable_viewport",
            "low_resolution_input_occlusion",
            "injected_event_did_not_reach_target",
            "synthetic_sequence_did_not_emit_pressed",
            "pressed_without_confirmation",
        )
        positions = [classifier.index(value) for value in reasons]
        self.assertEqual(positions, sorted(positions))

    def _write_marker(self, project: Path, identity: dict[str, str]) -> Path:
        evidence = project / "docs" / "validation" / identity["task_id"].lower().replace("-", "_")
        evidence.mkdir(parents=True)
        (evidence / chain.EVIDENCE_MARKER).write_text(
            json.dumps({"schema_version": 1, "identity": identity, "leaf_name": evidence.name}),
            encoding="utf-8",
        )
        return evidence

    def _copy_routes(self, project: Path) -> None:
        route_copy = project / chain.ROUTE_MANIFEST_REL
        route_copy.parent.mkdir(parents=True)
        route_copy.write_bytes(R62_ROUTE_PATH.read_bytes())
        historical = project / self.route["historical_route"]["path"]
        historical.write_bytes(R61_ROUTE_PATH.read_bytes())

    def test_old_identity_and_wrong_stage_are_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            self._copy_routes(project)
            old = {
                "task_id": "CH01-RETURN-EXIT-960-HIT-PATH-ISOLATED-DIAGNOSTIC-01",
                "acceptance_target_id": "return_exit_pause_return_cancel_960_hit_path_isolated_diagnostic",
                "authorization_revision": "1",
            }
            old_root = self._write_marker(project, old)
            with self.assertRaises(chain.HitTestRuntimeAuthorizedChainSpecError) as rejected:
                chain.authorized_identity(project.resolve(), old_root.resolve(), "hit_path_diagnostic")
            self.assertEqual(rejected.exception.code, "authorization_not_routed")
            qualification = chain.EXPECTED_AUTHORIZATION_IDENTITIES[0]
            identity = {field: qualification[field] for field in chain.AUTHORIZATION_BASE_FIELDS}
            qualification_root = self._write_marker(project, identity)
            with self.assertRaises(chain.HitTestRuntimeAuthorizedChainSpecError) as wrong_stage:
                chain.authorized_identity(project.resolve(), qualification_root.resolve(), "hit_path_diagnostic")
            self.assertEqual(wrong_stage.exception.code, "authorization_stage_forbidden")

    def test_r62_wrapper_translates_route_rejection_without_attribute_error(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            self._copy_routes(project)
            old = {
                "task_id": "CH01-RETURN-EXIT-960-HIT-PATH-ISOLATED-DIAGNOSTIC-01",
                "acceptance_target_id": "return_exit_pause_return_cancel_960_hit_path_isolated_diagnostic",
                "authorization_revision": "1",
            }
            old_root = self._write_marker(project, old)
            with self.assertRaises(diagnostic_spec.HitPathDiagnosticSpecError) as rejected:
                diagnostic_spec.build_hit_path_diagnostic_spec(
                    project_root_value=project.resolve(),
                    evidence_root_value=old_root.resolve(),
                    godot_executable="/nonexistent/godot",
                    environment_result=old_root / "missing_environment.json",
                    qualification_result=old_root / "missing_qualification.json",
                )
            self.assertEqual(rejected.exception.code, "authorization_not_routed")

    def test_route_drift_duplicate_occupancy_and_tool_hashes_fail_closed(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            self._copy_routes(project)
            (project / chain.ROUTE_MANIFEST_REL).write_bytes(R62_ROUTE_PATH.read_bytes() + b"\n")
            with self.assertRaises(chain.HitTestRuntimeAuthorizedChainSpecError) as drift:
                chain.load_route(project.resolve())
            self.assertEqual(drift.exception.code, "route_manifest_hash_mismatch")

            layout_project = Path(directory) / "layout"
            evidence = layout_project / "docs" / "validation" / "fixed_task"
            evidence.mkdir(parents=True)
            authorization = {
                "task_id": "FIXED-TASK",
                "acceptance_target_id": "fixed_target",
                "authorization_revision": "1",
                "stage": "harness_qualification",
            }
            output_layout.reserve_authorized_run_layout(layout_project, evidence, authorization, run_id="first")
            with self.assertRaises(output_layout.OutputLayoutError) as duplicate:
                output_layout.reserve_authorized_run_layout(layout_project, evidence, authorization, run_id="second")
            self.assertEqual(duplicate.exception.code, "authorization_already_reserved")

        _path, route = chain.load_route(ROOT.resolve())
        hashes = chain.execution_tool_hashes(ROOT.resolve(), route)
        self.assertEqual(set(hashes), set(route["qualification"]["execution_tools"]))
        self.assertTrue(all(len(value) == 64 for value in hashes.values()))
        self.assertIn(
            "validation/ch01_return_exit_explicit_token_consumer_recovery/authorized_chain_spec_builder.py",
            hashes,
        )
        self.assertIn(
            "validation/ch01_return_exit_explicit_token_consumer_recovery/hit_path_authorized_chain_spec_builder.py",
            hashes,
        )

    def test_diagnostic_runner_keeps_fixed_mouse_command_and_r62_identity(self) -> None:
        identity = chain.EXPECTED_AUTHORIZATION_IDENTITIES[1]
        authorization = {
            "task_id": identity["task_id"],
            "acceptance_target_id": identity["acceptance_target_id"],
            "authorization_revision": identity["authorization_revision"],
            "stage": "hit_path_diagnostic",
        }
        contract = diagnostic_spec.build_consumer_result_contract(authorization)
        command = diagnostic_runner.command_for(
            {"consumer_result_contract": contract}, ROOT, Path("/fixed/godot"), Path("/fixed/case")
        )
        separator = command.index("--")
        self.assertEqual(command.count(diagnostic_runner.CONTRACT_TOKEN), 1)
        self.assertTrue(all(value.startswith("--") for value in command[separator + 1:]))
        self.assertEqual(sum("return-exit-task-id=" in value for value in command), 1)
        self.assertEqual(sum("before-capture=" in value for value in command), 1)
        self.assertEqual(sum("after-capture=" in value for value in command), 1)

    def test_product_files_are_unchanged_and_offline_suite_has_zero_godot_launch(self) -> None:
        for relative in PRODUCT_PATHS:
            self.assertEqual((ROOT / relative).read_bytes(), baseline_bytes(relative), relative)
        implementation = "\n".join(
            path.read_text(encoding="utf-8")
            for path in (
                ROOT / "validation/ch01_return_exit_explicit_token_consumer_recovery/hit_test_runtime_authorized_chain_spec_builder.py",
                ROOT / "validation/ch01_return_exit_explicit_token_consumer_recovery/hit_test_runtime_diagnostic_spec_builder.py",
                ROOT / "validation/ch01_return_exit_explicit_token_consumer_recovery/run_hit_test_runtime_diagnostic.py",
            )
        )
        self.assertNotIn("subprocess.run(", implementation)
        self.assertEqual(self.route["hit_path_diagnostic"]["automatic_retry_count"], 0)
        self.assertEqual(self.route["hit_path_diagnostic"]["product_matrix_count"], 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)

