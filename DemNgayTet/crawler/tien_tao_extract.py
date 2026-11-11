#!/usr/bin/env python3
"""Trích dữ liệu + tải asset cho feature `tien_tao` (trang /tien-tao của locdaunam.com).

Nguồn:
  data/raw/locdaunam/js/0x10idr00nxnp.js   chunk trang Tiễn Táo (module 72064: danh sách cá chép,
                                           module 53494: component mô phỏng + bài viết)
  data/raw/locdaunam/pages/tien-tao.html   HTML server-render (bài viết ý nghĩa)

Kết quả:
  Flutter/assets/tien_tao/tien_tao.json    cá chép + bài viết
  Flutter/assets/tien_tao/*.png|*.mp3      ảnh, âm thanh gốc

Chạy lại:  python3 crawler/tien_tao_extract.py [--no-download]
"""
import html
import json
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data" / "raw" / "locdaunam"
OUT = ROOT / "Flutter" / "assets" / "tien_tao"
SITE = "https://locdaunam.com"

# Ảnh/âm thanh mà chunk tham chiếu (đường dẫn web -> tên file asset).
ASSETS = {
    "/images/carp_red.png": "carp_red.png",
    "/images/carp_gold.png": "carp_gold.png",
    "/images/carp_white.png": "carp_white.png",
    "/images/lucky_wheel_bg.png": "lucky_wheel_bg.png",
    "/images/so_tao_bg.png": "so_tao_bg.png",
    "/images/mam_cung.png": "mam_cung.png",
    "/images/lu_huong.png": "lu_huong.png",
    "/images/release_bg.png": "release_bg.png",
    "/images/ong_tao.png": "ong_tao.png",
    "/images/tien_tao_bg.png": "tien_tao_bg.png",
    "/temple-bells.mp3": "temple_bells.mp3",
    "/spinopel-spinning.mp3": "spin.mp3",
    "/universfield-interface.mp3": "success.mp3",
}


def extract_carps(js: str):
    """Mảng `c` của module 72064: [{id,color,label,image}, ...]."""
    m = re.search(r'e\.s\(\["c",0,(\[\{id:"red".*?\}\])', js, re.S)
    if not m:
        raise SystemExit("Không tìm thấy danh sách cá chép trong chunk")
    carps = []
    for item in re.finditer(
        r'\{id:"([^"]+)",color:"([^"]+)",label:"([^"]+)",image:"([^"]+)"\}', m.group(1)
    ):
        cid, color, label, image = item.groups()
        carps.append({"id": cid, "color": color, "label": label, "image": ASSETS[image]})
    return carps


def extract_article(page: str):
    """Khối <article> cuối trang: tiêu đề, mô tả, các đoạn (giữ **đậm**)."""
    m = re.search(r"<article.*?</article>", page, re.S)
    if not m:
        raise SystemExit("Không tìm thấy <article> trong tien-tao.html")
    art = m.group(0)

    def text(fragment: str) -> str:
        fragment = re.sub(r"<!--.*?-->", "", fragment, flags=re.S)
        fragment = re.sub(r"</?strong[^>]*>", "**", fragment)
        fragment = re.sub(r"<[^>]+>", "", fragment)
        return html.unescape(fragment).strip()

    title = text(re.search(r"<h2[^>]*>(.*?)</h2>", art, re.S).group(1))
    header = re.search(r"<header.*?</header>", art, re.S).group(0)
    subtitle = text(re.search(r"<p[^>]*>(.*?)</p>", header, re.S).group(1))
    body = art.replace(header, "")
    paragraphs = [text(p) for p in re.findall(r"<p[^>]*>(.*?)</p>", body, re.S)]
    return {"title": title, "subtitle": subtitle, "paragraphs": paragraphs}


def download():
    for src, name in ASSETS.items():
        dst = OUT / name
        req = urllib.request.Request(SITE + src, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=60) as res:
            data = res.read()
        dst.write_bytes(data)
        print(f"  {src} -> {dst.name} ({len(data)} bytes)")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    js = (RAW / "js" / "0x10idr00nxnp.js").read_text(encoding="utf-8")
    page = (RAW / "pages" / "tien-tao.html").read_text(encoding="utf-8")
    data = {
        "source": "https://locdaunam.com/tien-tao",
        "carps": extract_carps(js),
        "article": extract_article(page),
    }
    (OUT / "tien_tao.json").write_text(
        json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"tien_tao.json: {len(data['carps'])} cá chép, {len(data['article']['paragraphs'])} đoạn")
    if "--no-download" not in sys.argv:
        download()


if __name__ == "__main__":
    main()
