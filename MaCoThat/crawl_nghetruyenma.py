#!/usr/bin/env python3
"""Snapshot of every audio story on nghetruyenma.net (list only, no MP3).

Usage: python3 crawl_nghetruyenma.py
Output: data/audio/nghetruyenma.json
  {"crawledAt", "categories": {id: name},
   "items": [[id, date, title, link, image, [catIds]], ...] newest first}
MP3 URLs live in each story page's player and are resolved by the app when a
story is opened; new stories are pulled by the app (REST `after=`).
"""
import html
import json
import subprocess
import time
from datetime import datetime, timezone
from pathlib import Path

UA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 Chrome/124 Safari/537.36"
API = "https://nghetruyenma.net/wp-json/wp/v2"
OUT = Path(__file__).parent / "data" / "audio" / "nghetruyenma.json"
FIELDS = "id,date,title,link,categories,yoast_head_json.og_image"


def get(url, retries=6):
    for i in range(retries):
        r = subprocess.run(["curl", "-sSL", "--connect-timeout", "10", "--max-time", "60",
                            "-A", UA, "-w", "\n%{http_code}", url], capture_output=True)
        body, _, code = r.stdout.decode("utf-8", "replace").rpartition("\n")
        if r.returncode == 0 and code == "200":
            return body
        if code == "400":  # past the last page
            return None
        print(f"   retry {i + 1}: curl {r.returncode} http {code}")
        time.sleep(2 + i * 2)
    raise RuntimeError(url)


def main():
    cats = {str(c["id"]): html.unescape(c["name"]) for c in json.loads(
        get(f"{API}/categories?per_page=100&_fields=id,name"))}
    items, seen, page = [], set(), 1
    while True:
        raw = get(f"{API}/posts?per_page=100&page={page}&_fields={FIELDS}")
        if raw is None:
            break
        batch = json.loads(raw)
        if not batch:
            break
        for p in batch:
            if p["id"] in seen:
                continue
            seen.add(p["id"])
            img = ((p.get("yoast_head_json") or {}).get("og_image") or [{}])[0].get("url")
            items.append([p["id"], p["date"], html.unescape(p["title"]["rendered"]).strip(),
                          p["link"], img, p.get("categories", [])])
        print(f"  trang {page}: {len(items)} truyện", flush=True)
        if len(batch) < 100:
            break
        page += 1
        time.sleep(0.3)
    items.sort(key=lambda x: (x[1], x[0]), reverse=True)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps({
        "crawledAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "categories": cats, "items": items}, ensure_ascii=False, separators=(",", ":")), "utf-8")
    print(f"Xong: {len(items)} truyện -> {OUT} ({OUT.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
