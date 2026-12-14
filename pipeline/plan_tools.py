"""Plan validation, human-readable plan.md generation and Gemini-assisted ideation."""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
from pathlib import Path

import requests

from common import CONTENT, SCENE_TYPES, SECRETS, list_topics, load_config, load_plan


def validate(plan: dict) -> list[str]:
    errs: list[str] = []
    for key in ("slug", "title", "scenes", "youtube"):
        if key not in plan:
            errs.append(f"thiếu trường '{key}'")
    for i, sc in enumerate(plan.get("scenes", []), 1):
        if sc.get("type") not in SCENE_TYPES:
            errs.append(f"scene {i}: type '{sc.get('type')}' không hợp lệ (chọn: {sorted(SCENE_TYPES)})")
        if not str(sc.get("narration", "")).strip():
            errs.append(f"scene {i}: thiếu narration")
    yt = plan.get("youtube", {})
    if len(yt.get("title", "")) > 100:
        errs.append("youtube.title dài hơn 100 ký tự")
    return errs


def plan_to_md(plan: dict) -> str:
    L = [f"# {plan['title']}", ""]
    L.append(f"- **Chủ đề:** {plan.get('topic', '')}")
    L.append(f"- **Không khí âm nhạc:** {plan.get('mood', 'dark')}")
    L.append(f"- **Số cảnh:** {len(plan['scenes'])}")
    L.append("")
    if plan.get("hook"):
        L += [f"> **Hook:** {plan['hook']}", ""]
    L.append("## Kịch bản từng cảnh")
    L.append("")
    for i, sc in enumerate(plan["scenes"], 1):
        L.append(f"### Cảnh {i} — `{sc['type']}`")
        L.append(f"**Lời đọc:** {sc['narration']}")
        L.append("")
        if sc.get("note"):
            L.append(f"*Ghi chú dựng:* {sc['note']}")
            L.append("")
        for ov in sc.get("overlays", []):
            L.append(f"- Chữ lớn: **{ov['text']}** (từ {ov.get('at', 0)}s, {ov.get('dur', 3)}s)")
        for fx in sc.get("sfx", []):
            L.append(f"- SFX: {fx['type']}")
        L.append(f"- Tham số engine: `{json.dumps(sc.get('params', {}), ensure_ascii=False)}`")
        L.append("")
    if plan.get("facts"):
        L.append("## Nguồn / fact cần kiểm chứng")
        L += [f"- {f}" for f in plan["facts"]]
        L.append("")
    yt = plan["youtube"]
    L += ["## YouTube", f"**Tiêu đề:** {yt['title']}", "", yt.get("description", ""), "",
          "**Tags:** " + ", ".join(yt.get("tags", [])), ""]
    return "\n".join(L)


def write_plan_md(topic_dir: Path) -> None:
    plan = load_plan(topic_dir)
    (topic_dir / "plan.md").write_text(plan_to_md(plan), encoding="utf-8")


# ---------------------------------------------------------------- Gemini ----

PROMPT = """Bạn là biên kịch cho kênh YouTube Shorts về vũ trụ, giọng bí ẩn, cuốn hút, chính xác về khoa học.
Hãy viết KẾ HOẠCH VIDEO cho chủ đề: "{topic}".

Chỉ trả về JSON hợp lệ (không markdown) theo đúng cấu trúc của ví dụ dưới đây. Quy tắc:
- 6 đến 8 cảnh, tổng lời đọc khoảng 110-150 từ (40-60 giây). Tiếng Việt, câu ngắn, mở đầu bằng hook gây tò mò, kết bằng câu mời theo dõi.
- Mỗi cảnh có "type" thuộc: {types}. Chọn type phù hợp nhất với nội dung cảnh.
- Viết số bằng chữ trong narration (TTS đọc); số liệu dạng chữ số chỉ dùng trong overlays.
- Chỉ dùng sự kiện khoa học đã được xác nhận hoặc nêu rõ là giả thuyết. Liệt kê trong "facts".
- "params" dùng các khóa như ví dụ (r, az, el = camera; mỗi khóa là [bắt_đầu, kết_thúc]).
- "mood" là một trong: dark, wonder, tense.

VÍ DỤ:
{example}
"""


def _gemini_key() -> str | None:
    key = os.environ.get("GEMINI_API_KEY") or os.environ.get("GOOGLE_API_KEY")
    if key:
        return key
    f = SECRETS / "gemini_api_key.txt"
    if f.exists():
        return f.read_text(encoding="utf-8").strip()
    return None


def _call_gemini(prompt: str) -> str:
    cli = shutil.which("gemini")
    key = _gemini_key()
    if key:
        model = load_config().get("gemini", {}).get("model", "gemini-2.5-flash")
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
        r = requests.post(
            url,
            headers={"x-goog-api-key": key},
            json={"contents": [{"parts": [{"text": prompt}]}],
                  "generationConfig": {"responseMimeType": "application/json", "temperature": 0.9}},
            timeout=120,
        )
        r.raise_for_status()
        return r.json()["candidates"][0]["content"]["parts"][0]["text"]
    if cli:
        return subprocess.run([cli, "-p", prompt], check=True, capture_output=True, text=True,
                              encoding="utf-8").stdout
    raise SystemExit("Chưa có Gemini: đặt biến môi trường GEMINI_API_KEY (hoặc file secrets/gemini_api_key.txt), "
                     "hoặc cài Gemini CLI vào PATH.")


def ideate(topic: str, slug: str | None = None) -> Path:
    topics = list_topics()
    example = load_plan(topics[0]) if topics else {}
    prompt = PROMPT.format(topic=topic, types=", ".join(sorted(SCENE_TYPES)),
                           example=json.dumps(example, ensure_ascii=False, indent=1))
    raw = _call_gemini(prompt).strip()
    raw = re.sub(r"^```(?:json)?|```$", "", raw, flags=re.M).strip()
    plan = json.loads(raw)
    slug = slug or plan.get("slug") or re.sub(r"[^a-z0-9]+", "-", topic.lower()).strip("-")
    plan["slug"] = slug
    errs = validate(plan)
    if errs:
        raise SystemExit("Plan từ Gemini chưa hợp lệ:\n- " + "\n- ".join(errs))
    nn = len(topics) + 1
    d = CONTENT / f"{nn:02d}-{slug}"
    d.mkdir(parents=True, exist_ok=True)
    (d / "plan.json").write_text(json.dumps(plan, ensure_ascii=False, indent=2), encoding="utf-8")
    write_plan_md(d)
    print(f"Đã tạo {d}. Hãy đọc lại plan.md và kiểm chứng fact trước khi build.")
    return d
