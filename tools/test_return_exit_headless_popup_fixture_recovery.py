"""Offline checks for the single R73 headless-popup qualification route."""

from __future__ import annotations

import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock


ROOT = Path(__file__).resolve().parents[1]
BUILDER = ROOT / "validation/ch01_return_exit_headless_popup_fixture_recovery_01/headless_popup_v1_spec_builder.py"
LOADER = ROOT / "validation/ch01_return_exit_headless_popup_fixture_recovery_01/headless_popup_minimum_loader_v5.gd"
OBSERVER = ROOT / "validation/ch01_return_exit_headless_popup_fixture_recovery_01/dialog_input_observer_v5.gd"
spec = importlib.util.spec_from_file_location("headless_popup_spec_builder", BUILDER)
assert spec is not None and spec.loader is not None
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)


class HeadlessPopupOfflineTests(unittest.TestCase):
    def test_new_identity_excludes_closed_identity_and_other_stages(self) -> None:
        route = builder.route()
        self.assertEqual(len(route["authorization_identities"]), 1)
        self.assertEqual(route["authorization_identities"][0]["task_id"], builder.TASK_ID)
        self.assertNotIn("INPUT-OBSERVER-QUALIFICATION-REPAIR", str(route))
        with self.assertRaises(builder.RouteError):
            builder.identity("product_matrix")

    def test_route_hash_drift_fails_closed(self) -> None:
        with mock.patch.object(builder, "ROUTE_SHA256", "0" * 64):
            with self.assertRaises(builder.RouteError):
                builder.route()

    def test_duplicate_stage_occupancy_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            project = Path(temporary)
            evidence = project / "docs/validation" / builder.TASK_ID.lower().replace("-", "_")
            evidence.mkdir(parents=True)
            auth = builder.identity("environment_readiness")
            builder.output_layout.reserve_authorized_run_layout(project, evidence, auth, run_id="one")
            with self.assertRaises(builder.output_layout.OutputLayoutError):
                builder.output_layout.reserve_authorized_run_layout(project, evidence, auth, run_id="two")

    def test_popup_order_and_two_frame_preflight(self) -> None:
        source = LOADER.read_text(encoding="utf-8")
        self.assertLess(source.index("dialog.position ="), source.index("dialog.popup()"))
        self.assertLess(source.index("dialog.size ="), source.index("dialog.popup()"))
        self.assertLess(source.index("dialog.popup()"), source.index("await _wait_for_layout"))
        self.assertIn("consecutive_stable_frames >= 2", source)
        self.assertIn("Time.get_ticks_msec() - started_ms <= 2000", source)
        self.assertNotIn("popup(Rect2i", source)

    def test_observer_preserves_input_and_signal_edges(self) -> None:
        loader = LOADER.read_text(encoding="utf-8")
        observer = OBSERVER.read_text(encoding="utf-8")
        for item in ("viewport.push_input(motion, true)", "viewport.push_input(press, true)", "viewport.push_input(release, true)", "button.is_hovered()", "button.button_down.connect", "button.button_up.connect", "button.pressed.connect", "dialog.canceled.connect"):
            self.assertIn(item, loader)
        self.assertIn("root_point_for_target_center", observer)
        self.assertIn("target_canvas.affine_inverse()", observer)

    def test_display_service_rect_is_distinct_from_root_viewport_rect(self) -> None:
        source = LOADER.read_text(encoding="utf-8")
        self.assertIn("DisplayServer.get_name()", source)
        self.assertIn("DisplayServer.screen_get_usable_rect()", source)
        self.assertIn('"root_visible_rect": _rect(root.get_visible_rect())', source)
        self.assertIn('"display_usable_rect": _recti(latest_usable_rect)', source)
        self.assertIn('"position": _vector(Vector2(value.position))', source)
        self.assertIn('"size": _vector(Vector2(value.size))', source)
        self.assertNotIn('"available_area"', source)

    def test_deterministic_environment_spec_without_engine_launch(self) -> None:
        with mock.patch.object(subprocess, "run", side_effect=AssertionError("engine launch forbidden")):
            first = builder.build_environment()
            second = builder.build_environment()
        self.assertEqual(first.encoded_json, second.encoded_json)
        self.assertEqual(first.payload["authorization"], builder.identity("environment_readiness"))
        self.assertEqual(first.payload["argv"][-1], "--import")
        self.assertEqual(first.payload["expected_global_classes"], {
            "HeadlessPopupInputObserverV5": "validation/ch01_return_exit_headless_popup_fixture_recovery_01/dialog_input_observer_v5.gd"
        })


if __name__ == "__main__":
    unittest.main()

