"""Mechanical helpers for isolating historical immutable-release tests."""

from __future__ import annotations

import json
import shutil
from pathlib import Path


R37 = "CH01-R37-HERO-SYSTEM-DESIGN-01"
R38 = "CH01-R38-WINDOW-ROLE-RESEARCH-ROUTING-01"
R39 = "CH01-R39-VALIDATION-HARNESS-PREFLIGHT-01"
R40 = "CH01-R40-TASK-USAGE-BUDGET-PAUSE-01"
R41 = "CH01-R41-HERO-SKILL-MANUAL-WINDOW-01"
R42 = "CH01-R42-RETURN-EXIT-FIRST-VERSION-01"
R43 = "CH01-R43-RETURN-EXIT-RESULT-PAGE-RETURN-01"
R44 = "CH01-R44-STATUS-META-DRAFT-DESIGN-01"
R45 = "CH01-R45-HIGH-IMPACT-UNCERTAINTY-THREE-WAY-REVIEW-01"
R46 = "CH01-R46-VALIDATION-EXECUTION-CONTRACT-CONSOLIDATION-01"
R47 = "CH01-R47-ROGUE-STATUS-D3-TRANSACTIONAL-ROUTE-01"
R48 = "CH01-R48-ROGUE-STATUS-D3-CONTRACT-HARDENING-01"
R49 = "CH01-R49-ROGUE-STATUS-D4A-MOUSE-PLAYER-REACHABILITY-01"
R50 = "CH01-R50-ROGUE-STATUS-D4A-VALIDATION-CHAIN-HARDENING-01"
R51 = "CH01-R51-CANONICAL-TRUTH-VALIDATION-RECOVERY-01"
R52 = "CH01-R52-DYNAMIC-STATUS-VALIDATOR-DECOUPLING-01"
R53 = "CH01-R53-RETURN-EXIT-INDEPENDENT-VALIDATION-RECOVERY-01"
R54 = "CH01-R54-RETURN-EXIT-PRODUCT-MATRIX-AUTHORIZED-LAYOUT-01"
R55 = "CH01-R55-RETURN-EXIT-HARNESS-REHABILITATION-01"
R56 = "CH01-R56-RETURN-EXIT-QUALIFIED-PRODUCT-RECOVERY-01"
R57 = "CH01-R57-RETURN-EXIT-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01"
R58 = "CH01-R58-RETURN-EXIT-PAUSE-CANCEL-ORACLE-RECOVERY-01"
R59 = "CH01-R59-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-RECOVERY-01"
R60 = "CH01-R60-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-RECOVERY-01"
R61 = "CH01-R61-RETURN-EXIT-960-HIT-PATH-DIAGNOSTIC-RECOVERY-01"
R62 = "CH01-R62-RETURN-EXIT-HIT-TEST-RUNTIME-QUALIFICATION-RECOVERY-01"
R63 = "CH01-R63-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-RECOVERY-01"
R64 = "CH01-R64-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-RECOVERY-01"
R65 = "CH01-R65-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-RECOVERY-01"
R66 = "CH01-R66-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-01"
R67 = "CH01-R67-RETURN-EXIT-LOBBY-CANCEL-INPUT-DIAGNOSTIC-01"
R68 = "CH01-R68-RETURN-EXIT-LOBBY-CANCEL-QUALIFICATION-VIEWPORT-SIGNAL-RECOVERY-01"


R69 = "CH01-R69-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-RECOVERY-01"
R70 = "CH01-R70-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-SPEC-CHAIN-RECOVERY-01"
R71 = "CH01-R71-CANONICAL-BASELINE-HYGIENE-RECOVERY-01"
R72 = "CH01-R72-CODEX-GPT6-MODEL-ROUTING-01"
R73 = "CH01-R73-AUTHORIZED-INTERNAL-PROGRESSION-01"


def strip_r73(repo: Path) -> None:
    """Isolate historical R72 fixtures; never touch a real repository."""
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R73)
    module = doc_root / "domains/gov/GOV-CLOSEOUT-001/r0007.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R72}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R72 + "\n", encoding="ascii")


def strip_r72(repo: Path) -> None:
    """Isolate historical R71 tests from the new R72 release."""
    strip_r73(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R72)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0029.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R71}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R71 + "\n", encoding="ascii")


def strip_r71(repo: Path) -> None:
    """Isolate historical R70 tests from the new R71 release."""
    strip_r72(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R71)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0028.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R70}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R70 + "\n", encoding="ascii")


def strip_r70(repo: Path) -> None:
    """Isolate historical tests from the new R70 release."""
    strip_r71(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R70)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0027.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R69}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R69 + "\n", encoding="ascii")


def strip_r69(repo: Path) -> None:
    """Isolate historical tests from the new R69 release."""
    strip_r70(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R69)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0026.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R68}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R68 + "\n", encoding="ascii")


