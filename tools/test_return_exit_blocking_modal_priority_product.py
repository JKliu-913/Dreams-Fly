#!/usr/bin/env python3
from __future__ import annotations

import re
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SCENE_SCRIPT = ROOT / "ch01_demo_scene.gd"
SCENE_FILE = ROOT / "ch01_demo_scene.tscn"


def function_block(source: str, name: str) -> str:
    match = re.search(
        rf"(?ms)^func {re.escape(name)}\([^\n]*\)(?: -> [^:]+)?:\n.*?(?=^func |\Z)",
        source,
    )
    if match is None:
        raise AssertionError(f"missing function: {name}")
    return match.group(0)


class BlockingModalPriorityProductTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = SCENE_SCRIPT.read_text(encoding="utf-8")
        cls.scene = SCENE_FILE.read_text(encoding="utf-8")

    def test_blocking_canvas_and_transparent_full_viewport_root_are_fixed(self) -> None:
        block = function_block(self.source, "_setup_blocking_modal_hud")
        self.assertIn('_blocking_modal_hud.name = "Ch01BlockingModalHUD"', block)
        self.assertIn("_blocking_modal_hud.layer = 30", block)
        self.assertIn("_blocking_modal_hud.process_mode = Node.PROCESS_MODE_ALWAYS", block)
        self.assertIn('_blocking_modal_root.name = "RunBlockingModalRoot"', block)
        self.assertIn(
            "_blocking_modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)",
            block,
        )
        self.assertIn("_blocking_modal_root.mouse_filter = Control.MOUSE_FILTER_STOP", block)
        self.assertIn("_blocking_modal_root.visible = false", block)
        self.assertNotIn("ColorRect", block)

    def test_pause_and_result_content_are_children_of_blocking_root(self) -> None:
        setup = function_block(self.source, "_setup_gameplay_hud")
        self.assertIn("_setup_blocking_modal_hud()", setup)
        self.assertIn("_blocking_modal_root.add_child(_failure_label)", setup)
        self.assertIn("_blocking_modal_root.add_child(_victory_label)", setup)
        self.assertIn("_setup_pause_restart_menu(_blocking_modal_root)", setup)
        self.assertIn("_setup_result_restart_panels(_blocking_modal_root)", setup)
        self.assertNotIn("hud.add_child(_failure_label)", setup)
        self.assertNotIn("hud.add_child(_victory_label)", setup)

        pause = function_block(self.source, "_setup_pause_restart_menu")
        results = function_block(self.source, "_setup_result_restart_panels")
        result_factory = function_block(self.source, "_create_result_panel")
        self.assertIn("modal_root.add_child(_pause_menu_panel)", pause)
        self.assertIn('_create_result_panel(modal_root, "VictoryResultPanel")', results)
        self.assertIn('_create_result_panel(modal_root, "DefeatResultPanel")', results)
        self.assertIn("modal_root.add_child(panel)", result_factory)

    def test_blocking_root_reads_existing_authoritative_states_only(self) -> None:
        refresh = function_block(self.source, "_refresh_gameplay_hud")
        self.assertIn(
            "var blocking_pause_visible: bool = _is_game_paused and not _is_failed and not _is_victorious",
            refresh,
        )
        self.assertIn(
            "var blocking_victory_visible: bool = _is_victorious and not _is_failed",
            refresh,
        )
        self.assertIn("var blocking_defeat_visible: bool = _is_failed", refresh)
        self.assertIn(
            "var loading_visible: bool = _test_loading_root != null and _test_loading_root.visible",
            refresh,
        )
        self.assertIn(
            "_blocking_modal_root.visible = _runtime_initialized and not loading_visible and "
            "(blocking_pause_visible or blocking_victory_visible or blocking_defeat_visible)",
            refresh,
        )
        self.assertIn("_pause_menu_panel.visible = blocking_pause_visible", refresh)
        self.assertIn("_victory_result_panel.visible = blocking_victory_visible", refresh)
        self.assertIn("_defeat_result_panel.visible = blocking_defeat_visible", refresh)
        self.assertNotIn("_blocking_modal_root.visible = true", refresh)

    def test_existing_buttons_and_terminal_delegation_remain_intact(self) -> None:
        pause = function_block(self.source, "_setup_pause_restart_menu")
        results = function_block(self.source, "_setup_result_restart_panels")
        for expected in (
            '_pause_return_button.name = "PauseMenuReturnLobbyButton"',
            '_pause_return_button.text = "返回大厅"',
            "_pause_return_button.pressed.connect(_on_pause_menu_return_lobby_pressed)",
            '_pause_return_confirm_button.name = "PauseReturnLobbyConfirmButton"',
            "_pause_return_confirm_button.pressed.connect(_on_pause_return_lobby_confirmed)",
            '_pause_return_cancel_button.name = "PauseReturnLobbyCancelButton"',
            "_pause_return_cancel_button.pressed.connect(_on_pause_return_lobby_cancelled)",
        ):
            self.assertIn(expected, pause)
        for expected in (
            '_victory_return_button.name = "VictoryReturnLobbyButton"',
            "_victory_return_button.pressed.connect(_on_result_return_lobby_pressed)",
            '_defeat_return_button.name = "DefeatReturnLobbyButton"',
            "_defeat_return_button.pressed.connect(_on_result_return_lobby_pressed)",
        ):
            self.assertIn(expected, results)

        validation_entry = function_block(self.source, "request_validation_result_for_test")
        self.assertIn("_trigger_victory()", validation_entry)
        self.assertIn("_trigger_defeat()", validation_entry)

    def test_existing_layer_order_anchors_remain_explicit(self) -> None:
        gameplay = function_block(self.source, "_setup_gameplay_hud")
        presentation = function_block(self.source, "_setup_test_presentation_layer")
        self.assertIn("hud.layer = 10", gameplay)
        self.assertRegex(
            self.scene,
            r'\[node name="HeroCardHUDInput" type="CanvasLayer" parent="\."\]\n'
            r'unique_name_in_owner = true\nlayer = 12\n',
        )
        self.assertIn("_test_presentation_layer.layer = 80", presentation)


if __name__ == "__main__":
    unittest.main()

