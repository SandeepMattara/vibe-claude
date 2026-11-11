#!/usr/bin/env python3
"""Đối chiếu bản tái tạo almanac trên thiết bị với phản hồi thật của server.

    python3 crawler/tuvi_almanac_verify.py              # dựng bundle + so mọi fixture
    python3 crawler/tuvi_almanac_verify.py --fetch D…   # tải thêm fixture (tuần tự, lịch sự)

1. Dựng Flutter/assets/tuvi/almanac_engine.js = crawler/vendor/lunar.js (lunar-javascript
   1.7.7, chủ dự án tự tải) + crawler/tuvi_almanac_local.js, chèn bảng nhãn nghi/kỵ tiếng Việt
   gom từ fixture (nhãn đúng như server trả).
2. Chạy bundle bằng jsc của macOS cho mỗi ngày trong crawler/tuvi_almanac_fixtures/ và so
   sánh sâu (deep-equal) với JSON server; in tỉ lệ khớp và các trường lệch.
"""
import json
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
FIX = HERE / "tuvi_almanac_fixtures"
VENDOR = HERE / "vendor" / "lunar.js"
LOCAL = HERE / "tuvi_almanac_local.js"
OUT = ROOT / "Flutter" / "assets" / "tuvi" / "almanac_engine.js"
JSC = "/System/Library/Frameworks/JavaScriptCore.framework/Versions/Current/Helpers/jsc"
API = "https://tuvi-ai-three.vercel.app/api/almanac?date="


def fetch(dates):
    for d in dates:
        path = FIX / f"{d}.json"
        if path.exists():
            continue
        with urllib.request.urlopen(API + d, timeout=30) as r:
            path.write_bytes(r.read())
        print("đã lưu", path.name)
        time.sleep(1.0)


def vocab():
    voc = {}
    for f in sorted(FIX.glob("*.json")):
        day = json.loads(f.read_text("utf-8")).get("day") or {}
        for it in day.get("yiItems", []) + day.get("jiItems", []):
            if it.get("translated"):
                voc[it["han"]] = it["label"]
    return dict(sorted(voc.items()))


def medical():
    """Mục y tế/sinh sản server đánh dấu (không dùng để chọn giờ chăm sóc sức khỏe)."""
    med = {"求嗣": 1, "针灸": 1, "治病": 1, "求医": 1, "疗目": 1, "服药": 1}
    for f in sorted(FIX.glob("*.json")):
        day = json.loads(f.read_text("utf-8")).get("day") or {}
        for it in day.get("yiItems", []) + day.get("jiItems", []):
            if it.get("medical"):
                med[it["han"]] = 1
    return dict(sorted(med.items()))


def build():
    local = LOCAL.read_text("utf-8")
    marker = "/*VOCAB*/{}"
    assert marker in local
    local = local.replace(marker, json.dumps(vocab(), ensure_ascii=False))
    local = local.replace("/*MEDICAL*/{}", json.dumps(medical(), ensure_ascii=False))
    header = ("/* Sinh tự động bởi crawler/tuvi_almanac_verify.py — không sửa tay.\n"
              " * lunar-javascript 1.7.7 (MIT, 6tail) + lớp ánh xạ crawler/tuvi_almanac_local.js */\n")
    OUT.write_text(header + VENDOR.read_text("utf-8") + "\n;\n" + local + "\n", "utf-8")
    return OUT


def diff(a, b, path="", out=None):
    out = [] if out is None else out
    if isinstance(a, dict) and isinstance(b, dict):
        for k in sorted(set(a) | set(b)):
            if k not in a or k not in b:
                out.append(f"{path}.{k}: {'thiếu ở bản tái tạo' if k not in a else 'thừa'}")
            else:
                diff(a[k], b[k], f"{path}.{k}", out)
    elif isinstance(a, list) and isinstance(b, list):
        if len(a) != len(b):
            out.append(f"{path}: độ dài {len(a)} ≠ {len(b)}")
        for i, (x, y) in enumerate(zip(a, b)):
            diff(x, y, f"{path}[{i}]", out)
    elif a != b:
        out.append(f"{path}: {a!r} ≠ server {b!r}")
    return out


def main():
    if "--fetch" in sys.argv:
        fetch(sys.argv[sys.argv.index("--fetch") + 1:])
    bundle = build()
    files = sorted(FIX.glob("*.json"))
    dates = [f.stem for f in files]
    runner = HERE / "__almanac_run.js"
    runner.write_text(f"load({json.dumps(str(bundle))});\n" +
                      "".join(f"print(AlmanacEngine.forDate({json.dumps(d)}));\n" for d in dates), "utf-8")
    try:
        p = subprocess.run([JSC, str(runner)], capture_output=True, text=True, timeout=600)
    finally:
        runner.unlink(missing_ok=True)
    if p.returncode != 0:
        sys.exit(p.stderr[-3000:])
    lines = p.stdout.strip().split("\n")
    ok, field_stats = 0, {}
    for d, f, line in zip(dates, files, lines):
        mine, server = json.loads(line), json.loads(f.read_text("utf-8"))
        problems = diff(mine, server)
        if not problems:
            ok += 1
            continue
        print(f"✗ {d}: {len(problems)} chỗ lệch")
        for x in problems[:8]:
            print("   ", x)
        for x in problems:
            key = x.split(":")[0]
            key = "".join(c for c in key if not c.isdigit())
            field_stats[key] = field_stats.get(key, 0) + 1
    print(f"\nKhớp hoàn toàn {ok}/{len(dates)} fixture. Bundle: {bundle.stat().st_size // 1024} KB, {len(vocab())} nhãn nghi/kỵ.")
    for k, v in sorted(field_stats.items(), key=lambda kv: -kv[1]):
        print(f"  {v:4d} × {k}")
    sys.exit(0 if ok == len(dates) else 1)


if __name__ == "__main__":
    main()