def strip_r68(repo: Path) -> None:
    """Isolate R67 fixtures from the new R68 release."""
    strip_r69(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R68)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0025.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R67}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R67 + "\n", encoding="ascii")


def strip_r67(repo: Path) -> None:
    """Remove R67-only assets and revision from a copied R66 fixture."""
    strip_r68(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R67)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0024.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R66}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R66 + "\n", encoding="ascii")


def strip_r66(repo: Path) -> None:
    """Remove R66-only assets and revision from a copied R65 fixture."""

    strip_r67(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R66)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0023.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R65}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R65 + "\n", encoding="ascii")


def strip_r65(repo: Path) -> None:
    """Remove R65-only assets and revision from a copied R64 fixture."""

    strip_r66(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R65)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0022.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R64}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R64 + "\n", encoding="ascii")


def strip_r64(repo: Path) -> None:
    """Remove R64-only assets and revision from a copied R63 fixture."""

    strip_r65(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R64)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0021.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R63}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R63 + "\n", encoding="ascii")


def strip_r63(repo: Path) -> None:
    """Remove R63-only assets and revisions from a copied R62 fixture."""

    strip_r64(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R63)
    for module in (
        doc_root / "domains/gd/GD-RUN-FLOW-001/r0007.md",
        doc_root / "domains/gd/GD-RESULTS-001/r0004.md",
        doc_root / "domains/eng/ENG-ARCH-001/r0010.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0020.md",
    ):
        if module.exists():
            module.unlink()
    parent_catalog = doc_root / f"releases/{R62}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R62 + "\n", encoding="ascii")


def strip_r62(repo: Path) -> None:
    """Remove R62-only assets and revision from a copied R61 fixture."""

    strip_r63(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R62)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0019.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R61}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R61 + "\n", encoding="ascii")
    handoff = repo / "项目通用资料/项目记忆/策划中枢交接包.md"
    if handoff.exists():
        handoff.write_text(
            handoff.read_text(encoding="utf-8")
            .replace("当前R62（第62版正式发布）合同任务是唯一活动任务", "当前R61（第61版正式发布）合同任务是唯一活动任务")
            .replace("R62在仅快进合入前仍是候选", "R61在仅快进合入前仍是候选"),
            encoding="utf-8",
        )


def strip_r61(repo: Path) -> None:
    """Remove R61-only assets and revision from a copied R60 fixture."""

    strip_r62(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R61)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0018.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R60}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R60 + "\n", encoding="ascii")


def strip_r60(repo: Path) -> None:
    """Remove R60-only assets and revision from a copied R59 fixture."""

    strip_r61(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R60)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0017.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R59}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R59 + "\n", encoding="ascii")


def strip_r59(repo: Path) -> None:
    """Remove R59-only assets and revision from a copied R58 fixture."""

    strip_r60(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R59)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0016.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R58}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R58 + "\n", encoding="ascii")


def strip_r58(repo: Path) -> None:
    """Remove R58-only assets and revision from a copied R57 fixture."""

    strip_r59(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R58)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0015.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R57}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R57 + "\n", encoding="ascii")
    status_path = repo / "项目通用资料/项目记忆/当前状态.md"
    if status_path.exists():
        status_path.write_text(
            status_path.read_text(encoding="utf-8").replace(
                "当前长期合同由R58（第58版正式发布）继承",
                "当前长期合同由R57（第57版正式发布）继承",
            ),
            encoding="utf-8",
        )


def _remove_release(repo: Path, release_id: str) -> None:
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    assets = releases / f"{release_id}-assets"
    manifest = releases / f"{release_id}.json"
    if assets.exists():
        shutil.rmtree(assets)
    if manifest.exists():
        manifest.unlink()
    index_path = releases / "release-index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    index["releases"] = [item for item in index["releases"] if item["release_id"] != release_id]
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def strip_r57(repo: Path) -> None:
    """Remove R57-only assets and revision from a copied R56 fixture."""

    strip_r58(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R57)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0014.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R56}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R56 + "\n", encoding="ascii")
    status_path = repo / "项目通用资料/项目记忆/当前状态.md"
    if status_path.exists():
        status_path.write_text(
            status_path.read_text(encoding="utf-8").replace(
                "当前长期合同由R57（第57版正式发布）继承",
                "当前长期合同由R56（第56版正式发布）继承",
            ),
            encoding="utf-8",
        )


def strip_r56(repo: Path) -> None:
    """Remove R57 and R56 assets and revisions from a copied R55 fixture."""

    strip_r57(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R56)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0013.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R55}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R55 + "\n", encoding="ascii")


