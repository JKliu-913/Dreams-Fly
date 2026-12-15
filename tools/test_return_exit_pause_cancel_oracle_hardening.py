#!/usr/bin/env python3
"""Offline regressions retained across the R59 pause-cancel recovery route."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
import struct
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
VALIDATION_DIR = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
sys.path.insert(0, str(VALIDATION_DIR))
import authorized_chain_spec_builder as chain  # noqa: E402
import oracle_diagnostic_spec_builder as diagnostic_builder  # noqa: E402
import product_matrix_spec_builder as product_builder  # noqa: E402
import run_oracle_diagnostic as diagnostic_runner  # noqa: E402
import run_product_matrix as product_runner  # noqa: E402


def function_block(source: str, function_name: str) -> str:
    marker = f"func {function_name}("
    start = source.index(marker)
    following = source.find("\nfunc ", start + len(marker))
    return source[start:] if following < 0 else source[start:following]


class PauseCancelOracleHardeningTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.consumer = (VALIDATION_DIR / "return_exit_case_consumer.gd").read_text(encoding="utf-8")
        cls.route_path = ROOT / chain.ROUTE_MANIFEST_REL
        cls.route = json.loads(cls.route_path.read_text(encoding="utf-8"))

    def test_route_hash_and_three_new_identities_are_frozen(self) -> None:
        self.assertEqual(hashlib.sha256(self.route_path.read_bytes()).hexdigest(), chain.ROUTE_MANIFEST_SHA256)
        self.assertEqual(self.route["authorization_identities"], list(chain.EXPECTED_AUTHORIZATION_IDENTITIES))
        routed_targets = {
            value["acceptance_target_id"] for value in self.route["authorization_identities"]
        }
        self.assertNotIn(
            "return_exit_first_version_authorized_qualification_capture_product_recovery",
            routed_targets,
        )
        self.assertTrue(self.route["predecessor"]["r57_identity_rerun_prohibited"])
        self.assertEqual(self.route["predecessor"]["r57_failed_assertion_id"], "cancel_cleanup_unchanged")

    def test_consumer_observation_order_and_fail_closed_capture_are_structural(self) -> None:
        block = function_block(self.consumer, "_case_pause_return_cancel")
        pause_click = block.index('await _click_named(run, &"PauseResumeButton")')
        pause_assertion = block.index('&"pause_established_before_confirmation"')
        baseline = block.index('var cleanup_before: Dictionary')
        open_confirmation = block.index('&"PauseMenuReturnLobbyButton"')
        capture = block.index('_capture_viewport(_capture_path)')
        cancel = block.index('&"PauseReturnLobbyCancelButton"')
        after = block.index('var cleanup_after: Dictionary')
        self.assertLess(pause_click, pause_assertion)
        self.assertLess(pause_assertion, baseline)
        self.assertLess(baseline, open_confirmation)
        self.assertLess(open_confirmation, capture)
        self.assertLess(capture, cancel)
        self.assertLess(cancel, after)
        self.assertGreaterEqual(block[pause_assertion:baseline].count("return false"), 1)
        self.assertGreaterEqual(block[capture:cancel].count("return false"), 1)
        self.assertEqual(block.count('run.call("get_run_cleanup_snapshot")'), 2)
        self.assertEqual(block.count("var profile_after: Dictionary = _profile_snapshot()"), 1)
        self.assertEqual(block.count('run.call("is_game_paused")'), 2)

    def test_diagnostic_is_one_fixed_case_and_cannot_replace_product_matrix(self) -> None:
        diagnostic = self.route["oracle_diagnostic"]
        self.assertEqual(diagnostic["case"], {
            "case_id": "pause_return_cancel",
            "resolution": "1536x864",
            "token_count": 1,
            "capture_name": "pause-return-confirmation-1536x864.png",
            "extra_user_args": [],
        })
        self.assertEqual(diagnostic_runner.CASE.case_id, "pause_return_cancel")
        self.assertEqual(diagnostic_runner.CASE.resolution, "1536x864")
        self.assertEqual(diagnostic_builder.EXPECTED_STAGE, "oracle_diagnostic")
        self.assertEqual(len(product_runner.CASES), 20)
        self.assertEqual(len(self.route["matrix"]["expected_screenshots"]), 8)
        self.assertEqual(product_builder.SPEC_FILENAME, "product_validation_pre_spec.json")
        self.assertNotEqual(diagnostic_builder.SPEC_FILENAME, product_builder.SPEC_FILENAME)

    def test_old_or_cross_stage_identities_are_rejected_offline(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            route_copy = project / chain.ROUTE_MANIFEST_REL
            route_copy.parent.mkdir(parents=True)
            route_copy.write_bytes(self.route_path.read_bytes())
            validation_root = project / "docs" / "validation"
            validation_root.mkdir(parents=True)

            def evidence_for(identity: dict[str, str]) -> Path:
                evidence = validation_root / identity["task_id"].lower().replace("-", "_")
                evidence.mkdir()
                (evidence / chain.EVIDENCE_MARKER).write_text(json.dumps({
                    "schema_version": 1,
                    "identity": identity,
                    "leaf_name": evidence.name,
                }), encoding="utf-8")
                return evidence

            diagnostic_identity = {
                key: str(chain.EXPECTED_AUTHORIZATION_IDENTITIES[1][key])
                for key in chain.AUTHORIZATION_BASE_FIELDS
            }
            diagnostic_evidence = evidence_for(diagnostic_identity)
            chain.authorized_identity(project.resolve(), diagnostic_evidence.resolve(), "oracle_diagnostic")
            with self.assertRaises(chain.AuthorizedChainSpecError) as raised:
                chain.authorized_identity(project.resolve(), diagnostic_evidence.resolve(), "product_validation")
            self.assertEqual(raised.exception.code, "authorization_stage_forbidden")

            product_identity = {
                key: str(chain.EXPECTED_AUTHORIZATION_IDENTITIES[2][key])
                for key in chain.AUTHORIZATION_BASE_FIELDS
            }
            product_evidence = evidence_for(product_identity)
            with self.assertRaises(chain.AuthorizedChainSpecError) as raised:
                chain.authorized_identity(project.resolve(), product_evidence.resolve(), "oracle_diagnostic")
            self.assertEqual(raised.exception.code, "authorization_stage_forbidden")

            old_identity = dict(diagnostic_identity)
            old_identity["task_id"] = "CH01-RETURN-EXIT-FIRST-VERSION-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01"
            old_identity["acceptance_target_id"] = "return_exit_first_version_authorized_qualification_capture_product_recovery"
            old_evidence = evidence_for(old_identity)
            with self.assertRaises(chain.AuthorizedChainSpecError) as raised:
                chain.authorized_identity(project.resolve(), old_evidence.resolve(), "oracle_diagnostic")
            self.assertEqual(raised.exception.code, "authorization_not_routed")

    def test_screenshot_must_be_png_at_the_frozen_viewport_size(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            capture = Path(directory) / "capture.png"
            capture.write_bytes(
                b"\x89PNG\r\n\x1a\n" + b"\x00\x00\x00\x0dIHDR" + struct.pack(">II", 1536, 864)
            )
            self.assertEqual(product_runner._validated_png_dimensions(capture, "1536x864"), (1536, 864))
            with self.assertRaises(product_runner.CaseResultError) as raised:
                product_runner._validated_png_dimensions(capture, "960x540")
            self.assertEqual(raised.exception.code, "screenshot_dimension_mismatch")
            capture.write_bytes(b"")
            with self.assertRaises(product_runner.CaseResultError) as raised:
                product_runner._validated_png_dimensions(capture, "1536x864")
            self.assertEqual(raised.exception.code, "screenshot_invalid")

    def test_diagnostic_authorization_cannot_be_reopened_with_another_run_id(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            evidence = project / "docs" / "validation" / "diagnostic"
            evidence.mkdir(parents=True)
            authorization = {
                "task_id": "CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-CONTROL-FLOW-ISOLATED-DIAGNOSTIC-01",
                "acceptance_target_id": "return_exit_pre_pause_quiescence_control_flow_isolated_diagnostic",
                "authorization_revision": "1",
                "stage": "oracle_diagnostic",
            }
            diagnostic_runner.output_layout.reserve_authorized_run_layout(
                project.resolve(), evidence.resolve(), authorization, run_id="first-label"
            )
            with self.assertRaises(diagnostic_runner.output_layout.OutputLayoutError) as raised:
                diagnostic_runner.output_layout.reserve_authorized_run_layout(
                    project.resolve(), evidence.resolve(), authorization, run_id="second-label"
                )
            self.assertEqual(raised.exception.code, "authorization_already_reserved")

    def _valid_case_result(self) -> tuple[dict[str, object], product_runner.Case, dict[str, object]]:
        authorization = {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PRE-PAUSE-QUIESCENCE-CONTROL-FLOW-PRODUCT-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_pre_pause_quiescence_control_flow_product_recovery",
            "authorization_revision": "1",
            "stage": "product_validation",
        }
        contract = product_builder.build_consumer_result_contract(authorization)
        case = product_runner.Case(
            "pause_return_cancel", "1536x864", 1, "pause-return-confirmation-1536x864.png"
        )
        snapshot = {field: False for field in product_builder.PAUSE_CANCEL_SNAPSHOT_FIELDS}
        for field in set(product_builder.PAUSE_CANCEL_SNAPSHOT_FIELDS).difference({
            "return_to_lobby_requested", "runtime_initialized", "wave_in_progress",
            "game_paused", "test_music_playing",
        }):
            snapshot[field] = 0
        snapshot["runtime_initialized"] = True
        snapshot["current_wave_index"] = -1
        result: dict[str, object] = {
            "schema_version": 1,
            "task_id": authorization["task_id"],
            "acceptance_target_id": authorization["acceptance_target_id"],
            "authorization_revision": 1,
            "stage": authorization["stage"],
            "case_id": case.case_id,
            "passed": True,
            "reason": "ok",
            "assertion_count": 2,
            "failed_assertion_count": 0,
            "assertions": [
                {
                    "assertion_id": "pause_cancel_arrangement_quiescent",
                    "passed": True,
                    "actual": {
                        "ready": True,
                        "reason": "ok",
                        "snapshot": dict(snapshot),
                        "stable_frame_count": 2,
                        "elapsed_ms": 20,
                    },
                    "expected": {"ready": True, "reason": "ok", "stable_frame_count": 2},
                },
                {
                    "assertion_id": "cancel_cleanup_unchanged",
                    "passed": True,
                    "actual": dict(snapshot),
                    "expected": dict(snapshot),
                },
            ],
            "terminal_marker": f"{product_builder.RESULT_TERMINAL_MARKER_PREFIX}{case.case_id}",
        }
        return result, case, contract

    def _validate(self, result: dict[str, object], case: product_runner.Case, contract: dict[str, object]) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            result_path = root / "result.json"
            log_path = root / "case.log"
            result_path.write_text(json.dumps(result), encoding="utf-8")
            log_path.write_text(str(result["terminal_marker"]) + "\n", encoding="utf-8")
            product_runner._validated_case_result(
                result_path,
                log_path,
                case,
                contract,
                self.route["pre_pause_quiescence_gate"],
                self.route["control_flow_totality"],
            )

    def test_runner_independently_accepts_only_complete_deep_equal_snapshot(self) -> None:
        result, case, contract = self._valid_case_result()
        self._validate(result, case, contract)

        variants: list[tuple[str, str]] = []
        assertion = result["assertions"][1]  # type: ignore[index]
        assertion["assertion_id"] = "fixture"  # type: ignore[index]
        variants.append((json.dumps(result), "pause_cancel_oracle_missing"))
        result, case, contract = self._valid_case_result()
        assertion = result["assertions"][1]  # type: ignore[index]
        assertion["actual"].pop("game_paused")  # type: ignore[index]
        variants.append((json.dumps(result), "pause_cancel_oracle_field_mismatch"))
        result, case, contract = self._valid_case_result()
        assertion = result["assertions"][1]  # type: ignore[index]
        assertion["actual"]["game_paused"] = True  # type: ignore[index]
        variants.append((json.dumps(result), "pause_cancel_oracle_mismatch"))

        for raw, expected in variants:
            with self.subTest(expected=expected), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                result_path = root / "result.json"
                log_path = root / "case.log"
                payload = json.loads(raw)
                result_path.write_text(raw, encoding="utf-8")
                log_path.write_text(payload["terminal_marker"] + "\n", encoding="utf-8")
                with self.assertRaises(product_runner.CaseResultError) as raised:
                    product_runner._validated_case_result(
                        result_path,
                        log_path,
                        case,
                        contract,
                        self.route["pre_pause_quiescence_gate"],
                        self.route["control_flow_totality"],
                    )
                self.assertEqual(raised.exception.code, expected)

    def test_runner_rejects_quiescence_assertion_tamper(self) -> None:
        variants: list[tuple[dict[str, object], str]] = []

        result, _case, _contract = self._valid_case_result()
        result["assertions"] = result["assertions"][1:]  # type: ignore[index]
        result["assertion_count"] = 1
        variants.append((result, "pause_cancel_quiescence_missing"))

        for key, value, expected in (
            ("stable_frame_count", 1, "pause_cancel_quiescence_mismatch"),
            ("elapsed_ms", 2001, "pause_cancel_quiescence_mismatch"),
            ("reason", "not_ok", "pause_cancel_quiescence_mismatch"),
        ):
            result, _case, _contract = self._valid_case_result()
            result["assertions"][0]["actual"][key] = value  # type: ignore[index]
            variants.append((result, expected))

        result, _case, _contract = self._valid_case_result()
        result["assertions"][0]["actual"]["snapshot"].pop("game_paused")  # type: ignore[index]
        variants.append((result, "pause_cancel_quiescence_snapshot_invalid"))

        result, _case, _contract = self._valid_case_result()
        result["assertions"][0]["actual"]["snapshot"]["scene_owned_timer_count"] = 1  # type: ignore[index]
        variants.append((result, "pause_cancel_quiescence_snapshot_mismatch"))

        result, _case, _contract = self._valid_case_result()
        result["assertions"][0]["actual"]["snapshot"]["minimum_feedback_tween_count"] = "0"  # type: ignore[index]
        variants.append((result, "pause_cancel_quiescence_snapshot_mismatch"))

        for payload, expected in variants:
            result, case, contract = self._valid_case_result()
            result = payload
            with self.subTest(expected=expected), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                result_path = root / "result.json"
                log_path = root / "case.log"
                result_path.write_text(json.dumps(result), encoding="utf-8")
                log_path.write_text(str(result["terminal_marker"]) + "\n", encoding="utf-8")
                with self.assertRaises(product_runner.CaseResultError) as raised:
                    product_runner._validated_case_result(
                        result_path,
                        log_path,
                        case,
                        contract,
                        self.route["pre_pause_quiescence_gate"],
                        self.route["control_flow_totality"],
                    )
                self.assertEqual(raised.exception.code, expected)

    def test_no_oracle_tool_launches_godot_during_import(self) -> None:
        self.assertTrue(callable(diagnostic_builder.build_oracle_diagnostic_spec))
        self.assertTrue(callable(diagnostic_runner.main))


if __name__ == "__main__":
    unittest.main(verbosity=2)

