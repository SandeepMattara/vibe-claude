"""Crawl giờ lễ toàn quốc từ netdepconggiao.com -> Flutter/assets/giao_phan/<id>.json.

Danh sách nhà thờ lấy từ sitemap gio-le-sitemap-*.xml. Trang thô được cache ở
data/netdep_cache/ nên chạy lại chỉ tải trang chưa có (xoá cache để cập nhật).
Giáo phận Sài Gòn giữ dữ liệu tgpsaigon.net (có ảnh, linh mục) — bỏ qua ở đây.
"""
import hashlib
import html
import json
import os
import re
import time
import unicodedata
import urllib.request
from concurrent.futures import ThreadPoolExecutor

DIR = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(DIR, "data", "netdep_cache")
ASSETS = os.path.join(DIR, "Flutter", "assets", "giao_phan")
BASE = "https://netdepconggiao.com"
UA = {"User-Agent": "GioThanhLe/1.0 (personal app)"}
SKIP = {"sai-gon"}
DAYS = {"Chúa Nhật": "chua_nhat", "Thứ Hai": "thu_hai", "Thứ Ba": "thu_ba",
        "Thứ Tư": "thu_tu", "Thứ Năm": "thu_nam", "Thứ Sáu": "thu_sau",
        "Thứ Bảy": "thu_bay"}


def fetch(url, tries=4):
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers=UA)
            with urllib.request.urlopen(req, timeout=30) as r:
                return r.read().decode("utf-8")
        except Exception:
            if i == tries - 1:
                raise
            time.sleep(3 * (i + 1))


def cached(url):
    path = os.path.join(CACHE, hashlib.md5(url.encode()).hexdigest() + ".html")
    if os.path.exists(path):
        return open(path, encoding="utf-8").read()
    page = fetch(url)
    open(path, "w", encoding="utf-8").write(page)
    time.sleep(0.3)
    return page


def clean(s):
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", s))).strip()


def field(page, label):
    m = re.search(rf"<strong>{label}</strong><span>(.*?)</span></p>", page, re.S)
    return m.group(1) if m else ""


def parse(url, page):
    title = re.search(r"<h1>(.*?)</h1>", page, re.S)
    name = re.sub(r"^Giờ lễ tại\s+", "", clean(title.group(1))) if title else ""
    addr_html = field(page, "Địa chỉ")
    coord = re.search(r"query=(-?[\d.]+)%2C(-?[\d.]+)", addr_html)
    dio = re.search(r'giao-phan/([\w-]+)">(.*?)</a>', field(page, "Giáo phận"))
    gio_le = {k: [] for k in DAYS.values()}
    for row in re.findall(r'<tr class="ndcg-gl-place-day[^"]*">(.*?)</tr>', page, re.S):
        label = clean(re.search(r"<span>(.*?)<time", row, re.S).group(1)).split("·")[-1].strip()
        key = DAYS.get(label)
        if key:
            gio_le[key] = re.findall(r'T\d\d:\d\d:\d\d[^"]*">(\d\d:\d\d)</time>', row)
    lat = float(coord.group(1)) if coord else None
    lng = float(coord.group(2)) if coord else None
    # Web dùng 10.78,106.699 (trung tâm Sài Gòn) làm toạ độ mặc định khi chưa có
    # vị trí thật -> coi như không có toạ độ.
    if lat is not None and abs(lat - 10.78) < 0.001 and abs(lng - 106.699) < 0.001:
        lat = lng = None
    return {
        "giao_phan_id": dio.group(1) if dio else None,
        "giao_phan": clean(dio.group(2)) if dio else None,
        "giao_hat_id": 0,
        "giao_hat": clean(field(page, "Giáo hạt")),
        "giao_xu": clean(field(page, "Giáo xứ")) or name,
        "ten_day_du": name,
        "url": url,
        "dia_chi": clean(re.sub(r"<a .*", "", addr_html, flags=re.S)),
        "gio_le": gio_le,
        "lat": lat,
        "lng": lng,
    }


def main():
    os.makedirs(CACHE, exist_ok=True)
    urls = []
    for i in range(1, 20):
        try:
            xml = fetch(f"{BASE}/gio-le-sitemap-{i}.xml")
        except Exception:
            break
        found = re.findall(r"<loc>([^<]+)</loc>", xml)
        if not found:
            break
        urls += [u for u in found if "/gio-le/" in u and "/giao-phan/" not in u]
    print(f"{len(urls)} nhà thờ trong sitemap")

    def work(u):
        try:
            return parse(u, cached(u))
        except Exception as e:
            print("Lỗi", u, e)
            return None

    rows, done = [], 0
    with ThreadPoolExecutor(2) as ex:
        for r in ex.map(work, urls):
            done += 1
            if r:
                rows.append(r)
            if done % 200 == 0:
                print(f"{done}/{len(urls)}", flush=True)

    by_dio = {}
    for r in rows:
        if r["giao_phan_id"] and r["giao_phan_id"] not in SKIP:
            by_dio.setdefault(r["giao_phan_id"], []).append(r)

    index_path = os.path.join(ASSETS, "index.json")
    index = {d["id"]: d for d in json.load(open(index_path, encoding="utf-8"))}
    for did, items in sorted(by_dio.items()):
        items.sort(key=lambda r: r["ten_day_du"])
        json.dump(items, open(os.path.join(ASSETS, f"{did}.json"), "w", encoding="utf-8"),
                  ensure_ascii=False, separators=(",", ":"))
        prefix = "Tổng Giáo phận" if did in ("ha-noi", "hue") else "Giáo phận"
        index[did] = {"id": did, "ten": f"{prefix} {items[0]['giao_phan']}",
                      "khu_vuc": "", "nguon": "netdepconggiao.com"}
        print(f"{items[0]['giao_phan']}: {len(items)} nhà thờ")
    def key(d):
        name = re.sub(r"^(Tổng )?Giáo phận ", "", d["ten"]).replace("Đ", "D").replace("đ", "d")
        return "".join(c for c in unicodedata.normalize("NFD", name)
                       if unicodedata.category(c) != "Mn").lower()
    out = sorted(index.values(), key=key)
    json.dump(out, open(index_path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(f"Tổng {sum(map(len, by_dio.values()))} nhà thờ, {len(out)} giáo phận")


if __name__ == "__main__":
    main()
