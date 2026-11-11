#!/usr/bin/env python3
"""Dựng dữ liệu "Xin xăm" cho app từ các ES module GỐC của tuvi-ai-three.vercel.app.

    python3 crawler/tuvi_xam_build.py            # tải lại module từ web rồi dựng asset
    python3 crawler/tuvi_xam_build.py --offline  # dùng bản crawl sẵn trong data/raw/tuvi

Cách làm: không gõ lại kho xăm, không dịch tay logic ghép lời giải sang Dart. Script tải
các module (đi theo `import` đệ quy từ module gốc), rồi cho JavaScriptCore của macOS
(`jsc -m`) chạy `crawler/tuvi_xam_dump.js` — file này gọi đúng hàm của web
(fortuneById, explainFortune, literaryReading, fortuneDossier, poemColumns,
fortuneRevealSummary, fortuneReportText) cho 2 bộ × 100 quẻ × 4 chủ đề và in JSON.

Kết quả: Flutter/assets/tuvi/xam_meta.json, xam_guanyin.json, xam_guigu.json.
"""
import json
import re
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SITE = "https://tuvi-ai-three.vercel.app"
RAW = ROOT / "data" / "raw" / "tuvi"            # bản crawl chung (chỉ đọc)
WORK = ROOT / "data" / "raw" / "tuvi_xam"       # bản tải mới của riêng script này
ASSETS = ROOT / "Flutter" / "assets" / "tuvi"
DUMP = Path(__file__).resolve().parent / "tuvi_xam_dump.js"
JSC_CANDIDATES = [
    "/System/Library/Frameworks/JavaScriptCore.framework/Versions/Current/Helpers/jsc",
    "/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc",
    "/System/Library/Frameworks/JavaScriptCore.framework/Versions/Current/Resources/jsc",
]
# Module mà tuvi_xam_dump.js import trực tiếp; phần còn lại lần theo `import`.
ENTRIES = [
    "fortune-draw.js", "fortune-reading.js", "fortune-literary.js", "fortune-dossier.js",
    "fortune-poem-view.js", "fortune-reveal.js", "fortune-report.js",
    "fortune-edition-bindings.js",
]
IMPORT_RE = re.compile(r"""(?:import|export)\s[^'"]*?from\s*['"]\./([\w.-]+\.js)['"]|import\s*['"]\./([\w.-]+\.js)['"]""")


def find_jsc() -> str:
    for p in JSC_CANDIDATES:
        if Path(p).exists():
            return p
    sys.exit("Không tìm thấy JavaScriptCore shell (jsc) của macOS.")


def fetch(name: str) -> str:
    req = urllib.request.Request(f"{SITE}/{name}", headers={"User-Agent": "DemNgayTet-crawler"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.read().decode("utf-8")


def collect(offline: bool) -> list[str]:
    """Lấy module gốc + toàn bộ phụ thuộc vào WORK; trả về danh sách tên file."""
    if WORK.exists():
        shutil.rmtree(WORK)
    WORK.mkdir(parents=True)
    todo, done = list(ENTRIES), []
    while todo:
        name = todo.pop()
        if name in done:
            continue
        text = (RAW / name).read_text("utf-8") if offline else fetch(name)
        if "export" not in text:
            sys.exit(f"{name}: nội dung tải về không phải ES module.")
        (WORK / name).write_text(text, "utf-8")
        done.append(name)
        for a, b in IMPORT_RE.findall(text):
            dep = a or b
            if dep not in done:
                todo.append(dep)
    return sorted(done)


def evaluate(jsc: str) -> dict:
    # jsc phân giải `./x.js` theo thư mục của file gốc → chép file dump vào cạnh module.
    entry = WORK / "__tuvi_xam_dump.js"
    shutil.copyfile(DUMP, entry)
    try:
        p = subprocess.run([jsc, "-m", entry.name], cwd=WORK, capture_output=True, text=True, timeout=300)
    finally:
        entry.unlink(missing_ok=True)
    if p.returncode != 0 or not p.stdout.strip():
        sys.exit("jsc lỗi:\n" + (p.stderr or p.stdout)[-3000:])
    return json.loads(p.stdout)


def validate(data: dict) -> None:
    intents = list(data["meta"]["intents"])
    assert intents == ["general", "work", "bond", "self"], intents
    for system, sticks in data["systems"].items():
        assert [s["id"] for s in sticks] == list(range(1, 101)), system
        for s in sticks:
            where = f"{system} {s['id']}"
            for key in ("title", "poem", "meaning", "action", "source", "sourceScope", "version"):
                assert s[key].strip(), f"{where}: thiếu {key}"
            assert s["literary"]["translation"], where
            assert s["columns"]["original"] == s["poem"], where
            assert s["reveal"]["meaning"].strip(), where
            assert len(s["intents"]["general"]["sections"]) == 8, where
            for it in intents:
                assert s["intents"][it]["reportHash"], where
            if system == "guanyin":
                assert s["grade"] in ("Thượng", "Trung", "Hạ"), where
                assert s["traditional"] and s["traditional"]["original"].strip(), where


def write(name: str, obj) -> int:
    path = ASSETS / name
    path.write_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":")), "utf-8")
    return path.stat().st_size


def main() -> None:
    offline = "--offline" in sys.argv
    jsc = find_jsc()
    modules = collect(offline)
    print(f"{'Đọc' if offline else 'Tải'} {len(modules)} module: {', '.join(modules)}")
    data = evaluate(jsc)
    validate(data)
    ASSETS.mkdir(parents=True, exist_ok=True)
    data["meta"]["modules"] = modules
    sizes = {"xam_meta.json": write("xam_meta.json", data["meta"])}
    for system, sticks in data["systems"].items():
        sizes[f"xam_{system}.json"] = write(f"xam_{system}.json", {"system": system, "sticks": sticks})
    for system, sticks in data["systems"].items():
        print(f"  {system}: {len(sticks)} quẻ × {len(data['meta']['intents'])} chủ đề")
    for name, size in sizes.items():
        print(f"  {name}: {size / 1024:.0f} KB")


if __name__ == "__main__":
    main()
