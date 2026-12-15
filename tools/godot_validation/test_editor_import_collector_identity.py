#!/usr/bin/env python3
"""Pure-tool coverage for the legacy editor-import collector's shared lock."""

from __future__ import annotations

import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock


TOOLS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS_DIR))
import engine_identity  # noqa: E402

COLLECTOR_PATH = (
    TOOLS_DIR.parents[1]
    / "validation/ch01_rogue_status_d1_profile_data_editor_import_final_recovery_01"
    / "editor_import_collector.py"
)
MODULE_SPEC = importlib.util.spec_from_file_location("editor_import_collector_test", COLLECTOR_PATH)
assert MODULE_SPEC is not None and MODULE_SPEC.loader is not None
collector = importlib.util.module_from_spec(MODULE_SPEC)
MODULE_SPEC.loader.exec_module(collector)


class EditorImportCollectorIdentityTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.product = self.root / "product.gd"
        self.product.write_text("extends Node\n", encoding="utf-8")
        self.executable = self.root / "fake_godot.py"
        self.executable.write_text(
            "#!/usr/bin/env python3\n"
            "import sys\n"
            "if sys.argv[1:] == ['--version']:\n"
            "    print('4.6.1.stable.official.fixture')\n"
            "    raise SystemExit(0)\n"
            "print('import fixture')\n",
            encoding="utf-8",
        )
        self.executable.chmod(0o755)
        self.lock = self.root / "engine_identity_lock.json"
        engine_identity.write_lock(str(self.executable.resolve()), cwd=self.root, lock_path=self.lock)
        self.spec = self.root / "spec.json"
        self.spec.write_text(json.dumps({
            "schema_version": 1,
            "case_id": "identity_fixture",
            "cwd": str(self.root.resolve()),
            "argv": [str(self.executable.resolve()), "--headless", "--import"],
            "timeout_seconds": 1,
            "product_paths": [str(self.product.resolve())],
        }), encoding="utf-8")

    def tearDown(self) -> None:
        self.temporary.cleanup()

    def _run(self, output: Path) -> int:
        with mock.patch.object(engine_identity, "default_lock_path", return_value=self.lock), mock.patch.object(
            sys, "argv", ["editor_import_collector.py", "--spec", str(self.spec), "--output-dir", str(output)]
        ):
            return collector.main()

    def test_matching_lock_is_recorded_and_mismatch_blocks_import(self) -> None:
        passed_output = self.root / "passed"
        self.assertEqual(self._run(passed_output), 0)
        passed = json.loads((passed_output / "command_result.json").read_text(encoding="utf-8"))
        self.assertTrue(passed["identity_matches"])
        self.assertEqual(passed["engine_identity"]["expected_version"], "4.6.1.stable.official.fixture")
        lock_value = json.loads(self.lock.read_text(encoding="utf-8"))
        lock_value["godot_version"] = "4.6.1.stable.official.wrong"
        self.lock.write_text(json.dumps(lock_value), encoding="utf-8")
        failed_output = self.root / "failed"
        self.assertEqual(self._run(failed_output), 1)
        failed = json.loads((failed_output / "command_result.json").read_text(encoding="utf-8"))
        self.assertFalse(failed["identity_matches"])
        self.assertEqual(failed["project_process_count"], 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)

