#!/usr/bin/env python3
"""Offline regressions for the R64 qualification authorization route completion."""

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
import qualification_tool_list_compatibility_authorized_chain_spec_builder as chain  # noqa: E402
import qualify_harness  # noqa: E402
import spec_builder  # noqa: E402


BASELINE = "e26d7f963429d06322c474293bf4b9e7c84f40a6"
ROUTE_PATH = VALIDATION_DIR / "qualification_tool_list_compatibility_route.json"
HISTORICAL_ROUTE = VALIDATION_DIR / "blocking_modal_priority_recovery_route.json"
PRODUCT_PATHS = (
    "project.godot",
    "ch01_demo_scene.gd",
    "ch01_demo_scene.tscn",
    "lobby_test_scene.gd",
    "lobby_test_scene.tscn",
    "hero_card_demo_controller.gd",
    "hero_card_hud_input_controller.gd",
)


def baseline_bytes(relative: str) -> bytes:
    return subprocess.run(
        ["git", "show", f"{BASELINE}:{relative}"],
        cwd=ROOT,
        shell=False,
        check=True,
        capture_output=True,
    ).stdout


class QualificationAuthorizationRouteCompletionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.route = json.loads(ROUTE_PATH.read_text(encoding="utf-8"))

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.project_root = Path(self.temp.name).resolve()
        validation = self.project_root / chain.ROUTE_MANIFEST_REL
        validation.parent.mkdir(parents=True)
        shutil.copyfile(ROUTE_PATH, validation)
        historical = self.project_root / self.route["historical_route"]["path"]
        historical.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(HISTORICAL_ROUTE, historical)
        self.evidence_root = (
            self.project_root
            / "docs"
            / "validation"
            / chain.EXPECTED_IDENTITY["task_id"].lower().replace("-", "_")
        )
        self.evidence_root.mkdir(parents=True)
        marker = {
            "schema_version": 1,
            "identity": {
                field: chain.EXPECTED_IDENTITY[field]
                for field in chain.AUTHORIZATION_BASE_FIELDS
            },
            "leaf_name": self.evidence_root.name,
        }
        (self.evidence_root / chain.EVIDENCE_MARKER).write_text(
            json.dumps(marker, sort_keys=True), encoding="utf-8"
        )

    def tearDown(self) -> None:
        self.temp.cleanup()

    def test_route_is_hash_locked_and_authorizes_only_the_two_qualification_stages(self) -> None:
        self.assertEqual(
            hashlib.sha256(ROUTE_PATH.read_bytes()).hexdigest(), chain.ROUTE_MANIFEST_SHA256
        )
        self.assertEqual(self.route["authorization_identities"], [chain.EXPECTED_IDENTITY])
        self.assertEqual(
            self.route["authorization_identities"][0]["allowed_stages"],
            ["environment_readiness", "harness_qualification"],
        )
        self.assertNotIn("blocking_modal_validation", self.route)
        self.assertNotIn("full_product_recovery", self.route)
        self.assertEqual(self.route["qualification_run"], chain.EXPECTED_RUN_BUDGET)

    def test_route_reuses_the_frozen_r63_loader_consumer_and_shared_tool_parser(self) -> None:
        profile = self.route["qualification_profiles"][chain.EXPECTED_IDENTITY["kind"]]
        self.assertTrue(profile["minimum_loader"].endswith("blocking_modal_priority_minimum_loader.gd"))
        self.assertTrue(profile["harness_sources"][1].endswith("blocking_modal_priority_consumer.gd"))
        self.assertEqual(
            profile["terminal_marker"],
            "HARNESS_TERMINAL: return_exit_blocking_modal_priority_minimum_load",
        )
        resolved = qualify_harness.resolve_qualification_execution_tools(self.route)
        self.assertEqual(resolved, tuple(self.route["shared_qualification"]["execution_tools"]))
        source = (VALIDATION_DIR / "qualification_tool_list_compatibility_authorized_chain_spec_builder.py").read_text(encoding="utf-8")
        self.assertIn("resolve_qualification_execution_tools(route)", source)
        self.assertNotIn('_shared_paths(route, "execution_tools")', source)

    def test_authorized_identity_rejects_old_identity_and_forbidden_stage(self) -> None:
        _root, _route_path, _route, authorization, kind = chain.authorized_identity(
            self.project_root, self.evidence_root, "harness_qualification"
        )
        self.assertEqual(kind, chain.EXPECTED_IDENTITY["kind"])
        self.assertEqual(authorization["stage"], "harness_qualification")
        with self.assertRaises(chain.QualificationAuthorizationRouteError) as raised:
            chain.authorized_identity(self.project_root, self.evidence_root, "blocking_modal_validation")
        self.assertEqual(raised.exception.code, "authorization_stage_forbidden")

        marker_path = self.evidence_root / chain.EVIDENCE_MARKER
        marker = json.loads(marker_path.read_text(encoding="utf-8"))
        marker["identity"]["acceptance_target_id"] = "return_exit_blocking_modal_priority_dual_viewport_recovery"
        marker_path.write_text(json.dumps(marker), encoding="utf-8")
        with self.assertRaises(chain.QualificationAuthorizationRouteError) as old_identity:
            chain.authorized_identity(self.project_root, self.evidence_root, "harness_qualification")
        self.assertEqual(old_identity.exception.code, "authorization_not_routed")

    def test_cold_spec_derivation_is_offline_and_uses_only_the_fixed_environment_identity(self) -> None:
        executable = self.project_root / "godot"
        executable.write_bytes(b"not executed")
        built = spec_builder.BuiltSpec(
            project_root=self.project_root,
            spec_path=self.evidence_root / chain.COLD_SPEC_FILENAME,
            payload={"sentinel": True},
            encoded_json=b"{}\n",
            engine_identity_lock={},
        )
        with mock.patch.object(chain, "_tracked_paths", return_value=("project.godot",)), mock.patch.object(
            chain.spec_builder, "build_cold_import_spec", return_value=built
        ) as build, mock.patch("subprocess.run") as process:
            result = chain.build_cold_import(
                project_root_value=self.project_root,
                evidence_root_value=self.evidence_root,
                godot_executable=executable,
                candidate_head="candidate",
            )
        self.assertIs(result, built)
        process.assert_not_called()
        fields = build.call_args.kwargs["fields"]
        self.assertEqual(fields["authorization"]["stage"], "environment_readiness")
        self.assertEqual(fields["project_baseline"], "candidate")

    def test_qualification_spec_requires_a_verified_cold_result_and_binds_exact_tools(self) -> None:
        cold_spec = self.evidence_root / chain.COLD_SPEC_FILENAME
        cold_result = self.evidence_root / "cold_import_result.json"
        cold_spec.write_text("{}", encoding="utf-8")
        cold_result.write_text(
            json.dumps({"qualified": True, "project_process_count": 1}), encoding="utf-8"
        )
        authorization = {
            field: chain.EXPECTED_IDENTITY[field] for field in chain.AUTHORIZATION_BASE_FIELDS
        }
        normalized = {
            "authorization": {**authorization, "stage": "environment_readiness"},
            "project_root": str(self.project_root),
            "project_baseline": "candidate",
            "godot_executable": str(self.project_root / "godot"),
        }
        tool_hashes = {path: "a" * 64 for path in qualify_harness.resolve_qualification_execution_tools(self.route)}
        with mock.patch.object(chain.capture_cold_import, "read_and_normalize_spec", return_value=(normalized, b"{}")), mock.patch.object(
            chain.capture_cold_import, "verify_result", return_value=({"verified": True}, 0)
        ), mock.patch.object(chain, "execution_tool_hashes", return_value=tool_hashes):
            payload = chain.build_qualification(
                project_root_value=self.project_root,
                evidence_root_value=self.evidence_root,
                cold_spec_value=cold_spec,
                cold_result_value=cold_result,
                canonical_baseline="canonical",
                candidate_head="candidate",
            )
        self.assertEqual(payload["authorization"]["stage"], "harness_qualification")
        self.assertEqual(payload["execution_tool_hashes"], tool_hashes)
        self.assertEqual(payload["authorization_route"]["route_id"], chain.EXPECTED_ROUTE_ID)
        self.assertNotIn("qualification_result_sha256", payload)

        with mock.patch.object(chain.capture_cold_import, "read_and_normalize_spec", return_value=(normalized, b"{}")), mock.patch.object(
            chain.capture_cold_import, "verify_result", return_value=({"verified": False}, 2)
        ):
            with self.assertRaises(chain.QualificationAuthorizationRouteError) as raised:
                chain.build_qualification(
                    project_root_value=self.project_root,
                    evidence_root_value=self.evidence_root,
                    cold_spec_value=cold_spec,
                    cold_result_value=cold_result,
                    canonical_baseline="canonical",
                    candidate_head="candidate",
                )
        self.assertEqual(raised.exception.code, "cold_result_not_qualified")

    def test_frozen_r63_route_and_product_files_remain_byte_identical(self) -> None:
        historical_relative = HISTORICAL_ROUTE.relative_to(ROOT).as_posix()
        self.assertEqual(HISTORICAL_ROUTE.read_bytes(), baseline_bytes(historical_relative))
        for relative in PRODUCT_PATHS:
            self.assertEqual((ROOT / relative).read_bytes(), baseline_bytes(relative), relative)


if __name__ == "__main__":
    unittest.main(verbosity=2)