def strip_r55(repo: Path) -> None:
    """Remove R56 and R55 assets and revisions from a copied R54 fixture."""

    strip_r56(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R55)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0012.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R54}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R54 + "\n", encoding="ascii")


def strip_r54(repo: Path) -> None:
    """Remove R55 and R54 assets and revisions from a copied R53 fixture."""

    strip_r55(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R54)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0011.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R53}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R53 + "\n", encoding="ascii")


def strip_r53(repo: Path) -> None:
    """Remove R55 through R53 assets and revisions from a copied R52 fixture."""

    strip_r54(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R53)
    for path in (
        doc_root / "domains/eng/ENG-ARCH-001/r0009.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0010.md",
    ):
        if path.exists():
            path.unlink()
    parent_catalog = doc_root / f"releases/{R52}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R52 + "\n", encoding="ascii")


def strip_r52(repo: Path) -> None:
    """Remove R55 through R52 assets and revisions from a copied R51 fixture."""

    strip_r53(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R52)
    module = doc_root / "domains/gov/GOV-DOC-SYNC-001/r0003.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R51}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")
    (doc_root / "releases/CURRENT").write_text(R51 + "\n", encoding="ascii")


def strip_r51(repo: Path) -> None:
    """Remove R55 through R51 assets and revisions from a copied R50 fixture."""

    strip_r52(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R51)
    for path in (
        doc_root / "domains/gd/GD-RESULTS-001/r0003.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0009.md",
    ):
        if path.exists():
            path.unlink()
    parent_catalog = doc_root / f"releases/{R50}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")


def strip_r50(repo: Path) -> None:
    """Remove R50-only assets and revision from a copied R49 fixture."""

    strip_r51(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R50)
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0008.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R49}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")


def strip_r49(repo: Path) -> None:
    """Remove R49-only assets and revisions from a copied R48 fixture."""

    strip_r50(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R49)
    for path in (
        doc_root / "domains/gd/GD-ROGUE-STATUS-001/r0003.md",
        doc_root / "domains/gd/GD-RUN-FLOW-001/r0006.md",
        doc_root / "domains/eng/ENG-ARCH-001/r0008.md",
        doc_root / "domains/eng/ENG-STATUS-001/r0006.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0007.md",
    ):
        if path.exists():
            path.unlink()
    parent_catalog = doc_root / f"releases/{R48}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")


def strip_r48(repo: Path) -> None:
    """Remove R48-only assets and revisions from a copied R47 fixture."""

    strip_r49(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R48)
    for path in (
        doc_root / "domains/eng/ENG-ARCH-001/r0007.md",
        doc_root / "domains/eng/ENG-STATUS-001/r0005.md",
    ):
        if path.exists():
            path.unlink()
    parent_catalog = doc_root / f"releases/{R47}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")


def strip_r47(repo: Path) -> None:
    """Remove R47-only assets and revisions from a copied R46 fixture."""

    strip_r48(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R47)
    for path in (
        doc_root / "domains/gd/GD-ROGUE-STATUS-001/r0002.md",
        doc_root / "domains/eng/ENG-STATUS-001/r0004.md",
        doc_root / "domains/eng/ENG-ARCH-001/r0006.md",
    ):
        if path.exists():
            path.unlink()
    parent_catalog = doc_root / f"releases/{R46}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")


def strip_r46(repo: Path) -> None:
    """Remove R46-only assets and revisions from a copied R45 fixture."""

    strip_r47(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R46)
    for path in (
        doc_root / "domains/gov/GOV-CLOSEOUT-001/r0006.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0006.md",
    ):
        if path.exists():
            path.unlink()
    parent_catalog = doc_root / f"releases/{R45}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")


def strip_r45(repo: Path) -> None:
    """Remove R45-only assets and revision from a copied R44 fixture."""

    strip_r46(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R45)
    module = doc_root / "domains/gov/GOV-CLOSEOUT-001/r0005.md"
    if module.exists():
        module.unlink()
    parent_catalog = doc_root / f"releases/{R44}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")


def strip_r44(repo: Path) -> None:
    """Remove R45 and R44 assets, modules, and revisions from a copied fixture."""

    strip_r45(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R44)
    for path in (
        doc_root / "domains/gd/GD-ROGUE-STATUS-001",
        doc_root / "domains/gd/GD-RUN-FLOW-001/r0005.md",
        doc_root / "domains/gd/GD-FUTURE-001/r0006.md",
        doc_root / "domains/gd/GD-STATUS-001/r0003.md",
        doc_root / "domains/eng/ENG-ARCH-001/r0005.md",
        doc_root / "domains/eng/ENG-ROADMAP-001/r0004.md",
        doc_root / "domains/eng/ENG-STATUS-001/r0003.md",
    ):
        if path.is_dir():
            shutil.rmtree(path)
        elif path.exists():
            path.unlink()
    parent_catalog = doc_root / f"releases/{R43}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")


