#!/usr/bin/env python3
"""Offline structural regressions for the R53 Return/Exit implementation seam."""

from __future__ import annotations

import ast
import json
from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[1]
SCENE_PATH = ROOT / "ch01_demo_scene.gd"
VALIDATION_ROOT = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
CONSUMER_PATH = VALIDATION_ROOT / "return_exit_case_consumer.gd"
LOADER_PATH = VALIDATION_ROOT / "minimum_loader.gd"
RUNNER_PATH = VALIDATION_ROOT / "run_product_matrix.py"
MANIFEST_PATH = VALIDATION_ROOT / "case_manifest.json"
OLD_FIXTURE_PATH = (
    ROOT
    / "validation"
    / "ch01_return_exit_first_version_candidate_rebuild_01"
    / "result_page_button_smoke.gd"
)


def function_block(source: str, function_name: str) -> str:
    marker = f"func {function_name}("
    start = source.index(marker)
    following = source.find("\nfunc ", start + len(marker))
    return source[start:] if following < 0 else source[start:following]


def python_function_block(source: str, function_name: str) -> str:
    marker = f"def {function_name}("
    start = source.index(marker)
    following = source.find("\ndef ", start + len(marker))
    return source[start:] if following < 0 else source[start:following]


class ReturnExitValidationSeamConsumerTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.scene = SCENE_PATH.read_text(encoding="utf-8")
        cls.consumer = CONSUMER_PATH.read_text(encoding="utf-8")
        cls.loader = LOADER_PATH.read_text(encoding="utf-8")
        cls.runner = RUNNER_PATH.read_text(encoding="utf-8")
        cls.manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))

    def test_public_seam_and_exact_token_are_frozen(self) -> None:
        self.assertIn(
            'const RETURN_EXIT_VALIDATION_CONTRACT_ARG: String = "--ch01-validation-contract=return-exit-v1"',
            self.scene,
        )
        seam = function_block(self.scene, "request_validation_result_for_test")
        token_gate = function_block(self.scene, "_has_exact_return_exit_validation_contract_token")
        self.assertIn("outcome: StringName) -> bool", seam)
        self.assertIn("argument == RETURN_EXIT_VALIDATION_CONTRACT_ARG", token_gate)
        self.assertIn("return matching_token_count == 1", token_gate)

    def test_all_rejections_precede_the_only_terminal_delegation(self) -> None:
        seam = function_block(self.scene, "request_validation_result_for_test")
        victory_index = seam.index("_trigger_victory()")
        defeat_index = seam.index("_trigger_defeat()")
        self.assertLess(seam.index("_has_exact_return_exit_validation_contract_token"), victory_index)
        self.assertLess(seam.index('outcome != &"victory"'), victory_index)
        self.assertLess(seam.index("_is_clean_validation_prepare_phase"), victory_index)
        self.assertGreater(defeat_index, victory_index)
        self.assertEqual(seam.count("_trigger_victory()"), 1)
        self.assertEqual(seam.count("_trigger_defeat()"), 1)

    def test_clean_prepare_gate_covers_every_r53_precondition(self) -> None:
        gate = function_block(self.scene, "_is_clean_validation_prepare_phase")
        required = (
            "_runtime_initialized",
            "RUN_READINESS_STAGE_READY",
            "_is_game_paused",
            "_is_failed",
            "_is_victorious",
            "_wave_in_progress",
            "_current_wave_index != -1",
            "_return_to_lobby_requested",
            "_restart_scene_reload_requested",
            "_is_placement_preview_active()",
            "_hero_card_hud_input.is_deploying()",
        )
        for token in required:
            self.assertIn(token, gate)

    def test_cleanup_projection_exposes_every_consumer_owned_residue_check(self) -> None:
        snapshot = function_block(self.scene, "get_run_cleanup_snapshot")
        for field in (
            '"projectile_count"',
            '"impact_vfx_count"',
            '"registered_status_target_count"',
            '"registered_status_effect_count"',
            '"test_music_playing"',
        ):
            self.assertIn(field, snapshot)
            self.assertIn(field, function_block(self.consumer, "_cleanup_is_complete"))

    def test_ordinary_ready_path_does_not_auto_invoke_seam(self) -> None:
        ready = function_block(self.scene, "_ready")
        self.assertNotIn("request_validation_result_for_test", ready)
        self.assertNotIn("RETURN_EXIT_VALIDATION_CONTRACT_ARG", ready)

    def test_consumer_uses_real_viewport_input_and_no_retired_shortcut(self) -> None:
        self.assertIn("viewport.push_input(motion, true)", self.consumer)
        self.assertIn("viewport.push_input(event, true)", self.consumer)
        self.assertIn("InputEventMouseButton.new()", self.consumer)
        self.assertNotIn("pressed.emit", self.consumer)
        self.assertNotIn("_trigger_victory", self.consumer)
        self.assertNotIn("_trigger_defeat", self.consumer)
        self.assertNotRegex(self.consumer, r'\.call\(["\']_trigger_(victory|defeat)')

    def test_consumer_re_resolves_controls_and_uses_stable_observer_fields(self) -> None:
        self.assertIn("class StableObserver extends RefCounted", self.consumer)
        self.assertIn("var cleanup_snapshot: Dictionary", self.consumer)
        self.assertIn("var lobby_exit_count: int", self.consumer)
        click = function_block(self.consumer, "_click_named")
        self.assertIn("find_child", click)
        self.assertIn("await process_frame", click)
        self.assertNotIn("control.", click[click.index("await process_frame") :])

    def test_new_gdscript_declarations_are_explicitly_typed(self) -> None:
        untyped = re.compile(r"^\s*var\s+[A-Za-z_][A-Za-z0-9_]*\s*(?::=|=)", re.MULTILINE)
        for path, source in ((CONSUMER_PATH, self.consumer), (LOADER_PATH, self.loader)):
            self.assertEqual(untyped.findall(source), [], path.as_posix())
        function_without_return = re.compile(r"^func\s+[^\n]+\)\s*:", re.MULTILINE)
        self.assertEqual(function_without_return.findall(self.consumer), [])
        self.assertEqual(function_without_return.findall(self.loader), [])

    def test_runner_is_fixed_shell_free_and_puts_user_args_after_separator(self) -> None:
        tree = ast.parse(self.runner)
        run_calls = [
            node
            for node in ast.walk(tree)
            if isinstance(node, ast.Call)
            and isinstance(node.func, ast.Attribute)
            and isinstance(node.func.value, ast.Name)
            and node.func.value.id == "subprocess"
            and node.func.attr == "run"
        ]
        self.assertEqual(len(run_calls), 1)
        shell_keywords = [kw for kw in run_calls[0].keywords if kw.arg == "shell"]
        self.assertEqual(len(shell_keywords), 1)
        self.assertIsInstance(shell_keywords[0].value, ast.Constant)
        self.assertIs(shell_keywords[0].value.value, False)
        command_builder = python_function_block(self.runner, "command_for")
        self.assertLess(command_builder.index('"--",'), command_builder.index('f"--return-exit-case='))
        self.assertIn("command.extend([CONTRACT_TOKEN] * case.token_count)", command_builder)
        self.assertIn("command.extend(case.extra_user_args)", command_builder)
        self.assertIn("--ch01-validation-contract=return-exit-v2", self.runner)
        self.assertNotIn("retry", python_function_block(self.runner, "main").lower())

    def test_manifest_matches_frozen_matrix_and_viewport_evidence(self) -> None:
        case_ids = self.manifest["case_ids"]
        self.assertEqual(len(case_ids), len(set(case_ids)))
        for case_id in case_ids:
            self.assertIn(f'&"{case_id}"', self.consumer)
            self.assertIn(f'Case("{case_id}"', self.runner)
        evidence = set(self.manifest["viewport_evidence"])
        expected = {
            "pause-return-confirmation-1536x864.png",
            "pause-return-confirmation-960x540.png",
            "victory-return-1536x864.png",
            "victory-return-960x540.png",
            "defeat-return-1536x864.png",
            "defeat-return-960x540.png",
            "lobby-exit-confirmation-1536x864.png",
            "lobby-exit-confirmation-960x540.png",
        }
        self.assertEqual(evidence, expected)
        self.assertEqual(self.manifest["automatic_retry_count"], 0)

    def test_lobby_exit_confirm_captures_visible_dialog_before_real_click(self) -> None:
        block = function_block(self.consumer, "_case_lobby_exit_confirm")
        visible_index = block.index('exit_confirm_dialog_visible')
        capture_index = block.index('_capture_viewport(_capture_path)')
        stop_index = block.index('if not capture_saved:')
        click_index = block.index('_dispatch_click(confirm_button.get_global_rect().get_center())')
        self.assertLess(visible_index, capture_index)
        self.assertLess(capture_index, stop_index)
        self.assertLess(stop_index, click_index)
        self.assertIn('return false', block[stop_index:click_index])

    def test_old_failed_fixture_remains_present_and_unchanged_by_new_consumer(self) -> None:
        old_fixture = OLD_FIXTURE_PATH.read_text(encoding="utf-8")
        self.assertIn('ch01.call(result_method)', old_fixture)
        self.assertIn('&"_trigger_victory"', old_fixture)
        self.assertNotIn(OLD_FIXTURE_PATH.as_posix(), self.runner)


if __name__ == "__main__":
    unittest.main()

