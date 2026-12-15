#!/usr/bin/env python3
"""Offline regression checks for the R67 lobby-cancel observer route."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
VALIDATION = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
sys.path.insert(0, str(VALIDATION))
import lobby_cancel_input_observer_authorized_chain_spec_builder as route  # noqa: E402


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReturnExitLobbyCancelObserverTest(unittest.TestCase):
    def test_route_is_hash_bound_and_contains_only_two_new_identities(self) -> None:
        path, payload = route.load_route(ROOT)
        self.assertEqual(path, ROOT / route.ROUTE_MANIFEST_REL)
        self.assertEqual(payload["authorization_identities"], list(route.EXPECTED_IDENTITIES))
        self.assertEqual(sha256(path), route.ROUTE_MANIFEST_SHA256)
        self.assertEqual(payload["historical_route"]["sha256"], route.HISTORICAL_ROUTE_SHA256)
        self.assertEqual(payload["diagnostic"]["case_id"], "lobby_exit_cancel")
        self.assertEqual(payload["diagnostic"]["resolution"], "1536x864")
        self.assertEqual(payload["diagnostic"]["input_sequence"], ["motion", "press", "release"])
        self.assertEqual(payload["diagnostic"]["click_count"], 1)

    def test_observer_contract_is_typed_and_uses_local_rect(self) -> None:
        source = (VALIDATION / "dialog_input_observer.gd").read_text(encoding="utf-8")
        self.assertIn("dialog: ConfirmationDialog", source)
        self.assertIn("target: Button", source)
        self.assertIn("injection_viewport: Viewport", source)
        self.assertIn("injection_point: Vector2", source)
        self.assertIn("Rect2(Vector2.ZERO, target.size)", source)
        self.assertIn("local_rect.has_point(local_point)", source)
        self.assertIn("class_name LobbyCancelInputObserver", source)
        self.assertNotIn("Control.has_point(", source)
        self.assertNotIn("._has_point(", source)

    def test_minimum_loader_calls_observer_and_has_fail_closed_endpoint(self) -> None:
        source = (VALIDATION / "lobby_cancel_input_observer_minimum_loader.gd").read_text(encoding="utf-8")
        self.assertIn("ObserverScript.dialog_input_facts", source)
        self.assertIn("wrong_position_hit", source)
        self.assertEqual(source.count("print(TERMINAL_MARKER)"), 1)

    def test_narrow_consumer_preserves_real_mouse_sequence_and_no_signal_emit(self) -> None:
        source = (VALIDATION / "lobby_cancel_input_observer_consumer.gd").read_text(encoding="utf-8")
        self.assertIn("root.push_input(motion, true)", source)
        self.assertIn("for pressed: bool in [true, false]", source)
        self.assertIn("root.push_input(event, true)", source)
        self.assertIn("lobby.lobby_exit_requested.connect", source)
        self.assertNotIn("pressed.emit", source)
        self.assertNotIn("canceled.emit", source)
        self.assertNotIn("force_hide", source)

    def test_old_consumer_is_byte_identical_to_r67_baseline(self) -> None:
        path = VALIDATION / "return_exit_case_consumer.gd"
        baseline = subprocess.run(
            ["git", "show", "9af066fbe75922c7b5f1330770b0fd9379a50cf1:" + path.relative_to(ROOT).as_posix()],
            cwd=ROOT, shell=False, check=True, capture_output=True,
        ).stdout
        self.assertEqual(path.read_bytes(), baseline)

    def test_python_tools_compile_without_starting_godot(self) -> None:
        files = [
            VALIDATION / "lobby_cancel_input_observer_authorized_chain_spec_builder.py",
            VALIDATION / "run_lobby_cancel_input_diagnostic.py",
            Path(__file__).resolve(),
        ]
        completed = subprocess.run([sys.executable, "-m", "py_compile", *map(str, files)], cwd=ROOT, shell=False, check=False, capture_output=True, text=True)
        self.assertEqual(completed.returncode, 0, completed.stderr)

    def test_route_rejects_wrong_identity_without_engine_start(self) -> None:
        with tempfile.TemporaryDirectory(dir=ROOT / "docs") as temporary:
            evidence = Path(temporary)
            with self.assertRaises(route.LobbyCancelObserverSpecError) as caught:
                route.authorized_identity(ROOT, evidence, "harness_qualification")
            self.assertIn(caught.exception.code, {"evidence_marker_invalid", "evidence_root_missing", "evidence_identity_mismatch", "evidence_root_escape"})


if __name__ == "__main__":
    unittest.main()

