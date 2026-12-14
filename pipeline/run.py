"""Command line entry point:  python pipeline/run.py <command> ..."""
from __future__ import annotations

import argparse
import importlib.util
import json
import sys

from common import BUILD, OUTPUT, ROOT, fix_console, find_ffmpeg, find_godot, list_topics, resolve_topic


def cmd_list(_a) -> None:
    for p in list_topics():
        plan = json.loads((p / "plan.json").read_text(encoding="utf-8"))
        built = (OUTPUT / f"{p.name}.mp4").exists()
        up = (p / "upload.json")
        vid = json.loads(up.read_text(encoding="utf-8"))["video_id"] if up.exists() else "-"
        print(f"{p.name:28} cảnh={len(plan['scenes'])}  video={'có' if built else 'chưa'}  youtube={vid}")


def cmd_build(a) -> None:
    from build import build
    targets = list_topics() if a.topic == "all" else [resolve_topic(a.topic)]
    for t in targets:
        build(t, only=a.only, scale=a.scale, force=a.force)


def cmd_preview(a) -> None:
    from build import contact_sheet
    print("=>", contact_sheet(resolve_topic(a.topic)))


def cmd_plan_md(a) -> None:
    from plan_tools import write_plan_md
    for t in (list_topics() if a.topic == "all" else [resolve_topic(a.topic)]):
        write_plan_md(t)
        print("plan.md:", t.name)


def cmd_ideate(a) -> None:
    from plan_tools import ideate
    ideate(a.topic, a.slug)


def cmd_auth(_a) -> None:
    from upload import auth
    auth()


def cmd_upload(a) -> None:
    from upload import upload
    upload(resolve_topic(a.topic), privacy=a.privacy, publish_at=a.publish_at, force=a.force)


def cmd_auto(a) -> None:
    """Build + upload the next topic that has not been uploaded yet."""
    from build import build
    from upload import upload
    for t in list_topics():
        if (t / "upload.json").exists():
            continue
        build(t)
        upload(t, privacy=a.privacy)
        return
    print("Không còn chủ đề nào chưa upload. Hãy thêm plan mới (ideate) vào content/.")


def cmd_doctor(_a) -> None:
    ok = True
    for name, fn in (("ffmpeg", find_ffmpeg), ("godot", find_godot)):
        try:
            print(f"[ok] {name}: {fn()}")
        except SystemExit as e:
            ok = False
            print(f"[!!] {name}: {e}")
    for mod in ("numpy", "scipy", "PIL", "requests", "edge_tts", "googleapiclient", "google_auth_oauthlib"):
        if importlib.util.find_spec(mod):
            print(f"[ok] python:{mod}")
        else:
            ok = False
            print(f"[!!] python:{mod}  -> pip install -r requirements.txt")
    from upload import CLIENT_SECRET, TOKEN
    print(f"[{'ok' if CLIENT_SECRET.exists() else '..'}] YouTube client_secret.json")
    print(f"[{'ok' if TOKEN.exists() else '..'}] YouTube token.json (đã đăng nhập)")
    sys.exit(0 if ok else 1)


def main() -> None:
    fix_console()
    ap = argparse.ArgumentParser(prog="run.py")
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list", help="liệt kê chủ đề").set_defaults(fn=cmd_list)
    sub.add_parser("doctor", help="kiểm tra môi trường").set_defaults(fn=cmd_doctor)
    sub.add_parser("auth", help="đăng nhập YouTube (1 lần)").set_defaults(fn=cmd_auth)
    p = sub.add_parser("build", help="tạo video từ plan")
    p.add_argument("topic", help="tên thư mục, slug, số thứ tự hoặc 'all'")
    p.add_argument("--only", choices=["audio", "render", "compose"])
    p.add_argument("--scale", type=float, default=1.0, help="0.5 = render nửa độ phân giải (thử nhanh)")
    p.add_argument("--force", action="store_true", help="render lại toàn bộ frame")
    p.set_defaults(fn=cmd_build)
    p = sub.add_parser("preview", help="ảnh contact-sheet mỗi cảnh (nhanh, độ phân giải thấp)")
    p.add_argument("topic")
    p.set_defaults(fn=cmd_preview)
    p = sub.add_parser("plan-md", help="sinh lại plan.md từ plan.json")
    p.add_argument("topic", nargs="?", default="all")
    p.set_defaults(fn=cmd_plan_md)
    p = sub.add_parser("ideate", help="nhờ Gemini viết plan mới")
    p.add_argument("topic")
    p.add_argument("--slug")
    p.set_defaults(fn=cmd_ideate)
    p = sub.add_parser("upload", help="upload video đã build lên YouTube")
    p.add_argument("topic")
    p.add_argument("--privacy", choices=["private", "unlisted", "public"])
    p.add_argument("--publish-at", help="hẹn giờ công khai, vd 2026-12-20T19:00:00+07:00")
    p.add_argument("--force", action="store_true")
    p.set_defaults(fn=cmd_upload)
    p = sub.add_parser("auto", help="build + upload chủ đề kế tiếp chưa đăng")
    p.add_argument("--privacy", choices=["private", "unlisted", "public"])
    p.set_defaults(fn=cmd_auto)
    a = ap.parse_args()
    a.fn(a)


if __name__ == "__main__":
    main()
