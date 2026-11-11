#!/usr/bin/env python3
"""Crawl trang Giới thiệu + Chính sách quyền riêng tư của locdaunam.com cho app Flutter.

    python3 crawler/about_crawl.py            # lấy từ web đang chạy
    python3 crawler/about_crawl.py --offline  # dùng bản crawl trong data/raw/locdaunam/pages

Kết quả: Flutter/assets/about/about.json (+ logo-floral.webp).

Văn bản giữ nguyên văn của web. Riêng các câu chỉ đúng với website (banner Google Analytics,
gửi câu hỏi tới dịch vụ AI, "Clear Data" của Android…) được chỉnh tối thiểu cho ngữ cảnh ứng dụng bằng
bảng APP_EDITS bên dưới — mỗi mục ghi rõ lý do, và được ghi lại trong `appEdits` của file JSON.
Nếu web đổi câu chữ làm một mục không còn khớp, script sẽ cảnh báo để rà lại.

Chỉ dùng thư viện chuẩn Python 3.
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import news_blocks as nb  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "Flutter", "assets", "about")
RAW_DIR = os.path.join(ROOT, "data", "raw", "locdaunam", "pages")

# (trang, kiểu, tìm, thay, lý do)
#   replace: thay chuỗi con trong một span/tiêu đề
#   drop_link: bỏ nút có nhãn này
#   href: đổi đích của liên kết có đúng đích cũ
# LƯU Ý: about.json trong app đã được sửa tay thêm (2026-11-11): bỏ các mục
# PayOS/VietQR, Anonymous Device ID và "quản lý số lượt quẻ" ở trang quyền riêng tư,
# vì app miễn phí và không đếm lượt. Chạy lại script này cần bỏ lại các mục đó.
APP_EDITS = [
    (
        "about", "replace",
        ", trải nghiệm hái lộc, chơi trò chơi và khám phá không gian Tết.",
        ", trải nghiệm hái lộc và chơi trò chơi.",
        "'Không gian Tết' là mô phỏng 3D chỉ có trên website, không có trong ứng dụng.",
    ),
    (
        "about", "replace",
        "Khi dùng tính năng luận giải, câu hỏi hoặc thông tin bạn nhập được gửi tới dịch vụ xử lý AI của dự án. "
        "Chỉ nhập thông tin cần thiết và tránh đưa dữ liệu riêng tư vào câu hỏi.",
        "Trong ứng dụng, lời luận giải được tạo ngay trên thiết bị; câu hỏi hoặc thông tin bạn nhập "
        "không được gửi tới máy chủ AI nào.",
        "Ứng dụng tạo lời luận (tarot, quẻ, tử vi) trên thiết bị, không gửi dữ liệu tới dịch vụ AI.",
    ),
    (
        "about", "replace",
        "Trang có tùy chọn đồng ý hoặc từ chối Google Analytics. Âm thanh chỉ bật khi bạn chọn; "
        "bạn có thể chọn giao diện và hiệu ứng thời tiết trong thanh điều hướng.",
        "Ứng dụng không nhúng Google Analytics; tùy chọn đồng ý hoặc từ chối Google Analytics chỉ có "
        "trên website locdaunam.com.",
        "Banner Google Analytics, nút âm thanh và hiệu ứng thời tiết trên thanh điều hướng chỉ có ở website.",
    ),
    (
        "privacy", "replace",
        "nội dung văn bản này chỉ được gửi tới hệ thống xử lý ngôn ngữ AI để tạo lời chúc hoặc lời luận giải "
        "chiêm nghiệm tương ứng.",
        "nội dung văn bản này được xử lý ngay trên thiết bị để tạo lời chúc hoặc lời luận giải chiêm nghiệm "
        "tương ứng; ứng dụng không gửi nội dung này tới máy chủ AI nào.",
        "Ứng dụng tạo lời luận (tarot, quẻ, tử vi) trên thiết bị, không gửi dữ liệu tới dịch vụ AI.",
    ),
    (
        "privacy", "replace",
        "Giúp phân tích lưu lượng truy cập và hiển thị quảng cáo phù hợp theo chính sách của Google.",
        "Giúp phân tích lưu lượng truy cập và hiển thị quảng cáo phù hợp theo chính sách của Google. "
        "Hai dịch vụ này chỉ chạy trên website locdaunam.com; ứng dụng không nhúng mã phân tích hay quảng cáo.",
        "Ứng dụng không có Google Analytics/AdSense.",
    ),
    (
        "privacy", "replace",
        " trên điện thoại hoặc gỡ cài đặt ứng dụng.",
        " trên điện thoại Android, hoặc gỡ cài đặt ứng dụng (trên iPhone, iPad).",
        "iOS không có mục 'Xóa dữ liệu (Clear Data)'; trên iPhone/iPad chỉ có cách gỡ ứng dụng.",
    ),
    (
        "privacy", "drop_link", "Quay về trang chủ", "",
        "Nút điều hướng của website; trong ứng dụng đã có nút quay lại.",
    ),
    (
        "privacy", "href", "/", nb.SITE,
        "Liên kết 'https://locdaunam.com' mở website trong trình duyệt thay vì về trang chủ web.",
    ),
]


def page_html(path: str, offline: bool) -> str:
    if offline:
        with open(os.path.join(RAW_DIR, path.strip("/") + ".html"), encoding="utf-8") as f:
            return f.read()
    return nb.fetch(nb.SITE + path)


def parse_page(html: str) -> dict:
    main = nb.main_node(html)
    art = main.find("article") or main
    header = art.find("header")
    out = {"eyebrow": "", "title": "", "lead": ""}
    if header is not None:
        h1 = header.find("h1")
        out["title"] = h1.text() if h1 else ""
        seen = False
        for c in header.children:
            if not isinstance(c, nb.Node):
                continue
            if c is h1:
                seen = True
            elif c.tag == "p" and not seen:
                out["eyebrow"] = c.text()
            elif c.tag == "p" and not out["lead"]:
                out["lead"] = c.text()
    out["blocks"] = nb.to_blocks([c for c in art.children if c is not header])
    return out


def parse_footer(html: str) -> dict:
    """Lời tự giới thiệu ngắn ở chân trang web (dùng cho phần đầu màn Giới thiệu)."""
    m = re.search(r"<footer\b.*?</footer>", html, re.S)
    if not m:
        return {}
    footer = nb.parse(m.group(0))
    ps = [p.text() for p in footer.find_all("p")]
    img = footer.find("img")
    name = next((s.text() for s in footer.find_all("span") if "font-serif" in s.cls), "Lộc Đầu Năm")
    return {
        "name": name,
        "description": ps[0] if ps else "",
        "tagline": ps[1] if len(ps) > 1 else "",
        "logoSrc": nb.original_image(img.attrs.get("src", "")) if img is not None else None,
    }


def apply_edits(page_key: str, page: dict) -> list[dict]:
    applied = []
    for key, kind, find, repl, why in APP_EDITS:
        if key != page_key:
            continue
        hit = 0

        def visit(blocks):
            nonlocal hit
            keep = []
            for b in blocks:
                if b["t"] == "box":
                    b["blocks"] = visit(b["blocks"])
                    if not b["blocks"]:
                        continue
                span_lists = []
                if b["t"] == "p":
                    span_lists = [b["spans"]]
                elif b["t"] in ("ul", "ol"):
                    span_lists = b["items"]
                for sl in span_lists:
                    for s in sl:
                        if kind == "replace" and find in s["x"]:
                            s["x"] = s["x"].replace(find, repl)
                            hit += 1
                        if kind == "href" and s.get("href") == find:
                            s["href"] = repl
                            hit += 1
                if b["t"] == "links" and kind == "drop_link":
                    n = len(b["items"])
                    b["items"] = [i for i in b["items"] if i["text"] != find]
                    hit += n - len(b["items"])
                    if not b["items"]:
                        continue
                keep.append(b)
            return keep

        page["blocks"] = visit(page["blocks"])
        if hit:
            applied.append({"kind": kind, "from": find, "to": repl, "reason": why})
        else:
            print(f"  ! CẢNH BÁO: mục chỉnh cho app không còn khớp ({page_key}): {find[:60]}…")
    return applied


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--offline", action="store_true", help="đọc data/raw thay vì web")
    args = ap.parse_args()
    os.makedirs(OUT_DIR, exist_ok=True)

    print("• /gioi-thieu")
    about_html = page_html("/gioi-thieu", args.offline)
    about = parse_page(about_html)
    print("• /chinh-sach-quyen-rieng-tu")
    privacy = parse_page(page_html("/chinh-sach-quyen-rieng-tu", args.offline))
    # Web đặt dòng "Cập nhật lần cuối" ở vị trí đoạn mở đầu.
    privacy["updated"] = privacy.pop("lead", "")

    about["appEdits"] = apply_edits("about", about)
    privacy["appEdits"] = apply_edits("privacy", privacy)

    site = parse_footer(about_html)
    logo = site.pop("logoSrc", None)
    site["logo"] = None
    if logo:
        name = os.path.basename(logo)
        dest = os.path.join(OUT_DIR, name)
        if not args.offline:
            try:
                with open(dest, "wb") as f:
                    f.write(nb.fetch(nb.SITE + logo, binary=True))
            except RuntimeError as e:
                print("  ! bỏ qua logo:", e)
        if os.path.exists(dest):
            site["logo"] = "assets/about/" + name
    site["url"] = nb.SITE

    data = {
        "source": nb.SITE,
        "generatedAt": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "site": site,
        "about": about,
        "privacy": privacy,
    }
    path = os.path.join(OUT_DIR, "about.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print(f"✓ {path} ({os.path.getsize(path) // 1024} KB) — "
          f"{len(about['appEdits'])} + {len(privacy['appEdits'])} chỉnh sửa cho app")
    return 0


if __name__ == "__main__":
    sys.exit(main())
