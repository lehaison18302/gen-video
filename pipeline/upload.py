"""YouTube upload via the official YouTube Data API v3 (OAuth 2.0, resumable upload)."""
from __future__ import annotations

import json
from datetime import datetime
from pathlib import Path

from common import OUTPUT, SECRETS, load_config, load_plan

SCOPES = ["https://www.googleapis.com/auth/youtube.upload"]
CLIENT_SECRET = SECRETS / "client_secret.json"
TOKEN = SECRETS / "token.json"


def get_credentials(interactive: bool = False):
    from google.auth.transport.requests import Request
    from google.oauth2.credentials import Credentials
    from google_auth_oauthlib.flow import InstalledAppFlow

    creds = None
    if TOKEN.exists():
        creds = Credentials.from_authorized_user_file(str(TOKEN), SCOPES)
    if creds and creds.valid:
        return creds
    if creds and creds.expired and creds.refresh_token:
        creds.refresh(Request())
    else:
        if not interactive:
            raise SystemExit("Chưa đăng nhập YouTube. Chạy:  python pipeline/run.py auth")
        if not CLIENT_SECRET.exists():
            raise SystemExit(f"Thiếu {CLIENT_SECRET}. Xem README mục 'Thiết lập YouTube'.")
        flow = InstalledAppFlow.from_client_secrets_file(str(CLIENT_SECRET), SCOPES)
        creds = flow.run_local_server(port=0, prompt="consent",
                                      authorization_prompt_message="Mở trình duyệt để cấp quyền upload...")
    SECRETS.mkdir(exist_ok=True)
    TOKEN.write_text(creds.to_json(), encoding="utf-8")
    return creds


def auth() -> None:
    get_credentials(interactive=True)
    print(f"Đã lưu token tại {TOKEN}. Từ giờ upload chạy tự động, không cần đăng nhập lại.")


def build_body(plan: dict, cfg: dict, privacy: str, publish_at: str | None) -> dict:
    yt, ycfg = plan["youtube"], cfg["youtube"]
    title = yt["title"]
    desc = yt.get("description", "").rstrip() + "\n\n" + ycfg.get("description_footer", "")
    tags = list(dict.fromkeys(yt.get("tags", []) + ycfg.get("default_tags", [])))
    status = {
        "privacyStatus": "private" if publish_at else privacy,
        "selfDeclaredMadeForKids": bool(ycfg.get("made_for_kids", False)),
    }
    if ycfg.get("contains_synthetic_media"):
        status["containsSyntheticMedia"] = True
    if publish_at:
        status["publishAt"] = publish_at  # RFC 3339, e.g. 2026-12-20T19:00:00+07:00
    return {
        "snippet": {"title": title[:100], "description": desc[:4900], "tags": tags,
                    "categoryId": str(ycfg.get("category_id", "27")),
                    "defaultLanguage": ycfg.get("default_language", "vi"),
                    "defaultAudioLanguage": ycfg.get("default_language", "vi")},
        "status": status,
    }


def upload(topic: Path, privacy: str | None = None, publish_at: str | None = None, force: bool = False) -> str:
    from googleapiclient.discovery import build
    from googleapiclient.http import MediaFileUpload

    cfg = load_config()
    record = topic / "upload.json"
    if record.exists() and not force:
        info = json.loads(record.read_text(encoding="utf-8"))
        print(f"Đã upload trước đó: https://youtu.be/{info['video_id']} (dùng --force để upload lại)")
        return info["video_id"]
    video = OUTPUT / f"{topic.name}.mp4"
    if not video.exists():
        raise SystemExit(f"Chưa có {video}. Chạy build trước.")
    plan = load_plan(topic)
    body = build_body(plan, cfg, privacy or cfg["youtube"]["privacy"], publish_at)
    yt = build("youtube", "v3", credentials=get_credentials(), cache_discovery=False)
    media = MediaFileUpload(str(video), mimetype="video/mp4", chunksize=8 * 1024 * 1024, resumable=True)
    req = yt.videos().insert(part="snippet,status", body=body, media_body=media)
    resp = None
    while resp is None:
        status, resp = req.next_chunk()
        if status:
            print(f"  upload {int(status.progress() * 100)}%")
    vid = resp["id"]
    record.write_text(json.dumps({"video_id": vid, "privacy": body["status"]["privacyStatus"],
                                  "publish_at": publish_at, "uploaded_at": datetime.now().isoformat()},
                                 indent=2), encoding="utf-8")
    print(f"Upload xong: https://youtu.be/{vid}  ({body['status']['privacyStatus']})")
    return vid
