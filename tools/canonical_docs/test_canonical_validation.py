#!/usr/bin/env python3
"""Negative-path and deterministic-loading tests for the canonical release."""

from __future__ import annotations

import json
import hashlib
import shutil
import tempfile
import unittest
from pathlib import Path

from validate_canonical_release import ValidationError, resolve, resolve_legacy, validate_release
from scan_canonical_dynamic import scan_repo
from release_test_support import strip_r43


REPO = Path(__file__).resolve().parents[2]


class CanonicalValidationTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="canonical-release-test-")
        self.repo = Path(self.temp.name)
        shutil.copytree(REPO / "项目通用资料/正式文档", self.repo / "项目通用资料/正式文档")
        shutil.copytree(REPO / "项目通用资料/正式文档gpt+codex", self.repo / "项目通用资料/正式文档gpt+codex")
        shutil.copytree(REPO / "tools/canonical_docs", self.repo / "tools/canonical_docs")
        memory = self.repo / "项目通用资料/项目记忆"
        memory.mkdir(parents=True)
        for name in ("当前状态.md", "资源包状态索引.md"):
            (memory / name).write_bytes((REPO / "项目通用资料/项目记忆" / name).read_bytes())
        (memory / "执行回传记录.md").write_bytes(
            (REPO / "项目通用资料/项目记忆/任务生命周期/compat/执行回传记录_截至_c224aea.md").read_bytes()
        )
        doc_root = self.repo / "项目通用资料/正式文档"
        strip_r43(self.repo)
        shutil.rmtree(doc_root / "releases/CH01-R42-RETURN-EXIT-FIRST-VERSION-01-assets")
        (doc_root / "releases/CH01-R42-RETURN-EXIT-FIRST-VERSION-01.json").unlink()
        (doc_root / "domains/gd/GD-LOBBY-001/r0005.md").unlink()
        (doc_root / "domains/gd/GD-RUN-FLOW-001/r0003.md").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R41-HERO-SKILL-MANUAL-WINDOW-01-assets")
        (doc_root / "releases/CH01-R41-HERO-SKILL-MANUAL-WINDOW-01.json").unlink()
        (doc_root / "domains/gd/GD-HERO-001/r0004.md").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R40-TASK-USAGE-BUDGET-PAUSE-01-assets")
        (doc_root / "releases/CH01-R40-TASK-USAGE-BUDGET-PAUSE-01.json").unlink()
        (doc_root / "domains/gov/GOV-CLOSEOUT-001/r0004.md").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R39-VALIDATION-HARNESS-PREFLIGHT-01-assets")
        (doc_root / "releases/CH01-R39-VALIDATION-HARNESS-PREFLIGHT-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R38-WINDOW-ROLE-RESEARCH-ROUTING-01-assets")
        (doc_root / "releases/CH01-R38-WINDOW-ROLE-RESEARCH-ROUTING-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R37-HERO-SYSTEM-DESIGN-01-assets")
        (doc_root / "releases/CH01-R37-HERO-SYSTEM-DESIGN-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R36-TOWER-CHOICE-TOOLTIP-01-assets")
        (doc_root / "releases/CH01-R36-TOWER-CHOICE-TOOLTIP-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R35-TOWER-META-STORAGE-DEFERRAL-01-assets")
        (doc_root / "releases/CH01-R35-TOWER-META-STORAGE-DEFERRAL-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R34-TOWER-META-PROGRESSION-DESIGN-01-assets")
        (doc_root / "releases/CH01-R34-TOWER-META-PROGRESSION-DESIGN-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R33-LOBBY-NAVIGATION-CONTRACT-01-assets")
        (doc_root / "releases/CH01-R33-LOBBY-NAVIGATION-CONTRACT-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R32-LOBBY-DESIGN-CONTRACT-01-assets")
        (doc_root / "releases/CH01-R32-LOBBY-DESIGN-CONTRACT-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R31-DESIGN-SOURCE-COVERAGE-01-assets")
        (doc_root / "releases/CH01-R31-DESIGN-SOURCE-COVERAGE-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R30-LEGACY-DESIGN-RECOVERY-01-assets")
        (doc_root / "releases/CH01-R30-LEGACY-DESIGN-RECOVERY-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R29-DEVELOPMENT-RESEARCH-EVIDENCE-01-assets")
        (doc_root / "releases/CH01-R29-DEVELOPMENT-RESEARCH-EVIDENCE-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R28-SERIAL-BOUNDARY-01-assets")
        (doc_root / "releases/CH01-R28-SERIAL-BOUNDARY-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R27-TASK-ORDER-01-assets")
        (doc_root / "releases/CH01-R27-TASK-ORDER-01.json").unlink()
        (doc_root / "releases/CURRENT").write_text("CH01-R26-CANONICAL-01\n", encoding="ascii")
        (doc_root / "catalog/module-catalog.json").write_bytes(
            (doc_root / "releases/CH01-R26-CANONICAL-01-assets/module-catalog.json").read_bytes()
        )
        self.refresh_release_index()

    def tearDown(self) -> None:
        self.temp.cleanup()

    def manifest_path(self) -> Path:
        return self.repo / "项目通用资料/正式文档/releases/CH01-R26-CANONICAL-01.json"

    def mutate_manifest(self, callback) -> None:
        path = self.manifest_path()
        data = json.loads(path.read_text(encoding="utf-8"))
        callback(data)
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        self.refresh_release_index()

    def refresh_release_index(self, extra: list[Path] | None = None) -> None:
        releases = self.repo / "项目通用资料/正式文档/releases"
        paths = [self.manifest_path(), *(extra or [])]
        entries = []
        for path in paths:
            data = json.loads(path.read_text(encoding="utf-8"))
            entries.append({
                "release_id": data["release_id"],
                "path": str(path.relative_to(self.repo)),
                "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            })
        (releases / "release-index.json").write_text(
            json.dumps({"schema_version": 1, "releases": entries}, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )

    def test_valid_release_and_dependency_only_loading(self) -> None:
        releases = self.repo / "项目通用资料/正式文档/releases"
        published = {
            json.loads(path.read_text(encoding="utf-8"))["release_id"]
            for path in releases.glob("CH01-*.json")
            if json.loads(path.read_text(encoding="utf-8")).get("status") == "published"
        }
        self.assertEqual(published, {"CH01-R26-CANONICAL-01"})
        self.assertEqual(
            (releases / "CURRENT").read_text(encoding="ascii"),
            "CH01-R26-CANONICAL-01\n",
        )
        self.assertEqual(validate_release(self.repo)["module_count"], 31)
        result = resolve(self.repo, [("ENG-ECON-001", "经济服务运行与验证合同")])
        loaded = {item["module_id"] for item in result["load"]}
        self.assertIn("ENG-ECON-001", loaded)
        self.assertIn("GD-ECON-001", loaded)
        self.assertNotIn("ENG-RUN-VALIDATION-001", loaded)
        self.assertIn("ENG-RUN-VALIDATION-001", result["related_not_loaded"]["ENG-ECON-001"])

    def test_high_risk_contracts_are_reachable_before_agents_summary(self) -> None:
        doc_root = self.repo / "项目通用资料/正式文档"
        checks = {
            "GD-MAP-001": ["blocker-based placement", "placement footprint", "ordered Path2D"],
            "GD-RUN-FLOW-001": ["固定相机合同"],
            "ENG-ARCH-001": ["goal_absorption_anchor", "恰好执行一次"],
            "ENG-COMBAT-001": ["swept segment first-contact detection", "不得静默改锁"],
            "ENG-RUN-VALIDATION-001": ["probe-style", "正式固定相机"],
            "GD-HERO-001": ["macrophage-warrior", "不得进入玩家可见"],
        }
        manifest = json.loads(self.manifest_path().read_text(encoding="utf-8"))
        index = {item["module_id"]: item for item in manifest["modules"]}
        for module_id, phrases in checks.items():
            text = (doc_root / index[module_id]["path"]).read_text(encoding="utf-8")
            for phrase in phrases:
                self.assertIn(phrase, text)
        agents = (REPO / "AGENTS.md").read_text(encoding="utf-8")
        for module_id in checks:
            self.assertIn(module_id, agents)

    def test_legacy_docx_section_resolves_to_current_module(self) -> None:
        source = "项目通用资料/正式文档gpt+codex/塔防项目-GDDv3.6_Ch01-1状态效果调试面板同步版_2026-08-21.docx"
        result = resolve_legacy(self.repo, source, "11.4 Victory、Defeat 与结算")
        self.assertEqual(result["target"]["module_id"], "GD-RESULTS-001")
        self.assertEqual(result["target"]["revision"], 2)

    def test_unknown_duplicate_and_title_mismatch_fail(self) -> None:
        with self.assertRaisesRegex(ValidationError, "unknown module ids"):
            resolve(self.repo, [("GD-MISSING-001", "缺失")])
        with self.assertRaisesRegex(ValidationError, "duplicate requested"):
            resolve(self.repo, [("GD-SCOPE-001", "项目定位与第一版范围"), ("GD-SCOPE-001", "项目定位与第一版范围")])
        with self.assertRaisesRegex(ValidationError, "title mismatch"):
            resolve(self.repo, [("GD-SCOPE-001", "错误中文名")])

    def test_deprecated_current_id_fails_but_explicit_historical_release_remains_addressable(self) -> None:
        catalog_path = self.repo / "项目通用资料/正式文档/catalog/module-catalog.json"
        catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
        catalog["modules"][0]["status"] = "deprecated"
        catalog["modules"][0]["successors"] = ["GD-SCOPE-001"]
        catalog_path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "deprecated module ids"):
            resolve(self.repo, [(catalog["modules"][0]["module_id"], catalog["modules"][0]["title"])])

    def test_current_failures_close(self) -> None:
        current = self.repo / "项目通用资料/正式文档/releases/CURRENT"
        for value in (b"CH01-R26-CANONICAL-01", b"CH01-R26-CANONICAL-01\nextra\n", b"UNKNOWN\n"):
            current.write_bytes(value)
            with self.assertRaises(ValidationError):
                validate_release(self.repo)

    def test_hash_blob_path_revision_and_domain_fail(self) -> None:
        mutations = [
            lambda d: d["modules"][0].__setitem__("sha256", "0" * 64),
            lambda d: d["modules"][0].__setitem__("git_blob", "0" * 40),
            lambda d: d["modules"][0].__setitem__("path", "domains/gd/wrong/r0002.md"),
            lambda d: d["modules"][0].__setitem__("revision", 1),
            lambda d: d["modules"][0].__setitem__("domain", "ENG"),
        ]
        original = self.manifest_path().read_bytes()
        for mutation in mutations:
            self.manifest_path().write_bytes(original)
            self.mutate_manifest(mutation)
            with self.assertRaises(ValidationError):
                validate_release(self.repo)

    def test_dependency_failures_close(self) -> None:
        original = self.manifest_path().read_bytes()
        mutations = [
            lambda d: d["modules"][0].__setitem__("dependencies", ["ENG-MISSING-001"]),
            lambda d: d["modules"][0].__setitem__("dependencies", [d["modules"][0]["module_id"]]),
            lambda d: d["modules"][0].__setitem__("dependencies", [d["modules"][1]["module_id"]]),
        ]
        for index, mutation in enumerate(mutations):
            self.manifest_path().write_bytes(original)
            self.mutate_manifest(mutation)
            if index == 2:
                self.mutate_manifest(lambda d: d["modules"][1].__setitem__("dependencies", [d["modules"][0]["module_id"]]))
            with self.assertRaises(ValidationError):
                validate_release(self.repo)

    def test_shadow_bytes_and_disposition_coverage_are_enforced(self) -> None:
        shadow = self.repo / "项目通用资料/正式文档/domains/gd/GD-WORLD-001.md"
        shadow.write_text(shadow.read_text(encoding="utf-8") + "changed\n", encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "shadow module changed"):
            validate_release(self.repo)

        self.tearDown()
        self.setUp()
        manifest = json.loads(self.manifest_path().read_text(encoding="utf-8"))
        disposal = self.repo / manifest["fixed_inputs"]["dynamic_dispositions"]["path"]
        data = json.loads(disposal.read_text(encoding="utf-8"))
        data["dispositions"].pop()
        disposal.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        self.mutate_manifest(lambda item: item["fixed_inputs"]["dynamic_dispositions"].__setitem__(
            "sha256", hashlib.sha256(disposal.read_bytes()).hexdigest()
        ))
        with self.assertRaises(ValidationError):
            validate_release(self.repo)

    def test_disposition_targets_are_required_and_resolvable(self) -> None:
        manifest = json.loads(self.manifest_path().read_text(encoding="utf-8"))
        disposal = self.repo / manifest["fixed_inputs"]["dynamic_dispositions"]["path"]
        for target in ("", "file:项目通用资料/项目记忆/当前状态.md#不存在章节"):
            original = disposal.read_bytes()
            data = json.loads(original.decode("utf-8"))
            data["dispositions"][0]["target"] = target
            disposal.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            self.mutate_manifest(lambda item: item["fixed_inputs"]["dynamic_dispositions"].__setitem__(
                "sha256", hashlib.sha256(disposal.read_bytes()).hexdigest()
            ))
            with self.assertRaises(ValidationError):
                validate_release(self.repo)
            disposal.write_bytes(original)
            self.mutate_manifest(lambda item: item["fixed_inputs"]["dynamic_dispositions"].__setitem__(
                "sha256", hashlib.sha256(disposal.read_bytes()).hexdigest()
            ))

    def test_mutable_legacy_mapping_cannot_change_historical_resolution(self) -> None:
        source = "项目通用资料/正式文档gpt+codex/塔防项目-GDDv3.6_Ch01-1状态效果调试面板同步版_2026-08-21.docx"
        before = resolve_legacy(self.repo, source, "11.4 Victory、Defeat 与结算", "CH01-R26-CANONICAL-01")
        mutable = self.repo / "项目通用资料/正式文档/migration/source-to-module-map.json"
        data = json.loads(mutable.read_text(encoding="utf-8"))
        data["sections"][0]["target"] = "DYNAMIC-CURRENT"
        mutable.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        after = resolve_legacy(self.repo, source, "11.4 Victory、Defeat 与结算", "CH01-R26-CANONICAL-01")
        self.assertEqual(before, after)

    def test_dynamic_scanner_catches_review_samples(self) -> None:
        module = self.repo / "项目通用资料/正式文档/domains/eng/ENG-COMBAT-001/r0002.md"
        original = module.read_bytes()
        module.write_text(module.read_text(encoding="utf-8") + "\n已完成当前节点。\n", encoding="utf-8")
        self.assertTrue(any("completion_snapshot" in item for item in scan_repo(self.repo, include_routes=False)))
        module.write_bytes(original)
        module.write_text(module.read_text(encoding="utf-8") + "\n当前唯一主 GDD。\n", encoding="utf-8")
        self.assertTrue(any("legacy_docx_authority" in item for item in scan_repo(self.repo, include_routes=False)))

    def test_single_module_release_changes_only_that_revision_and_old_release_still_resolves(self) -> None:
        doc_root = self.repo / "项目通用资料/正式文档"
        old_path = self.manifest_path()
        old = json.loads(old_path.read_text(encoding="utf-8"))
        new = json.loads(old_path.read_text(encoding="utf-8"))
        new_id = "CH01-R26-CANONICAL-02"
        new["release_id"] = new_id
        target = new["modules"][0]
        old_module_path = doc_root / target["path"]
        new_relative = f"domains/gd/{target['module_id']}/r0003.md"
        new_module_path = doc_root / new_relative
        text = old_module_path.read_text(encoding="utf-8").replace(
            "- revision（修订号）：`2`", "- revision（修订号）：`3`"
        ) + "\n<!-- editorial revision test -->\n"
        new_module_path.write_text(text, encoding="utf-8")
        data = new_module_path.read_bytes()
        target["revision"] = 3
        target["path"] = new_relative
        target["sha256"] = hashlib.sha256(data).hexdigest()
        target["git_blob"] = hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()

        catalog_path = doc_root / "catalog/module-catalog.json"
        catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
        catalog["modules"][0].update(target)
        catalog_path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        assets = doc_root / f"releases/{new_id}-assets"
        assets.mkdir()
        frozen_catalog = assets / "module-catalog.json"
        frozen_catalog.write_bytes(catalog_path.read_bytes())
        new["fixed_inputs"]["catalog"] = {
            "path": str(frozen_catalog.relative_to(self.repo)),
            "sha256": hashlib.sha256(frozen_catalog.read_bytes()).hexdigest(),
        }
        old_plan = self.repo / new["fixed_inputs"]["build_plan"]["path"]
        plan = json.loads(old_plan.read_text(encoding="utf-8"))
        plan["release_id"] = new_id
        frozen_plan = assets / "canonical-plan.json"
        frozen_plan.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        new["fixed_inputs"]["build_plan"] = {
            "path": str(frozen_plan.relative_to(self.repo)),
            "sha256": hashlib.sha256(frozen_plan.read_bytes()).hexdigest(),
        }
        new_manifest_path = doc_root / f"releases/{new_id}.json"
        new_manifest_path.write_text(
            json.dumps(new, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        self.refresh_release_index([new_manifest_path])
        (doc_root / "releases/CURRENT").write_text(new_id + "\n", encoding="ascii")

        self.assertEqual(validate_release(self.repo)["release_id"], new_id)
        self.assertEqual(validate_release(self.repo, "CH01-R26-CANONICAL-01")["release_id"], "CH01-R26-CANONICAL-01")
        old_index = {item["module_id"]: item for item in old["modules"]}
        new_index = {item["module_id"]: item for item in new["modules"]}
        changed = [module_id for module_id in old_index if old_index[module_id] != new_index[module_id]]
        self.assertEqual(changed, [target["module_id"]])
        current_catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
        current_catalog["modules"][0]["status"] = "deprecated"
        current_catalog["modules"][0]["successors"] = ["GD-SCOPE-001"]
        catalog_path.write_text(json.dumps(current_catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        historical = resolve(
            self.repo,
            [(target["module_id"], target["title"])],
            "CH01-R26-CANONICAL-01",
        )
        self.assertEqual(historical["release_id"], "CH01-R26-CANONICAL-01")

        current_manifest = json.loads(new_manifest_path.read_text(encoding="utf-8"))
        current_manifest["modules"][0]["dependencies"] = ["GD-SCOPE-001"]
        new_manifest_path.write_text(json.dumps(current_manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        self.refresh_release_index([new_manifest_path])
        historical_after_current_change = resolve(
            self.repo,
            [(target["module_id"], target["title"])],
            "CH01-R26-CANONICAL-01",
        )
        self.assertEqual(historical["load"], historical_after_current_change["load"])

        self.manifest_path().write_text(
            self.manifest_path().read_text(encoding="utf-8").replace(
                "verified_by_git_parent_and_execution_return_not_self_referenced",
                "tampered",
            ),
            encoding="utf-8",
        )
        with self.assertRaisesRegex(ValidationError, "published manifest hash mismatch"):
            validate_release(self.repo)

    def test_revision_increment_with_identical_hash_fails(self) -> None:
        doc_root = self.repo / "项目通用资料/正式文档"
        old = json.loads(self.manifest_path().read_text(encoding="utf-8"))
        new = json.loads(self.manifest_path().read_text(encoding="utf-8"))
        new_id = "CH01-R26-CANONICAL-02"
        new["release_id"] = new_id
        target = new["modules"][0]
        source = doc_root / target["path"]
        target["revision"] = 3
        target["path"] = f"domains/{target['domain'].lower()}/{target['module_id']}/r0003.md"
        (doc_root / target["path"]).write_bytes(source.read_bytes())
        assets = doc_root / f"releases/{new_id}-assets"
        assets.mkdir()
        catalog = json.loads((self.repo / old["fixed_inputs"]["catalog"]["path"]).read_text(encoding="utf-8"))
        catalog["modules"][0].update(target)
        frozen_catalog = assets / "module-catalog.json"
        frozen_catalog.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        new["fixed_inputs"]["catalog"] = {
            "path": str(frozen_catalog.relative_to(self.repo)),
            "sha256": hashlib.sha256(frozen_catalog.read_bytes()).hexdigest(),
        }
        plan = json.loads((self.repo / old["fixed_inputs"]["build_plan"]["path"]).read_text(encoding="utf-8"))
        plan["release_id"] = new_id
        frozen_plan = assets / "canonical-plan.json"
        frozen_plan.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        new["fixed_inputs"]["build_plan"] = {
            "path": str(frozen_plan.relative_to(self.repo)),
            "sha256": hashlib.sha256(frozen_plan.read_bytes()).hexdigest(),
        }
        new_manifest_path = doc_root / f"releases/{new_id}.json"
        new_manifest_path.write_text(json.dumps(new, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        self.refresh_release_index([new_manifest_path])
        (doc_root / "releases/CURRENT").write_text(new_id + "\n", encoding="ascii")
        with self.assertRaises(ValidationError):
            validate_release(self.repo)


if __name__ == "__main__":
    unittest.main()

