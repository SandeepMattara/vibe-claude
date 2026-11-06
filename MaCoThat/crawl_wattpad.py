#!/usr/bin/env python3
"""Crawl a Wattpad story into the shared reader-app format.

Usage: python3 crawl_wattpad.py <story_url_or_id> [--out data]

Output (same layout for every source site):
  data/<source>-<storyId>/story.json        meta + chapter index
  data/<source>-<storyId>/chapters/0001.json one file per chapter
Re-running skips chapters already downloaded.
"""
import argparse
import html
import json
import re
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

UA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 Chrome/124 Safari/537.36"
API = "https://www.wattpad.com"
DELAY = 1.0


def get(url, retries=8):
    # curl instead of urllib: urllib's TLS handshake to wattpad keeps timing out
    for i in range(retries):
        r = subprocess.run(["curl", "-sSL", "--connect-timeout", "10", "--max-time", "40", "-A", UA, url],
                           capture_output=True)
        if r.returncode == 0:
            return r.stdout.decode("utf-8")
        if i == retries - 1:
            raise RuntimeError(f"curl {r.returncode}: {r.stderr.decode().strip()}")
        print(f"   retry {i + 1}: curl {r.returncode}")
        time.sleep(2 + i)
    return ""


def clean(raw_html):
    """HTML -> plain text, paragraphs separated by one blank line."""
    t = re.sub(r"(?i)<br\s*/?>", "\n", raw_html)
    t = re.sub(r"(?i)</p\s*>|<p[^>]*>", "\n\n", t)
    t = re.sub(r"<[^>]+>", "", t)
    t = html.unescape(t).replace(" ", " ").replace("\r", "")
    lines = [re.sub(r"[ \t]+", " ", l).strip() for l in t.split("\n")]
    # collapse runs of empty lines -> one paragraph break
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


def fetch_chapter(part_id, declared_len):
    """Full chapter text. Default endpoint returns all pages; if it looks
    truncated, follow the 'next page' pages manually."""
    full = get(f"{API}/apiv2/storytext?id={part_id}")
    text = clean(full)
    if declared_len and len(full) < declared_len * 0.6:
        pages, p = [], 1
        while p < 50:
            chunk = get(f"{API}/apiv2/?m=storytext&id={part_id}&page={p}")
            if not chunk.strip():
                break
            pages.append(chunk)
            p += 1
            time.sleep(DELAY)
        alt = clean("\n".join(pages))
        if len(alt) > len(text):
            text = alt
    return text


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("story")
    ap.add_argument("--out", default=str(Path(__file__).parent / "data"))
    a = ap.parse_args()

    m = re.search(r"story/(\d+)", a.story) or re.match(r"(\d+)$", a.story)
    if not m:
        sys.exit("Không đọc được story id")
    sid = m.group(1)

    fields = ("id,title,description,url,cover,completed,mature,tags,numParts,"
              "language(name),user(name),parts(id,title,length,createDate,modifyDate)")
    meta = json.loads(get(f"{API}/api/v3/stories/{sid}?fields={fields}"))
    parts = meta["parts"]

    # "Đọc tiếp" check: the API part list should match numParts, and the last
    # chapter's "next part" button must point nowhere (or to a part we have).
    if meta.get("numParts") and meta["numParts"] != len(parts):
        print(f"  ! numParts={meta['numParts']} nhưng API trả {len(parts)} chương")
    known = {str(p["id"]) for p in parts}
    while True:
        try:
            page = get(f"{API}/{parts[-1]['id']}", retries=4)
        except Exception as e:
            print(f"  ? không check được 'đọc tiếp' ở chương cuối: {e}")
            break
        mm = re.search(r'"nextPart":(\{[^{}]*\})', page)
        nxt = json.loads(mm.group(1)) if mm else None
        if not nxt or str(nxt["id"]) in known:
            print("  'đọc tiếp' OK: chương cuối không còn chương sau")
            break
        print(f"  + chương thêm qua 'đọc tiếp': {nxt['title']}")
        parts.append(nxt)
        known.add(str(nxt["id"]))

    root = Path(a.out) / f"wattpad-{sid}"
    (root / "chapters").mkdir(parents=True, exist_ok=True)

    index = []
    for n, p in enumerate(parts, 1):
        f = root / "chapters" / f"{n:04d}.json"
        if f.exists():
            ch = json.loads(f.read_text("utf-8"))
        else:
            print(f"[{n}/{len(parts)}] {p['title']}")
            try:
                text = fetch_chapter(p["id"], p.get("length"))
            except Exception as e:
                print(f"   !! lỗi mạng: {e}")
                text = ""
            if not text:
                print("   !! rỗng, bỏ qua (chạy lại sau)")
                continue
            ch = {"index": n, "sourceId": str(p["id"]), "title": p["title"].strip(),
                  "url": f"https://www.wattpad.com/{p['id']}", "text": text}
            f.write_text(json.dumps(ch, ensure_ascii=False, indent=1), "utf-8")
            time.sleep(DELAY)
        index.append({"index": n, "title": ch["title"], "file": f"chapters/{f.name}",
                      "chars": len(ch["text"])})

    story = {
        "source": "wattpad",
        "sourceId": sid,
        "url": f"https://www.wattpad.com/story/{sid}",
        "title": meta["title"],
        "author": meta.get("user", {}).get("name"),
        "description": meta.get("description", ""),
        "cover": meta.get("cover"),
        "tags": meta.get("tags", []),
        "language": (meta.get("language") or {}).get("name"),
        "completed": meta.get("completed"),
        "mature": meta.get("mature"),
        "chapterCount": len(index),
        "crawledAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "chapters": index,
    }
    (root / "story.json").write_text(json.dumps(story, ensure_ascii=False, indent=1), "utf-8")
    print(f"Xong: {len(index)}/{len(parts)} chương -> {root}")


if __name__ == "__main__":
    main()
