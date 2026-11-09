#!/usr/bin/env python3
"""Truyện ma Nguyễn Ngọc Ngạn từ nghetruyenma.net (chuyên mục id 5).

Usage: python3 crawl_nguyenngocngan.py
Output: data/audio/nguyen-ngoc-ngan.json, rows
  [postId, date, title, link, image, [catIds], [[tên phần, url]...]]

Story list from the WordPress REST API; MP3 list read from each post's player
(`title:"…",mp3:"…"`, files on archive.org item nguyenngocnganfull). Ids are
the nghetruyenma post ids, so progress is shared with "Nghe Truyện Ma MP3".
"""
import html
import json
import re
import time
from datetime import datetime, timezone
from pathlib import Path

from crawl_nghetruyenma import API, FIELDS, get

CATEGORY = 5  # Truyện Ma Nguyễn Ngọc Ngạn
OUT = Path(__file__).parent / "data" / "audio" / "nguyen-ngoc-ngan.json"
TRACK = re.compile(r'title:\s*"((?:[^"\\]|\\.)*)"\s*,\s*mp3:\s*"([^"]+)"')


def main():
    posts = json.loads(get(f"{API}/posts?categories={CATEGORY}&per_page=100&_fields={FIELDS}"))
    items = []
    for p in posts:
        title = html.unescape(p["title"]["rendered"]).strip()
        page = get(p["link"])
        tracks, seen = [], set()
        for name, url in TRACK.findall(page or ""):
            url = url.replace("\\/", "/")
            if url in seen:
                continue
            seen.add(url)
            tracks.append([html.unescape(name).strip(), url])
        if not tracks:
            print(f"  ! {title}: không có file nghe")
            continue
        if len(tracks) == 1:
            tracks[0][0] = title
        img = ((p.get("yoast_head_json") or {}).get("og_image") or [{}])[0].get("url")
        items.append([p["id"], p["date"], title, p["link"], img, p.get("categories", []), tracks])
        print(f"  {title} ({len(tracks)} phần)")
        time.sleep(0.4)
    items.sort(key=lambda r: r[2])
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps({
        "crawledAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "source": "https://nghetruyenma.net/truyen-ma-nguyen-ngoc-ngan",
        "categories": {}, "items": items}, ensure_ascii=False, indent=1), "utf-8")
    print(f"Xong: {len(items)} truyện, {sum(len(r[6]) for r in items)} file -> {OUT}")


if __name__ == "__main__":
    main()
