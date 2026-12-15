#!/usr/bin/env python3
"""Offline regression for the R68 lobby-cancel viewport/signal hardening."""

from __future__ import annotations

import ast
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
HARNESS = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
sys.path.insert(0, str(HARNESS))
sys.path.insert(0, str(ROOT / "tools" / "godot_validation"))

import lobby_cancel_input_observer_authorized_chain_spec_builder_v2 as builder  # noqa: E402
import run_lobby_cancel_input_diagnostic_v2 as runner  # noqa: E402
import output_layout  # noqa: E402


BASELINE = "0d04906154246094c4ed7ceae7d5ac83dec03c8d"
FROZEN_HASHES = {
    "validation/ch01_return_exit_explicit_token_consumer_recovery/dialog_input_observer.gd": "d912a0e7d7b28cfc490e8bfcf387f7d030f27cabddac0252e8ff2ab42be206e4",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_input_observer_minimum_loader.gd": "b943a27ca7e3438d803fa1957959bec54e06f088b6e6add5a924b50c13b59af3",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_input_observer_consumer.gd": "5b8eba1a9fa4b843a6462c54c07946436cb902a7b164e48932087512f969cd27",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_input_observer_route.json": "49fda427227db70a21116e12cbc47f8661044aa836d2dc6fbd86cf6fc424fb25",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_input_observer_authorized_chain_spec_builder.py": "e1a2a7804de6ad01bd8376f625639b03d6bb4ba30664239ae8b224db52ced092",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/run_lobby_cancel_input_diagnostic.py": "77ecb853ee7161e71240fabcce941287945ac155d1148167350c7bde057018db",
    "tools/godot_validation/qualify_harness.py": "54c34651ccd3ca72a20e541a308360994cb86f6f2105ffbf1d58f27bedf52eeb",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd": "c6121d4f7290a66d2e5700aef3f0dc30ec31068a0dba55e34887d21a12c176c3",
    "validation/ch01_return_exit_explicit_token_consumer_recovery/case_manifest.json": "e2e5b4dbfefb3c7cdd3778306746822c56a0215067d8f00e4b0a9ff3a630cea1",
}


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


