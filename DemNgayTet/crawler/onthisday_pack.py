"""Rut gon on_this_day_vi.json (tu onthisday_vi_vn_world.py fetch-vi) thanh asset cho app.

Chay: python3 onthisday_pack.py   (trong thu muc crawler/)
Ra:   ../Flutter/assets/onthisday/vi.json
      {"MM-DD": {"events": [...], "births": [...], "deaths": [...]}}
      moi muc: {"y": nam (am = TCN) | null, "t": noi dung, "s": "vn" | "world", "p": ten bai Wikipedia}
Bo nhom "holidays" (app da co man Ngay le rieng).
"""
import json
import os
import re

SRC = "on_this_day_vi.json"
DST = os.path.join("..", "Flutter", "assets", "onthisday", "vi.json")


def slim(item):
    out = {"y": item.get("year"), "t": item["text"], "s": item.get("scope", "world")}
    pages = item.get("pages") or []
    if pages:
        out["p"] = pages[0]["title"]
    return out


YEAR_ONLY = re.compile(r"^(\d{1,4})(\s*TCN)?\s*[\"':.]*$")
BROKEN = re.compile(r"\[\[|\]\]|\{\{|\}\}|\|")


def fix_years(items):
    """Trang hay ghi "* 1985:" mot dong roi cac su kien o dong con ("**") -> bo phan tich
    giu dong nam thanh mot muc va lam mat nam cua dong con. Bo dong chi co nam, gan nam
    do cho cac muc khong ro nam ngay sau no."""
    out, year = [], None
    for it in items:
        m = YEAR_ONLY.match(it["text"].strip())
        if m:
            year = int(m.group(1)) * (-1 if m.group(2) else 1)
            continue
        if it.get("year") is not None:
            year = None
        elif year is not None:
            it = {**it, "year": year}
        out.append(it)
    return out


def main():
    data = json.load(open(SRC, encoding="utf-8"))
    packed, vn_empty = {}, []
    for key in sorted(data):
        day = data[key]
        packed[key] = {
            cat: [slim(i) for i in fix_years(day.get(cat, [])) if i.get("text") and not BROKEN.search(i["text"])]
            for cat in ("events", "births", "deaths")
        }
        if not any(i["s"] == "vn" for cat in packed[key].values() for i in cat):
            vn_empty.append(key)
    os.makedirs(os.path.dirname(DST), exist_ok=True)
    json.dump(packed, open(DST, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    total = sum(len(c) for d in packed.values() for c in d.values())
    print(f"{len(packed)} ngay, {total} muc -> {DST} ({os.path.getsize(DST) // 1024} KB)")
    print(f"{len(vn_empty)} ngay chua co muc Viet Nam: {', '.join(vn_empty[:40])}{' ...' if len(vn_empty) > 40 else ''}")


if __name__ == "__main__":
    main()
