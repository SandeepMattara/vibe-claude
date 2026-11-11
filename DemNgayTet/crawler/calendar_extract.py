#!/usr/bin/env python3
"""Trích nội dung tĩnh của feature `calendar` từ bản crawl locdaunam.com.

Đầu vào  : data/raw/locdaunam/pages/{lich-am,lich-van-nien-2026,lich-van-nien-2027,
           tet-2027,tin-tuc__lich-nghi-le-2026}.html và js/*.js (mốc đếm ngược)
Đầu ra   : Flutter/assets/calendar/tet_2027.json        (toàn bộ trang /tet-2027)
           Flutter/assets/calendar/calendar_pages.json  (chữ của /lich-am, /lich-van-nien-*)
           Flutter/assets/calendar/holidays.json        (ngày lễ âm + dương có trên web)

Chạy lại khi web cập nhật:
    python3 crawler/calendar_extract.py            # chỉ trích từ bản crawl sẵn có
    python3 crawler/calendar_extract.py --fetch    # tải lại 5 trang HTML + 2 ảnh trước khi trích

Chỉ dùng thư viện chuẩn của Python.
"""
from __future__ import annotations

import glob
import json
import re
import sys
import urllib.request
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data" / "raw" / "locdaunam"
OUT = ROOT / "Flutter" / "assets" / "calendar"
SITE = "https://locdaunam.com"

PAGES = {
    "lich-am": "/lich-am",
    "lich-van-nien-2026": "/lich-van-nien-2026",
    "lich-van-nien-2027": "/lich-van-nien-2027",
    "tet-2027": "/tet-2027",
    "tin-tuc__lich-nghi-le-2026": "/tin-tuc/lich-nghi-le-2026",
}
IMAGES = ["/lich-bloc-2027.webp", "/menu-lich-van-nien-art.webp"]

VOID = {"img", "br", "input", "meta", "link", "hr", "source"}


class Node:
    def __init__(self, tag, attrs=None, parent=None):
        self.tag = tag
        self.attrs = dict(attrs or {})
        self.children = []  # Node | str
        self.parent = parent

    def find_all(self, tag=None, cls=None):
        out = []
        for c in self.children:
            if isinstance(c, Node):
                if (tag is None or c.tag == tag) and (cls is None or cls in c.attrs.get("class", "").split()):
                    out.append(c)
                out.extend(c.find_all(tag, cls))
        return out

    def find(self, tag=None, cls=None):
        r = self.find_all(tag, cls)
        return r[0] if r else None

    def kids(self, tag=None):
        return [c for c in self.children if isinstance(c, Node) and (tag is None or c.tag == tag)]

    def text(self):
        parts = []
        for c in self.children:
            parts.append(c if isinstance(c, str) else c.text())
        return re.sub(r"\s+", " ", "".join(parts)).strip()

    def segments(self):
        """Đoạn văn → danh sách mảnh {t, b?, href?} để app dựng lại chữ đậm/đường dẫn."""
        segs = []

        def walk(n, bold, href):
            for c in n.children:
                if isinstance(c, str):
                    if not c:
                        continue
                    seg = {"t": c}
                    if bold:
                        seg["b"] = True
                    if href:
                        seg["href"] = href
                    # gộp mảnh liền kề cùng kiểu (React chèn <!-- --> giữa các mảnh)
                    if segs and {k: v for k, v in segs[-1].items() if k != "t"} == {
                        k: v for k, v in seg.items() if k != "t"
                    }:
                        segs[-1]["t"] += c
                    else:
                        segs.append(seg)
                else:
                    walk(c, bold or c.tag in ("strong", "b"), c.attrs.get("href", href) if c.tag == "a" else href)

        walk(self, False, None)
        for s in segs:
            s["t"] = re.sub(r"\s+", " ", s["t"])
        if segs:
            segs[0]["t"] = segs[0]["t"].lstrip()
            segs[-1]["t"] = segs[-1]["t"].rstrip()
        return [s for s in segs if s["t"]]


