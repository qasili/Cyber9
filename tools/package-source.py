#!/usr/bin/env python3
"""Create a clean Cyber9 source archive for Windows launcher embedding."""
from __future__ import annotations

from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo
import os

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "Cyber9-local.zip"
EXCLUDED_DIRS = {
    ".git", ".next", "node_modules", "out", "coverage", "__pycache__",
    ".pytest_cache", ".mypy_cache", ".ruff_cache", "backups", "transcripts",
}
EXCLUDED_FILES = {
    ".env", "Cyber9-local.zip", ".DS_Store", "Thumbs.db", "desktop.ini",
}


def should_skip(path: Path) -> bool:
    rel = path.relative_to(ROOT)
    if any(part in EXCLUDED_DIRS for part in rel.parts):
        return True
    if path.name in EXCLUDED_FILES:
        return True
    if path.name.startswith(".env.") and path.name != ".env.example":
        return True
    if path.suffix in {".pyc", ".pyo", ".tmp", ".bak"}:
        return True
    if rel.parts and rel.parts[0] in {"data", "keys", "backups"}:
        return True
    # The archive is embedded in the launcher only during its build and must
    # never recursively include itself or a previously built executable.
    if path.name.lower() in {"cyber9.exe", "cyber9-local.zip"}:
        return True
    return False


def main() -> None:
    files = [p for p in ROOT.rglob("*") if p.is_file() and not should_skip(p)]
    with ZipFile(OUTPUT, "w", compression=ZIP_DEFLATED, compresslevel=8) as archive:
        for path in sorted(files):
            rel = Path("Cyber9") / path.relative_to(ROOT)
            info = ZipInfo(rel.as_posix())
            info.compress_type = ZIP_DEFLATED
            stat = path.stat()
            mode = stat.st_mode & 0o777
            info.external_attr = (mode & 0xFFFF) << 16
            info.date_time = (2026, 12, 19, 12, 0, 0)
            archive.writestr(info, path.read_bytes())
    print(f"Created {OUTPUT} with {len(files)} files ({OUTPUT.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
