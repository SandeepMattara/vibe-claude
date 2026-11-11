#!/usr/bin/env python3
"""Trích nội dung trang /tro-choi-dan-gian (+ caro, bầu cua) từ bản crawl thành
Flutter/assets/games/games.json, và tải ảnh tĩnh của hai trò chơi.

Chạy lại khi web cập nhật:
    python3 crawler/games_extract.py            # chỉ dựng lại games.json
    python3 crawler/games_extract.py --download # kèm tải lại ảnh từ locdaunam.com
"""
import html
import json
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PAGES = ROOT / "data" / "raw" / "locdaunam" / "pages"
OUT = ROOT / "Flutter" / "assets" / "games"
BASE = "https://locdaunam.com"

# Ảnh tĩnh hai trò chơi dùng (web không phát âm thanh trong hai trang này).
ASSETS = [
    "/bau_refined.png",
    "/cua_refined.png",
    "/tom_refined.png",
    "/ca_refined.png",
    "/ga_refined.png",
    "/nai_refined.png",
    "/menu-tro-choi-bau-cua.webp",
]


def text(fragment: str) -> str:
    """Bỏ thẻ + comment React (<!-- -->), giải mã entity."""
    fragment = re.sub(r"<!--.*?-->", "", fragment, flags=re.S)
    fragment = re.sub(r"<svg.*?</svg>", "", fragment, flags=re.S)
    fragment = re.sub(r"<[^>]+>", "", fragment)
    return html.unescape(fragment).strip()


def main_of(page: str) -> str:
    src = (PAGES / f"{page}.html").read_text(encoding="utf-8")
    m = re.search(r"<main.*?</main>", src, re.S)
    if not m:
        raise SystemExit(f"Không thấy <main> trong {page}.html")
    return src, m.group(0)


def meta(src: str) -> dict:
    title = re.search(r"<title>(.*?)</title>", src, re.S)
    desc = re.search(r'<meta name="description" content="([^"]*)"', src)
    return {
        "metaTitle": html.unescape(title.group(1)) if title else "",
        "metaDescription": html.unescape(desc.group(1)) if desc else "",
    }


def image_path(img_tag: str) -> str:
    """src của <img>; ảnh qua /_next/image thì lấy lại đường dẫn gốc."""
    src = html.unescape(re.search(r'\ssrc="([^"]*)"', img_tag).group(1))
    m = re.search(r"[?&]url=([^&]+)", src)
    return urllib.request.unquote(m.group(1)) if m else src


def extract_index() -> dict:
    src, main = main_of("tro-choi-dan-gian")
    header = re.search(r"<header.*?</header>", main, re.S).group(0)
    ps = re.findall(r"<p(?:\s[^>]*)?>(.*?)</p>", header, re.S)
    cards = []
    for art in re.findall(r"<article.*?</article>", main, re.S):
        aps = re.findall(r"<p(?:\s[^>]*)?>(.*?)</p>", art, re.S)
        link = re.search(r'<a[^>]*href="([^"]*)"[^>]*>(.*?)</a>', art, re.S)
        cards.append({
            "number": text(re.search(r"<span[^>]*>(.*?)</span>", art, re.S).group(1)),
            "image": image_path(re.search(r"<img[^>]*>", art).group(0)),
            "tag": text(aps[0]),
            "title": text(re.search(r"<h2[^>]*>(.*?)</h2>", art, re.S).group(1)),
            "description": text(aps[1]),
            "href": link.group(1),
            "cta": text(link.group(2)),
        })
    after = main[main.rfind("</article>"):]
    note = re.search(r"<p(?:\s[^>]*)?>(.*?)</p>", after, re.S)
    return {
        **meta(src),
        "eyebrow": text(ps[0]),
        "title": text(re.search(r"<h1[^>]*>(.*?)</h1>", header, re.S).group(1)),
        "intro": text(ps[1]),
        "cards": cards,
        "disclaimer": text(note.group(1)) if note else "",
    }


def extract_caro() -> dict:
    src, main = main_of("tro-choi-dan-gian__caro")
    header = re.search(r"<header.*?</header>", main, re.S).group(0)
    return {
        **meta(src),
        "eyebrow": text(re.search(r"<span[^>]*>(.*?)</span>", header, re.S).group(1)),
        "title": text(re.search(r"<h1[^>]*>(.*?)</h1>", header, re.S).group(1)),
        "intro": text(re.search(r"<p(?:\s[^>]*)?>(.*?)</p>", header, re.S).group(1)),
    }


def extract_bau_cua() -> dict:
    src, main = main_of("tro-choi-dan-gian__bau-cua")
    ps = re.findall(r"<p(?:\s[^>]*)?>(.*?)</p>", main, re.S)
    info = meta(src)
    # Câu cuối của mô tả trang là lời nhắc "điểm ảo, không đổi thưởng" — app hiện lại dưới bàn chơi.
    sentences = [x.strip() for x in info["metaDescription"].split(". ") if x.strip()]
    return {
        **info,
        "title": text(re.search(r"<h1[^>]*>(.*?)</h1>", main, re.S).group(1)),
        "intro": text(ps[0]),
        "disclaimer": sentences[-1] if sentences else "",
    }


def download() -> None:
    for path in ASSETS:
        dest = OUT / path.lstrip("/")
        req = urllib.request.Request(BASE + path, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=30) as r:
            dest.write_bytes(r.read())
        print(f"tải {path} -> {dest.name} ({dest.stat().st_size} byte)")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    data = {"index": extract_index(), "caro": extract_caro(), "bauCua": extract_bau_cua()}
    (OUT / "games.json").write_text(
        json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"ghi {OUT / 'games.json'}")
    if "--download" in sys.argv:
        download()


if __name__ == "__main__":
    main()
