#!/usr/bin/env python3
"""Tarot — tải bộ bài 78 lá + ảnh + bài viết của trang /tarot về Flutter/assets/tarot/.

Web locdaunam.com KHÔNG nhúng bộ bài trong JS: chunk `1n99zqto35vyj.js` gọi
`GET {worker}/cards/random?count=3` lúc rút bài. Worker có sẵn `GET /cards` trả đủ 78 lá
(tên + nghĩa xuôi/ngược + mô tả tiếng Anh theo Waite) và ảnh nằm trên CDN r2.dev.

Kết quả (chạy lại được, file đã có thì bỏ qua trừ khi --force):
  Flutter/assets/tarot/deck.json        78 lá, giữ nguyên field của API + `image` (tên file cục bộ)
  Flutter/assets/tarot/page.json        bài viết "Ý Nghĩa Trải Bài Tarot 3 Lá" trích từ pages/tarot.html
  Flutter/assets/tarot/<name_short>.jpg ảnh mặt lá bài (file gốc, không chuyển định dạng)
  Flutter/assets/tarot/card_back.webp   mặt sau lá bài
  data/raw/tarot/cards_api.json         bản gốc của API để đối chiếu

Dùng:  python3 crawler/tarot_fetch_deck.py [--force] [--offline]
  --offline: không gọi mạng, dựng lại deck.json/page.json từ data/raw (không tải ảnh).

Thư mục assets/tarot phải PHẲNG (pubspec chỉ khai báo `assets/tarot/`, Flutter không quét đệ quy).
"""
from __future__ import annotations

import html
import json
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "Flutter" / "assets" / "tarot"
RAW = ROOT / "data" / "raw"
RAW_TAROT = RAW / "tarot"
PAGE_HTML = RAW / "locdaunam" / "pages" / "tarot.html"

API = "https://tarot-worker.lvthanh-work.workers.dev/api"
SITE = "https://locdaunam.com"
UA = "Mozilla/5.0 (DemNgayTet crawler)"
# Mã thiết bị riêng của crawler — /cards không tính lượt nhưng worker vẫn đọc header này.
DEVICE = "crawler-tarot-dev-0001"

KEEP = ("name", "type", "suit", "value", "value_int", "meaning_up", "meaning_rev", "desc", "image_url")


def fetch(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": UA, "X-Device-Id": DEVICE})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.read()
    except Exception:
        # Python của macOS đôi khi thiếu chứng chỉ gốc → nhờ curl hệ thống.
        return subprocess.run(
            ["curl", "-fsSL", "-m", "60", "-A", UA, "-H", f"X-Device-Id: {DEVICE}", url],
            check=True,
            capture_output=True,
        ).stdout


def load_cards(offline: bool) -> list[dict]:
    raw_file = RAW_TAROT / "cards_api.json"
    if offline:
        data = json.loads(raw_file.read_text(encoding="utf-8"))
    else:
        body = fetch(f"{API}/cards")
        data = json.loads(body.decode("utf-8"))
        RAW_TAROT.mkdir(parents=True, exist_ok=True)
        raw_file.write_bytes(body)
    cards = data.get("data", {}).get("cards")
    if not data.get("success") or not isinstance(cards, list) or len(cards) != 78:
        raise SystemExit(f"API /cards trả dữ liệu lạ: {str(data)[:200]}")
    return cards


def build_deck(cards: list[dict]) -> dict:
    out = []
    for c in cards:
        short = c["name_short"]
        if not re.fullmatch(r"[a-z0-9]+", short):
            raise SystemExit(f"name_short lạ: {short!r}")
        url = c.get("image_url") or ""
        ext = Path(url.split("?")[0]).suffix.lower() or ".jpg"
        item = {"id": short}
        item.update({k: c.get(k) for k in KEEP})
        item["image"] = f"{short}{ext}"
        out.append(item)
    return {"source": f"{API}/cards", "count": len(out), "cards": out}


def strip_tags(s: str) -> str:
    return html.unescape(re.sub(r"<[^>]+>", "", s)).strip()


def build_page() -> dict:
    """Trích khối <article> SEO cuối trang thành danh sách block để app tự vẽ."""
    src = PAGE_HTML.read_text(encoding="utf-8")
    m = re.search(r"<article\b.*?</article>", src, re.S)
    if not m:
        raise SystemExit("Không thấy <article> trong tarot.html")
    art = m.group(0)
    head = re.search(r"<header>.*?</header>", art, re.S).group(0)
    title = strip_tags(re.search(r"<h2[^>]*>(.*?)</h2>", head, re.S).group(1))
    subtitle = strip_tags(re.search(r"<p[^>]*>(.*?)</p>", head, re.S).group(1))
    body = art.replace(head, "")
    blocks = []
    for tag, inner in re.findall(r"<(p|li|h3)\b[^>]*>(.*?)</\1>", body, re.S):
        if tag == "li":
            sm = re.match(r"\s*<strong>(.*?)</strong>(.*)", inner, re.S)
            blocks.append({
                "type": "li",
                "strong": strip_tags(sm.group(1)) if sm else "",
                "text": strip_tags(sm.group(2) if sm else inner),
            })
        else:
            blocks.append({"type": tag, "text": strip_tags(inner)})
    return {"title": title, "subtitle": subtitle, "blocks": blocks}


def download(url: str, dest: Path, force: bool) -> bool:
    if dest.exists() and dest.stat().st_size > 0 and not force:
        return False
    data = fetch(url)
    if len(data) < 1000:
        raise SystemExit(f"Ảnh quá nhỏ, có thể lỗi: {url}")
    dest.write_bytes(data)
    return True


def main() -> None:
    force = "--force" in sys.argv
    offline = "--offline" in sys.argv
    ASSETS.mkdir(parents=True, exist_ok=True)

    cards = load_cards(offline)
    deck = build_deck(cards)
    (ASSETS / "deck.json").write_text(json.dumps(deck, ensure_ascii=False, indent=1), encoding="utf-8")
    (ASSETS / "page.json").write_text(json.dumps(build_page(), ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"deck.json: {deck['count']} lá · page.json OK")

    if offline:
        return
    new = 0
    for c in deck["cards"]:
        new += download(c["image_url"], ASSETS / c["image"], force)
    new += download(f"{SITE}/card_back.webp", ASSETS / "card_back.webp", force)
    files = [p for p in ASSETS.iterdir() if p.suffix.lower() in (".jpg", ".jpeg", ".png", ".webp")]
    total = sum(p.stat().st_size for p in files)
    print(f"ảnh: {len(files)} file ({total / 1e6:.1f} MB), tải mới {new}")


if __name__ == "__main__":
    main()
