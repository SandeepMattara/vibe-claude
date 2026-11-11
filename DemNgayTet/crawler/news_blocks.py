#!/usr/bin/env python3
"""Bộ chuyển HTML (Next.js render sẵn của locdaunam.com) -> danh sách "block" sạch.

Dùng chung cho `news_crawl.py` và `about_crawl.py`. Chỉ dùng thư viện chuẩn.

Block (khoá `t`):
  h      {level, text, id?}
  p      {spans, style?}            style: small | lead | note | eyebrow
  ul/ol  {items: [spans]}
  toc    {items: [{text, anchor}]}
  table  {caption?, head: [[spans]], rows: [[spans]], rowHeader: bool}
  img    {src, alt, caption?}       src là đường dẫn gốc trên web, bên gọi tự đổi sang asset
  links  {items: [{text, href}]}    dãy nút/đường dẫn
  box    {tone, blocks}             tone: info | warn | cta | plain
Span: {x: chữ, b?: 1, i?: 1, href?: đường dẫn}
"""
from __future__ import annotations

import re
import time
import urllib.error
import urllib.parse
import urllib.request
from html.parser import HTMLParser

SITE = "https://locdaunam.com"
UA = "Mozilla/5.0 (DemNgayTet crawler; +https://locdaunam.com)"

VOID = {"br", "img", "meta", "link", "input", "hr", "source", "path", "circle", "line", "rect", "polyline", "polygon"}
INLINE = {"strong", "b", "em", "i", "a", "span", "br", "time", "kbd", "u", "small", "sup", "sub", "code"}
SKIP = {"script", "style", "svg", "nav", "button", "meta", "h1", "noscript", "template"}
CONTAINER = {"div", "section", "aside", "article", "header", "main", "footer"}


def fetch(url: str, binary: bool = False, tries: int = 3):
    """Tải một URL; thử lại vài lần vì CDN đôi khi trả 5xx."""
    last = None
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=40) as r:
                data = r.read()
            return data if binary else data.decode("utf-8", "replace")
        except (urllib.error.URLError, TimeoutError) as e:  # noqa: PERF203
            last = e
            time.sleep(1.5 * (i + 1))
    raise RuntimeError(f"Không tải được {url}: {last}")


class Node:
    __slots__ = ("tag", "attrs", "children")

    def __init__(self, tag, attrs=None):
        self.tag = tag
        self.attrs = dict(attrs or {})
        self.children = []

    @property
    def cls(self) -> str:
        return self.attrs.get("class") or ""

    def find_all(self, tag):
        out = []
        for c in self.children:
            if isinstance(c, Node):
                if c.tag == tag:
                    out.append(c)
                out.extend(c.find_all(tag))
        return out

    def find(self, tag):
        r = self.find_all(tag)
        return r[0] if r else None

    def text(self) -> str:
        parts = []
        for c in self.children:
            if isinstance(c, str):
                parts.append(c)
            elif c.tag == "br":
                parts.append("\n")
            elif c.tag not in ("svg", "script", "style"):
                parts.append(c.text())
        return norm("".join(parts))


def norm(s: str) -> str:
    s = s.replace("\xa0", " ")
    s = re.sub(r"[ \t\r\f\v]+", " ", s)
    s = re.sub(r" ?\n ?", "\n", s)
    return s.strip()


