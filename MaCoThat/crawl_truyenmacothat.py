#!/usr/bin/env python3
"""Crawl one category of truyenmacothat.net into the shared reader-app format.

Usage: python3 crawl_truyenmacothat.py [--category 10513] [--name "Truyện Ma Ngắn"]
       [--limit N] [--workers 3]

Story list comes from the WordPress REST API; chapter text from the story
pages (chapter 1 = /truyen/<slug>/, chapter N = /truyen/<slug>/chuong-N/).
Output: data/truyenmacothat-<postId>/story.json + chapters/0001.json ...
Re-running skips stories already complete.
"""
import argparse
import html
import json
import re
import subprocess
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path

UA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 Chrome/124 Safari/537.36"
SITE = "https://truyenmacothat.net"
DELAY = 0.4
OUT = Path(__file__).parent / "data"


def get(url, retries=6):
    for i in range(retries):
        r = subprocess.run(["curl", "-sSL", "--connect-timeout", "10", "--max-time", "40",
                            "-A", UA, "-w", "\n%{http_code}", url], capture_output=True)
        if r.returncode == 0:
            body, _, code = r.stdout.decode("utf-8", "replace").rpartition("\n")
            if code == "200":
                return body
            if code == "404":
                return None
        if i == retries - 1:
            raise RuntimeError(f"{url}: curl {r.returncode}")
        time.sleep(2 + i * 2)


def clean(raw_html):
    """HTML -> plain text, paragraphs separated by one blank line."""
    t = re.sub(r"(?is)<(script|style)[^>]*>.*?</\1>", "", raw_html)
    t = re.sub(r"(?i)<br\s*/?>", "\n", t)
    t = re.sub(r"(?i)</p\s*>|<p[^>]*>|</?div[^>]*>|</?h\d[^>]*>", "\n\n", t)
    t = re.sub(r"<[^>]+>", "", t)
    t = html.unescape(t).replace(" ", " ").replace("\r", "")
    lines = [re.sub(r"[ \t]+", " ", l).strip() for l in t.split("\n")]
    paras, buf = [], []
    for l in lines:
        if l:
            buf.append(l)
        elif buf:
            paras.append("\n".join(buf))
            buf = []
    if buf:
        paras.append("\n".join(buf))
    return "\n\n".join(paras)


def reader_text(page):
    m = re.search(r'<div class="reader-text">(.*?)</div>\s*</div>\s*<div class="chapter-nav-wrap',
                  page, re.S) or re.search(r'<div class="reader-text">(.*?)</div>', page, re.S)
    return clean(m.group(1)) if m else ""


def chapter_urls(page, first_url):
    # Dropdown "Ch. n/N" lists every chapter; no dropdown = 1 chapter.
    sel = re.search(r'<select class="chapter-jump">(.*?)</select>', page, re.S)
    if not sel:
        return [first_url]
    urls = re.findall(r'data-url="([^"]+)"', sel.group(1))
    return list(dict.fromkeys(urls)) or [first_url]


def list_stories(category, limit):
    out, page = [], 1
    while True:
        raw = get(f"{SITE}/wp-json/wp/v2/truyen?the-loai={category}&per_page=100&page={page}"
                  "&_fields=id,slug,link,title,excerpt,date,modified,tinh-trang")
        if not raw:
            break
        items = json.loads(raw)
        if not items:
            break
        out += items
        print(f"  danh sách trang {page}: {len(out)} truyện")
        if limit and len(out) >= limit:
            return out[:limit]
        if len(items) < 100:  # trang cuối
            break
        page += 1
        time.sleep(DELAY)
    return out


def crawl_story(item, collection):
    root = OUT / f"truyenmacothat-{item['id']}"
    if (root / "story.json").exists():
        return "skip"
    first = item["link"]
    page = get(first)
    if page is None:
        return "404"
    urls = chapter_urls(page, first)
    (root / "chapters").mkdir(parents=True, exist_ok=True)
    index = []
    title = html.unescape(item["title"]["rendered"]).strip()
    for n, url in enumerate(urls, 1):
        if n > 1:
            time.sleep(DELAY)
            page = get(url)
            if page is None:
                continue
        text = reader_text(page)
        if not text:
            continue
        ch_title = title if len(urls) == 1 else f"Chương {n}"
        f = root / "chapters" / f"{n:04d}.json"
        f.write_text(json.dumps({"index": n, "sourceId": url, "title": ch_title,
                                 "url": url, "text": text}, ensure_ascii=False, indent=1), "utf-8")
        index.append({"index": n, "title": ch_title, "file": f"chapters/{f.name}",
                      "chars": len(text)})
    if not index:
        return "empty"
    story = {
        "source": "truyenmacothat",
        "sourceId": str(item["id"]),
        "url": first,
        "collection": collection,
        "title": title,
        "author": None,
        "description": clean(item.get("excerpt", {}).get("rendered", "")),
        "cover": None,
        "tags": [],
        "completed": None,
        "publishedAt": item.get("date"),
        "chapterCount": len(index),
        "crawledAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "chapters": index,
    }
    # story.json written last = story complete.
    (root / "story.json").write_text(json.dumps(story, ensure_ascii=False, indent=1), "utf-8")
    return len(index)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--category", default="10513")
    ap.add_argument("--name", default="Truyện Ma Ngắn")
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--workers", type=int, default=3)
    a = ap.parse_args()

    items = list_stories(a.category, a.limit)
    print(f"Tổng {len(items)} truyện")
    done = [0]

    def job(item):
        try:
            r = crawl_story(item, a.name)
        except Exception as e:
            r = f"lỗi: {e}"
        done[0] += 1
        print(f"[{done[0]}/{len(items)}] {item['slug']}: {r}", flush=True)
        time.sleep(DELAY)

    with ThreadPoolExecutor(a.workers) as ex:
        list(ex.map(job, items))


if __name__ == "__main__":
    main()
