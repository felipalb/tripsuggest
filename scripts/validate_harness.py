#!/usr/bin/env python3
"""Harness validator — enforces .harness/ rules with agent-legible errors.

Stdlib only (no pyyaml): structural checks use regex/path logic so the gate
runs on any Python 3.9+. Exit 0 = harness coherent; exit 1 = violations
(each printed with what/why/fix/where, per .harness/enforcement.yml).
"""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ERRORS: list[str] = []
WARNINGS: list[str] = []

SKIP_DIRS = {
    ".git", ".venv", "__pycache__", ".claude", ".specify", "node_modules",
    "TripSuggest.xcodeproj", ".pytest_cache", "DerivedData",
}


def fail(msg: str) -> None:
    ERRORS.append(msg)


def warn(msg: str) -> None:
    WARNINGS.append(msg)


def iter_files(base: Path, suffix: str):
    for path in base.rglob(f"*{suffix}"):
        if any(part in SKIP_DIRS for part in path.parts):
            continue
        yield path


# --- 1. Knowledge layer: required files + AGENTS.md size -------------------

REQUIRED_PATHS = [
    "AGENTS.md",
    "ARCHITECTURE.md",
    "DECISIONS.md",
    ".specify/memory/constitution.md",
    "specs/001-trip-itinerary-mvp/plan.md",
    ".harness/config.yml",
    ".harness/domains.yml",
    ".harness/principles.yml",
    ".harness/enforcement.yml",
    ".harness/quality.yml",
    ".harness/knowledge.yml",
    "docs/design-docs/index.md",
    "docs/design-docs/core-beliefs.md",
    "docs/product-specs/index.md",
    "docs/exec-plans/active/index.md",
    "docs/exec-plans/tech-debt-tracker.md",
    "docs/PRODUCT_SENSE.md",
    "docs/AI_ROUTING.md",
]


def check_required_paths() -> None:
    for rel in REQUIRED_PATHS:
        if not (ROOT / rel).exists():
            fail(
                f"missing required harness file: {rel}. Why: AGENTS.md/knowledge.yml "
                f"route agents here. Fix: restore the file or update the references."
            )
    agents = ROOT / "AGENTS.md"
    if agents.exists():
        lines = len(agents.read_text().splitlines())
        if lines > 120:
            warn(
                f"AGENTS.md is {lines} lines (target ≤ ~100). Why: it is a routing "
                f"table, not an encyclopedia. Fix: move depth into docs/ and link."
            )


# --- 2. Markdown links resolve ---------------------------------------------

LINK_RE = re.compile(r"\]\((?!https?://|mailto:|#)([^)#\s]+)(?:#[^)]*)?\)")


def check_markdown_links() -> None:
    md_files = [ROOT / "AGENTS.md", ROOT / "ARCHITECTURE.md", ROOT / "DECISIONS.md"]
    md_files += list(iter_files(ROOT / "docs", ".md"))
    for md in md_files:
        if not md.exists():
            continue
        for target in LINK_RE.findall(md.read_text()):
            resolved = (md.parent / target).resolve()
            if not resolved.exists():
                fail(
                    f"{md.relative_to(ROOT)} links to missing path '{target}'. "
                    f"Why: broken routing strands agents. Fix: correct the link or "
                    f"restore the target."
                )


# --- 3. iOS Domain purity ---------------------------------------------------

DOMAIN_BANNED = ["SwiftUI", "FoundationModels", "Observation", "Security", "UIKit"]


def check_domain_purity() -> None:
    domain = ROOT / "ios/TripSuggest/Domain"
    for swift in iter_files(domain, ".swift"):
        text = swift.read_text()
        for banned in DOMAIN_BANNED:
            if re.search(rf"^\s*import\s+{banned}\b", text, re.MULTILINE):
                fail(
                    f"{swift.relative_to(ROOT)} imports {banned}, violating Domain "
                    f"purity (Constitution II). Fix: move framework code to Data/ or "
                    f"Presentation/, or invert with a protocol seam. "
                    f"See: ARCHITECTURE.md#layer-rules."
                )


# --- 4. FoundationModels allowlist ------------------------------------------

FM_ALLOWED = {
    "ios/TripSuggest/Data/AI/LocalAIAvailability.swift",
    "ios/TripSuggest/Data/AI/LocalItineraryGenerator.swift",
}


