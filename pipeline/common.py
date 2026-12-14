"""Shared paths, config loading and tool discovery."""
from __future__ import annotations

import glob
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONTENT = ROOT / "content"
BUILD = ROOT / "build"
OUTPUT = ROOT / "output"
ENGINE = ROOT / "engine"
SECRETS = ROOT / "secrets"
BIN = ROOT / "bin"

SCENE_TYPES = {"black_hole", "supernova", "galaxy", "nebula", "planet", "signal", "dyson"}


def load_config() -> dict:
    return json.loads((ROOT / "config.json").read_text(encoding="utf-8"))


def list_topics() -> list[Path]:
    if not CONTENT.exists():
        return []
    return sorted(p for p in CONTENT.iterdir() if p.is_dir() and (p / "plan.json").exists())


def resolve_topic(name: str) -> Path:
    """Accept '01-black-hole', 'black-hole' or '1'."""
    topics = list_topics()
    for p in topics:
        if p.name == name:
            return p
    for p in topics:
        if p.name.split("-", 1)[-1] == name or p.name.startswith(name.zfill(2) + "-"):
            return p
    raise SystemExit(f"Không tìm thấy chủ đề '{name}'. Có: {', '.join(p.name for p in topics)}")


def load_plan(topic_dir: Path) -> dict:
    return json.loads((topic_dir / "plan.json").read_text(encoding="utf-8"))


def _works(exe: str) -> bool:
    try:
        return subprocess.run([exe, "-version"], capture_output=True, timeout=30).returncode == 0
    except Exception:
        return False


_ff_cache: dict[str, str] = {}


def find_ffmpeg(name: str = "ffmpeg") -> str:
    """Return a *working* ffmpeg/ffprobe (mise shims on this machine are broken, so every candidate is tested)."""
    if name in _ff_cache:
        return _ff_cache[name]
    local = os.environ.get("LOCALAPPDATA", "")
    cands: list[str] = []
    for pat in (
        str(BIN / "ffmpeg" / f"{name}.exe"),
        f"{local}/mise/installs/ffmpeg/*/Library/bin/{name}.exe",
        f"{local}/mise/installs/ffmpeg/*/bin/{name}.exe",
    ):
        cands += sorted(glob.glob(pat), reverse=True)
    which = shutil.which(name)
    if which:
        cands.append(which)
    for c in cands:
        if _works(c):
            _ff_cache[name] = c
            return c
    raise SystemExit(f"Không tìm thấy {name} chạy được. Cài ffmpeg hoặc thêm vào PATH.")


def find_godot() -> str:
    for pat in (str(BIN / "godot" / "Godot*console*.exe"), str(BIN / "godot" / "Godot*.exe")):
        hits = sorted(glob.glob(pat))
        if hits:
            return hits[0]
    exe = shutil.which("godot")
    if exe:
        return exe
    raise SystemExit("Không tìm thấy Godot. Tải Godot 4.x vào bin/godot/ (xem README).")


def run(cmd: list[str], **kw) -> subprocess.CompletedProcess:
    print("  $", " ".join(str(c) for c in cmd[:6]), "..." if len(cmd) > 6 else "")
    return subprocess.run([str(c) for c in cmd], check=True, **kw)


def ffprobe_duration(path: Path) -> float:
    out = subprocess.run(
        [find_ffmpeg("ffprobe"), "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
        check=True, capture_output=True, text=True,
    ).stdout.strip()
    return float(out)


def fix_console() -> None:
    try:
        sys.stdout.reconfigure(encoding="utf-8")  # type: ignore[attr-defined]
    except Exception:
        pass
