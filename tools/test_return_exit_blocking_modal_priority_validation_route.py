#!/usr/bin/env python3
"""Offline regressions for the R63 blocking-modal validation route."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest import mock


ROOT = Path(__file__).resolve().parents[1]
VALIDATION_DIR = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
sys.path.insert(0, str(VALIDATION_DIR))
import blocking_modal_priority_authorized_chain_spec_builder as chain  # noqa: E402
import blocking_modal_priority_spec_builder as spec_builder  # noqa: E402
import blocking_modal_product_spec_builder as product_spec_builder  # noqa: E402
import run_blocking_modal_validation as runner  # noqa: E402
import run_blocking_modal_product_matrix as product_runner  # noqa: E402
sys.path.insert(0, str(ROOT / "tools" / "godot_validation"))
import output_layout  # noqa: E402


BASELINE = "61c6c460e804dc760dc3883e630e23a6e1e867df"
ROUTE_PATH = VALIDATION_DIR / "blocking_modal_priority_recovery_route.json"
CONSUMER_PATH = VALIDATION_DIR / "blocking_modal_priority_consumer.gd"
LOADER_PATH = VALIDATION_DIR / "blocking_modal_priority_minimum_loader.gd"
OLD_CONSUMER = "validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd"
PRODUCT_PATHS = (
    "project.godot",
    "ch01_demo_scene.gd",
    "ch01_demo_scene.tscn",
    "lobby_test_scene.gd",
    "lobby_test_scene.tscn",
    "hero_card_demo_controller.gd",
    "hero_card_hud_input_controller.gd",
)
EXPECTED_CASES = [
    "pause_return_cancel_1536",
    "pause_return_cancel_960",
    "pause_modal_input_exclusive_960",
    "victory_result_return_1536",
    "victory_result_return_960",
    "defeat_result_return_1536",
    "defeat_result_return_960",
]
EXPECTED_SCREENSHOTS = [
    "pause-return-confirmation-1536x864.png",
    "pause-return-confirmation-960x540.png",
    "victory-return-1536x864.png",
    "victory-return-960x540.png",
    "defeat-return-1536x864.png",
    "defeat-return-960x540.png",
]


def baseline_bytes(relative: str) -> bytes:
    return subprocess.run(
        ["git", "show", f"{BASELINE}:{relative}"],
        cwd=ROOT,
        shell=False,
        check=True,
        capture_output=True,
    ).stdout


def baseline_old_routes() -> tuple[str, ...]:
    listing = subprocess.run(
        ["git", "ls-tree", "-r", "--name-only", BASELINE],
        cwd=ROOT,
        shell=False,
        check=True,
        capture_output=True,
        text=True,
    ).stdout.splitlines()
    prefix = "validation/ch01_return_exit_explicit_token_consumer_recovery/"
    return tuple(
        path
        for path in listing
        if path.startswith(prefix)
        and path.endswith("_route.json")
        and path != ROUTE_PATH.relative_to(ROOT).as_posix()
    )


class BlockingModalPriorityValidationRouteTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.route = json.loads(ROUTE_PATH.read_text(encoding="utf-8"))
        cls.consumer = CONSUMER_PATH.read_text(encoding="utf-8")
        cls.loader = LOADER_PATH.read_text(encoding="utf-8")

    def test_route_is_hash_locked_and_contains_only_two_legal_identities(self) -> None:
        self.assertEqual(hashlib.sha256(ROUTE_PATH.read_bytes()).hexdigest(), chain.ROUTE_MANIFEST_SHA256)
        self.assertEqual(self.route["route_id"], "return_exit_blocking_modal_priority_recovery_v1")
        self.assertEqual(self.route["authorization_identities"], list(chain.EXPECTED_AUTHORIZATION_IDENTITIES))
        self.assertEqual(len(self.route["authorization_identities"]), 2)
        self.assertEqual(
            {item["acceptance_target_id"] for item in self.route["authorization_identities"]},
            {
                "return_exit_blocking_modal_priority_dual_viewport_recovery",
                "return_exit_first_version_blocking_modal_priority_product_recovery",
            },
        )

    def test_specialty_cases_and_screenshots_match_the_frozen_r63_evidence(self) -> None:
        validation = self.route["blocking_modal_validation"]
        self.assertEqual([case["case_id"] for case in validation["cases"]], EXPECTED_CASES)
        self.assertEqual(validation["expected_screenshots"], EXPECTED_SCREENSHOTS)
        self.assertEqual(validation["stage"], "blocking_modal_validation")
        self.assertEqual(validation["automatic_retry_count"], 0)
        self.assertEqual(validation["godot_project_process_max"], 9)
        self.assertEqual([case.case_id for case in runner.CASES], EXPECTED_CASES)

    def test_qualification_profiles_bind_the_correct_consumer_for_each_identity(self) -> None:
        profiles = self.route["qualification_profiles"]
        specialty = profiles["blocking_modal_validation_task"]
        product = profiles["product_recovery_task"]
        self.assertIn("blocking_modal_priority_consumer.gd", specialty["harness_sources"][1])
        self.assertIn("blocking_modal_priority_minimum_loader.gd", specialty["minimum_loader"])
        self.assertIn("return_exit_case_consumer.gd", product["harness_sources"][1])
        self.assertTrue(product["minimum_loader"].endswith("/minimum_loader.gd"))
        self.assertNotEqual(specialty["minimum_loader"], product["minimum_loader"])

    def test_complete_execution_tool_set_is_hash_bound(self) -> None:
        _path, route = chain.load_route(ROOT.resolve())
        hashes = chain.execution_tool_hashes(ROOT.resolve(), route)
        self.assertEqual(set(hashes), set(route["shared_qualification"]["execution_tools"]))
        self.assertTrue(all(len(value) == 64 for value in hashes.values()))
        self.assertIn(
            "validation/ch01_return_exit_explicit_token_consumer_recovery/run_blocking_modal_validation.py",
            hashes,
        )
        self.assertIn(
            "validation/ch01_return_exit_explicit_token_consumer_recovery/run_blocking_modal_product_matrix.py",
            hashes,
        )
        self.assertIn("tools/godot_validation/output_layout.py", hashes)

    def test_spec_builder_and_qualifier_share_one_tool_list_resolver(self) -> None:
        builder_source = (
            VALIDATION_DIR / "blocking_modal_priority_authorized_chain_spec_builder.py"
        ).read_text(encoding="utf-8")
        qualifier_source = (ROOT / "tools/godot_validation/qualify_harness.py").read_text(
            encoding="utf-8"
        )
        call = "resolve_qualification_execution_tools(route)"
        self.assertEqual(builder_source.count(call), 2)
        self.assertEqual(qualifier_source.count(call), 1)
        self.assertNotIn('_shared_paths(route, "execution_tools")', builder_source)
        self.assertNotIn('route.get("qualification", {}).get("execution_tools")', qualifier_source)

    def test_consumer_uses_real_mouse_and_direct_lower_input_observers(self) -> None:
        self.assertIn("viewport.push_input(motion, true)", self.consumer)
        self.assertIn("viewport.push_input(event, true)", self.consumer)
        self.assertIn("for pressed: bool in [true, false]", self.consumer)
        self.assertIn("control.gui_input.connect(observer.observe_lower_gui_input.bind", self.consumer)
        self.assertIn("button.pressed.connect(observer.observe_lower_pressed.bind", self.consumer)
        self.assertIn("class WorldInputProbe extends Node", self.consumer)
        self.assertIn("process_mode = Node.PROCESS_MODE_ALWAYS", self.consumer)
        self.assertIn("func _unhandled_input(event: InputEvent) -> void", self.consumer)
        self.assertNotIn("accept_event()", self.consumer)
        self.assertNotIn("set_input_as_handled", self.consumer)

    def test_each_case_is_bound_to_all_required_input_and_product_assertions(self) -> None:
        self.assertEqual(self.consumer.count("_record_blocking_modal_contract(run,"), 3)
        self.assertEqual(self.consumer.count('&"blocking_modal_contract"'), 1)
        for assertion_id in (
            "target_received_once",
            "lower_hud_input_zero",
            "hero_input_zero",
            "world_input_zero",
            "world_state_matches_expected",
        ):
            self.assertEqual(self.consumer.count(f'&"{assertion_id}"'), 3, assertion_id)
        required = self.route["blocking_modal_validation"]["required_case_assertions"]
        self.assertEqual(
            required,
            [
                "blocking_modal_contract",
                "target_received_once",
                "lower_hud_input_zero",
                "hero_input_zero",
                "world_input_zero",
                "world_state_matches_expected",
            ],
        )

    def test_background_case_uses_underlying_pause_point_and_proves_root_ownership(self) -> None:
        self.assertIn('run.find_child("PauseResumeButton", true, false)', self.consumer)
        self.assertIn("lower_pause_button.get_global_rect().get_center()", self.consumer)
        self.assertIn("modal_root.get_global_rect().has_point(click_point)", self.consumer)
        self.assertIn("not pause_panel.get_global_rect().has_point(click_point)", self.consumer)
        self.assertIn("modal_root.gui_input.connect(observer.observe_modal_root_gui_input)", self.consumer)
        self.assertIn('&"underlying_pause_signal_zero"', self.consumer)

    def test_result_observers_survive_scene_release(self) -> None:
        self.assertIn("class InputObserver extends RefCounted", self.consumer)
        self.assertIn("class WorldInputState extends RefCounted", self.consumer)
        self.assertIn("class CleanupObserver extends RefCounted", self.consumer)
        self.assertNotIn("world_observer.mouse_", self.consumer)
        self.assertIn("world_state.mouse_press_count", self.consumer)

    def test_all_historical_routes_and_twenty_case_consumer_are_byte_identical(self) -> None:
        self.assertEqual((ROOT / OLD_CONSUMER).read_bytes(), baseline_bytes(OLD_CONSUMER))
        for relative in baseline_old_routes():
            self.assertEqual((ROOT / relative).read_bytes(), baseline_bytes(relative), relative)
        manifest = json.loads((VALIDATION_DIR / "case_manifest.json").read_text(encoding="utf-8"))
        self.assertEqual(len(manifest["case_ids"]), 20)
        self.assertEqual(len(manifest["viewport_evidence"]), 8)
        recovery = self.route["full_product_recovery"]
        self.assertEqual(recovery["consumer_sha256"], hashlib.sha256((ROOT / OLD_CONSUMER).read_bytes()).hexdigest())
        self.assertEqual(recovery["case_manifest_sha256"], hashlib.sha256((VALIDATION_DIR / "case_manifest.json").read_bytes()).hexdigest())
        legacy_route = recovery["legacy_product_route"]
        self.assertTrue(legacy_route["preserved_read_only"])
        self.assertEqual(
            legacy_route["sha256"],
            hashlib.sha256((ROOT / legacy_route["path"]).read_bytes()).hexdigest(),
        )

    def test_full_product_identity_has_an_executable_frozen_twenty_case_entry(self) -> None:
        recovery = self.route["full_product_recovery"]
        old_route = json.loads((ROOT / recovery["legacy_product_route"]["path"]).read_text(encoding="utf-8"))
        self.assertEqual(len(old_route["matrix"]["cases"]), 20)
        self.assertEqual(len(old_route["matrix"]["expected_screenshots"]), 8)
        self.assertIs(product_runner.frozen_runner.spec_builder, product_spec_builder)
        self.assertIs(product_runner.frozen_runner.CASES.__class__, tuple)
        self.assertEqual(len(product_runner.frozen_runner.CASES), 20)
        self.assertEqual(product_spec_builder.EXPECTED_STAGE, "product_validation")
        self.assertEqual(product_spec_builder.EXPECTED_KIND, "product_recovery_task")
        self.assertEqual(
            [case.case_id for case in product_runner.frozen_runner.CASES],
            [case["case_id"] for case in old_route["matrix"]["cases"]],
        )
        source = (VALIDATION_DIR / "run_blocking_modal_product_matrix.py").read_text(encoding="utf-8")
        reservation = source.index("reserve_authorized_run_layout")
        revalidation = source.index("validate_product_matrix_spec", reservation)
        exception_guard = source.index("except BaseException", revalidation)
        terminal = source.index("complete_stage", exception_guard)
        self.assertLess(reservation, revalidation)
        self.assertLess(revalidation, exception_guard)
        self.assertLess(exception_guard, terminal)

    def test_full_product_pre_spec_uses_non_successor_shared_helper_contract(self) -> None:
        source = (VALIDATION_DIR / "blocking_modal_product_spec_builder.py").read_text(
            encoding="utf-8"
        )
        self.assertIn("common._route_bound_paths(route, successor=False)", source)
        prerequisites = source[source.index("environment, qualification = common._read_prerequisites("):]
        prerequisites = prerequisites[:prerequisites.index(")\n        engine =")]
        self.assertIn("successor=False,", prerequisites)
        self.assertNotIn("common._route_bound_paths(route)", source)

    def test_old_identity_wrong_stage_and_route_drift_fail_closed(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            route_copy = project / chain.ROUTE_MANIFEST_REL
            route_copy.parent.mkdir(parents=True)
            route_copy.write_bytes(ROUTE_PATH.read_bytes())
            historical = project / self.route["historical_route"]["path"]
            historical.write_bytes((ROOT / self.route["historical_route"]["path"]).read_bytes())
            recovery = self.route["full_product_recovery"]
            for key in ("case_manifest", "consumer"):
                target = project / recovery[key]
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes((ROOT / recovery[key]).read_bytes())
            legacy_product = project / recovery["legacy_product_route"]["path"]
            legacy_product.parent.mkdir(parents=True, exist_ok=True)
            legacy_product.write_bytes((ROOT / recovery["legacy_product_route"]["path"]).read_bytes())
            old_identity = {
                "task_id": "CH01-RETURN-EXIT-960-HIT-PATH-RECT-OBSERVER-ISOLATED-DIAGNOSTIC-01",
                "acceptance_target_id": "return_exit_pause_return_cancel_960_rect_hit_observer_isolated_diagnostic",
                "authorization_revision": "1",
            }
            evidence = project / "docs" / "validation" / old_identity["task_id"].lower().replace("-", "_")
            evidence.mkdir(parents=True)
            (evidence / chain.EVIDENCE_MARKER).write_text(
                json.dumps({"schema_version": 1, "identity": old_identity, "leaf_name": evidence.name}),
                encoding="utf-8",
            )
            with self.assertRaises(chain.BlockingModalAuthorizedChainSpecError) as old:
                chain.authorized_identity(project.resolve(), evidence.resolve(), "blocking_modal_validation")
            self.assertEqual(old.exception.code, "authorization_not_routed")

            route_copy.write_bytes(ROUTE_PATH.read_bytes() + b"\n")
            with self.assertRaises(chain.BlockingModalAuthorizedChainSpecError) as drift:
                chain.load_route(project.resolve())
            self.assertEqual(drift.exception.code, "route_manifest_hash_mismatch")

    def test_duplicate_authorization_is_rejected_even_when_run_id_changes(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            evidence = project / "docs" / "validation" / "fixed_task"
            evidence.mkdir(parents=True)
            authorization = {
                "task_id": "FIXED-TASK",
                "acceptance_target_id": "fixed_target",
                "authorization_revision": "1",
                "stage": "blocking_modal_validation",
            }
            output_layout.reserve_authorized_run_layout(project, evidence, authorization, run_id="first")
            with self.assertRaises(output_layout.OutputLayoutError) as duplicate:
                output_layout.reserve_authorized_run_layout(project, evidence, authorization, run_id="second")
            self.assertEqual(duplicate.exception.code, "authorization_already_reserved")

    def test_command_keeps_user_arguments_after_separator_and_one_token(self) -> None:
        identity = chain.EXPECTED_AUTHORIZATION_IDENTITIES[0]
        authorization = {
            "task_id": identity["task_id"],
            "acceptance_target_id": identity["acceptance_target_id"],
            "authorization_revision": identity["authorization_revision"],
            "stage": "blocking_modal_validation",
        }
        contract = spec_builder.build_consumer_result_contract(authorization, self.route)
        command = runner.command_for(
            runner.CASES[0], ROOT, Path("/fixed/godot"), Path("/fixed/case"), contract
        )
        separator = command.index("--")
        self.assertEqual(command.count(runner.CONTRACT_TOKEN), 1)
        self.assertTrue(all(value.startswith("--") for value in command[separator + 1:]))
        self.assertEqual(sum("return-exit-task-id=" in value for value in command), 1)
        self.assertEqual(sum("blocking-modal-capture=" in value for value in command), 1)

    def test_runner_validates_before_reservation_revalidates_after_and_closes_all_paths(self) -> None:
        source = (VALIDATION_DIR / "run_blocking_modal_validation.py").read_text(encoding="utf-8")
        first_validation = source.index("spec, project_root, godot_executable, evidence_root = validated_inputs")
        reservation = source.index("output_layout.reserve_authorized_run_layout")
        second_validation = source.index("rebuilt = spec_builder.validate_spec", reservation)
        self.assertLess(first_validation, reservation)
        self.assertLess(reservation, second_validation)
        self.assertGreaterEqual(source.count("output_layout.complete_stage("), 2)
        self.assertIn('if output_layout.read_stage_record(layout)["state"] != "completed":', source)

    def test_runner_independently_checks_actual_input_counts_and_modal_facts(self) -> None:
        source = (VALIDATION_DIR / "run_blocking_modal_validation.py").read_text(encoding="utf-8")
        for field in (
            "target_gui_press_count", "target_gui_release_count", "target_pressed_count",
            "modal_root_press_count", "modal_root_release_count",
            "lower_hud_gui_input_count", "lower_hud_pressed_count",
            "hero_gui_input_count", "hero_pressed_count",
        ):
            self.assertIn(field, source)
        self.assertIn('assertions_by_id["blocking_modal_contract"]', source)
        self.assertIn('"world_input_zero": ("mouse_press_count", "mouse_release_count")', source)

    def test_full_product_post_reservation_unexpected_revalidation_error_completes_stage(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            output_dir = Path(directory)
            authorization = {
                "task_id": "TASK",
                "acceptance_target_id": "target",
                "authorization_revision": "1",
                "stage": "product_validation",
            }
            spec = {
                "authorization": authorization,
                "product_hash": "product",
                "harness_hash": "harness",
            }
            arguments = SimpleNamespace(
                spec="/fixed/spec.json",
                project_root=str(ROOT),
                evidence_root=str(output_dir),
                run_id="first",
            )
            layout = SimpleNamespace(output_dir=output_dir, authorization_key="key")
            with (
                mock.patch.object(product_runner.frozen_runner, "parse_args", return_value=arguments),
                mock.patch.object(
                    product_runner.frozen_runner,
                    "validated_inputs",
                    return_value=(spec, ROOT, Path("/fixed/godot"), output_dir),
                ),
                mock.patch.object(
                    product_runner.frozen_runner.output_layout,
                    "reserve_authorized_run_layout",
                    return_value=layout,
                ),
                mock.patch.object(
                    product_spec_builder,
                    "validate_product_matrix_spec",
                    side_effect=KeyError("unexpected"),
                ),
                mock.patch.object(
                    product_runner.frozen_runner.output_layout, "complete_stage"
                ) as complete,
            ):
                self.assertEqual(product_runner.main(), 1)
            complete.assert_called_once()
            self.assertEqual(complete.call_args.args[1], "exception")

    def test_product_files_are_unchanged_and_offline_tests_launch_no_godot(self) -> None:
        for relative in PRODUCT_PATHS:
            self.assertEqual((ROOT / relative).read_bytes(), baseline_bytes(relative), relative)
        with mock.patch.object(subprocess, "run", side_effect=AssertionError("no process allowed")):
            with self.assertRaises(AssertionError):
                baseline_bytes(PRODUCT_PATHS[0])
        self.assertEqual(self.route["blocking_modal_validation"]["automatic_retry_count"], 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)

