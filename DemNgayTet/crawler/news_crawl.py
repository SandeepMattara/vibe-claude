#!/usr/bin/env python3
"""Crawl chuyên mục Cẩm nang (https://locdaunam.com/tin-tuc) cho app Flutter.

Chạy lại bất cứ lúc nào web có bài mới:

    python3 crawler/news_crawl.py            # lấy từ web đang chạy
    python3 crawler/news_crawl.py --offline  # dùng bản crawl trong data/raw/locdaunam/pages

Kết quả:
    Flutter/assets/news/articles.json   (trang danh sách + toàn bộ bài viết dạng block)
    Flutter/assets/news/<ảnh>           (ảnh bìa; PNG lớn được đổi sang JPEG bằng `sips` của macOS)

Chỉ dùng thư viện chuẩn Python 3.
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import news_blocks as nb  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "Flutter", "assets", "news")
RAW_DIR = os.path.join(ROOT, "data", "raw", "locdaunam", "pages")
ASSET_PREFIX = "assets/news/"
WORDS_PER_MINUTE = 200
PNG_LIMIT = 400_000  # PNG lớn hơn mức này thì nén thành JPEG


def page_html(path: str, offline: bool) -> str:
    """`/tin-tuc/abc` -> HTML (web hoặc bản lưu)."""
    if offline:
        name = path.strip("/").replace("/", "__") + ".html"
        with open(os.path.join(RAW_DIR, name), encoding="utf-8") as f:
            return f.read()
    return nb.fetch(nb.SITE + path)


def sitemap_slugs(offline: bool) -> list[str]:
    if offline:
        with open(os.path.join(ROOT, "data", "raw", "locdaunam", "urls.txt"), encoding="utf-8") as f:
            urls = f.read().split()
    else:
        urls = re.findall(r"<loc>(.*?)</loc>", nb.fetch(nb.SITE + "/sitemap.xml"))
    out = []
    for u in urls:
        m = re.search(r"/tin-tuc/([^/?#]+)/?$", u.strip())
        if m and m.group(1) not in out:
            out.append(m.group(1))
    return out


def download_image(web_path: str, offline: bool) -> str | None:
    """Tải ảnh gốc về assets/news, trả về đường dẫn asset."""
    web_path = nb.original_image(web_path)
    if not web_path:
        return None
    name = os.path.basename(web_path.split("?")[0])
    stem, ext = os.path.splitext(name)
    dest = os.path.join(OUT_DIR, name)
    jpg = os.path.join(OUT_DIR, stem + ".jpg")
    if offline:
        for p in (jpg, dest):
            if os.path.exists(p):
                return ASSET_PREFIX + os.path.basename(p)
        return None
    url = web_path if web_path.startswith("http") else nb.SITE + web_path
    try:
        data = nb.fetch(url, binary=True)
    except RuntimeError as e:
        print("  ! bỏ qua ảnh:", e)
        return None
    with open(dest, "wb") as f:
        f.write(data)
    # Ảnh bìa trên web là PNG 1–3 MB: nén lại để app không phình (chỉ khi có sips).
    if ext.lower() == ".png" and len(data) > PNG_LIMIT and shutil.which("sips"):
        r = subprocess.run(
            ["sips", "-s", "format", "jpeg", "-s", "formatOptions", "72", "-Z", "1200", dest, "--out", jpg],
            capture_output=True,
        )
        if r.returncode == 0 and os.path.exists(jpg):
            os.remove(dest)
            return ASSET_PREFIX + os.path.basename(jpg)
    return ASSET_PREFIX + name


def json_ld(html: str, kind: str) -> dict:
    for m in re.finditer(r'<script type="application/ld\+json">(.*?)</script>', html, re.S):
        try:
            d = json.loads(m.group(1))
        except ValueError:
            continue
        for item in d if isinstance(d, list) else [d]:
            if isinstance(item, dict) and item.get("@type") == kind:
                return item
    return {}


# ---------------------------------------------------------------- trang danh sách

def parse_listing(html: str) -> tuple[dict, list[dict]]:
    main = nb.main_node(html)
    page = {"eyebrow": "", "title": "", "description": "", "sections": []}
    header = main.find("header")
    if header is not None:
        ps = header.find_all("p")
        h1 = header.find("h1")
        page["title"] = h1.text() if h1 else ""
        if ps:
            page["eyebrow"] = ps[0].text()
        if len(ps) > 1:
            page["description"] = ps[1].text()

    for d in main.find_all("div"):
        if "journal-cover" in d.cls.split():
            ps = d.find_all("p")
            h2 = d.find("h2")
            img = d.find("img")
            page["cover"] = {
                "kicker": ps[0].text() if ps else "",
                "title": h2.text() if h2 else "",
                "text": ps[1].text() if len(ps) > 1 else "",
                "imageSrc": nb.original_image(img.attrs.get("src", "")) if img is not None else None,
                "imageAlt": img.attrs.get("alt", "") if img is not None else "",
            }
            break

    cards = []
    for sec in main.find_all("section"):
        h2 = sec.find("h2")
        section = {"title": h2.text() if h2 else "", "slugs": []}
        # Thẻ nổi bật dẫn sang trang khác (vd /tet-2027)
        for a in sec.children:
            if isinstance(a, nb.Node) and a.tag == "a" and a.find("h3") is not None:
                p = a.find("p")
                section["feature"] = {
                    "title": a.find("h3").text(),
                    "text": p.text() if p else "",
                    "href": a.attrs.get("href", ""),
                }
        for art in sec.find_all("article"):
            link = next((a for a in art.find_all("a") if "/tin-tuc/" in (a.attrs.get("href") or "") and a.text()), None)
            if link is None:
                continue
            slug = link.attrs["href"].rstrip("/").rsplit("/", 1)[-1]
            h3 = art.find("h3")
            img = art.find("img")
            tm = art.find("time")
            # <p> đứng trước <h3> là nhãn chuyên mục, <p> sau là mô tả
            before, after, seen = [], [], False
            for n in _walk(art):
                if n is h3:
                    seen = True
                elif n.tag == "p":
                    (after if seen else before).append(n.text())
            cards.append({
                "slug": slug,
                "title": h3.text() if h3 else link.text(),
                "category": before[0] if before else "",
                "excerpt": after[0] if after else "",
                "date": (tm.attrs.get("datetime") or "")[:10] if tm is not None else None,
                "imageSrc": nb.original_image(img.attrs.get("src", "")) if img is not None else None,
                "section": section["title"],
            })
            section["slugs"].append(slug)
        if section["slugs"] or section.get("feature"):
            page["sections"].append(section)

    aside = main.find("aside")
    if aside is not None:
        h = aside.find("h2")
        page["links"] = {
            "title": h.text() if h else "",
            "items": [{"text": a.text(), "href": a.attrs.get("href", "")} for a in aside.find_all("a")],
        }
    return page, cards


def _walk(n):
    for c in n.children:
        if isinstance(c, nb.Node):
            yield c
            yield from _walk(c)


# ---------------------------------------------------------------- bài viết

def parse_article(html: str, slug: str) -> dict:
    main = nb.main_node(html)
    art = main.find("article") or main
    header = art.find("header")
    out = {"slug": slug, "url": f"{nb.SITE}/tin-tuc/{slug}"}
    lead_blocks = []
    if header is not None:
        h1 = header.find("h1")
        out["headline"] = h1.text() if h1 else ""
        tm = header.find("time")
        if tm is not None:
            out["updated"] = (tm.attrs.get("datetime") or "")[:10]
        rest = []
        seen_h1 = False
        for c in header.children:
            if not isinstance(c, nb.Node):
                continue
            if c is h1:
                seen_h1 = True
                continue
            has_time = c.find("time") is not None
            if c.tag == "p" and not seen_h1:
                out["kicker"] = c.text()
            elif has_time and c.tag == "p":
                out["byline"] = c.text()
            elif has_time:
                # dòng meta: ngày cập nhật · chuyên mục · nút chia sẻ
                out["byline"] = tm.text()
                for d in c.children:
                    if isinstance(d, nb.Node) and d.tag == "div" and d.find("time") is None:
                        out["category"] = d.text()
            elif c.tag == "p" and "lead" not in out:
                out["lead"] = c.text()
            else:
                rest.append(c)
        lead_blocks = nb.to_blocks(rest)

    related: list[dict] = []
    body_nodes = [c for c in art.children if c is not header]
    blocks = lead_blocks + nb.to_blocks(body_nodes, related)
    out["blocks"] = blocks
    out["related"] = [r for r in related if r["slug"] and r["slug"] != slug]

    ld = json_ld(html, "Article")
    for k_src, k_dst in (("datePublished", "published"), ("dateModified", "updated"), ("description", "description")):
        if ld.get(k_src) and not out.get(k_dst):
            out[k_dst] = ld[k_src][:10] if "date" in k_src else ld[k_src]
    m = re.search(r'<meta name="description" content="([^"]*)"', html)
    if m and not out.get("description"):
        import html as _h
        out["description"] = _h.unescape(m.group(1))
    return out


def reading_minutes(a: dict) -> int:
    text = " ".join([a.get("headline", ""), a.get("lead", ""), nb.block_text(a["blocks"])])
    return max(1, round(len(text.split()) / WORDS_PER_MINUTE))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--offline", action="store_true", help="đọc data/raw thay vì web")
    args = ap.parse_args()
    os.makedirs(OUT_DIR, exist_ok=True)

    print("• Trang danh sách /tin-tuc")
    page, cards = parse_listing(page_html("/tin-tuc", args.offline))
    by_slug = {c["slug"]: c for c in cards}
    # Sitemap là nguồn chính; bài chưa có thẻ ở trang danh sách vẫn được lấy.
    slugs = [c["slug"] for c in cards]
    for s in sitemap_slugs(args.offline):
        if s not in slugs:
            slugs.append(s)
    print(f"  {len(slugs)} bài: {', '.join(slugs)}")

    cover = page.get("cover")
    if cover:
        cover["image"] = download_image(cover.pop("imageSrc"), args.offline)

    articles = []
    for slug in slugs:
        print("• Bài", slug)
        try:
            a = parse_article(page_html(f"/tin-tuc/{slug}", args.offline), slug)
        except (RuntimeError, OSError) as e:
            print("  ! lỗi, bỏ qua:", e)
            continue
        card = by_slug.get(slug, {})
        a["title"] = card.get("title") or a.get("headline", slug)
        a["category"] = card.get("category") or a.get("category") or (a.get("kicker") or "").title() or "Cẩm nang"
        a["section"] = card.get("section", "")
        a["excerpt"] = card.get("excerpt") or a.get("description") or a.get("lead", "")
        a["date"] = card.get("date") or a.get("updated") or a.get("published")
        a["image"] = download_image(card["imageSrc"], args.offline) if card.get("imageSrc") else None

        # Ảnh trong bài: tải về; ảnh trùng ảnh bìa thì chỉ giữ chú thích (màn chi tiết đã vẽ bìa).
        cover_stem = os.path.splitext(os.path.basename(a["image"]))[0] if a["image"] else None

        def localize(blocks):
            keep = []
            for b in blocks:
                if b["t"] == "box":
                    b["blocks"] = localize(b["blocks"])
                if b["t"] == "img":
                    stem = os.path.splitext(os.path.basename(b["src"].split("?")[0]))[0]
                    asset = download_image(b["src"], args.offline)
                    if a["image"] is None and asset:
                        a["image"] = asset
                        a.setdefault("imageAlt", b.get("alt", ""))
                        if b.get("caption"):
                            a["imageCaption"] = b["caption"]
                        continue
                    if stem == cover_stem:
                        a["imageAlt"] = b.get("alt", "")
                        if b.get("caption"):
                            a["imageCaption"] = b["caption"]
                        continue
                    if not asset:
                        continue
                    b["src"] = asset
                keep.append(b)
            return keep

        a["blocks"] = localize(a["blocks"])
        a["readingMinutes"] = reading_minutes(a)
        articles.append(a)
        print(f"  {len(a['blocks'])} block, ~{a['readingMinutes']} phút đọc, ảnh: {a['image']}")

    if not articles:
        print("Không lấy được bài nào — giữ nguyên file cũ.")
        return 1

    data = {
        "source": nb.SITE + "/tin-tuc",
        "generatedAt": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "page": page,
        "articles": articles,
    }
    path = os.path.join(OUT_DIR, "articles.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print(f"✓ {path} ({os.path.getsize(path) // 1024} KB, {len(articles)} bài)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
