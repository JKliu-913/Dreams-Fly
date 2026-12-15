#!/usr/bin/env python3
"""Offline regressions for the R59 pre-pause quiescence harness."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
VALIDATION_DIR = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
CONSUMER_PATH = VALIDATION_DIR / "return_exit_case_consumer.gd"
ROUTE_PATH = VALIDATION_DIR / "pre_pause_quiescence_recovery_route.json"
CURRENT_ROUTE_PATH = VALIDATION_DIR / "control_flow_totality_recovery_route.json"
R58_ROUTE_PATH = VALIDATION_DIR / "pause_cancel_oracle_recovery_route.json"
R58_ROUTE_SHA256 = "e361ce8352af312e4a0f32a5597a53968102dadb53791c8c2a96dd83ba9f8e75"
R59_ROUTE_SHA256 = "4eb976143443d872bda56a8a2bd477e6decac8cf33c5798a9861bc273ad6af1d"


def function_block(source: str, function_name: str) -> str:
    marker = f"func {function_name}("
    start = source.index(marker)
    following = source.find("\nfunc ", start + len(marker))
    return source[start:] if following < 0 else source[start:following]


def evaluate_samples(samples: list[dict[str, int]], timeout_ms: int = 2000) -> tuple[bool, str, int]:
    """Mirror only the frozen consecutive-frame arithmetic for offline edge cases."""
    stable = 0
    for sample in samples:
        if sample["lifecycle_generation"] != 7:
            return False, "lifecycle_changed_during_quiescence", stable
        zero = all(
            sample[field] == 0
            for field in (
                "scene_owned_timer_count",
                "minimum_feedback_tween_count",
                "active_dynamic_audio_player_count",
            )
        )
        stable = stable + 1 if zero else 0
        if sample["elapsed_ms"] > timeout_ms:
            return False, "quiescence_timeout", stable
        if stable >= 2:
            return True, "ok", stable
    return False, "incomplete", stable


def sample(elapsed_ms: int, timers: int = 0, tweens: int = 0, audio: int = 0, lifecycle: int = 7) -> dict[str, int]:
    return {
        "elapsed_ms": elapsed_ms,
        "scene_owned_timer_count": timers,
        "minimum_feedback_tween_count": tweens,
        "active_dynamic_audio_player_count": audio,
        "lifecycle_generation": lifecycle,
    }


class PrePauseQuiescenceHarnessTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.consumer = CONSUMER_PATH.read_text(encoding="utf-8")
        cls.route = json.loads(ROUTE_PATH.read_text(encoding="utf-8"))

    def test_r59_route_is_frozen_and_r58_route_is_byte_unchanged(self) -> None:
        import sys
        sys.path.insert(0, str(VALIDATION_DIR))
        import authorized_chain_spec_builder as chain

        self.assertEqual(hashlib.sha256(ROUTE_PATH.read_bytes()).hexdigest(), R59_ROUTE_SHA256)
        self.assertEqual(hashlib.sha256(CURRENT_ROUTE_PATH.read_bytes()).hexdigest(), chain.ROUTE_MANIFEST_SHA256)
        self.assertEqual(chain.ROUTE_MANIFEST_REL, CURRENT_ROUTE_PATH.relative_to(ROOT).as_posix())
        self.assertEqual(hashlib.sha256(R58_ROUTE_PATH.read_bytes()).hexdigest(), R58_ROUTE_SHA256)
        self.assertEqual(self.route["route_id"], "return_exit_pre_pause_quiescence_recovery_v1")
        self.assertEqual(len(self.route["authorization_identities"]), 2)
        self.assertEqual(
            [value["acceptance_target_id"] for value in self.route["authorization_identities"]],
            [
                "return_exit_pre_pause_quiescence_oracle_isolated_diagnostic",
                "return_exit_first_version_pre_pause_quiescence_product_recovery",
            ],
        )

    def test_route_preserves_history_and_fixed_matrix_surface(self) -> None:
        predecessor = self.route["predecessor"]
        self.assertEqual(predecessor["original_nonconvergent_attempt_count"], 2)
        self.assertEqual(predecessor["r57_product_matrix_stop_count"], 1)
        self.assertEqual(predecessor["r58_diagnostic_stop_count"], 1)
        self.assertEqual(predecessor["r58_only_changed_field"], "scene_owned_timer_count")
        self.assertTrue(predecessor["r58_identity_rerun_prohibited"])
        self.assertEqual(len(self.route["matrix"]["cases"]), 20)
        self.assertEqual(len(self.route["matrix"]["expected_screenshots"]), 8)
        self.assertEqual(len(self.route["pause_cancel_oracle"]["snapshot_fields"]), 19)

    def test_case_fails_closed_before_profile_snapshot_or_pause_click(self) -> None:
        block = function_block(self.consumer, "_case_pause_return_cancel")
        wait = block.index("_wait_for_pause_cancel_arrangement_quiescence(run)")
        guard = block.index("if not arrangement_passed:")
        profile = block.index("var profile_before: Dictionary")
        pause = block.index('await _click_named(run, &"PauseResumeButton")')
        self.assertLess(wait, guard)
        self.assertLess(guard, profile)
        self.assertLess(profile, pause)
        self.assertIn("return false", block[guard:profile])

    def test_sampler_waits_distinct_frames_and_does_not_count_entrance_snapshot(self) -> None:
        block = function_block(self.consumer, "_wait_for_pause_cancel_arrangement_quiescence")
        entrance = block.index("var entrance_snapshot: Dictionary")
        stable = block.index("var stable_frame_count: int = 0")
        loop = block.index("while true:")
        frame = block.index("await process_frame", loop)
        sampled = block.index("var snapshot: Dictionary", frame)
        self.assertLess(entrance, stable)
        self.assertLess(stable, loop)
        self.assertLess(loop, frame)
        self.assertLess(frame, sampled)
        self.assertEqual(block.count("await process_frame"), 1)
        self.assertIn("stable_frame_count + 1 if asynchronous_counts_are_zero else 0", block)

    def test_gate_checks_timeout_lifecycle_clean_state_and_three_counts(self) -> None:
        wait = function_block(self.consumer, "_wait_for_pause_cancel_arrangement_quiescence")
        state = function_block(self.consumer, "_pause_cancel_quiescence_state_reason")
        self.assertIn("Time.get_ticks_msec()", wait)
        self.assertIn("PAUSE_CANCEL_QUIESCENCE_TIMEOUT_MS: int = 2000", self.consumer)
        self.assertIn("PAUSE_CANCEL_QUIESCENCE_REQUIRED_STABLE_FRAMES: int = 2", self.consumer)
        for field in self.route["pre_pause_quiescence_gate"]["required_zero_fields"]:
            self.assertIn(field, wait)
        self.assertIn('_is_clean_validation_prepare_phase', state)
        self.assertIn('lifecycle_changed_during_quiescence', state)
        self.assertIn('terminal_state_during_quiescence', state)
        self.assertIn('quiescence_timeout', wait)
        self.assertIn('cleanup_snapshot_field_mismatch', self.consumer)
        self.assertIn('cleanup_snapshot_type_mismatch', self.consumer)
        self.assertIn('typeof(snapshot[field]) != TYPE_BOOL', self.consumer)
        self.assertIn('typeof(snapshot[field]) != TYPE_INT', self.consumer)
        probe = self.route["pre_pause_quiescence_gate"]["clean_prepare_probe"]
        self.assertEqual(probe, {
            "method": "_is_clean_validation_prepare_phase",
            "access": "read_only_existing_private_validation_dependency",
            "product_change_authorized": False,
        })

    def test_consecutive_frame_arithmetic_covers_nonzero_jitter_and_timeout(self) -> None:
        self.assertEqual(evaluate_samples([sample(10), sample(20)]), (True, "ok", 2))
        self.assertEqual(evaluate_samples([sample(1990), sample(2000)]), (True, "ok", 2))
        self.assertEqual(
            evaluate_samples([sample(10), sample(20, timers=1), sample(30), sample(40)]),
            (True, "ok", 2),
        )
        for field in ("timers", "tweens", "audio"):
            values = {"timers": 0, "tweens": 0, "audio": 0}
            values[field] = 1
            self.assertEqual(evaluate_samples([sample(10, **values)])[2], 0)
        self.assertEqual(evaluate_samples([sample(1999), sample(2001)])[:2], (False, "quiescence_timeout"))
        self.assertEqual(
            evaluate_samples([sample(10), sample(20, lifecycle=8)])[:2],
            (False, "lifecycle_changed_during_quiescence"),
        )

    def test_all_arrangement_failures_are_structurally_fail_closed(self) -> None:
        case_block = function_block(self.consumer, "_case_pause_return_cancel")
        state_block = function_block(self.consumer, "_pause_cancel_quiescence_state_reason")
        wait_block = function_block(self.consumer, "_wait_for_pause_cancel_arrangement_quiescence")
        for reason in (
            "scene_released", "snapshot_interface_unavailable", "cleanup_snapshot_field_mismatch",
            "cleanup_snapshot_type_mismatch", "readiness_schema_invalid", "run_not_ready",
            "clean_prepare_probe_invalid", "not_clean_prepare_phase", "runtime_not_initialized",
            "pause_started_during_quiescence", "return_requested_during_quiescence",
            "wave_started_during_quiescence", "lifecycle_changed_during_quiescence",
            "terminal_state_during_quiescence", "quiescence_timeout",
        ):
            self.assertIn(reason, self.consumer)
        guard = case_block.index("if not arrangement_passed:")
        profile = case_block.index("var profile_before: Dictionary")
        pause = case_block.index('await _click_named(run, &"PauseResumeButton")')
        self.assertIn("return false", case_block[guard:profile])
        self.assertLess(guard, profile)
        self.assertLess(profile, pause)
        self.assertIn("VictoryResultPanel", state_block)
        self.assertIn("DefeatResultPanel", state_block)
        self.assertIn("await process_frame", wait_block)

    def test_old_identity_is_rejected_before_any_runtime_stage(self) -> None:
        import sys
        sys.path.insert(0, str(VALIDATION_DIR))
        import authorized_chain_spec_builder as chain

        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            route_copy = project / chain.ROUTE_MANIFEST_REL
            route_copy.parent.mkdir(parents=True)
            route_copy.write_bytes(CURRENT_ROUTE_PATH.read_bytes())
            identity = {
                "task_id": "CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-ISOLATED-DIAGNOSTIC-01",
                "acceptance_target_id": "return_exit_pause_cancel_oracle_isolated_diagnostic",
                "authorization_revision": "1",
            }
            evidence = project / "docs" / "validation" / identity["task_id"].lower().replace("-", "_")
            evidence.mkdir(parents=True)
            (evidence / chain.EVIDENCE_MARKER).write_text(json.dumps({
                "schema_version": 1,
                "identity": identity,
                "leaf_name": evidence.name,
            }), encoding="utf-8")
            with self.assertRaises(chain.AuthorizedChainSpecError) as raised:
                chain.authorized_identity(project.resolve(), evidence.resolve(), "oracle_diagnostic")
            self.assertEqual(raised.exception.code, "authorization_not_routed")


if __name__ == "__main__":
    unittest.main(verbosity=2)

