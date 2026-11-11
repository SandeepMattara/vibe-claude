#!/usr/bin/env python3
"""Đối chiếu bộ tính lá số trên máy (TuviEngine.makeChart) với API thật `/api/chart`.

    python3 crawler/tuvi_chart_verify.py --fetch   # tải các ca còn thiếu (tuần tự, chậm rãi)
    python3 crawler/tuvi_chart_verify.py           # chạy jsc so sánh từng ca với fixture

Fixture: crawler/tuvi_fixtures/case_XX.json = {"request": payload, "status": http, "response": body}.
`checksum` của server không tái tạo được (thuật toán băm không công bố) nên bị loại khỏi phép so.
"""
import argparse, json, subprocess, sys, time, urllib.request, urllib.error
from pathlib import Path

HERE = Path(__file__).resolve().parent
FIX = HERE / "tuvi_fixtures"
BUNDLE = HERE.parent / "Flutter" / "assets" / "tuvi" / "engine" / "tuvi_engine.js"
JSC = "/System/Library/Frameworks/JavaScriptCore.framework/Versions/Current/Helpers/jsc"
API = "https://tuvi-ai-three.vercel.app/api/chart"

def P(cal, g, y, m, d, h, mi, leap=False, fc=None):
    p = {"calendar": cal, "gender": g, "year": y, "month": m, "day": d, "hour": h, "minute": mi,
         "leapMonth": leap, "timezone": "Asia/Ho_Chi_Minh"}
    if fc: p["forecastDate"] = fc
    return p

CASES = [
    P("solar", "male", 1940, 3, 10, 1, 20), P("solar", "female", 1945, 8, 19, 3, 0),
    P("solar", "male", 1952, 11, 2, 5, 45), P("solar", "female", 1960, 6, 30, 7, 10),
    P("solar", "male", 1968, 1, 29, 12, 0), P("solar", "female", 1968, 1, 30, 8, 30),
    P("solar", "male", 1975, 4, 30, 13, 0), P("solar", "female", 1985, 1, 21, 15, 20),
    P("solar", "male", 1985, 2, 19, 17, 5), P("solar", "female", 1988, 8, 8, 19, 40),
    P("solar", "male", 1999, 12, 31, 21, 15), P("solar", "female", 2007, 2, 17, 22, 50),
    P("solar", "male", 2010, 10, 10, 0, 5), P("solar", "female", 2016, 2, 29, 11, 11),
    P("solar", "male", 2024, 7, 4, 23, 30), P("solar", "female", 2024, 12, 31, 9, 59),
    P("lunar", "male", 2020, 4, 10, 6, 0, True), P("lunar", "female", 2020, 4, 20, 14, 0, True),
    P("lunar", "male", 2023, 2, 15, 16, 30, True), P("lunar", "female", 2023, 2, 16, 18, 0, True),
    P("lunar", "male", 1987, 6, 5, 20, 20, True), P("lunar", "female", 1955, 3, 25, 2, 40, True),
    P("lunar", "male", 1990, 5, 16, 4, 0, True), P("lunar", "female", 1972, 12, 30, 10, 0),
    P("lunar", "male", 1949, 1, 1, 0, 30), P("lunar", "female", 2004, 2, 1, 12, 30, True),
    P("solar", "female", 1978, 9, 9, 8, 0, fc="2026-02-17"),
    P("lunar", "male", 1995, 8, 18, 15, 0, True, fc="2025-01-28"),
    P("solar", "male", 2001, 1, 1, 1, 0, fc="2030-06-01"),
    P("solar", "female", 1965, 5, 5, 5, 5, fc="2026-11-15"),
]

def legacy():
    """Các fixture cũ (chỉ thân phản hồi) + yêu cầu tương ứng trong requests.json."""
    meta = json.loads((FIX / "requests.json").read_text())
    for name, req in meta["fixtures"].items():
        yield name, {**req, "timezone": "Asia/Ho_Chi_Minh"}, 200, json.loads((FIX / name).read_text())

def fetch():
    for i, p in enumerate(CASES):
        f = FIX / f"case_{i:02d}.json"
        if f.exists(): continue
        req = urllib.request.Request(API, data=json.dumps(p).encode(), headers={"Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=60) as r: status, body = r.status, r.read()
        except urllib.error.HTTPError as e: status, body = e.code, e.read()
        f.write_text(json.dumps({"request": p, "status": status, "response": json.loads(body)}, ensure_ascii=False, indent=1))
        print(f.name, status); time.sleep(1.5)

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--fetch", action="store_true"); ap.add_argument("-v", action="store_true")
    a = ap.parse_args()
    if a.fetch: fetch()
    cases = list(legacy())
    for f in sorted(FIX.glob("case_*.json")):
        d = json.loads(f.read_text()); cases.append((f.name, d["request"], d["status"], d["response"]))
    tmp = HERE / "tuvi_fixtures" / ".verify_input.json"
    tmp.write_text(json.dumps([{"name": n, "request": r, "status": s, "response": b} for n, r, s, b in cases], ensure_ascii=False))
    out = subprocess.run([JSC, str(HERE / "tuvi_chart_verify.js"), "--", str(BUNDLE), str(tmp), "1" if a.v else "0"],
                         capture_output=True, text=True)
    tmp.unlink()
    print(out.stdout); print(out.stderr, file=sys.stderr)
    return 0 if "PASS ALL" in out.stdout else 1

if __name__ == "__main__": sys.exit(main())
