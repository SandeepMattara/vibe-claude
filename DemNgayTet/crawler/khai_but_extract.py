#!/usr/bin/env python3
"""Trích dữ liệu trang /khai-but-dau-nam của locdaunam.com cho feature `khai_but`.

Nguồn:
  data/raw/locdaunam/js/06wopigofsgd_.js                    – component trang (module 14702)
  data/raw/locdaunam/pages/tin-tuc__khai-but-dau-nam-viet-gi.html
  data/raw/locdaunam/pages/tin-tuc__loi-chuc-tet-2027.html  – câu gợi ý do web biên soạn
Kết quả:
  Flutter/assets/khai_but/khai_but.json   – câu chữ của trang, giới hạn ký tự, bài viết cuối trang
  Flutter/assets/khai_but/wishes.json     – câu gợi ý theo nhóm (lấy từ 2 bài cẩm nang)
  Flutter/assets/khai_but/khai-but-bg.webp, horse-icon.png (tải từ web)
  Flutter/assets/khai_but/*.ttf           – 3 phông thư pháp mở (OFL, kho google/fonts) cho các
                                            kiểu chữ app thêm vào; nạp bằng FontLoader để chạy offline

Chạy lại:  python3 crawler/khai_but_extract.py [--no-download]
"""
import html
import json
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data/raw/locdaunam"
CHUNK = RAW / "js/06wopigofsgd_.js"
OUT = ROOT / "Flutter/assets/khai_but"
SITE = "https://locdaunam.com"

ASSETS = {"/khai-but-bg.webp": "khai-but-bg.webp", "/horse-icon.png": "horse-icon.png"}

# Phông OFL hỗ trợ tiếng Việt (web chỉ có Playfair Display; đây là lựa chọn thêm của app).
FONTS_BASE = "https://raw.githubusercontent.com/google/fonts/main/"
FONTS = {
    "ofl/dancingscript/DancingScript%5Bwght%5D.ttf": "DancingScript.ttf",
    "ofl/charm/Charm-Regular.ttf": "Charm-Regular.ttf",
    "ofl/pattaya/Pattaya-Regular.ttf": "Pattaya-Regular.ttf",
}

# Bài cẩm nang chứa câu gợi ý (các <li> nằm trong ngoặc kép “…”).
WISH_PAGES = [
    ("tin-tuc__khai-but-dau-nam-viet-gi.html", "/tin-tuc/khai-but-dau-nam-viet-gi"),
    ("tin-tuc__loi-chuc-tet-2027.html", "/tin-tuc/loi-chuc-tet-2027"),
]


def js_str(raw: str) -> str:
    return json.loads('"' + re.sub(r"\\x([0-9a-fA-F]{2})", r"\\u00\1", raw) + '"')


def one(pattern: str, src: str) -> str:
    m = re.search(pattern, src, re.S)
    if not m:
        raise SystemExit(f"Không tìm thấy mẫu: {pattern[:70]}… (web đã đổi cấu trúc?)")
    return js_str(m.group(1))


def text(fragment: str) -> str:
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", "", fragment))).strip()


def wishes_from(page_file: str, path: str) -> list[dict]:
    src = (RAW / "pages" / page_file).read_text(encoding="utf-8")
    body = src[src.find("<main"):src.find("</main>")]
    groups: list[dict] = []
    current = None
    for tag, inner in re.findall(r"<(h2|li)\b[^>]*>(.*?)</\1>", body, re.S):
        t = text(inner)
        if tag == "h2":
            current = {"title": t.rstrip("?"), "source": path, "items": []}
            groups.append(current)
        elif current is not None and t.startswith("“") and t.endswith("”"):
            current["items"].append(t[1:-1])
    return [g for g in groups if g["items"]]


def main() -> None:
    src = CHUNK.read_text(encoding="utf-8")
    page = src[src.index("14702,e=>"):]
    sec = page[page.rindex('"section"'):]
    # Đoạn 2 của bài viết có <strong>Lộc Đầu Năm</strong> chen giữa: children:["Tại ",jsx("strong",…),", chúng tôi…"]
    m = re.search(r'"p",\{children:\["(.*?)",\(0,t\.jsx\)\("strong",\{children:"(.*?)"\}\),"(.*?)"\]\}', sec, re.S)
    if not m:
        raise SystemExit("Không tìm thấy đoạn 2 của bài viết khai bút.")
    data = {
        "source": f"{SITE}/khai-but-dau-nam",
        "chunk": CHUNK.name,
        "heading": {
            "eyebrow": one(r'eyebrow:"(.*?)"', page),
            "title": one(r'eyebrow:".*?",title:"(.*?)"', page),
            "description": one(r'eyebrow:".*?",title:".*?",description:"(.*?)"', page),
            "seal": one(r'seal:"(.*?)"', page),
        },
        "maxLength": int(re.search(r"\.slice\(0,(\d+)\)", page).group(1)),
        "labels": {
            "composeTitle": one(r'children:"(Khai Bút Đầu Năm)"', page),
            "placeholder": one(r'placeholder:"(.*?)"', page),
            "counterPrefix": one(r'children:\["(Đón xuân • )"', page),
            "submit": one(r'children:"(Khai bút)"', page),
            "cardTitle": one(r'children:"(Khai Bút)"', page),
            "cardFooter": one(r'children:"(Phúc Lộc Thọ Khang[^"]*)"', page),
            "sealAlt": one(r'alt:"(Bính Ngọ 2026)"', page),
            "save": one(r'x\?"[^"]*":"(Lưu bức liễn)"', page),
            "saving": one(r'x\?"([^"]*)":"Lưu bức liễn"', page),
            "share": one(r'" (Chia sẻ tác phẩm)"', page),
            "home": one(r'children:"(Quay về Trang chủ)"', page),
        },
        "article": {
            "title": one(r'"h3",\{className:"[^"]*",children:"(.*?)"\}', sec),
            "paragraphs": [
                one(r'"p",\{className:"mb-4",children:"(.*?)"\}', sec),
                js_str(m.group(1)) + js_str(m.group(2)) + js_str(m.group(3)),
            ],
        },
    }
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "khai_but.json").write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    groups = [g for f, p in WISH_PAGES for g in wishes_from(f, p)]
    (OUT / "wishes.json").write_text(
        json.dumps({"groups": groups}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"khai_but.json OK; wishes.json: {len(groups)} nhóm, {sum(len(g['items']) for g in groups)} câu")

    if "--no-download" not in sys.argv:
        urls = {SITE + p: n for p, n in ASSETS.items()} | {FONTS_BASE + p: n for p, n in FONTS.items()}
        for url, name in urls.items():
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(req, timeout=60) as r:
                body = r.read()
            (OUT / name).write_bytes(body)
            print(f"  {name}: {len(body)} byte")


if __name__ == "__main__":
    main()
