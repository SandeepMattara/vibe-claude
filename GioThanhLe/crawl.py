"""Crawl giờ lễ các giáo xứ TGP Sài Gòn từ tgpsaigon.net/gio-le/ -> data/."""
import csv
import html
import json
import os
import re
import time
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

BASE = "https://tgpsaigon.net"
UA = {"User-Agent": "Mozilla/5.0"}
DAYS = ["chua_nhat", "thu_hai", "thu_ba", "thu_tu", "thu_nam", "thu_sau", "thu_bay"]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data")


def fetch(url, data=None, tries=4):
    for i in range(tries):
        try:
            return _fetch(url, data)
        except Exception:
            if i == tries - 1:
                raise
            time.sleep(2 * (i + 1))


def _fetch(url, data=None):
    body = urllib.parse.urlencode(data).encode() if data is not None else None
    req = urllib.request.Request(url, data=body, headers=UA)
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read().decode("utf-8")


def deaneries():
    page = fetch(BASE + "/gio-le/")
    return [(int(v), html.unescape(n).strip())
            for v, n in re.findall(r'<option value="(\d+)">([^<]+)', page)]


def parse(table_html):
    rows = []
    for tr in re.findall(r'<tr class="mass-time-detail">(.*?)</tr>', table_html, re.S):
        tds = re.findall(r"<td[^>]*>(.*?)</td>", tr, re.S)
        m = re.search(r'href="([^"]+)"[^>]*>([^<]*)</a>', tds[1])
        rows.append({
            "giao_xu": html.unescape(m.group(2)).strip(),
            "url": BASE + m.group(1),
            "gio_le": {d: re.findall(r"<p>\s*([^<]*?)\s*</p>", td)
                       for d, td in zip(DAYS, tds[2:9])},
        })
    return rows


def clean(s):
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", "", s))).strip()


def detail(url):
    page = fetch(url)
    info = dict(re.findall(r"<li><b>([^<:]+):\s*</b>(.*?)</li>", page, re.S))
    img = re.search(r'class="parish-image[^"]*">\s*<img src="([^"]+)"', page)
    priests = []
    for tr in re.findall(r'<tr class="priest-list-info">(.*?)</tr>', page, re.S):
        tds = re.findall(r"<td[^>]*>(.*?)</td>", tr, re.S)
        pimg = re.search(r'src="([^"]+)"', tds[0])
        priests.append({
            "ten": clean(tds[1]), "vai_tro": clean(tds[2]),
            "tu_nam": clean(tds[3]), "dien_thoai": clean(tds[4]),
            "anh": BASE + pimg.group(1) if pimg else None,
        })
    posts = []
    sec = page.split("bài liên quan mới nhất", 1)
    if len(sec) == 2:
        for href, title in re.findall(r'<li class="article-right-newest[^"]*">.*?<a href="([^"]+)">(.*?)</a>', sec[1], re.S):
            posts.append({"tieu_de": clean(title), "url": BASE + href})
    return {
        "dia_chi": clean(info.get("Địa chỉ", "")),
        "bon_mang": clean(info.get("Bổn mạng", "")),
        "dien_thoai": clean(info.get("Điện thoại", "")),
        "nam_thanh_lap": clean(info.get("Năm thành lập", "")),
        "anh": BASE + img.group(1) if img else None,
        "linh_muc": priests,
        "bai_viet": posts,
    }


def main():
    os.makedirs(OUT, exist_ok=True)
    result = []
    for did, name in deaneries():
        rows = parse(fetch(BASE + "/ArchDiocese/LoadMassTime",
                           {"deaneryId": did, "keyword": ""}))
        print(f"{name}: {len(rows)} giáo xứ")
        for r in rows:
            result.append({"giao_hat_id": did, "giao_hat": name, **r})

    with ThreadPoolExecutor(4) as ex:
        for r, d in zip(result, ex.map(lambda r: detail(r["url"]), result)):
            r.update(d)

    with open(os.path.join(OUT, "gio_le.json"), "w", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False, indent=2)
    with open(os.path.join(OUT, "gio_le.csv"), "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(["giao_hat", "giao_xu", "dia_chi", "bon_mang", "dien_thoai", "nam_thanh_lap", "url", *DAYS])
        for r in result:
            w.writerow([r["giao_hat"], r["giao_xu"], r["dia_chi"], r["bon_mang"],
                        r["dien_thoai"], r["nam_thanh_lap"], r["url"],
                        *[", ".join(r["gio_le"][d]) for d in DAYS]])
    print(f"Tổng: {len(result)} giáo xứ -> {OUT}")

    # Gắn toạ độ (dùng cache data/geocode_cache.json, chỉ tra địa chỉ mới).
    import geocode
    geocode.main()


if __name__ == "__main__":
    main()