class _Tree(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.root = Node("root")
        self.stack = [self.root]

    def handle_starttag(self, tag, attrs):
        n = Node(tag, attrs)
        self.stack[-1].children.append(n)
        if tag not in VOID:
            self.stack.append(n)

    def handle_startendtag(self, tag, attrs):
        self.stack[-1].children.append(Node(tag, attrs))

    def handle_endtag(self, tag):
        for i in range(len(self.stack) - 1, 0, -1):
            if self.stack[i].tag == tag:
                del self.stack[i:]
                break

    def handle_data(self, data):
        self.stack[-1].children.append(data)


def parse(html: str) -> Node:
    t = _Tree()
    t.feed(html)
    return t.root


def main_node(html: str) -> Node:
    """Phần <main> của trang (bỏ thanh điều hướng và chân trang)."""
    m = re.search(r"<main\b.*?</main>", html, re.S)
    if not m:
        raise RuntimeError("Trang không có <main>")
    return parse(m.group(0)).find("main")


def original_image(src: str) -> str:
    """`/_next/image?url=%2Fa.png&w=..` -> `/a.png` (file gốc)."""
    if not src:
        return src
    if "/_next/image" in src:
        q = urllib.parse.parse_qs(urllib.parse.urlparse(src).query)
        if q.get("url"):
            return q["url"][0]
    return src


# ---------------------------------------------------------------- inline

def spans(node_or_list) -> list:
    """Gom nội dung inline thành list span, giữ đậm/nghiêng/liên kết."""
    out = []

    def add(text, b, i, href):
        if not text:
            return
        if out and out[-1].get("b") == b and out[-1].get("i") == i and out[-1].get("href") == href:
            out[-1]["x"] += text
        else:
            s = {"x": text}
            if b:
                s["b"] = b
            if i:
                s["i"] = i
            if href:
                s["href"] = href
            out.append(s)

    def walk(n, b, i, href):
        if isinstance(n, str):
            add(re.sub(r"\s+", " ", n.replace("\xa0", " ")), b, i, href)
            return
        if n.tag in ("svg", "script", "style", "button", "meta"):
            return
        if n.tag == "br":
            add("\n", b, i, href)
            return
        nb = 1 if (b or n.tag in ("strong", "b") or "font-bold" in n.cls or "font-semibold" in n.cls) else None
        ni = 1 if (i or n.tag in ("em", "i")) else None
        nh = n.attrs.get("href") if n.tag == "a" and n.attrs.get("href") else href
        for c in n.children:
            walk(c, nb, ni, nh)
        # <strong class="block"> là dòng tiêu đề riêng -> xuống dòng sau nó
        if n.tag in ("strong", "b") and "block" in n.cls.split():
            add("\n", None, None, None)

    items = node_or_list if isinstance(node_or_list, list) else node_or_list.children
    for c in items:
        walk(c, None, None, None)
    # cắt khoảng trắng đầu/cuối
    while out and not out[0]["x"].strip(" "):
        out.pop(0)
    while out and not out[-1]["x"].strip():
        out.pop()
    if out:
        out[0]["x"] = out[0]["x"].lstrip()
        out[-1]["x"] = out[-1]["x"].rstrip()
    for s in out:
        s["x"] = re.sub(r" *\n *", "\n", s["x"])
    return out


def plain(sp: list) -> str:
    return "".join(s["x"] for s in sp)


# ---------------------------------------------------------------- blocks

def _is_inline(c) -> bool:
    return isinstance(c, str) or c.tag in INLINE or c.tag == "svg"


def _p_style(cls: str):
    c = cls.split()
    if "uppercase" in c:
        return "eyebrow"
    if "italic" in c and "border-l-4" in c:
        return "lead"
    if "italic" in c:
        return "note"
    if "text-sm" in c or "text-xs" in c:
        return "small"
    return None


def _box_tone(n: Node):
    """Khung có viền/nền bo góc trên web -> box; None nếu chỉ là khung bố cục."""
    c = n.cls
    if "overflow-x-auto" in c:
        return None
    if "bg-gradient-to-r" in c:
        return "cta"
    words = c.split()
    rounded = any(w.startswith("rounded") for w in words)
    padded = any(re.fullmatch(r"p-\d+", w) for w in words)
    framed = any(w == "border" or w.startswith("border-l-") or w.startswith("bg-amber-50") or w.startswith("bg-red-50") for w in words)
    if rounded and padded and framed:
        return "warn" if "red-" in c else ("info" if "bg-" in c else "plain")
    return None


def _table(n: Node) -> dict:
    blk = {"t": "table", "head": [], "rows": [], "rowHeader": False}
    cap = n.find("caption")
    if cap:
        blk["caption"] = cap.text()
    for tr in n.find_all("tr"):
        cells = [c for c in tr.children if isinstance(c, Node) and c.tag in ("th", "td")]
        if not cells:
            continue
        row = [spans(c) for c in cells]
        if all(c.tag == "th" for c in cells) and not blk["rows"]:
            blk["head"].append(row)
        else:
            if cells[0].tag == "th":
                blk["rowHeader"] = True
            blk["rows"].append(row)
    return blk


def _list(n: Node) -> dict:
    lis = [c for c in n.children if isinstance(c, Node) and c.tag == "li"]
    anchors = []
    for li in lis:
        a = [c for c in li.children if isinstance(c, Node)]
        if len(a) == 1 and a[0].tag == "a" and (a[0].attrs.get("href") or "").startswith("#"):
            anchors.append({"text": a[0].text(), "anchor": a[0].attrs["href"][1:]})
    if lis and len(anchors) == len(lis):
        return {"t": "toc", "items": anchors}
    return {"t": n.tag, "items": [spans(li) for li in lis]}


def to_blocks(children: list, related: list | None = None) -> list:
    """Chuyển danh sách node con thành block. `related` (nếu có) nhận các thẻ bài liên quan."""
    out = []
    run = []  # node inline liên tiếp -> một đoạn văn
    links = []  # thẻ <a> cấp khối liên tiếp -> một dãy nút

    def flush(style=None):
        nonlocal run, links
        if links:
            out.append({"t": "links", "items": links})
            links = []
        if run:
            sp = spans(run)
            if sp:
                b = {"t": "p", "spans": sp}
                if style:
                    b["style"] = style
                out.append(b)
            run = []

    for c in children:
        if isinstance(c, str):
            if c.strip():
                run.append(c)
            continue
        tag = c.tag
        if tag in SKIP:
            continue
        if tag == "a" and not run:
            # <a> đứng riêng trong khung = nút bấm
            if links or not any(isinstance(x, str) and x.strip() for x in children):
                t = c.text()
                if t and c.attrs.get("href"):
                    links.append({"text": t, "href": c.attrs["href"]})
                continue
        if tag in INLINE:
            if links:
                flush()
            run.append(c)
            continue
        flush()
        if tag in ("h2", "h3", "h4", "h5"):
            t = c.text()
            if t:
                b = {"t": "h", "level": int(tag[1]), "text": t}
                if c.attrs.get("id"):
                    b["id"] = c.attrs["id"]
                out.append(b)
        elif tag == "p":
            sp = spans(c)
            if sp:
                b = {"t": "p", "spans": sp}
                st = _p_style(c.cls)
                if st:
                    b["style"] = st
                out.append(b)
        elif tag in ("ul", "ol"):
            out.append(_list(c))
        elif tag == "table":
            out.append(_table(c))
        elif tag == "figure":
            img = c.find("img")
            if img is not None:
                b = {"t": "img", "src": original_image(img.attrs.get("src", "")), "alt": img.attrs.get("alt", "")}
                cap = c.find("figcaption")
                if cap:
                    b["caption"] = cap.text()
                out.append(b)
        elif tag == "img":
            out.append({"t": "img", "src": original_image(c.attrs.get("src", "")), "alt": c.attrs.get("alt", "")})
        elif tag == "blockquote":
            out.append({"t": "p", "spans": spans(c), "style": "lead"})
        elif tag in CONTAINER:
            # Khối "Bài viết liên quan": các thẻ <a> chứa <h4>
            cards = [a for a in c.find_all("a") if a.find("h4") is not None]
            if cards and related is not None:
                for a in cards:
                    href = a.attrs.get("href", "")
                    ps = a.find("p")
                    label = next((x for x in a.children if isinstance(x, Node) and x.tag == "div"), None)
                    related.append({
                        "slug": href.rstrip("/").rsplit("/", 1)[-1],
                        "label": label.text() if label else "",
                        "title": a.find("h4").text(),
                        "excerpt": ps.text() if ps else "",
                    })
                continue
            kids = [k for k in c.children if not (isinstance(k, str) and not k.strip())]
            if kids and all(_is_inline(k) for k in kids) and not all(isinstance(k, Node) and k.tag == "a" for k in kids):
                # div chỉ chứa chữ (vd nhãn nhỏ trong khung CTA)
                sp = spans(kids)
                if sp:
                    b = {"t": "p", "spans": sp}
                    st = _p_style(c.cls)
                    if st:
                        b["style"] = st
                    out.append(b)
                continue
            inner = to_blocks(c.children, related)
            tone = _box_tone(c)
            if tone and inner:
                out.append({"t": "box", "tone": tone, "blocks": inner})
            else:
                out.extend(inner)
        else:
            out.extend(to_blocks(c.children, related))
    flush()
    return out


def block_text(blocks: list) -> str:
    """Toàn bộ chữ của bài (để đếm thời gian đọc)."""
    parts = []
    for b in blocks:
        t = b["t"]
        if t == "h":
            parts.append(b["text"])
        elif t == "p":
            parts.append(plain(b["spans"]))
        elif t in ("ul", "ol"):
            parts += [plain(i) for i in b["items"]]
        elif t == "table":
            for row in b["head"] + b["rows"]:
                parts += [plain(c) for c in row]
        elif t == "box":
            parts.append(block_text(b["blocks"]))
        elif t == "img":
            parts.append(b.get("caption", ""))
    return "\n".join(p for p in parts if p)


def walk_blocks(blocks: list):
    for b in blocks:
        yield b
        if b["t"] == "box":
            yield from walk_blocks(b["blocks"])
