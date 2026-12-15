#!/usr/bin/env python3
"""Unit tests for the fail-closed harness qualifier."""

from __future__ import annotations

from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import qualify_harness as qualifier
import engine_identity

TOOLS_DIR = Path(__file__).resolve().parent


class QualifyHarnessTests(unittest.TestCase):
    def _fingerprint(self) -> dict[str, object]:
        return {"identity_matches": True}

    def _lock_context(self, root: Path, executable: str) -> mock._patch:
        completed = subprocess.run(
            [str(Path(executable).resolve()), "--version"],
            cwd=root, shell=False, capture_output=True, check=False,
        )
        self.assertEqual(completed.returncode, 0)
        lock_path = root / "engine_identity_lock.json"
        lock_path.write_text(json.dumps({
            "schema_version": 1,
            "godot_version": completed.stdout.decode("utf-8").strip(),
            "godot_executable_sha256": engine_identity.sha256_file(Path(executable).resolve()),
        }, sort_keys=True) + "\n", encoding="utf-8")
        return mock.patch.object(engine_identity, "default_lock_path", return_value=lock_path)

    def _spec(self, root: Path, source: Path, marker: str) -> dict[str, object]:
        return {
            "schema_version": 1,
            "case_id": "tool_fixture",
            "cwd": str(root),
            "argv": [sys.executable, "-c", "print(%r)" % marker],
            "timeout_seconds": 1,
            "terminal_marker": marker,
            "godot_executable": sys.executable,
            "project_baseline": "baseline",
            "harness_sources": [str(source)],
            "declared_dependencies": [],
            "additional_log_paths": [],
            "isolated_fixture": True,
        }

    def _verify_silently(self, spec_path: Path, result_path: Path) -> int:
        spec = json.loads(spec_path.read_text(encoding="utf-8"))
        with self._lock_context(Path(spec["cwd"]), spec["godot_executable"]), redirect_stdout(io.StringIO()):
            return qualifier._verify_result(
                spec_path, result_path, allow_isolated_fixture=True
            )

    def _qualify_fixture(self, spec_path: Path, output: Path) -> int:
        spec = json.loads(spec_path.read_text(encoding="utf-8"))
        with self._lock_context(Path(spec["cwd"]), spec["godot_executable"]):
            return qualifier.qualify(spec_path, output, allow_isolated_fixture=True)

    def test_qualification_execution_tools_resolve_legacy_shared_and_equal_dual_fields(self) -> None:
        tools = ["tools/a.py", "tools/b.py"]
        fixtures = (
            {"qualification": {"execution_tools": tools}},
            {"shared_qualification": {"execution_tools": tools}},
            {
                "qualification": {"execution_tools": tools},
                "shared_qualification": {"execution_tools": list(tools)},
            },
        )
        for route in fixtures:
            with self.subTest(route=route):
                self.assertEqual(
                    qualifier.resolve_qualification_execution_tools(route), tuple(tools)
                )

    def test_qualification_execution_tools_fail_closed_for_every_invalid_shape(self) -> None:
        invalid = {
            "missing": {},
            "container": {"qualification": []},
            "non_array": {"qualification": {"execution_tools": ("a",)}},
            "empty": {"qualification": {"execution_tools": []}},
            "duplicate": {"qualification": {"execution_tools": ["a", "a"]}},
            "non_string": {"qualification": {"execution_tools": ["a", 1]}},
            "conflict": {
                "qualification": {"execution_tools": ["a", "b"]},
                "shared_qualification": {"execution_tools": ["b", "a"]},
            },
            "field_alias": {"qualification": {"executionTools": ["a"]}},
            "container_alias": {"shared-qualification": {"execution_tools": ["a"]}},
            "top_level_alias": {"execution_tools": ["a"]},
            "expanded_alias": {"qualification_execution_tools": ["a"]},
        }
        expected = {
            "missing": "qualification_tool_list_missing",
            "container": "qualification_tool_list_container_invalid",
            "non_array": "qualification_tool_list_invalid_type",
            "empty": "qualification_tool_list_empty",
            "duplicate": "qualification_tool_list_duplicate",
            "non_string": "qualification_tool_list_invalid_item",
            "conflict": "qualification_tool_list_conflict",
            "field_alias": "qualification_tool_list_unknown_alias",
            "container_alias": "qualification_tool_list_unknown_alias",
            "top_level_alias": "qualification_tool_list_unknown_alias",
            "expanded_alias": "qualification_tool_list_unknown_alias",
        }
        for name, route in invalid.items():
            with self.subTest(name=name), self.assertRaises(qualifier.SpecError) as raised:
                qualifier.resolve_qualification_execution_tools(route)
            self.assertEqual(str(raised.exception), expected[name])

    def _project_spec(self, root: Path, source: Path, marker: str) -> tuple[dict[str, object], Path, Path, dict[str, object]]:
        spec = self._spec(root, source, marker)
        spec.pop("isolated_fixture")
        cold_spec = root / "cold_import_spec.json"
        cold_result = root / "cold_import_result.json"
        cold_spec.write_text("{}", encoding="utf-8")
        cold_result.write_text(json.dumps({
            "qualified": True,
            "fingerprint": {"sha256": "cold-fingerprint"},
            "cache": {"exists": True, "nonempty": True, "sha256": "cache-sha"},
        }), encoding="utf-8")
        spec["environment_preflight"] = {
            "cold_import_spec": str(cold_spec),
            "cold_import_result": str(cold_result),
        }
        cold_normalized = {
            "project_root": str(root.resolve()),
            "project_baseline": "baseline",
            "godot_executable": str(Path(sys.executable).resolve()),
            "tracked_products": [{"relative_path": source.name}],
        }
        cold_normalized["engine_identity_lock"] = engine_identity.read_lock()
        return spec, cold_spec, cold_result, cold_normalized

    def _create_real_cold_chain(
        self, root: Path
    ) -> tuple[Path, Path, Path, Path, Path, Path, Path]:
        """Create a real cold-import evidence chain using a Python fake engine."""
        source = root / "source.gd"
        source.write_text("class_name FixtureSource\nextends SceneTree\n", encoding="utf-8")
        subprocess.run(["git", "init", "-q"], cwd=root, shell=False, check=True)
        subprocess.run(["git", "add", "source.gd"], cwd=root, shell=False, check=True)
        fake = root / "fake_godot.py"
        fake.write_text(
            "#!/usr/bin/env python3\n"
            "from pathlib import Path\n"
            "import sys\n"
            "if sys.argv[1:] == ['--version']:\n"
            " print('4.6.1.fixture')\n"
            " raise SystemExit(0)\n"
            "root = Path(sys.argv[sys.argv.index('--path') + 1])\n"
            "if '--import' in sys.argv:\n"
            " cache = root / '.godot' / 'global_script_class_cache.cfg'\n"
            " cache.parent.mkdir(parents=True, exist_ok=True)\n"
            " cache.write_text('list=Array[Dictionary]([{\\\"class\\\": &\\\"FixtureSource\\\", \\\"path\\\": \\\"res://source.gd\\\"}])')\n"
            "else:\n"
            " (root / 'project-load-sentinel').write_text('started')\n"
            " print('HARNESS_TERMINAL: chained')\n",
            encoding="utf-8",
        )
        fake.chmod(0o755)
        cold_spec = root / "cold_spec.json"
        cold_spec.write_text(json.dumps({
            "schema_version": 1, "case_id": "cold", "project_root": str(root.resolve()),
            "godot_executable": str(fake.resolve()),
            "project_baseline": "baseline", "timeout_seconds": 2,
            "authorization": {
                "task_id": "CH01-VALIDATION-EXECUTION-COLD-IMPORT-VERTICAL-SLICE-P2A-01",
                "acceptance_target_id": "validation_execution_cold_import_vertical_slice",
                "authorization_revision": 1,
                "stage": "environment_readiness",
            },
            "tracked_products": ["source.gd"],
            "expected_global_classes": {"FixtureSource": "source.gd"},
            "argv": [str(fake.resolve()), "--headless", "--rendering-method", "gl_compatibility", "--path", str(root.resolve()), "--import"],
        }), encoding="utf-8")
        cold_evidence = root / "docs" / "validation" / "cold_fixture"
        cold_evidence.mkdir(parents=True)
        with self._lock_context(root, str(fake)):
            result, code = qualifier.cold_import.qualify_with_layout(
                cold_spec,
                project_root=str(root),
                evidence_root=str(cold_evidence),
                run_id="qualification-fixture",
            )
        self.assertEqual(code, 0, result)
        self.assertTrue(result["qualified"])
        cold_output = cold_evidence / "runs" / result["authorization_key"]
        spec = {
            "schema_version": 1, "case_id": "project", "cwd": str(root),
            "argv": [str(fake), "--headless", "--path", str(root), "--minimum-load"],
            "timeout_seconds": 2, "terminal_marker": "HARNESS_TERMINAL: chained",
            "godot_executable": str(fake),
            "project_baseline": "baseline", "harness_sources": [str(source)],
            "declared_dependencies": [], "additional_log_paths": [],
            "environment_preflight": {
                "cold_import_spec": str(cold_spec),
                "cold_import_result": str(cold_output / qualifier.cold_import.RESULT_FILENAME),
            },
        }
        spec_path = root / "qualification_spec.json"
        spec_path.write_text(json.dumps(spec), encoding="utf-8")
        return (
            source,
            fake,
            cold_spec,
            cold_output / qualifier.cold_import.RESULT_FILENAME,
            spec_path,
            root / ".godot" / "global_script_class_cache.cfg",
            root / "project-load-sentinel",
        )

    def test_exit_zero_with_one_terminal_qualifies(self) -> None:
        result = qualifier.evaluate_qualification(
            return_code=0,
            timed_out=False,
            launch_error=None,
            combined_log="HARNESS_TERMINAL: case\n",
            terminal_marker="HARNESS_TERMINAL: case",
            fingerprint=self._fingerprint(),
        )
        self.assertTrue(result["qualified"])

    def test_missing_or_duplicate_terminal_fails(self) -> None:
        for log in ("", "HARNESS_TERMINAL: case\nHARNESS_TERMINAL: case\n"):
            result = qualifier.evaluate_qualification(
                return_code=0,
                timed_out=False,
                launch_error=None,
                combined_log=log,
                terminal_marker="HARNESS_TERMINAL: case",
                fingerprint=self._fingerprint(),
            )
            self.assertFalse(result["qualified"])

    def test_harness_fatal_and_timeout_fail(self) -> None:
        fatal = qualifier.evaluate_qualification(
            return_code=0,
            timed_out=False,
            launch_error=None,
            combined_log="HARNESS_FATAL: fixture\nHARNESS_TERMINAL: case\n",
            terminal_marker="HARNESS_TERMINAL: case",
            fingerprint=self._fingerprint(),
        )
        timed_out = qualifier.evaluate_qualification(
            return_code=None,
            timed_out=True,
            launch_error=None,
            combined_log="",
            terminal_marker="HARNESS_TERMINAL: case",
            fingerprint=self._fingerprint(),
        )
        self.assertFalse(fatal["qualified"])
        self.assertFalse(timed_out["qualified"])

    def test_shell_string_and_log_missing_fail(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "source.gd"
            source.write_text("extends SceneTree\n", encoding="utf-8")
            bad_spec = self._spec(root, source, "marker")
            bad_spec["argv"] = "godot --version"
            with self.assertRaises(qualifier.SpecError):
                qualifier.validate_spec(bad_spec)
        missing_log = qualifier.evaluate_qualification(
            return_code=0,
            timed_out=False,
            launch_error=None,
            combined_log=None,
            terminal_marker="marker",
            fingerprint=self._fingerprint(),
        )
        self.assertFalse(missing_log["qualified"])

    def test_argv0_must_match_godot_executable_identity(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "source.gd"
            source.write_text("first\n", encoding="utf-8")
            spec = self._spec(root, source, "marker")
            spec["argv"] = ["/bin/echo", "marker"]
            with self.assertRaises(qualifier.SpecError):
                qualifier.validate_spec(spec)

    def test_additional_parse_error_log_fails_and_is_archived(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "source.gd"
            source.write_text("extends SceneTree\n", encoding="utf-8")
            additional = root / "engine.log"
            additional.write_text("Parse Error: fixture\n", encoding="utf-8")
            marker = "HARNESS_TERMINAL: additional_log"
            spec = self._spec(root, source, marker)
            spec["additional_log_paths"] = [str(additional)]
            spec_path = root / "spec.json"
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            output = root / "qualification"
            self.assertEqual(self._qualify_fixture(spec_path, output), 1)
            result = json.loads((output / qualifier.RESULT_FILENAME).read_text(encoding="utf-8"))
            self.assertIn("failure_marker_Parse_Error_1", result["failures"])
            self.assertEqual(result["additional_logs"][0]["status"], "copied")
            self.assertTrue((output / result["additional_logs"][0]["copied_path"]).is_file())

    def test_missing_additional_log_fails(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "source.gd"
            source.write_text("extends SceneTree\n", encoding="utf-8")
            spec = self._spec(root, source, "HARNESS_TERMINAL: missing_log")
            spec["additional_log_paths"] = [str(root / "missing.log")]
            spec_path = root / "spec.json"
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            output = root / "qualification"
            self.assertEqual(self._qualify_fixture(spec_path, output), 1)
            result = json.loads((output / qualifier.RESULT_FILENAME).read_text(encoding="utf-8"))
            self.assertIn("additional_log_missing_0", result["failures"])

    def test_verify_result_refuses_changed_source(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "source.gd"
            source.write_text("first\n", encoding="utf-8")
            marker = "HARNESS_TERMINAL: fingerprint"
            spec = self._spec(root, source, marker)
            spec_path = root / "spec.json"
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            output = root / "qualification"
            self.assertEqual(self._qualify_fixture(spec_path, output), 0)
            result_path = output / qualifier.RESULT_FILENAME
            self.assertEqual(self._verify_silently(spec_path, result_path), 0)
            source.write_text("second\n", encoding="utf-8")
            self.assertEqual(self._verify_silently(spec_path, result_path), 1)

    def test_signal_observer_lint_failure_blocks_project_launch(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "unsafe.gd"
            source.write_text(
                "extends SceneTree\n"
                "func _case_a04_observer() -> void:\n"
                "    var observed: int = 0\n"
                "    var callback: Callable = func(value: int) -> void: observed = value\n",
                encoding="utf-8",
            )
            sentinel = root / "launched.txt"
            marker = "HARNESS_TERMINAL: must_not_launch"
            spec = self._spec(root, source, marker)
            spec["argv"] = [
                sys.executable,
                "-c",
                "from pathlib import Path; Path(%r).write_text('launched'); print(%r)"
                % (str(sentinel), marker),
            ]
            spec_path = root / "spec.json"
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            output = root / "qualification"
            self.assertEqual(self._qualify_fixture(spec_path, output), 1)
            self.assertFalse(sentinel.exists())
            result = json.loads((output / qualifier.RESULT_FILENAME).read_text(encoding="utf-8"))
            lint_report = json.loads((output / qualifier.LINT_REPORT_FILENAME).read_text(encoding="utf-8"))
            self.assertEqual(result["project_load_process_count"], 0)
            self.assertIn("signal_observer_lint_failed", result["failures"])
            self.assertEqual(lint_report["hit_count"], 1)

    def test_verify_result_refuses_changed_lint_policy(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "source.gd"
            source.write_text("extends SceneTree\n", encoding="utf-8")
            marker = "HARNESS_TERMINAL: policy"
            spec = self._spec(root, source, marker)
            spec_path = root / "spec.json"
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            output = root / "qualification"
            self.assertEqual(self._qualify_fixture(spec_path, output), 0)
            with mock.patch.object(
                qualifier.signal_observer_lint,
                "POLICY_VERSION",
                "gdscript_lambda_outer_local_rebinding_v2",
            ):
                self.assertEqual(
                    self._verify_silently(spec_path, output / qualifier.RESULT_FILENAME),
                    1,
                )

    def test_verify_result_refuses_changed_lint_implementation_bytes(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "source.gd"
            source.write_text("extends SceneTree\n", encoding="utf-8")
            linter_copy = root / "lint_copy.py"
            linter_copy.write_bytes(Path(qualifier.signal_observer_lint.__file__).read_bytes())
            marker = "HARNESS_TERMINAL: implementation"
            spec = self._spec(root, source, marker)
            spec_path = root / "spec.json"
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            output = root / "qualification"
            with mock.patch.object(qualifier.signal_observer_lint, "__file__", str(linter_copy)):
                self.assertEqual(self._qualify_fixture(spec_path, output), 0)
                self.assertEqual(
                    self._verify_silently(spec_path, output / qualifier.RESULT_FILENAME),
                    0,
                )
                linter_copy.write_text(
                    linter_copy.read_text(encoding="utf-8") + "\n# changed\n",
                    encoding="utf-8",
                )
                self.assertEqual(
                    self._verify_silently(spec_path, output / qualifier.RESULT_FILENAME),
                    1,
                )

    def test_harness_source_list_must_be_complete_and_unique(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "source.gd"
            source.write_text("extends SceneTree\n", encoding="utf-8")
            empty = self._spec(root, source, "marker")
            empty["harness_sources"] = []
            with self.assertRaises(qualifier.SpecError):
                qualifier.validate_spec(empty)
            duplicate = self._spec(root, source, "marker")
            duplicate["harness_sources"] = [str(source), str(source)]
            with self.assertRaises(qualifier.SpecError):
                qualifier.validate_spec(duplicate)

    def test_project_spec_requires_verified_environment_before_launch(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "source.gd"
            source.write_text("extends SceneTree\n", encoding="utf-8")
            marker = "HARNESS_TERMINAL: environment"
            spec, cold_spec, cold_result, cold_normalized = self._project_spec(root, source, marker)
            spec_path = root / "spec.json"
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            output = root / "qualification"
            sentinel = root / "launched.txt"
            spec["argv"] = [sys.executable, "-c", "from pathlib import Path; Path(%r).write_text('yes'); print(%r)" % (str(sentinel), marker)]
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            with self._lock_context(root, sys.executable):
                cold_normalized["engine_identity_lock"] = engine_identity.read_lock()
                with mock.patch.object(qualifier.cold_import, "read_and_normalize_spec", return_value=(cold_normalized, b"{}")), mock.patch.object(qualifier.cold_import, "verify_result", return_value=({"verified": False, "failure_codes": ["cache_missing"]}, 1)):
                    self.assertEqual(qualifier.qualify(spec_path, output), 1)
            result = json.loads((output / qualifier.RESULT_FILENAME).read_text(encoding="utf-8"))
            self.assertEqual(result["project_load_process_count"], 0)
            self.assertEqual(result["failure_code"], "environment_argv_project_root_missing")
            self.assertFalse(sentinel.exists())

    def test_cli_rejects_isolated_fixture_bypass_before_project_load(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "source.gd"
            source.write_text("extends SceneTree\n", encoding="utf-8")
            marker = "HARNESS_TERMINAL: forbidden"
            spec = self._spec(root, source, marker)
            sentinel = root / "launched.txt"
            spec["argv"] = [sys.executable, "-c", "from pathlib import Path; Path(%r).write_text('yes'); print(%r)" % (str(sentinel), marker)]
            spec_path = root / "spec.json"
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            evidence_root = root / "docs" / "validation" / "fixture"
            evidence_root.mkdir(parents=True)
            output = evidence_root / "runs" / "isolated-fixture"
            with self._lock_context(root, sys.executable):
                self.assertEqual(qualifier.qualify(spec_path, output), 1)
            result = json.loads((output / qualifier.RESULT_FILENAME).read_text(encoding="utf-8"))
            self.assertEqual(result["project_load_process_count"], 0)
            self.assertEqual(result["failure_code"], "environment_isolated_fixture_cli_forbidden")
            self.assertFalse(sentinel.exists())

    def test_cli_verify_result_rejects_isolated_fixture_bypass(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "source.gd"
            source.write_text("extends SceneTree\n", encoding="utf-8")
            spec_path = root / "spec.json"
            spec_path.write_text(json.dumps(self._spec(root, source, "fixture marker")), encoding="utf-8")
            output = root / "output"
            self.assertEqual(self._qualify_fixture(spec_path, output), 0)
            with self._lock_context(root, sys.executable):
                self.assertEqual(
                    qualifier._verify_result(spec_path, output / qualifier.RESULT_FILENAME), 1
                )

    def test_project_environment_identity_and_coverage_are_fail_closed(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "source.gd"
            source.write_text("extends SceneTree\n", encoding="utf-8")
            spec, cold_spec, cold_result, cold_normalized = self._project_spec(root, source, "marker")
            cases = {
                "root": {"project_root": str(root / "other")},
                "baseline": {"project_baseline": "other"},
                "coverage": {"tracked_products": []},
            }
            for name, change in cases.items():
                with self.subTest(name=name):
                    altered = dict(cold_normalized)
                    altered.update(change)
                    with mock.patch.object(qualifier.cold_import, "read_and_normalize_spec", return_value=(altered, b"{}")), mock.patch.object(qualifier.cold_import, "verify_result", return_value=({"verified": True}, 0)):
                        with self.assertRaises(qualifier.SpecError):
                            qualifier.validate_environment_preflight(spec)

    def test_real_cold_import_chain_allows_fake_project_load(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            _, fake, _, _, spec_path, cache_path, sentinel = self._create_real_cold_chain(root)
            output = root / "qualification_output"
            with self._lock_context(root, str(fake)):
                self.assertEqual(qualifier.qualify(spec_path, output), 0)
            qualified = json.loads((output / qualifier.RESULT_FILENAME).read_text(encoding="utf-8"))
            self.assertTrue(qualified["qualified"])
            self.assertEqual(qualified["project_load_process_count"], 1)
            self.assertTrue(sentinel.exists())
            sentinel.unlink()
            cache_bytes = cache_path.read_bytes()
            cache_path.unlink()
            missing_cache_output = root / "missing_cache"
            with self._lock_context(root, str(fake)):
                self.assertEqual(qualifier.qualify(spec_path, missing_cache_output), 1)
            missing_cache = json.loads((missing_cache_output / qualifier.RESULT_FILENAME).read_text(encoding="utf-8"))
            self.assertEqual(missing_cache["project_load_process_count"], 0)
            self.assertEqual(missing_cache["failure_code"], "environment_live_cache_missing")
            cache_path.write_bytes(cache_bytes)
            (root / "late.import").write_text("sidecar", encoding="utf-8")
            sidecar_output = root / "sidecar"
            with self._lock_context(root, str(fake)):
                self.assertEqual(qualifier.qualify(spec_path, sidecar_output), 1)
            sidecar = json.loads((sidecar_output / qualifier.RESULT_FILENAME).read_text(encoding="utf-8"))
            self.assertEqual(sidecar["project_load_process_count"], 0)
            self.assertEqual(sidecar["failure_code"], "environment_live_sidecar")

    def test_real_cold_chain_negative_cases_fail_before_project_load(self) -> None:
        def mutate_stored_unqualified(
            root: Path, source: Path, fake: Path, cold_result: Path, spec_path: Path, cache: Path
        ) -> tuple[str, str]:
            stored = json.loads(cold_result.read_text(encoding="utf-8"))
            stored["qualified"] = False
            cold_result.write_text(json.dumps(stored), encoding="utf-8")
            return "environment_preflight_invalid", "stored_result_not_qualified"

        def mutate_godot_identity(
            root: Path, source: Path, fake: Path, cold_result: Path, spec_path: Path, cache: Path
        ) -> tuple[str, str]:
            other = root / "other_godot.py"
            other.write_bytes(fake.read_bytes() + b"\n# different executable identity\n")
            other.chmod(0o755)
            spec = json.loads(spec_path.read_text(encoding="utf-8"))
            spec["argv"][0] = str(other)
            spec["godot_executable"] = str(other)
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            return "environment_godot_identity_mismatch", "environment_godot_identity_mismatch"

        def mutate_argv_path(
            root: Path, source: Path, fake: Path, cold_result: Path, spec_path: Path, cache: Path
        ) -> tuple[str, str]:
            spec = json.loads(spec_path.read_text(encoding="utf-8"))
            spec["argv"][spec["argv"].index("--path") + 1] = str(root / "other_project")
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            return "environment_argv_project_root_mismatch", "environment_argv_project_root_mismatch"

        def mutate_live_cache_hash(
            root: Path, source: Path, fake: Path, cold_result: Path, spec_path: Path, cache: Path
        ) -> tuple[str, str]:
            cache.write_bytes(cache.read_bytes() + b"\n# changed cache bytes\n")
            return "environment_live_cache_hash_mismatch", "environment_live_cache_hash_mismatch"

        def mutate_missing_class_mapping(
            root: Path, source: Path, fake: Path, cold_result: Path, spec_path: Path, cache: Path
        ) -> tuple[str, str]:
            cache.write_text("list=Array[Dictionary]([])", encoding="utf-8")
            stored = json.loads(cold_result.read_text(encoding="utf-8"))
            stored["cache"]["sha256"] = qualifier.sha256_file(cache)
            cold_result.write_text(json.dumps(stored), encoding="utf-8")
            return "environment_live_cache_class_mismatch", "environment_live_cache_class_mismatch:FixtureSource"

        def mutate_mismatched_class_mapping(
            root: Path, source: Path, fake: Path, cold_result: Path, spec_path: Path, cache: Path
        ) -> tuple[str, str]:
            cache.write_text(
                'list=Array[Dictionary]([{"class": &"FixtureSource", "path": "res://other.gd"}])',
                encoding="utf-8",
            )
            stored = json.loads(cold_result.read_text(encoding="utf-8"))
            stored["cache"]["sha256"] = qualifier.sha256_file(cache)
            cold_result.write_text(json.dumps(stored), encoding="utf-8")
            return "environment_live_cache_class_mismatch", "environment_live_cache_class_mismatch:FixtureSource"

        def mutate_tracked_source(
            root: Path, source: Path, fake: Path, cold_result: Path, spec_path: Path, cache: Path
        ) -> tuple[str, str]:
            source.write_text("class_name FixtureSource\nextends SceneTree\n# changed\n", encoding="utf-8")
            return "environment_preflight_invalid", "fingerprint_changed"

        cases = (
            ("stored_unqualified", mutate_stored_unqualified),
            ("godot_identity", mutate_godot_identity),
            ("argv_path", mutate_argv_path),
            ("live_cache_hash", mutate_live_cache_hash),
            ("class_mapping_missing", mutate_missing_class_mapping),
            ("class_mapping_mismatch", mutate_mismatched_class_mapping),
            ("tracked_source", mutate_tracked_source),
        )
        for name, mutate in cases:
            with self.subTest(name=name), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                source, fake, _, cold_result, spec_path, cache, sentinel = self._create_real_cold_chain(root)
                expected_code, expected_detail = mutate(root, source, fake, cold_result, spec_path, cache)
                output = root / "negative_qualification"
                with self._lock_context(root, str(fake)):
                    self.assertEqual(qualifier.qualify(spec_path, output), 1)
                result = json.loads((output / qualifier.RESULT_FILENAME).read_text(encoding="utf-8"))
                self.assertEqual(result["failure_code"], expected_code)
                self.assertIn(expected_detail, result["failure_message"])
                self.assertEqual(result["project_load_process_count"], 0)
                self.assertFalse(sentinel.exists())

    def test_declared_product_dependency_is_fingerprinted_but_not_linted(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            harness = root / "safe_harness.gd"
            harness.write_text("extends SceneTree\n", encoding="utf-8")
            product_dependency = root / "product.gd"
            product_dependency.write_text(
                "extends Node\n"
                "func product_callback() -> void:\n"
                "    var value: int = 0\n"
                "    var callback: Callable = func(next: int) -> void: value = next\n",
                encoding="utf-8",
            )
            marker = "HARNESS_TERMINAL: dependency_scope"
            spec = self._spec(root, harness, marker)
            spec["declared_dependencies"] = [str(product_dependency)]
            spec_path = root / "spec.json"
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            output = root / "qualification"
            self.assertEqual(self._qualify_fixture(spec_path, output), 0)
            result = json.loads((output / qualifier.RESULT_FILENAME).read_text(encoding="utf-8"))
            lint_report = json.loads((output / qualifier.LINT_REPORT_FILENAME).read_text(encoding="utf-8"))
            self.assertTrue(result["qualified"])
            self.assertEqual([item["path"] for item in lint_report["sources"]], [str(harness.resolve())])
            fingerprint_paths = [item["path"] for item in result["fingerprint"]["sources"]]
            self.assertIn(str(product_dependency), fingerprint_paths)


if __name__ == "__main__":
    unittest.main(verbosity=2)

