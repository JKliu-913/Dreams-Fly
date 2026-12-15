#!/usr/bin/env python3
"""Offline regressions for the R60 Return/Exit control-flow-totality hardening."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
VALIDATION_DIR = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
sys.path.insert(0, str(VALIDATION_DIR))
import authorized_chain_spec_builder as chain  # noqa: E402
import oracle_diagnostic_spec_builder as oracle_builder  # noqa: E402
import product_matrix_spec_builder as product_builder  # noqa: E402
import run_product_matrix as product_runner  # noqa: E402


CONSUMER_PATH = VALIDATION_DIR / "return_exit_case_consumer.gd"
R60_ROUTE_PATH = VALIDATION_DIR / "control_flow_totality_recovery_route.json"
R59_ROUTE_PATH = VALIDATION_DIR / "pre_pause_quiescence_recovery_route.json"
R59_ROUTE_SHA256 = "4eb976143443d872bda56a8a2bd477e6decac8cf33c5798a9861bc273ad6af1d"


def function_block(source: str, function_name: str) -> str:
    marker = f"func {function_name}("
    start = source.index(marker)
    following = source.find("\nfunc ", start + len(marker))
    return source[start:] if following < 0 else source[start:following]


class ControlFlowTotalityHardeningTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.consumer = CONSUMER_PATH.read_text(encoding="utf-8")
        cls.route = json.loads(R60_ROUTE_PATH.read_text(encoding="utf-8"))

    def test_explicit_fallback_is_after_preserved_loop_without_break(self) -> None:
        block = function_block(
            self.consumer, "_wait_for_pause_cancel_arrangement_quiescence"
        )
        loop = block.index("while true:")
        frame = block.index("await process_frame", loop)
        success = block.index('true, &"ok", snapshot', frame)
        fallback = block.index('&"quiescence_control_flow_fallback"', success)
        self.assertLess(loop, frame)
        self.assertLess(frame, success)
        self.assertLess(success, fallback)
        self.assertNotIn("break", block)
        self.assertEqual(block.count("await process_frame"), 1)
        fallback_call = (
            '\treturn _pause_cancel_quiescence_result(\n'
            '\t\tfalse,\n'
            '\t\t&"quiescence_control_flow_fallback",\n'
            '\t\tentrance_snapshot,\n'
            '\t\tstable_frame_count,\n'
            '\t\tTime.get_ticks_msec() - started_ms\n'
            '\t)\n'
        )
        self.assertTrue(block.endswith(fallback_call + "\n"))
        self.assertEqual(block.count(fallback_call), 1)

    def test_fallback_payload_is_fail_closed_and_uses_entry_facts(self) -> None:
        block = function_block(
            self.consumer, "_wait_for_pause_cancel_arrangement_quiescence"
        )
        fallback = block[block.index('&"quiescence_control_flow_fallback"') - 80:]
        self.assertIn("false", fallback)
        self.assertIn("entrance_snapshot", fallback)
        self.assertIn("stable_frame_count", fallback)
        self.assertIn("Time.get_ticks_msec() - started_ms", fallback)

    def test_r60_route_hash_three_identities_and_history_are_frozen(self) -> None:
        self.assertEqual(
            hashlib.sha256(R60_ROUTE_PATH.read_bytes()).hexdigest(),
            chain.ROUTE_MANIFEST_SHA256,
        )
        self.assertEqual(
            hashlib.sha256(R59_ROUTE_PATH.read_bytes()).hexdigest(), R59_ROUTE_SHA256
        )
        self.assertEqual(
            self.route["route_id"],
            "return_exit_harness_control_flow_totality_recovery_v1",
        )
        self.assertEqual(
            self.route["authorization_identities"],
            list(chain.EXPECTED_AUTHORIZATION_IDENTITIES),
        )
        self.assertEqual(len(self.route["authorization_identities"]), 3)
        predecessor = self.route["predecessor"]
        self.assertEqual(predecessor["original_nonconvergent_attempt_count"], 2)
        self.assertEqual(predecessor["r59_qualification_stop_count"], 1)
        self.assertTrue(predecessor["r59_identity_rerun_prohibited"])
        self.assertEqual(
            predecessor["r59_unrun_product_identity_disposition"],
            "superseded_not_failed_not_consumed",
        )

    def test_route_preserves_twenty_cases_eight_screenshots_and_nineteen_fields(self) -> None:
        self.assertEqual(len(self.route["matrix"]["cases"]), 20)
        self.assertEqual(len(self.route["matrix"]["expected_screenshots"]), 8)
        self.assertEqual(len(self.route["pause_cancel_oracle"]["snapshot_fields"]), 19)
        self.assertEqual(
            self.route["historical_route"],
            "validation/ch01_return_exit_explicit_token_consumer_recovery/pre_pause_quiescence_recovery_route.json",
        )

    def test_builders_validate_and_bind_the_totality_contract(self) -> None:
        route_path, route, authorization = product_builder._validated_route_manifest(
            ROOT.resolve()
        )
        self.assertEqual(route_path, R60_ROUTE_PATH.resolve())
        self.assertEqual(route["control_flow_totality"], self.route["control_flow_totality"])
        self.assertEqual(
            authorization["acceptance_target_id"],
            "return_exit_first_version_pre_pause_quiescence_control_flow_product_recovery",
        )
        self.assertEqual(
            route["control_flow_totality"]["fallback_reason"],
            "quiescence_control_flow_fallback",
        )
        self.assertFalse(route["control_flow_totality"]["failure_allows_pause_click"])
        self.assertFalse(route["control_flow_totality"]["failure_allows_later_stage"])
        diagnostic_builder = Path(oracle_builder.__file__).read_text(encoding="utf-8")
        self.assertEqual(
            diagnostic_builder.count(
            '"control_flow_totality": dict(route["control_flow_totality"]),',
            ),
            1,
        )

    def test_r59_identity_is_rejected_by_r60_route(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            route_copy = project / chain.ROUTE_MANIFEST_REL
            route_copy.parent.mkdir(parents=True)
            route_copy.write_bytes(R60_ROUTE_PATH.read_bytes())
            identity = {
                "task_id": "CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-ISOLATED-DIAGNOSTIC-01",
                "acceptance_target_id": "return_exit_pre_pause_quiescence_oracle_isolated_diagnostic",
                "authorization_revision": "1",
            }
            evidence = (
                project
                / "docs"
                / "validation"
                / identity["task_id"].lower().replace("-", "_")
            )
            evidence.mkdir(parents=True)
            (evidence / chain.EVIDENCE_MARKER).write_text(
                json.dumps(
                    {
                        "schema_version": 1,
                        "identity": identity,
                        "leaf_name": evidence.name,
                    }
                ),
                encoding="utf-8",
            )
            with self.assertRaises(chain.AuthorizedChainSpecError) as raised:
                chain.authorized_identity(
                    project.resolve(), evidence.resolve(), "harness_qualification"
                )
            self.assertEqual(raised.exception.code, "authorization_not_routed")

    def test_runtime_fallback_is_classified_as_harness_defect_before_generic_failure(self) -> None:
        authorization = {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PRE-PAUSE-QUIESCENCE-CONTROL-FLOW-PRODUCT-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_pre_pause_quiescence_control_flow_product_recovery",
            "authorization_revision": "1",
            "stage": "product_validation",
        }
        contract = product_builder.build_consumer_result_contract(authorization)
        case = product_runner.Case("pause_return_cancel", "1536x864", 1)
        terminal_marker = (
            f"{product_builder.RESULT_TERMINAL_MARKER_PREFIX}{case.case_id}"
        )
        result = {
            "schema_version": 1,
            **authorization,
            "authorization_revision": 1,
            "case_id": case.case_id,
            "passed": False,
            "reason": "failed_assertions",
            "assertion_count": 1,
            "failed_assertion_count": 1,
            "assertions": [
                {
                    "assertion_id": "pause_cancel_arrangement_quiescent",
                    "passed": False,
                    "actual": {
                        "ready": False,
                        "reason": "quiescence_control_flow_fallback",
                        "snapshot": {},
                        "stable_frame_count": 0,
                        "elapsed_ms": 0,
                    },
                    "expected": {"ready": True, "reason": "ok", "stable_frame_count": 2},
                }
            ],
            "terminal_marker": terminal_marker,
        }
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            result_path = root / "result.json"
            log_path = root / "case.log"
            result_path.write_text(json.dumps(result), encoding="utf-8")
            log_path.write_text(terminal_marker + "\n", encoding="utf-8")
            with self.assertRaises(product_runner.CaseResultError) as raised:
                product_runner._validated_case_result(
                    result_path,
                    log_path,
                    case,
                    contract,
                    self.route["pre_pause_quiescence_gate"],
                    self.route["control_flow_totality"],
                )
            self.assertEqual(
                raised.exception.code,
                "harness_defect_quiescence_control_flow_fallback",
            )


if __name__ == "__main__":
    unittest.main(verbosity=2)

