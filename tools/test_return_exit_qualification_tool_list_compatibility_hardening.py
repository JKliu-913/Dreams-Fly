#!/usr/bin/env python3
"""Offline regressions for the R64 qualification tool-list implementation."""

from __future__ import annotations

import json
from pathlib import Path
import subprocess
import sys
import unittest


ROOT = Path(__file__).resolve().parents[1]
VALIDATION_DIR = ROOT / "validation" / "ch01_return_exit_explicit_token_consumer_recovery"
TOOLS_DIR = ROOT / "tools" / "godot_validation"
sys.path.insert(0, str(TOOLS_DIR))
sys.path.insert(0, str(VALIDATION_DIR))
import qualify_harness as qualifier  # noqa: E402
import blocking_modal_priority_authorized_chain_spec_builder as chain  # noqa: E402


BASELINE = "54e176548a408beb6154dced9625200efb70c4bb"
ROUTE_PATH = VALIDATION_DIR / "blocking_modal_priority_recovery_route.json"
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


def baseline_route_paths() -> tuple[str, ...]:
    listing = subprocess.run(
        ["git", "ls-tree", "-r", "--name-only", BASELINE],
        cwd=ROOT,
        shell=False,
        check=True,
        capture_output=True,
        text=True,
    ).stdout.splitlines()
    prefix = "validation/ch01_return_exit_explicit_token_consumer_recovery/"
    return tuple(path for path in listing if path.startswith(prefix) and path.endswith("_route.json"))


class QualificationToolListCompatibilityHardeningTests(unittest.TestCase):
    def test_r63_shared_field_resolves_and_hashes_the_exact_frozen_key_set(self) -> None:
        route = json.loads(ROUTE_PATH.read_text(encoding="utf-8"))
        resolved = qualifier.resolve_qualification_execution_tools(route)
        self.assertEqual(resolved, tuple(route["shared_qualification"]["execution_tools"]))
        hashes = chain.execution_tool_hashes(ROOT.resolve(), route)
        self.assertEqual(tuple(hashes), resolved)
        self.assertTrue(all(len(value) == 64 for value in hashes.values()))

    def test_legacy_and_equal_dual_fields_resolve_without_union_or_precedence(self) -> None:
        tools = ["a.py", "b.py"]
        self.assertEqual(
            qualifier.resolve_qualification_execution_tools(
                {"qualification": {"execution_tools": tools}}
            ),
            tuple(tools),
        )
        self.assertEqual(
            qualifier.resolve_qualification_execution_tools(
                {
                    "qualification": {"execution_tools": tools},
                    "shared_qualification": {"execution_tools": list(tools)},
                }
            ),
            tuple(tools),
        )
        with self.assertRaises(qualifier.SpecError) as raised:
            qualifier.resolve_qualification_execution_tools(
                {
                    "qualification": {"execution_tools": tools},
                    "shared_qualification": {"execution_tools": ["b.py", "a.py"]},
                }
            )
        self.assertEqual(str(raised.exception), "qualification_tool_list_conflict")

    def test_both_consumers_call_the_shared_resolver_and_old_reads_are_absent(self) -> None:
        qualifier_source = (TOOLS_DIR / "qualify_harness.py").read_text(encoding="utf-8")
        builder_source = (
            VALIDATION_DIR / "blocking_modal_priority_authorized_chain_spec_builder.py"
        ).read_text(encoding="utf-8")
        call = "resolve_qualification_execution_tools(route)"
        self.assertEqual(qualifier_source.count(call), 1)
        self.assertEqual(builder_source.count(call), 2)
        self.assertNotIn('route.get("qualification", {}).get("execution_tools")', qualifier_source)
        self.assertNotIn('_shared_paths(route, "execution_tools")', builder_source)
        layout_entry = qualifier_source.index("def qualify_with_layout(")
        validation = qualifier_source.index(
            "validate_authorized_qualification_spec(", layout_entry
        )
        reservation = qualifier_source.index(
            "output_layout.reserve_authorized_run_layout(", layout_entry
        )
        launch = qualifier_source.index(
            "return_code = qualify(spec_path, layout.output_dir", layout_entry
        )
        self.assertLess(validation, reservation)
        self.assertLess(reservation, launch)

    def test_all_route_manifests_and_product_files_remain_at_r64_baseline_bytes(self) -> None:
        routes = baseline_route_paths()
        self.assertGreater(len(routes), 0)
        for relative in routes:
            self.assertEqual((ROOT / relative).read_bytes(), baseline_bytes(relative), relative)
        for relative in PRODUCT_PATHS:
            self.assertEqual((ROOT / relative).read_bytes(), baseline_bytes(relative), relative)


if __name__ == "__main__":
    unittest.main(verbosity=2)

