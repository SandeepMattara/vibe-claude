"""
Cong cu "Ngay nay nam xua": lay tieng Viet + gan nhan Viet Nam / Quoc te.
Chi dung thu vien chuan cua Python 3.

Cach chay:
    python onthisday_vi_vn_world.py fetch-vi   # tai 366 ngay tu vi.wikipedia.org -> on_this_day_vi.json
    python onthisday_vi_vn_world.py tag-en     # gan nhan cho file en da tai -> on_this_day_en_tagged.json
    python onthisday_vi_vn_world.py selftest   # kiem tra bo phan tich (khong can mang)

Moi muc (item) co truong "scope": "vn" (lien quan Viet Nam) hoac "world" (quoc te).
Gan nhan bang tu khoa nen CHI GAN DUNG TUONG DOI, can ra soat tay cac muc quan trong.

Ket qua fetch-vi ghi vao on_this_day_vi.json trong thu muc dang dung (chay tu crawler/).
"""
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from calendar import monthrange

# Wikimedia yeu cau User-Agent co thong tin lien he: dung trang web cua app.
UA = "SapTet/1.0 (https://locdaunam.com)"
SLEEP = 0.5

# ---------------------------------------------------------------- tu khoa Viet Nam
VN_VI = [
    r"Việt Nam", r"Việt Minh", r"Việt Cộng", r"Đại Việt", r"Đại Nam", r"An Nam",
    r"Đông Dương", r"Hà Nội", r"Sài Gòn", r"Hồ Chí Minh", r"Điện Biên Phủ",
    r"Nam Kỳ", r"Bắc Kỳ", r"Trung Kỳ", r"Tây Sơn", r"nhà (Nguyễn|Trần|Lý|Hồ|Mạc|Lê|Đinh|Ngô)\b",
    r"\bHuế\b", r"Đà Nẵng", r"Hải Phòng", r"Cần Thơ", r"Đà Lạt", r"Nha Trang",
    r"Quảng (Nam|Ngãi|Ninh|Bình|Trị)", r"Cao Bằng", r"Lạng Sơn", r"Đồng Nai",
    r"Bình Định", r"Nghệ An", r"Thanh Hóa", r"Hà Tĩnh", r"Biên Hòa", r"Vũng Tàu", r"Mỹ Tho",
    r"Hoàng Sa", r"Trường Sa", r"Bảo Đại", r"Gia Long", r"Quang Trung", r"Lê Lợi",
    r"Ngô Đình Diệm", r"Phan Bội Châu", r"Phan Châu Trinh", r"Võ Nguyên Giáp",
]
VN_EN = [
    r"Vietnam", r"Viet Minh", r"Viet Cong", r"Hanoi", r"Saigon", r"Ho Chi Minh",
    r"Indochina", r"Dien Bien Phu", r"Annam", r"Tonkin", r"Cochinchina",
    r"Nguyen dynasty", r"Tran dynasty", r"Tay Son", r"\bHu[eé]\b", r"Da Nang", r"Haiphong",
    r"Ngo Dinh Diem", r"Bao Dai", r"Vo Nguyen Giap",
]
VN_VI_RE = [re.compile(k, re.I) for k in VN_VI]
VN_EN_RE = [re.compile(k, re.I) for k in VN_EN]


def scope_of(text, titles, patterns):
    hay = (text or "") + " | " + " | ".join(t for t in titles if t)
    return "vn" if any(p.search(hay) for p in patterns) else "world"


# ---------------------------------------------------------------- phan tich wikitext tieng Viet
SECTION_MAP = [("sự kiện", "events"), ("sinh", "births"), ("mất", "deaths"), ("ngày lễ", "holidays")]
HEADING = re.compile(r"^(={2,6})\s*(.*?)\s*\1\s*$")
YEAR = re.compile(r"^(\d{1,4})(?:\s*(TCN|CN))?\s*[–—:\-]\s*(.*)$")
LINK = re.compile(r"\[\[([^\]|#]+)(?:#[^\]|]*)?(?:\|[^\]]*)?\]\]")


def section_key(title):
    t = re.sub(r"[=\s]+", " ", title).strip().lower()
    for prefix, key in SECTION_MAP:
        if t.startswith(prefix):
            return key
    return None


def clean(s):
    s = re.sub(r"<!--.*?-->", "", s, flags=re.S)
    s = re.sub(r"<ref[^>]*?/>|<ref[^>]*?>.*?</ref>", "", s, flags=re.S)
    for _ in range(3):
        s = re.sub(r"\{\{[^{}]*\}\}", "", s)
    s = re.sub(r"\[\[(?:Tập tin|File|Hình|Thể loại|Category):[^\]]*\]\]", "", s, flags=re.I)
    s = re.sub(r"\[\[(?:[^\]|]*\|)?([^\]]*)\]\]", r"\1", s)
    s = re.sub(r"\[https?://\S+\s+([^\]]*)\]", r"\1", s)
    s = re.sub(r"'{2,}", "", s)
    s = re.sub(r"<[^>]+>", "", s)
    return re.sub(r"\s+", " ", s).strip()


def link_pages(raw):
    pages = []
    for m in LINK.finditer(raw):
        title = m.group(1).strip()
        if re.match(r"^(Tập tin|File|Hình|Thể loại|Category|\d{1,4}$)", title, re.I):
            continue
        pages.append({"title": title,
                      "url": "https://vi.wikipedia.org/wiki/" + urllib.parse.quote(title.replace(" ", "_"))})
    return pages


