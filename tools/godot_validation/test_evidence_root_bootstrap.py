#!/usr/bin/env python3
"""Offline filesystem tests for task evidence-root bootstrap."""

from __future__ import annotations

import contextlib
import io
import json
import os
from pathlib import Path
import stat
import sys
import tempfile
import unittest
from unittest import mock


TOOLS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS_DIR))
import evidence_root_bootstrap as bootstrap  # noqa: E402
import output_layout  # noqa: E402


class EvidenceRootBootstrapTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.project = self.root / "project 中文 space"
        self.validation = self.project / "docs" / "validation"
        self.validation.mkdir(parents=True)

    def tearDown(self) -> None:
        self.temporary.cleanup()

    def identity(self, **changes: object) -> dict[str, object]:
        value: dict[str, object] = {
            "task_id": "CH01-VALIDATION-EVIDENCE-ROOT-BOOTSTRAP-IMPLEMENTATION-01",
            "acceptance_target_id": "validation_evidence_root_bootstrap_offline_contract",
            "authorization_revision": 1,
        }
        value.update(changes)
        return value

    @property
    def expected_leaf(self) -> Path:
        return self.validation / "ch01_validation_evidence_root_bootstrap_implementation_01"

    def test_01_creates_only_deterministic_leaf_and_is_idempotent(self) -> None:
        before_project = self.project.stat()
        before_docs = (self.project / "docs").stat()
        before_validation = self.validation.stat()
        first = bootstrap.prepare_evidence_root(self.project, self.identity())
        second = bootstrap.prepare_evidence_root(self.project, self.identity())
        self.assertTrue(first.created)
        self.assertFalse(second.created)
        self.assertEqual(first.evidence_root, self.expected_leaf.resolve())
        self.assertEqual(second.evidence_root, first.evidence_root)
        self.assertEqual((before_project.st_dev, before_project.st_ino), (self.project.stat().st_dev, self.project.stat().st_ino))
        self.assertEqual((before_docs.st_dev, before_docs.st_ino), ((self.project / "docs").stat().st_dev, (self.project / "docs").stat().st_ino))
        self.assertEqual((before_validation.st_dev, before_validation.st_ino), (self.validation.stat().st_dev, self.validation.stat().st_ino))
        marker = json.loads((self.expected_leaf / bootstrap.MARKER_FILENAME).read_text(encoding="utf-8"))
        self.assertEqual(marker["identity"], bootstrap.normalize_identity(self.identity()))

    def test_02_rejects_relative_missing_and_ambiguous_project_roots_without_ancestors(self) -> None:
        missing = self.root / "missing" / "project"
        cases = (
            ("relative", "bootstrap_relative_project_root"),
            (missing, "bootstrap_project_root_missing"),
            (self.project / "docs" / "..", "bootstrap_project_root_ambiguous"),
        )
        for root, reason in cases:
            with self.subTest(reason=reason), self.assertRaises(bootstrap.EvidenceRootBootstrapError) as raised:
                bootstrap.prepare_evidence_root(root, self.identity())
            self.assertEqual(raised.exception.code, reason)
        self.assertFalse(missing.parent.exists())

    def test_03_requires_existing_plain_docs_and_validation_parents(self) -> None:
        no_docs = self.root / "no-docs"
        no_docs.mkdir()
        with self.assertRaises(bootstrap.EvidenceRootBootstrapError) as missing_docs:
            bootstrap.prepare_evidence_root(no_docs, self.identity())
        self.assertEqual(missing_docs.exception.code, "bootstrap_docs_parent_missing")
        self.assertFalse((no_docs / "docs").exists())

        no_validation = self.root / "no-validation"
        (no_validation / "docs").mkdir(parents=True)
        with self.assertRaises(bootstrap.EvidenceRootBootstrapError) as missing_validation:
            bootstrap.prepare_evidence_root(no_validation, self.identity())
        self.assertEqual(missing_validation.exception.code, "bootstrap_validation_parent_missing")
        self.assertFalse((no_validation / "docs" / "validation").exists())

    def test_04_rejects_unapproved_project_alias_and_validation_symlink_escape(self) -> None:
        project_alias = self.root / "project-alias"
        project_alias.symlink_to(self.project, target_is_directory=True)
        with self.assertRaises(bootstrap.EvidenceRootBootstrapError) as alias:
            bootstrap.prepare_evidence_root(project_alias, self.identity())
        self.assertEqual(alias.exception.code, "bootstrap_project_root_alias_not_allowed")

        outside = self.root / "outside"
        outside.mkdir()
        self.validation.rmdir()
        self.validation.symlink_to(outside, target_is_directory=True)
        with self.assertRaises(bootstrap.EvidenceRootBootstrapError) as escape:
            bootstrap.prepare_evidence_root(self.project, self.identity())
        self.assertEqual(escape.exception.code, "bootstrap_validation_parent_symlink")
        self.assertEqual(list(outside.iterdir()), [])

    def test_05_existing_wrong_type_symlink_or_unmarked_leaf_fails_closed(self) -> None:
        self.expected_leaf.write_text("not a directory", encoding="utf-8")
        with self.assertRaises(bootstrap.EvidenceRootBootstrapError) as wrong_type:
            bootstrap.prepare_evidence_root(self.project, self.identity())
        self.assertEqual(wrong_type.exception.code, "bootstrap_leaf_not_directory")
        self.expected_leaf.unlink()

        outside = self.root / "outside-leaf"
        outside.mkdir()
        self.expected_leaf.symlink_to(outside, target_is_directory=True)
        with self.assertRaises(bootstrap.EvidenceRootBootstrapError) as symlink:
            bootstrap.prepare_evidence_root(self.project, self.identity())
        self.assertEqual(symlink.exception.code, "bootstrap_leaf_symlink")
        self.expected_leaf.unlink()

        self.expected_leaf.mkdir()
        with self.assertRaises(bootstrap.EvidenceRootBootstrapError) as missing_marker:
            bootstrap.prepare_evidence_root(self.project, self.identity())
        self.assertEqual(missing_marker.exception.code, "bootstrap_marker_missing")

    def test_06_identity_conflict_and_invalid_identity_do_not_rewrite_marker(self) -> None:
        bootstrap.prepare_evidence_root(self.project, self.identity())
        marker = self.expected_leaf / bootstrap.MARKER_FILENAME
        original = marker.read_bytes()
        with self.assertRaises(bootstrap.EvidenceRootBootstrapError) as conflict:
            bootstrap.prepare_evidence_root(
                self.project, self.identity(acceptance_target_id="different_target")
            )
        self.assertEqual(conflict.exception.code, "bootstrap_identity_conflict")
        self.assertEqual(marker.read_bytes(), original)
        for invalid in ("../escape", "", True):
            with self.subTest(invalid=invalid), self.assertRaises(bootstrap.EvidenceRootBootstrapError) as raised:
                bootstrap.prepare_evidence_root(self.project, self.identity(task_id=invalid))
            self.assertEqual(raised.exception.code, "bootstrap_identity_invalid")
        for invalid_revision in (0, -1, "1.0", "revision"):
            with self.subTest(invalid_revision=invalid_revision), self.assertRaises(bootstrap.EvidenceRootBootstrapError) as raised:
                bootstrap.prepare_evidence_root(
                    self.project, self.identity(authorization_revision=invalid_revision)
                )
            self.assertEqual(raised.exception.code, "bootstrap_identity_invalid")

    def test_07_parent_replacement_race_is_detected_and_created_leaf_is_removed(self) -> None:
        swapped = self.project / "docs" / "validation-before-race"
        original_mkdir = bootstrap.os.mkdir
        triggered = False

        def replace_parent_then_create(path: object, mode: int = 0o777, *, dir_fd: int | None = None) -> None:
            nonlocal triggered
            if not triggered and dir_fd is not None and path == self.expected_leaf.name:
                triggered = True
                self.validation.rename(swapped)
                original_mkdir(self.validation, 0o755)
            original_mkdir(path, mode, dir_fd=dir_fd)

        with mock.patch.object(bootstrap.os, "mkdir", side_effect=replace_parent_then_create):
            with self.assertRaises(bootstrap.EvidenceRootBootstrapError) as raised:
                bootstrap.prepare_evidence_root(self.project, self.identity())
        self.assertEqual(raised.exception.code, "bootstrap_race_detected")
        self.assertTrue(triggered)
        self.assertFalse((swapped / self.expected_leaf.name).exists())
        self.assertFalse(self.expected_leaf.exists())

    def test_08_existing_consumers_still_require_precreated_root(self) -> None:
        missing = self.validation / "missing_consumer_root"
        with self.assertRaises(output_layout.OutputLayoutError) as raised:
            output_layout.create_fresh_run_layout(self.project, missing, "one")
        self.assertEqual(raised.exception.code, "layout_missing_directory")
        self.assertFalse(missing.exists())

    def test_09_cleanup_does_not_remove_competing_replacement_leaf(self) -> None:
        original_assert = bootstrap._assert_directory_unchanged
        replaced = False

        def replace_leaf_before_failure(path: Path, expected: os.stat_result, *, label: str) -> None:
            nonlocal replaced
            if label == "validation_parent" and not replaced:
                replaced = True
                original = self.validation / (self.expected_leaf.name + "-moved")
                self.expected_leaf.rename(original)
                self.expected_leaf.mkdir()
                raise bootstrap.EvidenceRootBootstrapError("bootstrap_race_detected", "fixture")
            original_assert(path, expected, label=label)

        with mock.patch.object(bootstrap, "_assert_directory_unchanged", side_effect=replace_leaf_before_failure):
            with self.assertRaises(bootstrap.EvidenceRootBootstrapError) as raised:
                bootstrap.prepare_evidence_root(self.project, self.identity())
        self.assertEqual(raised.exception.code, "bootstrap_race_detected")
        self.assertTrue(replaced)
        self.assertTrue(self.expected_leaf.is_dir())

    def test_10_cli_reports_created_then_idempotent(self) -> None:
        arguments = [
            "--project-root", str(self.project),
            "--task-id", str(self.identity()["task_id"]),
            "--acceptance-target-id", str(self.identity()["acceptance_target_id"]),
            "--authorization-revision", "1",
        ]
        for expected_created in (True, False):
            stdout = io.StringIO()
            stderr = io.StringIO()
            with contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
                code = bootstrap.main(arguments)
            self.assertEqual(code, 0)
            self.assertEqual(stderr.getvalue(), "")
            self.assertEqual(json.loads(stdout.getvalue())["created"], expected_created)

    def test_11_marker_is_regular_and_leaf_mode_is_directory(self) -> None:
        bootstrap.prepare_evidence_root(self.project, self.identity())
        leaf_mode = self.expected_leaf.lstat().st_mode
        marker_mode = (self.expected_leaf / bootstrap.MARKER_FILENAME).lstat().st_mode
        self.assertTrue(stat.S_ISDIR(leaf_mode))
        self.assertTrue(stat.S_ISREG(marker_mode))


if __name__ == "__main__":
    unittest.main(verbosity=2)

