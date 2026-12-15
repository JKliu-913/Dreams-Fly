#!/usr/bin/env python3
"""Unit tests for the GDScript signal-observer static gate."""

from __future__ import annotations

from pathlib import Path
import sys
import tempfile
import unittest


sys.path.insert(0, str(Path(__file__).resolve().parent))
import lint_harness_signal_observers as linter


REPOSITORY_ROOT = Path(__file__).resolve().parents[2]
ARCHIVE_ROOT = REPOSITORY_ROOT / "docs/validation/ch01_rogue_status_d3_minimum_runtime_environment_corrected_final_recovery_01/archived_harness/validation_source"


class SignalObserverLintTests(unittest.TestCase):
    def test_archived_d3_sources_have_exactly_three_known_hits(self) -> None:
        report = linter.lint_paths([
            ARCHIVE_ROOT / "d3_layer_a_core_validation.gd.source.txt",
            ARCHIVE_ROOT / "d3_layer_b_ch01_validation.gd.source.txt",
        ])
        actual = [
            (item["case_id"], item["line"], item["name"], item["operator"])
            for item in report["hits"]
        ]
        self.assertEqual(report["error_count"], 0)
        self.assertEqual(report["hit_count"], 3)
        self.assertEqual(actual, [
            ("A04_hero_attack_consumes_registry_damage", 130, "observed_damage", "="),
            ("A09_d2_to_d3_confirmation_is_atomic", 210, "signal_count", "+="),
            ("B04_hero_attack_uses_real_consumer", 138, "observed_damage", "="),
        ])

    def test_read_only_capture_and_container_content_mutation_are_legal(self) -> None:
        source = """extends SceneTree
func _case_a01_legal() -> void:
    var expected: int = 2
    var events: Array[int] = []
    var cell: Dictionary = {"count": 0}
    var observer: Callable = func(value: int) -> void:
        print(expected + value)
        events.append(value)
        cell["count"] = value
    observer.call(3)
"""
        report = linter.lint_gdscript_text(source, "/fixture/legal.gd")
        self.assertEqual(report["hits"], [])
        self.assertEqual(report["errors"], [])

    def test_multiline_and_nested_outer_rebinding_are_rejected(self) -> None:
        source = """extends SceneTree
func _case_b07_nested() -> void:
    var total: int = 0
    var outer: Callable = func(value: int) -> void:
        total += value
        var inner_total: int = 1
        var inner: Callable = func() -> void:
            inner_total = 4
        inner.call()
    outer.call(2)
"""
        report = linter.lint_gdscript_text(source, "/fixture/nested.gd")
        self.assertEqual(report["errors"], [])
        self.assertEqual(
            [(item["case_id"], item["line"], item["name"]) for item in report["hits"]],
            [("B07_nested", 5, "total"), ("B07_nested", 8, "inner_total")],
        )

    def test_comments_and_strings_do_not_create_hits(self) -> None:
        source = """extends SceneTree
func _case_a02_masking() -> void:
    var count: int = 0
    var observer: Callable = func() -> void:
        # count += 1
        print("count = 3")
        print('count += 2')
    observer.call()
"""
        report = linter.lint_gdscript_text(source, "/fixture/masking.gd")
        self.assertEqual(report["hits"], [])
        self.assertEqual(report["errors"], [])

    def test_uncertain_function_syntax_fails_closed(self) -> None:
        source = """extends SceneTree
func _case_a03_uncertain() -> void:
    var count: int = 0
    var observer: Callable = func(value: int)
        count = value
"""
        report = linter.lint_gdscript_text(source, "/fixture/uncertain.gd")
        self.assertEqual(report["hits"], [])
        self.assertEqual(report["errors"][0]["code"], "missing_func_body_colon")

    def test_non_gdscript_harness_source_is_not_applicable(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "helper.py"
            source.write_text("count = 1\n", encoding="utf-8")
            report = linter.lint_paths([source])
            self.assertTrue(report["passed"])
            self.assertFalse(report["sources"][0]["applicable"])


if __name__ == "__main__":
    unittest.main(verbosity=2)

