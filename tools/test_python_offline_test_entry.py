#!/usr/bin/env python3
"""Contract tests for the explicit offline Python test launcher."""

from __future__ import annotations

import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock


TOOLS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS_DIR))
import python_offline_test_entry as entry  # noqa: E402


class OfflineTestEntryTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory(prefix="offline-test-entry-")
        self.root = Path(self.temporary.name).resolve()
        self.project = self.root / "project 中文 space"
        self.project.mkdir()
        self.output_parent = self.project / "docs" / "validation" / "test_task"
        self.output_parent.mkdir(parents=True)

    def tearDown(self) -> None:
        self.temporary.cleanup()

    def _script(self, relative: str, body: str) -> Path:
        path = self.project / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(body, encoding="utf-8")
        return path

    def _manifest(self, scripts: list[str], name: str = "manifest.json", timeout_seconds: float = 2) -> Path:
        path = self.root / name
        path.write_text(json.dumps({"schema_version": 1, "timeout_seconds": timeout_seconds, "test_scripts": scripts}), encoding="utf-8")
        return path

    def _run(self, manifest: Path, output: Path) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, str(TOOLS_DIR / "python_offline_test_entry.py"), "--project-root", str(self.project), "--manifest", str(manifest), "--output-dir", str(output)],
            shell=False, capture_output=True, text=True, check=False,
        )

    def test_valid_scripts_from_two_flat_directories_preserve_cwd_and_argv(self) -> None:
        body = "import os, unittest\nclass Case(unittest.TestCase):\n def test_ok(self): self.assertTrue(os.getcwd().endswith('project 中文 space'))\nunittest.main()\n"
        self._script("tools/alpha/test_one.py", body)
        self._script("tools/beta/test_two.py", body)
        completed = self._run(self._manifest(["tools/alpha/test_one.py", "tools/beta/test_two.py"]), self.output_parent / "out")
        self.assertEqual(completed.returncode, 0, completed.stderr)
        result = json.loads((self.output_parent / "out" / entry.RESULT_FILENAME).read_text(encoding="utf-8"))
        self.assertTrue(result["qualified"])
        self.assertEqual(result["counts"]["tests_run"], 2)
        self.assertEqual(result["scripts"][0]["argv"][0], str(Path(sys.executable).resolve()))
        self.assertEqual(result["scripts"][0]["cwd"], str(self.project))

    def test_manifest_invalid_entries_fail_before_children(self) -> None:
        sentinel = self.project / "started.txt"
        self._script("tools/test_ok.py", "from pathlib import Path\nPath('started.txt').write_text('bad')\n")
        cases = [[], ["tools/test_ok.py", "tools/test_ok.py"], ["tools/missing.py"], ["../outside.py"], ["tools/test_ok.txt"]]
        for index, scripts in enumerate(cases):
            with self.subTest(scripts=scripts):
                completed = self._run(self._manifest(scripts, "manifest-%d.json" % index), self.output_parent / ("out-%d" % index))
                self.assertEqual(completed.returncode, 2)
                self.assertFalse(sentinel.exists())

    def test_script_failure_stops_remaining_script(self) -> None:
        self._script("tools/a/test_fail.py", "import unittest\nclass Case(unittest.TestCase):\n def test_fail(self): self.fail('expected')\nunittest.main()\n")
        self._script("tools/b/test_not_run.py", "from pathlib import Path\nPath('should-not-exist').write_text('ran')\n")
        completed = self._run(self._manifest(["tools/a/test_fail.py", "tools/b/test_not_run.py"]), self.output_parent / "out")
        self.assertEqual(completed.returncode, 1)
        result = json.loads((self.output_parent / "out" / entry.RESULT_FILENAME).read_text(encoding="utf-8"))
        self.assertEqual(result["scripts"][0]["status"], "FAIL")
        self.assertEqual(result["scripts"][1]["status"], "NOT_RUN")
        self.assertFalse((self.project / "should-not-exist").exists())

    def test_zero_tests_is_fail_closed(self) -> None:
        self._script("tools/test_empty.py", "import unittest\nunittest.main()\n")
        completed = self._run(self._manifest(["tools/test_empty.py"]), self.output_parent / "out")
        self.assertEqual(completed.returncode, 1)
        result = json.loads((self.output_parent / "out" / entry.RESULT_FILENAME).read_text(encoding="utf-8"))
        self.assertEqual(result["scripts"][0]["reason"], "zero_tests")

    def test_existing_output_directory_fails_without_overwrite(self) -> None:
        self._script("tools/test_ok.py", "import unittest\nclass Case(unittest.TestCase):\n def test_ok(self): self.assertTrue(True)\nunittest.main()\n")
        output = self.output_parent / "out"
        output.mkdir()
        sentinel = output / "sentinel.txt"
        sentinel.write_text("keep", encoding="utf-8")
        completed = self._run(self._manifest(["tools/test_ok.py"]), output)
        self.assertEqual(completed.returncode, 2)
        self.assertEqual(sentinel.read_text(encoding="utf-8"), "keep")

    def test_log_and_result_write_failures_propagate(self) -> None:
        self._script("tools/test_ok.py", "import unittest\nclass Case(unittest.TestCase):\n def test_ok(self): self.assertTrue(True)\nunittest.main()\n")
        manifest = self._manifest(["tools/test_ok.py"])
        with mock.patch.object(entry, "write_text_atomic", side_effect=OSError("log unavailable")):
            with self.assertRaisesRegex(OSError, "log unavailable"):
                entry.run_manifest(self.project, manifest, self.output_parent / "log-failure")
        original_write_json = entry.write_json_atomic

        def fail_result(path: Path, value: dict) -> None:
            if path.name == entry.RESULT_FILENAME:
                raise OSError("result unavailable")
            original_write_json(path, value)

        with mock.patch.object(entry, "write_json_atomic", side_effect=fail_result):
            with self.assertRaisesRegex(OSError, "result unavailable"):
                entry.run_manifest(self.project, manifest, self.output_parent / "result-failure")

    def test_manifest_change_changes_identity(self) -> None:
        body = "import unittest\nclass Case(unittest.TestCase):\n def test_ok(self): self.assertTrue(True)\nunittest.main()\n"
        self._script("tools/a/test_one.py", body)
        self._script("tools/b/test_two.py", body)
        first = self._run(self._manifest(["tools/a/test_one.py"]), self.output_parent / "out-one")
        second = self._run(self._manifest(["tools/b/test_two.py"]), self.output_parent / "out-two")
        self.assertEqual(first.returncode, 0)
        self.assertEqual(second.returncode, 0)
        one = json.loads((self.output_parent / "out-one" / entry.RESULT_FILENAME).read_text(encoding="utf-8"))
        two = json.loads((self.output_parent / "out-two" / entry.RESULT_FILENAME).read_text(encoding="utf-8"))
        self.assertNotEqual(one["identity"]["sha256"], two["identity"]["sha256"])

    def test_normalized_alias_duplicate_and_py_directory_fail_before_children(self) -> None:
        self._script("tools/a.py", "import unittest\nclass Case(unittest.TestCase):\n def test_ok(self): self.assertTrue(True)\nunittest.main()\n")
        duplicate = self._run(self._manifest(["tools/a.py", "tools/./a.py"]), self.output_parent / "alias")
        self.assertEqual(duplicate.returncode, 2)
        directory = self.project / "tools" / "directory.py"
        directory.mkdir(parents=True)
        non_file = self._run(self._manifest(["tools/directory.py"]), self.output_parent / "directory")
        self.assertEqual(non_file.returncode, 2)

    def test_output_dir_rejects_wide_root_outside_and_symlink(self) -> None:
        self._script("tools/test_ok.py", "import unittest\nclass Case(unittest.TestCase):\n def test_ok(self): self.assertTrue(True)\nunittest.main()\n")
        manifest = self._manifest(["tools/test_ok.py"])
        for output in (self.project / "docs" / "validation", self.root / "outside"):
            with self.subTest(output=output):
                self.assertEqual(self._run(manifest, output).returncode, 2)
        external = self.root / "external"
        external.mkdir()
        link = self.project / "docs" / "validation" / "linked_task"
        link.symlink_to(external, target_is_directory=True)
        self.assertEqual(self._run(manifest, link / "out").returncode, 2)

    def test_timeout_preserves_partial_log_and_stops_remaining(self) -> None:
        self._script("tools/test_timeout.py", "import sys, time\nprint('partial evidence', flush=True)\ntime.sleep(2)\n")
        self._script("tools/test_not_run.py", "from pathlib import Path\nPath('should-not-run').write_text('ran')\n")
        output = self.output_parent / "timeout"
        completed = self._run(self._manifest(["tools/test_timeout.py", "tools/test_not_run.py"], timeout_seconds=0.1), output)
        self.assertEqual(completed.returncode, 1)
        result = json.loads((output / entry.RESULT_FILENAME).read_text(encoding="utf-8"))
        self.assertEqual(result["scripts"][0]["reason"], "timeout")
        self.assertEqual(result["scripts"][1]["status"], "NOT_RUN")
        self.assertIn("partial evidence", (output / result["scripts"][0]["raw_log"]).read_text(encoding="utf-8"))
        self.assertFalse((self.project / "should-not-run").exists())

    def test_startup_exception_writes_log_and_fails(self) -> None:
        log = self.output_parent / "startup.log"
        with mock.patch.object(entry.subprocess, "Popen", side_effect=OSError("cannot start")):
            result = entry.execute_script([sys.executable, "-c", "pass"], self.project, 1, log)
        self.assertEqual(result["status"], "FAIL")
        self.assertEqual(result["reason"], "startup_exception")
        self.assertIn("cannot start", log.read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main(verbosity=2)