class TreeBuilder(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.root = Node("root")
        self.cur = self.root
        self.skip = 0

    def handle_starttag(self, tag, attrs):
        if tag == "script":
            self.skip += 1
            return
        n = Node(tag, attrs, self.cur)
        self.cur.children.append(n)
        if tag not in VOID:
            self.cur = n

    def handle_startendtag(self, tag, attrs):
        self.cur.children.append(Node(tag, attrs, self.cur))

    def handle_endtag(self, tag):
        if tag == "script":
            self.skip = max(0, self.skip - 1)
            return
        n = self.cur
        while n is not None and n.tag != tag:
            n = n.parent
        if n is not None and n.parent is not None:
            self.cur = n.parent

    def handle_data(self, data):
        if not self.skip:
            self.cur.children.append(data)


def load_main(name: str) -> Node:
    html = (RAW / "pages" / f"{name}.html").read_text(encoding="utf-8")
    i, j = html.find("<main"), html.find("</main>")
    if i < 0 or j < 0:
        raise SystemExit(f"{name}.html: không thấy <main>")
    tb = TreeBuilder()
    tb.feed(html[i : j + 7])
    return tb.root


def fetch():
    (RAW / "pages").mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    for name, path in PAGES.items():
        req = urllib.request.Request(SITE + path, headers={"User-Agent": "Mozilla/5.0 (DemNgayTet crawler)"})
        (RAW / "pages" / f"{name}.html").write_bytes(urllib.request.urlopen(req, timeout=30).read())
        print("tải", path)
    for path in IMAGES:
        req = urllib.request.Request(SITE + path, headers={"User-Agent": "Mozilla/5.0 (DemNgayTet crawler)"})
        (OUT / path.lstrip("/")).write_bytes(urllib.request.urlopen(req, timeout=30).read())
        print("tải", path)


# ───────────────────────── /tet-2027 ─────────────────────────

def countdown_target() -> str:
    """Mốc đếm ngược nằm trong chunk JS: `new Date("2027-02-06T00:00:00+07:00")`."""
    for f in sorted(glob.glob(str(RAW / "js" / "*.js"))):
        if Path(f).stat().st_size > 400_000:
            continue
        s = Path(f).read_text(encoding="utf-8", errors="ignore")
        if "spring-countdown" in s:
            m = re.search(r'new Date\("(\d{4}-\d\d-\d\dT[\d:]+\+07:00)"\)', s)
            if m:
                return m.group(1)
    raise SystemExit("không tìm thấy mốc đếm ngược trong js/")


def countdown_strings() -> dict:
    for f in sorted(glob.glob(str(RAW / "js" / "*.js"))):
        if Path(f).stat().st_size > 400_000:
            continue
        s = Path(f).read_text(encoding="utf-8", errors="ignore")
        if "spring-countdown__note" in s:
            note = re.search(r'spring-countdown__note",children:\w+\?"([^"]+)":"([^"]+)"', s)
            labels = re.findall(r'\{key:"(hours|minutes|seconds)",label:"([^"]+)"\}', s)
            alt = re.search(r'lich-bloc-2027\.webp".*?alt:"([^"]+)"', s)
            return {
                "noteDone": note.group(1),
                "note": note.group(2),
                "labels": {k: v for k, v in labels},
                "imageAlt": alt.group(1) if alt else "",
            }
    raise SystemExit("không tìm thấy chữ của đồng hồ đếm ngược trong js/")


def lunar_label_to_rule(label: str) -> dict:
    m = re.match(r"(\d+) tháng (Chạp|Giêng|\d+)", label)
    if not m:
        raise SystemExit(f"không hiểu ngày âm: {label}")
    month = {"Chạp": 12, "Giêng": 1}.get(m.group(2)) or int(m.group(2))
    return {"day": int(m.group(1)), "month": month}


def extract_tet() -> tuple[dict, list]:
    main = load_main("tet-2027")
    header = main.find("header")
    copy = header.kids("div")[0]
    ps = copy.kids("p")
    cta = copy.find("a")
    sections = main.find_all("section")

    # 1) bảng ngày quan trọng
    s_dates = sections[0]
    rows = []
    for tr in s_dates.find("tbody").kids("tr"):
        rows.append(
            {
                "name": tr.find("th").text(),
                "lunar": tr.kids("td")[0].text(),
                "solar": tr.find("time").attrs["datetime"],
                "solarLabel": tr.find("time").text(),
            }
        )
    dates = {
        "title": s_dates.find("h2").text(),
        "caption": s_dates.find("caption").text(),
        "columns": [th.text() for th in s_dates.find("thead").find_all("th")],
        "rows": rows,
        "note": [p.segments() for p in s_dates.kids("p")],
    }

    # 2) lịch nghỉ
    s_off = sections[1]
    off_link = s_off.kids("a")[0]
    off = {
        "title": s_off.find("h2").text(),
        "paragraphs": [p.segments() for p in s_off.kids("p")],
        "link": {"label": off_link.text(), "href": off_link.attrs["href"]},
    }

    # 3) thẻ gợi ý
    s_cards = sections[2]
    cards = {
        "title": s_cards.find("h2").text(),
        "items": [
            {"title": a.find("h3").text(), "description": a.find("p").text(), "href": a.attrs["href"]}
            for a in s_cards.find_all("a")
        ],
    }

    # 4) hỏi đáp
    s_faq = sections[3]
    faq = {
        "title": s_faq.find("h2").text(),
        "items": [{"q": d.find("h3").text(), "a": d.find("p").text()} for d in s_faq.kids("div")],
    }

    footer = main.find("footer")
    tet = {
        "source": SITE + "/tet-2027",
        "breadcrumb": main.find("nav").find_all("span")[-1].text(),
        "eyebrow": ps[0].text(),
        "title": header.find("h1").text(),
        "lead": ps[1].segments(),
        "note": ps[2].text(),
        "cta": {"label": cta.text(), "href": cta.attrs["href"]},
        "countdown": {"target": countdown_target(), **countdown_strings()},
        "dates": dates,
        "holidayNotice": off,
        "cards": cards,
        "faq": faq,
        "footer": [p.segments() for p in footer.kids("p")],
    }

    # Quy tắc ngày lễ âm lịch rút từ bảng (dùng để đánh dấu trên lưới lịch mọi năm).
    lunar_rules = []
    for r in rows:
        rule = {"name": r["name"], "lunar": lunar_label_to_rule(r["lunar"])}
        if r["name"] == "Giao thừa":
            # Web ghi "29 tháng Chạp" vì Chạp năm Bính Ngọ thiếu; năm khác là ngày cuối tháng Chạp.
            rule["lastDayOfYear"] = True
        lunar_rules.append(rule)
    return tet, lunar_rules


# ───────────────────────── /lich-am, /lich-van-nien-* ─────────────────────────

def extract_calendar_pages() -> dict:
    base = load_main("lich-am")
    head = base.find("header")
    art = base.find("article")
    base_ps = [p.segments() for p in art.kids("p")]

    year_notes = {}
    for year in (2026, 2027):
        a = load_main(f"lich-van-nien-{year}").find("article")
        extra = [p.segments() for p in a.kids("p") if p.segments() not in base_ps]
        if extra:
            year_notes[str(year)] = extra

    return {
        "source": SITE + "/lich-am",
        "eyebrow": head.find("p", "ritual-kicker").text(),
        "title": head.find("h1").text(),
        "seal": head.find("span", "ritual-seal").text(),
        "description": head.find("p", "ritual-heading__description").text(),
        "gridNote": [p.text() for p in base.find_all("section")[1].kids("p")][-1],
        # Khối "Luận giải ngày bằng AI" không trích: app luận giải trên máy (daily_rules.json).
        "guide": {
            "title": art.find("h2").text(),
            # đoạn cuối là hàng liên kết, tách riêng
            "paragraphs": base_ps[:-1],
            "links": base_ps[-1],
        },
        "yearNotes": year_notes,
    }


# ───────────────────────── ngày lễ ─────────────────────────

def extract_holidays(lunar_rules: list) -> dict:
    main = load_main("tin-tuc__lich-nghi-le-2026")
    table = main.find("table")
    items = []
    for tr in table.find("tbody").kids("tr"):
        name = tr.find("th").text() if tr.find("th") else tr.kids("td")[0].text()
        cells = [td.text() for td in tr.kids("td")]
        when = next(c for c in cells if re.search(r"\d\d/\d\d/\d{4}", c))
        lunar = re.search(r"tức (\d\d)/(\d\d) âm lịch", when)
        solar = re.search(r"(\d\d)/(\d\d)/\d{4}", when)
        item = {"name": name, "official": True}
        if lunar:
            item["lunar"] = {"day": int(lunar.group(1)), "month": int(lunar.group(2))}
        else:
            item["solar"] = {"day": int(solar.group(1)), "month": int(solar.group(2))}
        items.append(item)
    return {
        "sources": [SITE + "/tet-2027", SITE + "/tin-tuc/lich-nghi-le-2026"],
        "note": "Chỉ gồm các mốc có trên web; app tự quy đổi cho từng năm.",
        "items": lunar_rules + items,
    }


def main():
    if "--fetch" in sys.argv:
        fetch()
    OUT.mkdir(parents=True, exist_ok=True)
    tet, lunar_rules = extract_tet()
    outputs = {
        "tet_2027.json": tet,
        "calendar_pages.json": extract_calendar_pages(),
        "holidays.json": extract_holidays(lunar_rules),
    }
    for name, data in outputs.items():
        (OUT / name).write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print("ghi", OUT / name)


if __name__ == "__main__":
    main()