def check_foundation_models_gating() -> None:
    for swift in iter_files(ROOT / "ios", ".swift"):
        rel = str(swift.relative_to(ROOT))
        text = swift.read_text()
        if "FoundationModels" not in text:
            continue
        if rel not in FM_ALLOWED:
            fail(
                f"{rel} references FoundationModels outside the allowlist. Why: "
                f"breaks the iOS 17 baseline (Constitution I). Fix: use the "
                f"ItineraryGenerating/LocalAIAvailability seams. See: docs/AI_ROUTING.md."
            )
            continue
        if "#if canImport(FoundationModels)" not in text:
            fail(
                f"{rel} uses FoundationModels without '#if canImport' gating. "
                f"Fix: wrap all FoundationModels code in the conditional block."
            )


# --- 5. Backend layering -----------------------------------------------------


def check_backend_layering() -> None:
    for py in iter_files(ROOT / "backend/app/routes", ".py"):
        text = py.read_text()
        if re.search(r"^\s*(from|import)\s+app\.db\.models\b", text, re.MULTILINE):
            fail(
                f"{py.relative_to(ROOT)} imports app.db.models, violating "
                f"routes→services→db layering. Fix: extend services/trip_store.py. "
                f"See: ARCHITECTURE.md#layer-rules."
            )


# --- 6. Banned Gemini model ids ----------------------------------------------

BANNED_MODELS = ["gemini-1.5", "gemini-2.0"]


def check_model_pins() -> None:
    code_files = list(iter_files(ROOT / "backend/app", ".py"))
    code_files += list(iter_files(ROOT / "ios/TripSuggest", ".swift"))
    code_files += [ROOT / "infra/docker-compose.yml", ROOT / "backend/.env.example"]
    for path in code_files:
        if not path.exists():
            continue
        text = path.read_text()
        for banned in BANNED_MODELS:
            if banned in text:
                fail(
                    f"{path.relative_to(ROOT)} contains banned model id pattern "
                    f"'{banned}'. Why: unavailable Flash families fail at runtime "
                    f"(D-002). Fix: use settings.gemini_model_flash / "
                    f"GEMINI_MODEL_FLASH env."
                )


# --- 7. No tracked .env files -------------------------------------------------


def check_no_tracked_env() -> None:
    try:
        out = subprocess.run(
            ["git", "ls-files"], cwd=ROOT, capture_output=True, text=True, check=True
        ).stdout
    except Exception:
        warn("git ls-files unavailable — skipped tracked-.env check.")
        return
    for line in out.splitlines():
        name = Path(line).name
        if name == ".env" or (name.startswith(".env.") and name != ".env.example"):
            fail(
                f"tracked secret file: {line}. Why: credentials must never be "
                f"committed. Fix: git rm --cached '{line}' and document variables "
                f"in backend/.env.example."
            )


# --- 8. File size limits -------------------------------------------------------


def check_file_sizes() -> None:
    for base, suffix in [(ROOT / "backend/app", ".py"), (ROOT / "ios/TripSuggest", ".swift")]:
        for path in iter_files(base, suffix):
            lines = len(path.read_text().splitlines())
            if lines > 1000:
                fail(
                    f"{path.relative_to(ROOT)} has {lines} lines (hard limit 1000). "
                    f"Fix: split along responsibility seams."
                )
            elif lines > 650:
                warn(
                    f"{path.relative_to(ROOT)} has {lines} lines (soft limit 650) — "
                    f"split at the next natural change."
                )


# --- main -----------------------------------------------------------------------


def main() -> int:
    checks = [
        check_required_paths,
        check_markdown_links,
        check_domain_purity,
        check_foundation_models_gating,
        check_backend_layering,
        check_model_pins,
        check_no_tracked_env,
        check_file_sizes,
    ]
    for check in checks:
        check()

    for message in WARNINGS:
        print(f"⚠️  {message}")
    for message in ERRORS:
        print(f"❌ {message}")

    if ERRORS:
        print(f"\nharness: {len(ERRORS)} error(s), {len(WARNINGS)} warning(s)")
        return 1
    print(f"✅ harness coherent ({len(WARNINGS)} warning(s))")
    return 0


if __name__ == "__main__":
    sys.exit(main())
