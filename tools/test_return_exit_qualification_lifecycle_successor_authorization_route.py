#!/usr/bin/env python3
"""Offline regressions for the R65 qualification lifecycle successor route v2."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock


ROOT = Path(__file__).resolve().parents[1]
VALIDATION_DIR = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
TOOLS_DIR = ROOT / "tools" / "godot_validation"
sys.path.insert(0, str(TOOLS_DIR))
sys.path.insert(0, str(VALIDATION_DIR))
import blocking_modal_priority_spec_builder as focused  # noqa: E402
import output_layout  # noqa: E402
import qualify_harness  # noqa: E402
import qualification_lifecycle_successor_authorized_chain_spec_builder as chain  # noqa: E402
import spec_builder  # noqa: E402


BASELINE = "4661f861f5ba26025278285cc5d0e260d09a9905"
ROUTE_PATH = ROOT / chain.ROUTE_MANIFEST_REL
R64_ROUTE = VALIDATION_DIR / "qualification_tool_list_compatibility_route.json"
R63_ROUTE = VALIDATION_DIR / "blocking_modal_priority_recovery_route.json"
CONTRACT_EVIDENCE = ROOT / "项目通用资料/正式文档/releases/CH01-R65-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-RECOVERY-01-assets/return-exit-qualification-lifecycle-successor-recovery-evidence.json"
PREDECESSOR_TASK = ROOT / "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-01/task.json"
FROZEN_PATHS = (
    "project.godot",
    "ch01_demo_scene.gd",
    "ch01_demo_scene.tscn",
    "lobby_test_scene.gd",
    "lobby_test_scene.tscn",
    "hero_card_demo_controller.gd",
    "hero_card_hud_input_controller.gd",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/qualification_tool_list_compatibility_route.json",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/blocking_modal_priority_recovery_route.json",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/blocking_modal_priority_minimum_loader.gd",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/blocking_modal_priority_consumer.gd",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/run_blocking_modal_validation.py",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/case_manifest.json",
)


def baseline_bytes(relative: str) -> bytes:
    return subprocess.run(
        ["git", "show", f"{BASELINE}:{relative}"],
        cwd=ROOT,
        shell=False,
        check=True,
        capture_output=True,
    ).stdout


class QualificationLifecycleSuccessorAuthorizationRouteTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.route = json.loads(ROUTE_PATH.read_text(encoding="utf-8"))
        cls.r63 = json.loads(R63_ROUTE.read_text(encoding="utf-8"))

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.project_root = Path(self.temp.name).resolve()
        for source in (ROUTE_PATH, R64_ROUTE, R63_ROUTE, CONTRACT_EVIDENCE, PREDECESSOR_TASK):
            relative = source.relative_to(ROOT)
            destination = self.project_root / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, destination)

    def tearDown(self) -> None:
        self.temp.cleanup()

    def evidence_root_for(self, identity: dict[str, object]) -> Path:
        root = (
            self.project_root
            / "docs"
            / "validation"
            / str(identity["task_id"]).lower().replace("-", "_")
        )
        root.mkdir(parents=True)
        marker = {
            "schema_version": 1,
            "identity": {
                field: identity[field] for field in chain.AUTHORIZATION_BASE_FIELDS
            },
            "leaf_name": root.name,
        }
        (root / chain.EVIDENCE_MARKER).write_text(
            json.dumps(marker, sort_keys=True), encoding="utf-8"
        )
        return root

    def test_route_is_hash_locked_and_has_exactly_two_successor_identities(self) -> None:
        self.assertEqual(
            hashlib.sha256(ROUTE_PATH.read_bytes()).hexdigest(), chain.ROUTE_MANIFEST_SHA256
        )
        self.assertEqual(
            self.route["authorization_identities"],
            list(chain.EXPECTED_AUTHORIZATION_IDENTITIES),
        )
        self.assertEqual(self.route["run_budgets"], chain.EXPECTED_RUN_BUDGETS)
        self.assertNotIn("product_validation", {
            stage
            for identity in self.route["authorization_identities"]
            for stage in identity["allowed_stages"]
        })

    def test_route_binds_both_frozen_routes_and_exact_r63_seven_case_contract(self) -> None:
        _path, loaded = chain.load_route(ROOT)
        self.assertEqual(loaded, self.route)
        bindings = self.route["historical_routes"]
        self.assertEqual(bindings["qualification_route_v1"]["sha256"], chain.R64_ROUTE_SHA256)
        self.assertEqual(bindings["blocking_modal_route_v1"]["sha256"], chain.R63_ROUTE_SHA256)
        self.assertEqual(
            self.route["blocking_modal_validation"], self.r63["blocking_modal_validation"]
        )
        self.assertEqual(
            self.route["consumer_result_contract"], self.r63["consumer_result_contract"]
        )
        self.assertEqual(len(self.route["blocking_modal_validation"]["cases"]), 7)
        self.assertEqual(len(self.route["blocking_modal_validation"]["expected_screenshots"]), 6)

    def test_shared_tool_resolver_is_the_only_execution_tool_source(self) -> None:
        resolved = qualify_harness.resolve_qualification_execution_tools(self.route)
        self.assertEqual(resolved, tuple(self.route["shared_qualification"]["execution_tools"]))
        self.assertEqual(len(resolved), len(set(resolved)))
        source = (VALIDATION_DIR / "qualification_lifecycle_successor_authorized_chain_spec_builder.py").read_text(encoding="utf-8")
        self.assertIn("resolve_qualification_execution_tools(route)", source)
        self.assertNotIn('_shared_paths(route, "execution_tools")', source)

    def test_both_identities_are_routed_but_old_revision_and_wrong_stages_are_rejected(self) -> None:
        qualification = chain.EXPECTED_AUTHORIZATION_IDENTITIES[0]
        qualification_root = self.evidence_root_for(qualification)
        _root, _route_path, _route, authorization, kind = chain.authorized_identity(
            self.project_root, qualification_root, "harness_qualification"
        )
        self.assertEqual(kind, chain.QUALIFICATION_SUCCESSOR_KIND)
        self.assertEqual(authorization["authorization_revision"], "2")
        with self.assertRaises(chain.QualificationLifecycleSuccessorRouteError) as forbidden:
            chain.authorized_identity(
                self.project_root, qualification_root, "blocking_modal_validation"
            )
        self.assertEqual(forbidden.exception.code, "authorization_stage_forbidden")

        focused_identity = chain.EXPECTED_AUTHORIZATION_IDENTITIES[1]
        focused_root = self.evidence_root_for(focused_identity)
        _root, _route_path, _route, authorization, kind = chain.authorized_identity(
            self.project_root, focused_root, "blocking_modal_validation"
        )
        self.assertEqual(kind, chain.FOCUSED_VALIDATION_KIND)
        self.assertEqual(authorization["stage"], "blocking_modal_validation")

        marker = qualification_root / chain.EVIDENCE_MARKER
        value = json.loads(marker.read_text(encoding="utf-8"))
        value["identity"]["authorization_revision"] = "1"
        marker.write_text(json.dumps(value), encoding="utf-8")
        with self.assertRaises(chain.QualificationLifecycleSuccessorRouteError) as old:
            chain.authorized_identity(
                self.project_root, qualification_root, "harness_qualification"
            )
        self.assertEqual(old.exception.code, "authorization_not_routed")

    def test_cold_spec_derivation_for_each_identity_is_offline(self) -> None:
        for identity in chain.EXPECTED_AUTHORIZATION_IDENTITIES:
            evidence_root = self.evidence_root_for(identity)
            executable = self.project_root / "godot"
            executable.write_bytes(b"never executed")
            built = spec_builder.BuiltSpec(
                project_root=self.project_root,
                spec_path=evidence_root / chain.COLD_SPEC_FILENAME,
                payload={"sentinel": True},
                encoded_json=b"{}\n",
                engine_identity_lock={},
            )
            with mock.patch.object(chain, "_tracked_paths", return_value=("project.godot",)), mock.patch.object(
                chain.spec_builder, "build_cold_import_spec", return_value=built
            ) as build, mock.patch("subprocess.run") as process:
                result = chain.build_cold_import(
                    project_root_value=self.project_root,
                    evidence_root_value=evidence_root,
                    godot_executable=executable,
                    candidate_head="candidate",
                )
            self.assertIs(result, built)
            process.assert_not_called()
            fields = build.call_args.kwargs["fields"]
            self.assertEqual(fields["authorization"]["stage"], "environment_readiness")
            self.assertEqual(fields["authorization"]["task_id"], identity["task_id"])

    def test_qualification_spec_binds_exact_route_identity_and_tools(self) -> None:
        for identity in chain.EXPECTED_AUTHORIZATION_IDENTITIES:
            evidence_root = self.evidence_root_for(identity)
            cold_spec = evidence_root / chain.COLD_SPEC_FILENAME
            cold_result = evidence_root / "cold_import_result.json"
            cold_spec.write_text("{}", encoding="utf-8")
            cold_result.write_text(
                json.dumps({"qualified": True, "project_process_count": 1}),
                encoding="utf-8",
            )
            base = {field: identity[field] for field in chain.AUTHORIZATION_BASE_FIELDS}
            normalized = {
                "authorization": {**base, "stage": "environment_readiness"},
                "project_root": str(self.project_root),
                "project_baseline": "candidate",
                "godot_executable": str(self.project_root / "godot"),
            }
            tools = {path: "a" * 64 for path in qualify_harness.resolve_qualification_execution_tools(self.route)}
            with mock.patch.object(chain.capture_cold_import, "read_and_normalize_spec", return_value=(normalized, b"{}")), mock.patch.object(
                chain.capture_cold_import, "verify_result", return_value=({"verified": True}, 0)
            ), mock.patch.object(chain, "execution_tool_hashes", return_value=tools):
                payload = chain.build_qualification(
                    project_root_value=self.project_root,
                    evidence_root_value=evidence_root,
                    cold_spec_value=cold_spec,
                    cold_result_value=cold_result,
                    canonical_baseline="canonical",
                    candidate_head="candidate",
                )
            self.assertEqual(payload["authorization"]["stage"], "harness_qualification")
            self.assertEqual(payload["authorization_route"]["route_id"], chain.EXPECTED_ROUTE_ID)
            self.assertEqual(payload["execution_tool_hashes"], tools)

    def test_focused_spec_builder_selects_the_successor_route_without_changing_runner(self) -> None:
        identity = chain.EXPECTED_AUTHORIZATION_IDENTITIES[1]
        evidence_root = self.evidence_root_for(identity)
        _root, route_path, route, authorization, kind, successor = focused._authorized_root(
            self.project_root, evidence_root
        )
        self.assertTrue(successor)
        self.assertEqual(kind, chain.FOCUSED_VALIDATION_KIND)
        self.assertEqual(route_path, self.project_root / chain.ROUTE_MANIFEST_REL)
        contract = focused.build_consumer_result_contract(authorization, route)
        self.assertEqual(contract["authorization"]["stage"], "blocking_modal_validation")
        self.assertEqual(
            contract["terminal_marker_prefix"],
            self.r63["consumer_result_contract"]["terminal_marker_prefix"],
        )
        runner = (VALIDATION_DIR / "run_blocking_modal_validation.py").read_bytes()
        self.assertEqual(runner, baseline_bytes(runner_path := "validation/ch01_return_exit_explicit_token_consumer_recovery/run_blocking_modal_validation.py"), runner_path)

    def test_route_drift_symlink_and_path_escape_fail_closed(self) -> None:
        route_copy = self.project_root / chain.ROUTE_MANIFEST_REL
        route_copy.write_text(route_copy.read_text(encoding="utf-8") + "\n", encoding="utf-8")
        with self.assertRaises(chain.QualificationLifecycleSuccessorRouteError) as drift:
            chain.load_route(self.project_root)
        self.assertEqual(drift.exception.code, "route_manifest_hash_mismatch")

        shutil.copyfile(ROUTE_PATH, route_copy)
        identity = chain.EXPECTED_AUTHORIZATION_IDENTITIES[0]
        real_root = self.evidence_root_for(identity)
        link = self.project_root / "docs" / "validation" / "linked_evidence"
        link.symlink_to(real_root, target_is_directory=True)
        with self.assertRaises(chain.QualificationLifecycleSuccessorRouteError):
            chain.authorized_identity(self.project_root, link, "harness_qualification")
        outside = Path(self.temp.name).parent / "outside-evidence"
        with self.assertRaises(chain.QualificationLifecycleSuccessorRouteError):
            chain.authorized_identity(self.project_root, outside, "harness_qualification")

    def test_qualification_tool_hash_drift_is_rejected_before_focused_spec_derivation(self) -> None:
        identity = chain.EXPECTED_AUTHORIZATION_IDENTITIES[1]
        authorization = {
            **{field: str(identity[field]) for field in chain.AUTHORIZATION_BASE_FIELDS},
            "stage": "blocking_modal_validation",
        }
        environment_path = self.project_root / "environment_result.json"
        qualification_path = self.project_root / "qualification_result.json"
        bound_files = {"bound.file": "a" * 64}
        environment_path.write_text(
            json.dumps(
                {
                    "qualified": True,
                    "failure_codes": [],
                    "product_hashes_unchanged": True,
                    "project_process_count": 1,
                    "authorization": {
                        **{field: authorization[field] for field in focused.BASE_FIELDS},
                        "stage": "environment_readiness",
                    },
                    "tracked_products_before": bound_files,
                    "tracked_products_after": bound_files,
                }
            ),
            encoding="utf-8",
        )
        qualification_authorization = {
            **{field: authorization[field] for field in focused.BASE_FIELDS},
            "stage": "harness_qualification",
        }
        qualification_path.write_text(
            json.dumps(
                {
                    "qualified": True,
                    "failures": [],
                    "return_code": 0,
                    "terminal_marker_count": 1,
                    "project_load_process_count": 1,
                    "authorization": qualification_authorization,
                    "authorization_key": focused.product._authorization_key(
                        qualification_authorization
                    ),
                    "godot_project_process_count": 1,
                    "stage_terminal_state": "completed",
                    "failure_classification": "none",
                    "environment_result_sha256": focused.product._sha256(environment_path),
                    "execution_tool_hashes": {"tool.py": "b" * 64},
                }
            ),
            encoding="utf-8",
        )
        with mock.patch.object(
            focused.successor_chain,
            "execution_tool_hashes",
            return_value={"tool.py": "c" * 64},
        ):
            with self.assertRaises(focused.BlockingModalSpecError) as drift:
                focused._read_prerequisites(
                    project_root=self.project_root,
                    route=self.route,
                    authorization=authorization,
                    environment_path=environment_path,
                    qualification_path=qualification_path,
                    bound_files=bound_files,
                    required_harness_sources=("consumer.gd",),
                    successor=True,
                )
        self.assertEqual(drift.exception.code, "qualification_not_ready")

    def test_duplicate_stage_occupancy_is_rejected_independent_of_run_id(self) -> None:
        identity = chain.EXPECTED_AUTHORIZATION_IDENTITIES[0]
        evidence_root = self.evidence_root_for(identity)
        authorization = {
            **{field: str(identity[field]) for field in chain.AUTHORIZATION_BASE_FIELDS},
            "stage": "harness_qualification",
        }
        first = output_layout.reserve_authorized_run_layout(
            self.project_root, evidence_root, authorization, run_id="first"
        )
        self.assertIsNotNone(first.stage_record_path)
        self.assertTrue(first.stage_record_path.exists())
        with self.assertRaises(output_layout.OutputLayoutError) as duplicate:
            output_layout.reserve_authorized_run_layout(
                self.project_root, evidence_root, authorization, run_id="second"
            )
        self.assertEqual(duplicate.exception.code, "authorization_already_reserved")

    def test_old_routes_product_loaders_consumers_cases_and_runner_are_byte_identical(self) -> None:
        for relative in FROZEN_PATHS:
            self.assertEqual((ROOT / relative).read_bytes(), baseline_bytes(relative), relative)


if __name__ == "__main__":
    unittest.main(verbosity=2)

