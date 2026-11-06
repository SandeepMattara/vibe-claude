#!/usr/bin/env python3
"""Copy crawled stories (data/<source>-<id>/) into the Flutter app assets.

Writes app/assets/library/index.json (list of stories, no chapter text) and
rewrites the asset folder list in app/pubspec.yaml between the LIBRARY markers.
Run after every crawl:  python3 sync_assets.py
"""
import json
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).parent
SRC = ROOT / "data"
APP = ROOT / "app"
DST = APP / "assets" / "library"

if DST.exists():
    shutil.rmtree(DST)
DST.mkdir(parents=True)

index = []
for d in sorted(p for p in SRC.iterdir() if (p / "story.json").exists()):
    shutil.copytree(d, DST / d.name)
    s = json.loads((d / "story.json").read_text("utf-8"))
    index.append({k: s.get(k) for k in (
        "source", "sourceId", "collection", "title", "author", "cover", "tags",
        "completed", "chapterCount", "publishedAt", "crawledAt")}
        | {"dir": d.name, "chars": sum(c.get("chars", 0) for c in s["chapters"])})

# Danh sách truyện MP3 (crawl_nghetruyenma.py) -> app/assets/audio/
AUDIO = APP / "assets" / "audio"
if (SRC / "audio").exists():
    if AUDIO.exists():
        shutil.rmtree(AUDIO)
    shutil.copytree(SRC / "audio", AUDIO)

(DST / "index.json").write_text(json.dumps(index, ensure_ascii=False, indent=1), "utf-8")

dirs = ["assets/library/"] + [
    f"assets/library/{e['dir']}/{sub}" for e in index for sub in ("", "chapters/")]
block = "\n".join(f"    - {x}" for x in dirs)
pub = APP / "pubspec.yaml"
txt = pub.read_text("utf-8")
txt = re.sub(r"    # LIBRARY>\n.*?    # <LIBRARY\n",
             f"    # LIBRARY>\n{block}\n    # <LIBRARY\n", txt, flags=re.S)
pub.write_text(txt, "utf-8")
print(f"{len(index)} truyện -> {DST}")
