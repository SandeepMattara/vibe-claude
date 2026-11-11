#!/usr/bin/env python3
"""Trích nội dung tĩnh + tải asset cho feature `tuvi_2026` (trang /tu-vi-2026).

Nguồn:
  data/raw/locdaunam/pages/tu-vi-2026.html   HTML server-render (tiêu đề, mô tả, bài "Ý nghĩa…")

Kết quả:
  Flutter/assets/tuvi_2026/tuvi_2026.json    chữ tĩnh của trang
  Flutter/assets/tuvi_2026/tu_vi_art.webp

App KHÔNG gọi máy chủ AI: lời luận giải ghép trên máy từ
`Flutter/assets/tuvi_2026/predictions.json` (file soạn tay, script này không đụng tới).
Vì vậy chữ "AI" trong câu chữ của web được bỏ đi khi trích.

Chạy lại:  python3 crawler/tuvi_2026_extract.py [--no-download]
"""
import html
import json
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data" / "raw" / "locdaunam"
OUT = ROOT / "Flutter" / "assets" / "tuvi_2026"
SITE = "https://locdaunam.com"

ASSETS = {"/menu-tu-vi-ai-art.webp": "tu_vi_art.webp"}


def text(fragment: str) -> str:
    fragment = re.sub(r"<!--.*?-->", "", fragment, flags=re.S)
    fragment = re.sub(r"<[^>]+>", "", fragment)
    return html.unescape(fragment).strip()


def no_ai(s: str) -> str:
    """App luận giải theo luật trên máy nên không hứa hẹn "AI"."""
    return re.sub(r"\s+AI\b", "", s)


def cls(page: str, tag: str, name: str) -> str:
    m = re.search(rf'<{tag}[^>]*class="[^"]*\b{name}\b[^"]*"[^>]*>(.*?)</{tag}>', page, re.S)
    if not m:
        raise SystemExit(f"Không tìm thấy .{name}")
    return m.group(1)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    page = (RAW / "pages" / "tu-vi-2026.html").read_text(encoding="utf-8")

    heading = re.search(r'<header class="ritual-heading.*?</header>', page, re.S).group(0)
    section = re.findall(r"<section.*?</section>", page, re.S)[-1]
    # Câu lưu ý nằm ngay trước nút "Luận Giải Vận Mệnh".
    note = re.search(r"<p[^>]*>(Luận giải[^<]*?âm lịch\.)</p>", page)
    if not note:
        raise SystemExit("Không tìm thấy câu lưu ý của form")

    data = {
        "source": "https://locdaunam.com/tu-vi-2026",
        "eyebrow": text(cls(heading, "p", "ritual-kicker")),
        "title": text(re.search(r"<h1[^>]*>(.*?)</h1>", heading, re.S).group(1)),
        "seal": text(cls(heading, "span", "ritual-seal")),
        "description": no_ai(text(cls(heading, "p", "ritual-heading__description"))),
        "formNote": no_ai(text(note.group(1))),
        "about": {
            "title": text(re.search(r"<h3[^>]*>(.*?)</h3>", section, re.S).group(1)),
            "paragraphs": [text(p) for p in re.findall(r"<p[^>]*>(.*?)</p>", section, re.S)],
        },
    }
    (OUT / "tuvi_2026.json").write_text(
        json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(json.dumps(data, ensure_ascii=False, indent=2))

    if "--no-download" not in sys.argv:
        for src, name in ASSETS.items():
            req = urllib.request.Request(SITE + src, headers={"User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(req, timeout=60) as res:
                body = res.read()
            (OUT / name).write_bytes(body)
            print(f"  {src} -> {name} ({len(body)} bytes)")


if __name__ == "__main__":
    main()