def strip_r43(repo: Path) -> None:
    """Remove R44 and R43 changes from a copied R42 historical fixture."""

    strip_r44(repo)
    doc_root = repo / "项目通用资料/正式文档"
    _remove_release(repo, R43)
    for path in (
        doc_root / "domains/gd/GD-LOBBY-001/r0006.md",
        doc_root / "domains/gd/GD-RUN-FLOW-001/r0004.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0005.md",
    ):
        if path.exists():
            path.unlink()
    parent_catalog = doc_root / f"releases/{R42}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")


def strip_r42(repo: Path) -> None:
    """Remove R42-only assets and revisions from a copied historical fixture."""

    strip_r43(repo)

    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    assets = releases / f"{R42}-assets"
    manifest = releases / f"{R42}.json"
    if assets.exists():
        shutil.rmtree(assets)
    if manifest.exists():
        manifest.unlink()
    for path in (
        doc_root / "domains/gd/GD-LOBBY-001/r0005.md",
        doc_root / "domains/gd/GD-RUN-FLOW-001/r0003.md",
    ):
        if path.exists():
            path.unlink()
    index_path = releases / "release-index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    index["releases"] = [item for item in index["releases"] if item["release_id"] != R42]
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    parent_catalog = releases / f"{R41}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")


def strip_r41(repo: Path) -> None:
    """Remove R41-only assets and revisions from a copied historical fixture."""

    strip_r42(repo)

    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    assets = releases / f"{R41}-assets"
    manifest = releases / f"{R41}.json"
    if assets.exists():
        shutil.rmtree(assets)
    if manifest.exists():
        manifest.unlink()
    module = doc_root / "domains/gd/GD-HERO-001/r0004.md"
    if module.exists():
        module.unlink()
    index_path = releases / "release-index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    index["releases"] = [item for item in index["releases"] if item["release_id"] != R41]
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    parent_catalog = releases / f"{R40}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")


def strip_r40(repo: Path) -> None:
    """Remove R40-only assets and revisions from a copied historical fixture."""

    strip_r41(repo)

    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    assets = releases / f"{R40}-assets"
    manifest = releases / f"{R40}.json"
    if assets.exists():
        shutil.rmtree(assets)
    if manifest.exists():
        manifest.unlink()
    module = doc_root / "domains/gov/GOV-CLOSEOUT-001/r0004.md"
    if module.exists():
        module.unlink()
    index_path = releases / "release-index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    index["releases"] = [item for item in index["releases"] if item["release_id"] != R40]
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    parent_catalog = releases / f"{R39}-assets/module-catalog.json"
    if parent_catalog.exists():
        shutil.copy2(parent_catalog, doc_root / "catalog/module-catalog.json")


def strip_r39(repo: Path) -> None:
    """Remove R39-only assets and revisions from a copied historical fixture."""

    strip_r40(repo)

    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    assets = releases / f"{R39}-assets"
    manifest = releases / f"{R39}.json"
    if assets.exists():
        shutil.rmtree(assets)
    if manifest.exists():
        manifest.unlink()
    module = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0004.md"
    if module.exists():
        module.unlink()
    index_path = releases / "release-index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    index["releases"] = [item for item in index["releases"] if item["release_id"] != R39]
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def strip_r38(repo: Path) -> None:
    """Remove R38-only assets and revisions from a copied historical fixture."""

    strip_r39(repo)

    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    assets = releases / f"{R38}-assets"
    manifest = releases / f"{R38}.json"
    if assets.exists():
        shutil.rmtree(assets)
    if manifest.exists():
        manifest.unlink()
    for path in (
        doc_root / "domains/gov/GOV-WINDOWS-001/r0004.md",
        doc_root / "domains/gov/GOV-DESIGN-REVIEW-001/r0003.md",
    ):
        if path.exists():
            path.unlink()
    index_path = releases / "release-index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    index["releases"] = [item for item in index["releases"] if item["release_id"] != R38]
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def strip_r37(repo: Path) -> None:
    """Remove R37-only assets and revisions from a copied historical fixture."""

    strip_r38(repo)

    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    assets = releases / f"{R37}-assets"
    manifest = releases / f"{R37}.json"
    if assets.exists():
        shutil.rmtree(assets)
    if manifest.exists():
        manifest.unlink()
    for path in (
        doc_root / "domains/gd/GD-HERO-001/r0003.md",
        doc_root / "domains/gd/GD-FUTURE-001/r0005.md",
        doc_root / "domains/gd/GD-LOBBY-001/r0004.md",
    ):
        if path.exists():
            path.unlink()
    index_path = releases / "release-index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    index["releases"] = [item for item in index["releases"] if item["release_id"] != R37]
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

