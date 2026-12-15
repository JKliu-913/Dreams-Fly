#!/usr/bin/env python3
"""Meta-test for the frozen P2-A cold-import consumer migration mapping."""

from __future__ import annotations

import unittest


MIGRATION_MAPPING = (
    ("authorized_identity_required", "T-LAYOUT-01", "authorization_identity", "C01/C02"),
    ("authorized_identity_required", "T-CAP-01", "validate_and_normalize_spec", "C01"),
    ("label_not_authority", "T-LAYOUT-02", "authorization_key", "C02"),
    ("label_not_authority", "T-CAP-02", "qualify_with_layout", "C01"),
    ("completed_terminal_once", "T-LAYOUT-03", "complete_stage", "C02"),
    ("completed_terminal_once", "T-CAP-03", "qualify_with_layout_success", "C01"),
    ("completed_terminal_once", "T-CAP-04", "qualify_with_layout_rejection", "C01"),
    ("completed_terminal_once", "T-CAP-05", "run_argv_to_raw_log_timeout", "C01"),
    ("completed_terminal_once", "T-CAP-06", "qualify_with_layout_internal_exception", "C01"),
    ("exclusive_raw_log", "T-CAP-07", "run_argv_to_raw_log", "C01"),
    ("fixture_and_reader_migrated", "T-CAP-08", "capture_fixture", "C03"),
    ("fixture_and_reader_migrated", "T-QUAL-01", "qualification_cold_spec_fixture", "C05"),
    ("fixture_and_reader_migrated", "T-DOC-01", "cold_import_readme", "C06"),
)

REQUIRED_ACCEPTANCE_IDS = {
    "authorized_identity_required",
    "label_not_authority",
    "completed_terminal_once",
    "exclusive_raw_log",
    "fixture_and_reader_migrated",
}

FROZEN_TEST_IDS = {
    "T-LAYOUT-01", "T-CAP-01", "T-LAYOUT-02", "T-CAP-02", "T-LAYOUT-03",
    "T-CAP-03", "T-CAP-04", "T-CAP-05", "T-CAP-06", "T-CAP-07", "T-CAP-08",
    "T-QUAL-01", "T-DOC-01",
}


class ColdImportVerticalSliceMetaTests(unittest.TestCase):
    def test_acceptance_mapping_is_complete_and_exact(self) -> None:
        acceptance_ids = {row[0] for row in MIGRATION_MAPPING}
        test_ids = [row[1] for row in MIGRATION_MAPPING]
        self.assertEqual(acceptance_ids, REQUIRED_ACCEPTANCE_IDS)
        self.assertEqual(set(test_ids), FROZEN_TEST_IDS)
        self.assertEqual(len(test_ids), len(set(test_ids)))
        for acceptance_id, test_id, branch, consumer in MIGRATION_MAPPING:
            with self.subTest(acceptance_id=acceptance_id, test_id=test_id):
                self.assertTrue(branch)
                self.assertTrue(consumer)


if __name__ == "__main__":
    unittest.main(verbosity=2)

