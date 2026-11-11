#!/usr/bin/env python3
"""Trích dữ liệu trang /hai-loc-dau-xuan của locdaunam.com cho feature `hai_loc`.

Nguồn: data/raw/locdaunam/js/2co9gnfvizrfb.js (chunk Turbopack của trang).
Kết quả:
  Flutter/assets/hai_loc/hai_loc.json   – 10 "thẻ lộc" (module 72064, export "O"),
                                           câu chữ của trang, bài viết cuối trang
  Flutter/assets/hai_loc/*.png|*.mp3    – ảnh ống xăm, thẻ xăm và 3 âm thanh (tải từ web)

Lưu ý: web lấy lời luận giải từ worker AI (`/ai/tuvi/daily`), KHÔNG có bộ quẻ cục bộ trong
chunk. App không gọi backend nên bộ 64 quẻ `assets/hai_loc/que.json` là nội dung biên soạn
tay — script này không sinh và không ghi đè tệp đó.

Chạy lại:  python3 crawler/hai_loc_extract.py [--no-download]
"""
import json
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CHUNK = ROOT / "data/raw/locdaunam/js/2co9gnfvizrfb.js"
OUT = ROOT / "Flutter/assets/hai_loc"
SITE = "https://locdaunam.com"

# Tệp tĩnh mà component trang hái lộc dùng (đường dẫn trên web -> tên tệp asset).
ASSETS = {
    "/images/que_container.png": "que_container.png",
    "/images/que_stick_new.png": "que_stick_new.png",
    "/spinopel-spinning.mp3": "spinopel-spinning.mp3",
    "/universfield-interface.mp3": "universfield-interface.mp3",
    "/temple-bells.mp3": "temple-bells.mp3",
}


def js_str(raw: str) -> str:
    """Giải escape chuỗi JS (\\xf2, \\u1ea1…) về tiếng Việt có dấu."""
    return json.loads('"' + re.sub(r"\\x([0-9a-fA-F]{2})", r"\\u00\1", raw) + '"')


def one(pattern: str, src: str) -> str:
    m = re.search(pattern, src, re.S)
    if not m:
        raise SystemExit(f"Không tìm thấy mẫu: {pattern[:70]}… (web đã đổi cấu trúc?)")
    return js_str(m.group(1))


def main() -> None:
    src = CHUNK.read_text(encoding="utf-8")

    # 1) Bộ thẻ lộc: `"O",0,[{id:1,content:"…"},…]`
    block = re.search(r'"O",0,\[(\{id:\d+,content:".*?"\}(?:,\{id:\d+,content:".*?"\})*)\]', src, re.S)
    if not block:
        raise SystemExit("Không tìm thấy bộ thẻ lộc (export O của module 72064).")
    messages = [
        {"id": int(i), "content": js_str(c)}
        for i, c in re.findall(r'\{id:(\d+),content:"(.*?)"\}', block.group(1))
    ]

    # 2) Component trang (module 61412)
    page = src[src.index("61412,e=>"):]
    heading = {
        "eyebrow": one(r'eyebrow:"(.*?)"', page),
        "title": one(r'eyebrow:".*?",title:"(.*?)"', page),
        "description": one(r'eyebrow:".*?",title:".*?",description:"(.*?)"', page),
        "seal": one(r'seal:"(.*?)"', page),
    }
    labels = {
        "resultKicker": one(r'children:"(Lời Linh Ứng)"', page),
        "retry": one(r'" (Gieo lại quẻ khác)"', page),
        "home": one(r'" (Về Trang Chủ)"', page),
        "shaking": one(r'children:\[b\?"([^"]*)":f\?', page),
        "reading": one(r'children:\[b\?"[^"]*":f\?"([^"]*)":', page),
        "cast": one(r'children:\[b\?"[^"]*":f\?"[^"]*":"([^"]*)"', page),
        "motto": one(r'children:"(Thành tâm gieo quẻ.*?)"', page),
    }
    sec = page[page.index('"section"'):]
    article = {
        "title": one(r'"h3",\{className:"[^"]*",children:"(.*?)"\}', sec),
        "paragraphs": [js_str(p) for p in re.findall(r'"p",\{children:"(.*?)"\}', sec, re.S)],
    }

    OUT.mkdir(parents=True, exist_ok=True)
    data = {
        "source": f"{SITE}/hai-loc-dau-xuan",
        "chunk": CHUNK.name,
        "heading": heading,
        "labels": labels,
        "messages": messages,
        "article": article,
    }
    (OUT / "hai_loc.json").write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"hai_loc.json: {len(messages)} thẻ lộc, {len(article['paragraphs'])} đoạn bài viết")

    if "--no-download" not in sys.argv:
        for path, name in ASSETS.items():
            if f'"{path}"' not in src:
                print(f"  ! chunk không còn tham chiếu {path}")
            req = urllib.request.Request(SITE + path, headers={"User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(req, timeout=60) as r:
                body = r.read()
            (OUT / name).write_bytes(body)
            print(f"  {name}: {len(body)} byte")


if __name__ == "__main__":
    main()