def parse_vi(wikitext):
    out = {"events": [], "births": [], "deaths": [], "holidays": []}
    current, last_year = None, None
    for line in wikitext.splitlines():
        h = HEADING.match(line.strip())
        if h:
            if len(h.group(1)) == 2:
                current = section_key(h.group(2))
            continue
        if current is None or not line.startswith("*"):
            continue
        nested = line.startswith("**")
        raw = line.lstrip("*: ").strip()
        text = clean(raw)
        if not text:
            continue
        year, m = None, YEAR.match(text)
        if m:
            year = int(m.group(1)) * (-1 if m.group(2) == "TCN" else 1)
            text = m.group(3).strip()
            last_year = year
        elif nested:
            year = last_year
        else:
            last_year = None
        pages = link_pages(raw)
        out[current].append({
            "year": year, "text": text, "pages": pages,
            "scope": scope_of(text, [p["title"] for p in pages], VN_VI_RE),
        })
    return out


def api_wikitext(title, retries=3):
    params = urllib.parse.urlencode({"action": "parse", "page": title, "prop": "wikitext",
                                     "format": "json", "formatversion": "2", "redirects": "1"})
    req = urllib.request.Request("https://vi.wikipedia.org/w/api.php?" + params,
                                 headers={"User-Agent": UA, "Accept": "application/json"})
    for attempt in range(retries):
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                j = json.load(r)
            if "error" in j:
                return None
            return j.get("parse", {}).get("wikitext")
        except urllib.error.HTTPError as e:
            time.sleep(5 * (attempt + 1) if e.code == 429 else 2)
        except Exception:
            time.sleep(2)
    return None


def fetch_vi():
    path = "on_this_day_vi.json"
    data = json.load(open(path, encoding="utf-8")) if os.path.exists(path) else {}
    failed = []
    for mm in range(1, 13):
        for dd in range(1, monthrange(2024, mm)[1] + 1):
            key = f"{mm:02d}-{dd:02d}"
            if key in data:
                continue
            wt = None
            for title in (f"{dd} tháng {mm}", f"Ngày {dd} tháng {mm}"):
                wt = api_wikitext(title)
                if wt:
                    break
            if not wt:
                failed.append(key)
                print(f"[vi] {key}: THAT BAI")
                continue
            data[key] = parse_vi(wt)
            c = data[key]
            vn = sum(1 for cat in c.values() for it in cat if it["scope"] == "vn")
            print(f"[vi] {key}: " + ", ".join(f"{len(v)} {k}" for k, v in c.items()) + f" (vn: {vn})")
            time.sleep(SLEEP)
        json.dump(data, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    json.dump(data, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(f"\nXong: {len(data)}/366 ngay -> {path}")
    if failed:
        print("Ngay loi (chay lai de thu tiep):", ", ".join(failed))


def tag_en():
    src, dst = "on_this_day_en.json", "on_this_day_en_tagged.json"
    if not os.path.exists(src):
        sys.exit(f"Khong thay {src}. Chay fetch_on_this_day.py truoc.")
    data = json.load(open(src, encoding="utf-8"))
    vn_total = 0
    for day in data.values():
        for cat in day.values():
            for it in cat:
                titles = [p.get("title") for p in it.get("pages", [])]
                it["scope"] = scope_of(it.get("text"), titles, VN_EN_RE)
                vn_total += it["scope"] == "vn"
    json.dump(data, open(dst, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(f"Da gan nhan {len(data)} ngay, {vn_total} muc lien quan Viet Nam -> {dst}")


SAMPLE = """
== Sự kiện ==
=== Thế kỷ 16 ===
* [[1532]] – [[Francisco Pizarro]] bắt giữ vua [[Đế quốc Inca|Inca]] [[Atahualpa]].<ref>nguon</ref>
=== Thế kỷ 20 ===
* '''[[1945]]''' – [[UNESCO]] được thành lập tại [[London]].
* [[1946]] – Quân Pháp tấn công [[Hải Phòng]].
** Nhiều người thiệt mạng.
* [[44 TCN]] – Sự kiện cổ đại.
== Sinh ==
* [[1957]] – Một người nổi tiếng.
== Mất ==
* [[1966]] – {{ill|abc}} Ai đó mất.
== Ngày lễ và kỷ niệm ==
* Ngày Quốc tế Khoan dung.
== Tham khảo ==
* Bo qua muc nay.
"""


def selftest():
    r = parse_vi(SAMPLE)
    ev = r["events"]
    assert [e["year"] for e in ev] == [1532, 1945, 1946, 1946, -44], [e["year"] for e in ev]
    assert ev[0]["scope"] == "world" and ev[2]["scope"] == "vn"
    assert "<ref" not in ev[0]["text"] and "'''" not in ev[1]["text"]
    assert len(r["births"]) == 1 and len(r["deaths"]) == 1 and len(r["holidays"]) == 1
    assert r["deaths"][0]["text"] == "Ai đó mất."
    assert r["holidays"][0]["year"] is None
    print("selftest OK")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    {"fetch-vi": fetch_vi, "tag-en": tag_en, "selftest": selftest}.get(
        cmd, lambda: print(__doc__))()