class R68ViewportSignalHardeningTest(unittest.TestCase):
    def test_frozen_r67_and_shared_files_are_byte_identical(self) -> None:
        for relative, expected in FROZEN_HASHES.items():
            self.assertEqual(sha256(ROOT / relative), expected, relative)

    def test_product_surface_has_no_worktree_change(self) -> None:
        changed = set(
            subprocess.check_output(
                ["git", "diff", "--name-only", BASELINE, "--"], cwd=ROOT, text=True
            ).splitlines()
        )
        product_paths = set(builder.product.discover_product_paths(ROOT))
        self.assertFalse(changed.intersection(product_paths), sorted(changed.intersection(product_paths)))

    def test_route_is_exact_revision_two_pair_and_no_product_matrix(self) -> None:
        route_path, route = builder.load_route(ROOT)
        self.assertEqual(sha256(route_path), builder.ROUTE_MANIFEST_SHA256)
        self.assertEqual(route["authorization_identities"], list(builder.EXPECTED_IDENTITIES))
        self.assertNotIn("matrix", route)
        self.assertTrue(all("product_validation" not in identity["allowed_stages"] for identity in route["authorization_identities"]))
        self.assertEqual(route["diagnostic"]["injection_viewport"], "root")
        self.assertEqual(route["diagnostic"]["click_point"], "cancel_button_get_global_rect_center")
        self.assertEqual(route["historical_route"]["sha256"], builder.HISTORICAL_ROUTE_SHA256)

    def test_v2_loader_uses_target_viewport_local_coordinates(self) -> None:
        source = read("validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_input_observer_minimum_loader_v2.gd")
        self.assertIn("cancel_button.get_viewport()", source)
        self.assertIn("cancel_button.get_global_transform_with_canvas()", source)
        self.assertIn("var outside_point: Vector2 = Vector2(-32.0, -32.0)", source)
        self.assertIn("target_transform * (cancel_button.size / 2.0)", source)
        self.assertIn("target_viewport.push_input(motion, true)", source)
        self.assertIn("target_viewport.push_input(event, true)", source)
        self.assertNotIn("root.push_input", source)
        self.assertNotIn("cancel_signal_counts_invalid", source)
        self.assertEqual(source.count("print(FACTS_PREFIX"), 1)
        self.assertLess(source.index('observation_phase = "outside_negative_click"'), source.index('observation_phase = "inside_positive_click"'))

    def test_v2_loader_has_negative_positive_and_specific_failures(self) -> None:
        source = read("validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_input_observer_minimum_loader_v2.gd")
        for token in (
            "outside_coordinate_hit_target", "inside_coordinate_missed_target",
            "outside_click_emitted_signal", "outside_click_hid_dialog",
            "dialog_hidden_before_release_stack_completed", "dialog_not_visible_at_button_up",
            "target_gui_input_events_missing", "dialog_not_hidden_on_subsequent_frame",
        ):
            self.assertIn(token, source)
        for signal in ("button_down", "button_up", "pressed", "canceled"):
            self.assertIn(f'"{signal}"', source)

    def test_v2_observer_has_ordered_typed_signal_facts(self) -> None:
        source = read("validation/ch01_return_exit_explicit_token_consumer_recovery/dialog_input_observer_v2.gd")
        for field in ("event_sequence", "phase", "signal_name", "frame", "timestamp"):
            self.assertIn(f'"{field}"', source)
        self.assertIn("signal_trace: Array[Dictionary]", source)
        self.assertIn("observation_phase: String", source)
        for forbidden in ("grab_focus", "mouse_filter =", "hide()", "popup_centered"):
            self.assertNotIn(forbidden, source)

    def test_v2_diagnostic_preserves_root_viewport_original_click_and_single_sequence(self) -> None:
        source = read("validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_input_observer_consumer_v2.gd")
        self.assertIn("cancel_button.get_global_rect().get_center()", source)
        self.assertEqual(source.count("root.push_input(motion, true)"), 1)
        self.assertEqual(source.count("root.push_input(press, true)"), 1)
        self.assertEqual(source.count("root.push_input(release, true)"), 1)
        self.assertNotIn("target_viewport.push_input", source)
        self.assertNotIn("pressed.emit", source)
        self.assertNotIn("canceled.emit", source)
        self.assertNotIn("dialog.hide", source)
        self.assertIn('visibility_samples["after_first_frame"]', source)
        self.assertIn('visibility_samples["after_second_frame"]', source)

    def test_v2_diagnostic_distinguishes_zero_chain_from_exact_chain(self) -> None:
        source = read("validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_input_observer_consumer_v2.gd")
        self.assertIn("var exact_chain", source)
        self.assertIn("var zero_chain", source)
        self.assertIn("direct_viewport_mismatch", source)
        self.assertIn("positive_operability_evidence", source)
        self.assertIn('return "unclassified"', source)
        self.assertNotIn("_all_passed()", source)
        self.assertIn("evidence_valid and responsibility", source)

    def test_authorization_accepts_only_fixed_revision_two_identities(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            project = Path(temporary)
            (project / "docs" / "validation").mkdir(parents=True)
            route_dir = project / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
            route_dir.mkdir(parents=True)
            shutil.copy2(ROOT / builder.ROUTE_MANIFEST_REL, route_dir / Path(builder.ROUTE_MANIFEST_REL).name)
            old_route = "validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_input_observer_route.json"
            shutil.copy2(ROOT / old_route, project / old_route)
            identity = builder.EXPECTED_IDENTITIES[0]
            evidence = project / "docs" / "validation" / identity["task_id"].lower().replace("-", "_")
            evidence.mkdir()
            marker = {
                "schema_version": 1,
                "identity": {field: str(identity[field]) for field in builder.AUTHORIZATION_BASE_FIELDS},
                "leaf_name": evidence.name,
            }
            (evidence / ".evidence-root-identity.json").write_text(json.dumps(marker), encoding="utf-8")
            _root, _path, _route, auth, kind = builder.authorized_identity(project, evidence, "harness_qualification")
            self.assertEqual(auth["authorization_revision"], "2")
            self.assertEqual(kind, identity["kind"])
            marker["identity"]["authorization_revision"] = "1"
            (evidence / ".evidence-root-identity.json").write_text(json.dumps(marker), encoding="utf-8")
            with self.assertRaisesRegex(builder.LobbyCancelObserverV2SpecError, "not uniquely authorized"):
                builder.authorized_identity(project, evidence, "harness_qualification")

    def test_path_escape_and_symlink_evidence_are_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            project = Path(temporary)
            (project / "docs" / "validation").mkdir(parents=True)
            outside = project / "outside"
            outside.mkdir()
            with self.assertRaises(Exception):
                builder.legacy._marker_identity(project, outside)
            link = project / "docs" / "validation" / "linked"
            link.symlink_to(outside, target_is_directory=True)
            with self.assertRaises(Exception):
                builder.legacy._marker_identity(project, link)

    def test_duplicate_authorization_is_rejected_regardless_of_run_id(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            project = Path(temporary)
            evidence = project / "docs" / "validation" / "task"
            evidence.mkdir(parents=True)
            auth = {
                "task_id": "TASK",
                "acceptance_target_id": "TARGET",
                "authorization_revision": "2",
                "stage": "dialog_input_diagnostic",
            }
            first = output_layout.reserve_authorized_run_layout(project, evidence, auth, run_id="first")
            output_layout.complete_stage(first, "fixture_complete", godot_process_count=0)
            with self.assertRaisesRegex(output_layout.OutputLayoutError, "already has a stage record"):
                output_layout.reserve_authorized_run_layout(project, evidence, auth, run_id="second")

    def test_observer_facts_validation_requires_one_complete_line(self) -> None:
        _path, route = builder.load_route(ROOT)
        valid_facts = {
            "schema_version": 2,
            "passed": True,
            "reason": "ok",
            "facts": {
                "outside": {"target": {"local_rect_has_point": False}},
                "inside": {"target": {"local_rect_has_point": True}, "injection": {"same_viewport_as_target": True}},
                "observer": {
                    "button_down_count": 1, "button_up_count": 1,
                    "pressed_count": 1, "canceled_count": 1,
                    "signal_trace": [
                        {"event_sequence": index, "phase": "inside_positive_click", "signal_name": name, "frame": 1, "timestamp": index}
                        for index, name in enumerate(("button_down", "pressed", "canceled", "button_up"), start=1)
                    ],
                },
                "visible_after_release_stack": True,
                "visible_after_first_frame": False,
            },
        }
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            log = root / "raw.log"
            result = root / "result.json"
            log.write_text("HARNESS_OBSERVER_FACTS:" + json.dumps(valid_facts) + "\n", encoding="utf-8")
            result.write_text(json.dumps({"raw_log": log.name, "raw_log_sha256": sha256(log)}), encoding="utf-8")
            self.assertEqual(builder._qualification_facts(result, route), valid_facts)
            log.write_text(log.read_text(encoding="utf-8") * 2, encoding="utf-8")
            result.write_text(json.dumps({"raw_log": log.name, "raw_log_sha256": sha256(log)}), encoding="utf-8")
            with self.assertRaisesRegex(builder.LobbyCancelObserverV2SpecError, "exactly once"):
                builder._qualification_facts(result, route)

    def test_runner_validates_before_reserve_and_always_completes_stage(self) -> None:
        source = read("validation/ch01_return_exit_explicit_token_consumer_recovery/run_lobby_cancel_input_diagnostic_v2.py")
        self.assertLess(source.index("validated_inputs(arguments)"), source.index("reserve_authorized_run_layout("))
        self.assertLess(source.index("reserve_authorized_run_layout("), source.index("subprocess.run("))
        self.assertIn("finally:", source)
        self.assertIn("output_layout.complete_stage(layout, outcome", source)
        self.assertIn("shell=False", source)
        self.assertIn("automatic_retry_count\": 0", source)

    def test_all_godot_user_arguments_follow_separator(self) -> None:
        spec = {
            "authorization": {
                "task_id": "TASK", "acceptance_target_id": "TARGET",
                "authorization_revision": "2", "stage": "dialog_input_diagnostic",
            },
            "case_contract": {"consumer": "res://consumer.gd"},
        }
        command = runner.command_for(spec, Path("/project"), Path("/godot"), Path("/case"))
        separator = command.index("--")
        user_args = [index for index, value in enumerate(command) if value.startswith("--return-exit-") or value.startswith("--authorization-")]
        self.assertTrue(user_args)
        self.assertTrue(all(index > separator for index in user_args))

    def test_spec_write_is_create_once_and_round_trips(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "spec.json"
            payload = {"schema_version": 2, "nested": {"ok": True}}
            builder.write_once(path, payload)
            self.assertEqual(json.loads(path.read_text(encoding="utf-8")), payload)
            with self.assertRaisesRegex(builder.LobbyCancelObserverV2SpecError, "already exists"):
                builder.write_once(path, payload)

    def test_offline_suite_never_invokes_godot(self) -> None:
        # This suite only inspects text, hashes, JSON and temporary layouts.
        # Its only subprocess is the fixed read-only git diff above.
        source = Path(__file__).read_text(encoding="utf-8")
        self.assertNotIn("Godot" + ".app", source)
        self.assertNotIn("--" + "headless", source)
        self.assertNotIn("runner" + ".main()", source)
        tree = ast.parse(source)
        direct_runs = [
            node for node in ast.walk(tree)
            if isinstance(node, ast.Call)
            and isinstance(node.func, ast.Attribute)
            and isinstance(node.func.value, ast.Name)
            and node.func.value.id == "subprocess"
            and node.func.attr == "run"
        ]
        self.assertEqual(direct_runs, [])


if __name__ == "__main__":
    unittest.main()

