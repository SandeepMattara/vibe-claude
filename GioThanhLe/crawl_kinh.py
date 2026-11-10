"""Crawl kinh nguyện từ conggiao.org/dao-cong-giao/tat-ca-cac-kinh/
-> Flutter/assets/kinh.json  ([{id, ten, url, html}], theo thứ tự trang gốc).

Cache trang thô ở data/kinh_cache/ để chạy lại không phải tải lại.
"""
import hashlib
import html
import json
import os
import re
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(ROOT, "data", "kinh_cache")
OUT = os.path.join(ROOT, "Flutter", "assets", "kinh.json")
INDEX = "https://www.conggiao.org/dao-cong-giao/tat-ca-cac-kinh/"
UA = {"User-Agent": "Mozilla/5.0 (GioThanhLe crawler)"}


def fetch(url, tries=4):
    path = os.path.join(CACHE, hashlib.md5(url.encode()).hexdigest() + ".html")
    if os.path.exists(path):
        return open(path, encoding="utf-8").read()
    for i in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
                page = r.read().decode("utf-8", "replace")
            break
        except Exception:
            if i == tries - 1:
                raise
            time.sleep(2 * (i + 1))
    with open(path, "w", encoding="utf-8") as f:
        f.write(page)
    time.sleep(0.3)
    return page


def links():
    page = fetch(INDEX)
    body = page[page.find('itemprop="articleBody"'):]
    body = body[:body.find("</article>")]
    seen, out = set(), []
    for href, title in re.findall(r'<li><a href="(https://www\.conggiao\.org/[^"#]+)"[^>]*>(.*?)</a>', body, re.S):
        if href in seen:
            continue
        seen.add(href)
        out.append((href, html.unescape(re.sub(r"<[^>]+>", "", title)).strip()))
    return out


def clean_body(page):
    m = re.search(r'<div class="post_content" itemprop="articleBody">(.*?)</div>\s*</article>', page, re.S)
    if not m:
        m = re.search(r'itemprop="articleBody">(.*)', page, re.S)
    s = m.group(1) if m else ""
    s = s.split("</article>")[0]
    s = re.sub(r"<(script|style|iframe|ins|form)[^>]*>.*?</\1>", "", s, flags=re.S | re.I)
    # bỏ chia sẻ/quảng cáo, ảnh, link nội bộ (giữ chữ)
    s = re.sub(r"<img[^>]*>", "", s)
    s = re.sub(r"</?(a|center|font|div)[^>]*>", "", s, flags=re.I)
    # chỉ giữ thuộc tính màu chữ, bỏ font/size/width...
    s = re.sub(r'\s(width|height|class|id|align|border|cellpadding|cellspacing)="[^"]*"', "", s)
    s = re.sub(r'style="[^"]*?color:\s*(#[0-9a-fA-F]{3,6})[^"]*"', r'style="color:\1"', s)
    s = re.sub(r'\sstyle="(?!color:)[^"]*"', "", s)
    s = re.sub(r"<p>(\s|&nbsp;|<br\s*/?>)*</p>", "", s)
    return s.strip()


def _safe(url):
    try:
        return fetch(url)
    except Exception as e:  # link chết trên trang gốc
        print("lỗi", url, e)
        return ""


def slug(url):
    return url.rstrip("/").rsplit("/", 1)[-1]


def main():
    os.makedirs(CACHE, exist_ok=True)
    items = links()
    print(len(items), "kinh")
    with ThreadPoolExecutor(4) as ex:
        pages = list(ex.map(lambda x: _safe(x[0]), items))
    out = []
    for (url, title), page in zip(items, pages):
        body = clean_body(page)
        if len(re.sub(r"<[^>]+>|\s", "", body)) < 20:
            print("bỏ (trống):", title)
            continue
        out.append({"id": slug(url), "ten": title, "url": url, "html": body})
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False)
    print("Đã lưu", len(out), "kinh ->", OUT, f"({os.path.getsize(OUT) // 1024} KB)")


if __name__ == "__main__":
    main()
