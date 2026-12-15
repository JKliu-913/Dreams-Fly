#!/usr/bin/env python3
"""Pure-tool tests for the shared Godot engine identity lock."""

from __future__ import annotations

import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import engine_identity  # noqa: E402


class EngineIdentityTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.executable = self.root / "fake_godot.py"
        self.executable.write_text(
            "#!/usr/bin/env python3\n"
            "import sys\n"
            "if sys.argv[1:] == ['--version']:\n"
            "    print('4.6.1.stable.official.fixture')\n"
            "    raise SystemExit(0)\n"
            "raise SystemExit(3)\n",
            encoding="utf-8",
        )
        self.executable.chmod(0o755)
        self.lock = self.root / "engine_identity_lock.json"
        engine_identity.write_lock(str(self.executable.resolve()), cwd=self.root, lock_path=self.lock)

    def tearDown(self) -> None:
        self.temporary.cleanup()

    def test_matching_full_version_and_binary_pass(self) -> None:
        result = engine_identity.verify(str(self.executable.resolve()), cwd=self.root, lock_path=self.lock)
        self.assertTrue(result["version_matches"])
        self.assertTrue(result["binary_matches"])
        self.assertEqual(result["actual_version"], "4.6.1.stable.official.fixture")

    def test_short_or_wrong_full_version_fails(self) -> None:
        value = json.loads(self.lock.read_text(encoding="utf-8"))
        for version in ("4.6.1", "4.6.1.stable.official.wrong"):
            with self.subTest(version=version):
                value["godot_version"] = version
                self.lock.write_text(json.dumps(value), encoding="utf-8")
                result = engine_identity.verify(str(self.executable.resolve()), cwd=self.root, lock_path=self.lock)
                self.assertFalse(result["version_matches"])

    def test_binary_bytes_mismatch_fails(self) -> None:
        self.executable.write_bytes(self.executable.read_bytes() + b"\n# changed\n")
        self.executable.chmod(0o755)
        result = engine_identity.verify(str(self.executable.resolve()), cwd=self.root, lock_path=self.lock)
        self.assertFalse(result["binary_matches"])

    def test_missing_or_corrupt_lock_fails(self) -> None:
        self.lock.unlink()
        with self.assertRaises(engine_identity.IdentityError):
            engine_identity.read_lock(self.lock)
        self.lock.write_text("{ invalid", encoding="utf-8")
        with self.assertRaises(engine_identity.IdentityError):
            engine_identity.read_lock(self.lock)

    def test_nonabsolute_executable_is_rejected(self) -> None:
        with self.assertRaises(engine_identity.IdentityError):
            engine_identity.verify(self.executable.name, cwd=self.root, lock_path=self.lock)

    def test_cli_verify_is_fail_closed_for_matching_and_mismatching_locks(self) -> None:
        command = [
            sys.executable, str(Path(engine_identity.__file__).resolve()), "verify",
            "--godot-executable", str(self.executable.resolve()), "--lock-path", str(self.lock),
        ]
        passed = subprocess.run(command, cwd=self.root, shell=False, capture_output=True, text=True, check=False)
        self.assertEqual(passed.returncode, 0)
        self.assertTrue(json.loads(passed.stdout)["passed"])
        lock_value = json.loads(self.lock.read_text(encoding="utf-8"))
        lock_value["godot_version"] = "4.6.1.stable.official.wrong"
        self.lock.write_text(json.dumps(lock_value), encoding="utf-8")
        failed = subprocess.run(command, cwd=self.root, shell=False, capture_output=True, text=True, check=False)
        self.assertNotEqual(failed.returncode, 0)
        self.assertFalse(json.loads(failed.stdout)["passed"])


if __name__ == "__main__":
    unittest.main(verbosity=2)

