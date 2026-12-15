#!/usr/bin/env python3
"""Offline regressions for the R61 Return/Exit 960x540 hit-path observability implementation."""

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
import authorized_chain_spec_builder as legacy_chain  # noqa: E402
import hit_path_authorized_chain_spec_builder as chain  # noqa: E402
import hit_path_diagnostic_spec_builder as spec_builder  # noqa: E402
import run_hit_path_diagnostic as runner  # noqa: E402
sys.path.insert(0, str(ROOT / "tools" / "godot_validation"))
import output_layout  # noqa: E402


BASELINE = "7c8cb8af6d5715185d7c592d75e83c193ddfb8fb"
CONSUMER_PATH = VALIDATION_DIR / "return_exit_case_consumer.gd"
R60_ROUTE_PATH = VALIDATION_DIR / "control_flow_totality_recovery_route.json"
R61_ROUTE_PATH = VALIDATION_DIR / "hit_path_diagnostic_recovery_route.json"
PRODUCT_PATHS = (
    "project.godot",
    "ch01_demo_scene.gd",
    "ch01_demo_scene.tscn",
    "lobby_test_scene.gd",
    "lobby_test_scene.tscn",
)


def function_block(source: str, name: str) -> str:
    marker = f"func {name}("
    start = source.index(marker)
    following = source.find("\nfunc ", start + len(marker))
    return source[start:] if following < 0 else source[start:following]


def baseline_file(relative: str) -> str:
    return subprocess.run(
        ["git", "show", f"{BASELINE}:{relative}"],
        cwd=ROOT,
        shell=False,
        check=True,
        text=True,
        capture_output=True,
    ).stdout


class HitPathObservabilityHardeningTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.consumer = CONSUMER_PATH.read_text(encoding="utf-8")
        cls.route = json.loads(R61_ROUTE_PATH.read_text(encoding="utf-8"))

    def test_r60_route_and_legacy_builders_remain_byte_identical(self) -> None:
        self.assertEqual(hashlib.sha256(R60_ROUTE_PATH.read_bytes()).hexdigest(), legacy_chain.ROUTE_MANIFEST_SHA256)
        for relative in (
            "validation/ch01_return_exit_explicit_token_consumer_recovery/control_flow_totality_recovery_route.json",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/authorized_chain_spec_builder.py",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/oracle_diagnostic_spec_builder.py",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/run_oracle_diagnostic.py",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/product_matrix_spec_builder.py",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/run_product_matrix.py",
        ):
            self.assertEqual((ROOT / relative).read_text(encoding="utf-8"), baseline_file(relative))

    def test_r61_route_is_hash_locked_and_has_one_fixed_identity(self) -> None:
        self.assertEqual(hashlib.sha256(R61_ROUTE_PATH.read_bytes()).hexdigest(), chain.ROUTE_MANIFEST_SHA256)
        self.assertEqual(self.route["route_id"], "return_exit_960_hit_path_diagnostic_recovery_v1")
        self.assertEqual(self.route["authorization_identities"], list(chain.EXPECTED_AUTHORIZATION_IDENTITIES))
        self.assertEqual(len(self.route["authorization_identities"]), 1)
        self.assertEqual(
            self.route["authorization_identities"][0]["allowed_stages"],
            ["environment_readiness", "harness_qualification", "hit_path_diagnostic"],
        )
        diagnostic = self.route["hit_path_diagnostic"]
        self.assertEqual(diagnostic["case"]["case_id"], "pause_return_cancel_960")
        self.assertEqual(diagnostic["case"]["resolution"], "960x540")
        self.assertEqual(diagnostic["input_sequence"], ["motion", "press", "release"])
        self.assertEqual(diagnostic["click_count"], 1)
        self.assertEqual(len(diagnostic["expected_screenshots"]), 2)
        self.assertEqual(diagnostic["product_matrix_count"], 0)

    def test_normal_product_case_and_frozen_dispatch_are_unchanged(self) -> None:
        before = baseline_file(
            "validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd"
        )
        self.assertEqual(
            function_block(self.consumer, "_case_pause_return_cancel"),
            function_block(before, "_case_pause_return_cancel"),
        )
        self.assertEqual(
            function_block(self.consumer, "_dispatch_click"),
            function_block(before, "_dispatch_click"),
        )
        branch = self.consumer[self.consumer.index('&"pause_return_cancel_960":'):]
        branch = branch[:branch.index('\n\t\t&"pause_return_two_cycles":')]
        self.assertIn('_stage == "hit_path_diagnostic"', branch)
        self.assertIn("else:", branch)
        self.assertIn("passed = await _case_pause_return_cancel()", branch)

    def test_diagnostic_preserves_one_true_mouse_chain_and_never_mutates_input(self) -> None:
        block = function_block(self.consumer, "_case_pause_return_cancel_960_hit_path_diagnostic")
        self.assertEqual(block.count("_dispatch_click(click_point)"), 1)
        before = block.index("before_capture_saved")
        dispatch = block.index("_dispatch_click(click_point)")
        after = block.index("after_capture_saved")
        classify = block.index("_classify_hit_path_observation")
        self.assertLess(before, dispatch)
        self.assertLess(dispatch, after)
        self.assertLess(after, classify)
        forbidden = (
            "accept_event(", "set_input_as_handled(", "pressed.emit(",
            ".show()", "mouse_filter =", "PauseReturnLobbyConfirmation.visible",
        )
        for token in forbidden:
            self.assertNotIn(token, block)
        observer = self.consumer[self.consumer.index("class HitPathObserver"):self.consumer.index("var _case_id")]
        self.assertIn("extends RefCounted", observer)
        self.assertNotIn("accept_event(", observer)
        self.assertNotIn("set_input_as_handled(", observer)
        self.assertNotIn("Control.new", observer)

    def test_static_candidates_and_actual_recipient_trace_are_distinct(self) -> None:
        block = function_block(self.consumer, "_case_pause_return_cancel_960_hit_path_diagnostic")
        self.assertIn('"static_mouse_candidates_at_point": static_candidates', block)
        self.assertIn('"actual_gui_recipient_trace": observer.gui_input_trace.duplicate(true)', block)
        self.assertIn('control.gui_input.connect(callable)', self.consumer)
        self.assertIn('HIT_TEST_GEOMETRY_OBSERVER.static_candidates(scope, root, click_point)', self.consumer)
        self.assertIn('HIT_TEST_GEOMETRY_OBSERVER.control_point_facts(control, root, click_point)', self.consumer)
        self.assertIn('viewport.is_input_handled()', self.consumer)
        self.assertNotIn('"final_receiver"', self.consumer)

    def test_observations_and_classification_priority_are_complete(self) -> None:
        diagnostic = self.route["required_observations"]
        for section in (
            "root_viewport", "target_button", "input", "receiver_evidence",
            "target_signals", "confirmation", "screenshots", "observer",
        ):
            self.assertIn(section, diagnostic)
        classifier = function_block(self.consumer, "_classify_hit_path_observation")
        ordered_reasons = (
            "viewport_size_mismatch",
            "computed_point_outside_target",
            "target_clipped_or_outside_operable_viewport",
            "low_resolution_input_occlusion",
            "injected_event_did_not_reach_target",
            "synthetic_sequence_did_not_emit_pressed",
            "pressed_without_confirmation",
            "original_failure_not_reproduced",
        )
        positions = [classifier.index(reason) for reason in ordered_reasons]
        self.assertEqual(positions, sorted(positions))
        self.assertIn('"product_validation_established": false', self.consumer)

    def test_old_identity_and_forbidden_stages_are_rejected_offline(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            route_copy = project / chain.ROUTE_MANIFEST_REL
            route_copy.parent.mkdir(parents=True)
            route_copy.write_bytes(R61_ROUTE_PATH.read_bytes())
            historical = project / self.route["historical_route"]["path"]
            historical.write_bytes(R60_ROUTE_PATH.read_bytes())
            identity = {
                "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PRE-PAUSE-QUIESCENCE-CONTROL-FLOW-PRODUCT-RECOVERY-01",
                "acceptance_target_id": "return_exit_first_version_pre_pause_quiescence_control_flow_product_recovery",
                "authorization_revision": "1",
            }
            evidence = project / "docs" / "validation" / identity["task_id"].lower().replace("-", "_")
            evidence.mkdir(parents=True)
            (evidence / chain.EVIDENCE_MARKER).write_text(json.dumps({"schema_version": 1, "identity": identity, "leaf_name": evidence.name}), encoding="utf-8")
            with self.assertRaises(chain.HitPathAuthorizedChainSpecError) as raised:
                chain.authorized_identity(project.resolve(), evidence.resolve(), "product_validation")
            self.assertEqual(raised.exception.code, "authorization_not_routed")

    def test_valid_identity_rejects_forbidden_product_stage_and_symlink_root(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            route_copy = project / chain.ROUTE_MANIFEST_REL
            route_copy.parent.mkdir(parents=True)
            route_copy.write_bytes(R61_ROUTE_PATH.read_bytes())
            historical = project / self.route["historical_route"]["path"]
            historical.write_bytes(R60_ROUTE_PATH.read_bytes())
            routed = chain.EXPECTED_AUTHORIZATION_IDENTITIES[0]
            identity = {field: routed[field] for field in chain.AUTHORIZATION_BASE_FIELDS}
            evidence = project / "docs" / "validation" / identity["task_id"].lower().replace("-", "_")
            evidence.mkdir(parents=True)
            (evidence / chain.EVIDENCE_MARKER).write_text(json.dumps({"schema_version": 1, "identity": identity, "leaf_name": evidence.name}), encoding="utf-8")
            with self.assertRaises(chain.HitPathAuthorizedChainSpecError) as raised:
                chain.authorized_identity(project.resolve(), evidence.resolve(), "product_validation")
            self.assertEqual(raised.exception.code, "authorization_stage_forbidden")
            link = evidence.parent / "linked_evidence"
            link.symlink_to(evidence, target_is_directory=True)
            with self.assertRaises(chain.HitPathAuthorizedChainSpecError) as linked:
                chain.authorized_identity(project.resolve(), link, "hit_path_diagnostic")
            self.assertEqual(linked.exception.code, "evidence_root_unsafe")

    def test_route_drift_and_duplicate_authorization_fail_closed(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            route_copy = project / chain.ROUTE_MANIFEST_REL
            route_copy.parent.mkdir(parents=True)
            route_copy.write_bytes(R61_ROUTE_PATH.read_bytes() + b"\n")
            historical = project / self.route["historical_route"]["path"]
            historical.write_bytes(R60_ROUTE_PATH.read_bytes())
            with self.assertRaises(chain.HitPathAuthorizedChainSpecError) as drift:
                chain.load_route(project.resolve())
            self.assertEqual(drift.exception.code, "route_manifest_hash_mismatch")

            clean_project = Path(directory) / "layout_project"
            evidence = clean_project / "docs" / "validation" / "fixed_task"
            evidence.mkdir(parents=True)
            authorization = {
                "task_id": "FIXED-TASK",
                "acceptance_target_id": "fixed_target",
                "authorization_revision": "1",
                "stage": "hit_path_diagnostic",
            }
            output_layout.reserve_authorized_run_layout(clean_project, evidence, authorization, run_id="first")
            with self.assertRaises(output_layout.OutputLayoutError) as duplicate:
                output_layout.reserve_authorized_run_layout(clean_project, evidence, authorization, run_id="second")
            self.assertEqual(duplicate.exception.code, "authorization_already_reserved")

    def test_complete_execution_tool_set_is_hash_bound(self) -> None:
        _path, route = chain.load_route(ROOT.resolve())
        hashes = chain.execution_tool_hashes(ROOT.resolve(), route)
        self.assertEqual(set(hashes), set(route["qualification"]["execution_tools"]))
        self.assertTrue(all(len(digest) == 64 for digest in hashes.values()))
        self.assertIn("validation/ch01_return_exit_explicit_token_consumer_recovery/run_hit_path_diagnostic.py", hashes)
        self.assertIn("tools/godot_validation/qualify_harness.py", hashes)

    def test_runner_command_is_fixed_and_places_user_args_after_separator(self) -> None:
        authorization = {
            "task_id": chain.EXPECTED_AUTHORIZATION_IDENTITIES[0]["task_id"],
            "acceptance_target_id": chain.EXPECTED_AUTHORIZATION_IDENTITIES[0]["acceptance_target_id"],
            "authorization_revision": "1",
            "stage": "hit_path_diagnostic",
        }
        spec = {"consumer_result_contract": spec_builder.build_consumer_result_contract(authorization)}
        command = runner.command_for(spec, ROOT, Path("/fixed/godot"), Path("/fixed/case"))
        separator = command.index("--")
        self.assertEqual(command.count(runner.CONTRACT_TOKEN), 1)
        self.assertTrue(all(item.startswith("--") for item in command[separator + 1:]))
        self.assertIn("--resolution", command[:separator])
        self.assertEqual(command[command.index("--resolution") + 1], "960x540")
        self.assertEqual(sum("before-capture=" in item for item in command), 1)
        self.assertEqual(sum("after-capture=" in item for item in command), 1)

    def test_product_files_are_unchanged_and_no_godot_is_started_by_offline_suite(self) -> None:
        for relative in PRODUCT_PATHS:
            self.assertEqual((ROOT / relative).read_bytes(), subprocess.run(
                ["git", "show", f"{BASELINE}:{relative}"], cwd=ROOT, shell=False,
                check=True, capture_output=True,
            ).stdout)
        implementation_files = "\n".join((ROOT / relative).read_text(encoding="utf-8") for relative in (
            "validation/ch01_return_exit_explicit_token_consumer_recovery/hit_path_authorized_chain_spec_builder.py",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/hit_path_diagnostic_spec_builder.py",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/run_hit_path_diagnostic.py",
        ))
        self.assertIn("subprocess.run", implementation_files)
        self.assertIn("shell=False", implementation_files)
        self.assertNotIn("automatic_retry_count\": 1", R61_ROUTE_PATH.read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main(verbosity=2)

