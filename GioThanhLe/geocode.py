"""Gắn toạ độ (lat/lng) cho data/gio_le.json bằng OpenStreetMap Nominatim.

Độ chính xác lưu ở trường "toa_do_do_chinh_xac":
  church = khớp đúng nhà thờ trên OSM
  street = theo tên đường + phường (sai số vài trăm mét)
  ward   = tâm phường/xã
Kết quả được cache ở data/geocode_cache.json nên chạy lại rất nhanh.
"""
import json
import os
import re
import time
import unicodedata
import urllib.parse
import urllib.request

DIR = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(DIR, "data", "gio_le.json")
CACHE = os.path.join(DIR, "data", "geocode_cache.json")
UA = {"User-Agent": "GioThanhLe/1.0 (personal app)"}
# Khung bao TP.HCM mở rộng — loại kết quả rơi ra tỉnh khác.
BOX = (10.3, 11.2, 106.3, 107.1)


def norm(s):
    s = unicodedata.normalize("NFD", s.lower().replace("đ", "d"))
    return re.sub(r"\s+", " ", "".join(c for c in s if unicodedata.category(c) != "Mn")).strip()


cache = json.load(open(CACHE, encoding="utf-8")) if os.path.exists(CACHE) else {}


def search(q):
    if q in cache:
        return cache[q]
    url = "https://nominatim.openstreetmap.org/search?" + urllib.parse.urlencode(
        {"q": q, "format": "json", "limit": 5, "countrycodes": "vn"})
    for i in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30) as r:
                res = json.load(r)
            break
        except Exception:
            time.sleep(3 * (i + 1))
    else:
        res = []
    time.sleep(1.1)  # chính sách Nominatim: tối đa 1 request/giây
    res = [x for x in res if BOX[0] < float(x["lat"]) < BOX[1] and BOX[2] < float(x["lon"]) < BOX[3]]
    cache[q] = res
    return res


def parts(addr):
    """-> (đường không số nhà, phường/xã) từ phần địa chỉ mới (ngoài ngoặc)."""
    new = re.sub(r"\s*\(.*\)\s*$", "", addr)
    segs = [s.strip() for s in new.split(",") if s.strip()]
    street = re.sub(r"^[\w/.-]*\d[\w/.-]*\s+", "", segs[0]) if segs else ""
    ward = next((s for s in segs[1:] if re.match(r"(?i)(p\.|phường|xã|x\.)", s)), "")
    ward = re.sub(r"(?i)^p\.\s*", "Phường ", ward)
    ward = re.sub(r"(?i)^x\.\s*", "Xã ", ward)
    return street, ward


def locate(p):
    street, ward = parts(p["dia_chi"])
    keys = [norm(k) for k in (street, re.sub(r"(?i)^(phường|xã)\s+", "", ward)) if k]
    name = norm(p["giao_xu"])
    for q in (f"Nhà thờ {p['giao_xu']}, Hồ Chí Minh", f"Giáo xứ {p['giao_xu']}, Hồ Chí Minh"):
        for r in search(q):
            dn = norm(r["display_name"])
            head = dn.split(",")[0]
            if name in head and any(k in dn for k in keys):
                return r, "church"
    if street and ward:
        res = search(f"{street}, {ward}, Hồ Chí Minh")
        if res:
            return res[0], "street"
    if ward:
        res = search(f"{ward}, Hồ Chí Minh")
        if res:
            return res[0], "ward"
    return None, None


def main():
    data = json.load(open(DATA, encoding="utf-8"))
    stats = {}
    try:
        for i, p in enumerate(data, 1):
            r, level = locate(p)
            p["lat"] = round(float(r["lat"]), 6) if r else None
            p["lng"] = round(float(r["lon"]), 6) if r else None
            p["toa_do_do_chinh_xac"] = level
            stats[level] = stats.get(level, 0) + 1
            print(f"[{i}/{len(data)}] {level or 'KHÔNG TÌM THẤY'}: {p['giao_xu']}")
    finally:
        json.dump(cache, open(CACHE, "w", encoding="utf-8"), ensure_ascii=False)
    json.dump(data, open(DATA, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(stats)


if __name__ == "__main__":
    main()
