#!/usr/bin/env python3
"""Giải mã các thẻ filter vivo (đầu ra của scan_cards) thành app/src/main/assets/builtin_vivo.json.

Định dạng bitCode vivo (13 byte, base64url, nằm giữa dấu #...#):
  [0]=0x10 header  [1]=base  [2]=exposure(x0.1EV)  [3]=aura|halo<<2|grain<<4
  [4]=warmth [5]=hue [6]=highlights [7]=shadows [8]=tone [9]=color
  [10]=warmBoost|coolBoost<<2  [11]=sharpness [12]=vignette   (các số có dấu int8)
Dùng: python3 build_builtin.py cards.jsonl ../app/src/main/assets/builtin_vivo.json
"""
import sys, json, re, base64, urllib.parse

GROUP = {}
for g, names in {
    "Leica": ["Leica", "Leica Classic", "Lecia Classic", "Leica Noctilux", "Leica M9", "Leica Authentic",
              "Hasselblad", "HB Pop color", "Zeiss N Jermaine", "Refined1"],
    "Fujifilm": ["Fujifilm Pro 400H", "Fuji Pro 400H V2", "Fujifilm", "Fuji", "Astia", "X-Pro Velvia", "Xpro",
                 "Provia 400X", "Holiday Fuji", "Zain Fuji-esque"],
    "Kodak": ["Kodak CP200", "Kodak Portra 400", "Portra 800", "Porta 400 JT35", "Kodachrome 25", "Kodachrome 64",
              "Kodachrome 64 V2", "Kodachrome T", "Kodachrome Fuji", "1956 Kodachrome", "Expired Portra",
              "Eastman 1983", "Cinestill 800T", "Cinestill 800T V2"],
    "Ricoh": ["Ricoh", "Ricoh GR", "Ricoh Rich", "Rich"],
    "Cinematic": ["Cinematic Game Look", "Chasing Light", "Moody", "Urban", "Floating Gold", "Light and Gold",
                  "Fallen Angels", "Nature", "Positive Enhance", "Cherry Blossom"],
    "Vintage": ["Disposable", "Super 8", "Faded Polaroid", "Expired Gold", "Agfacolor 40s", "Agfa Vista 200",
                "Film", "Warm Film"],
    "B&W": ["B/W", "Ricoh GR B&W"],
}.items():
    for n in names: GROUP[n] = g

def b64(s):
    s = s.replace('-', '+').replace('_', '/'); s += '=' * (-len(s) % 4); return base64.b64decode(s)
def s8(b): return b - 256 if b > 127 else b

def decode(raw):
    b = list(raw)
    assert len(b) >= 13 and b[0] == 16, "bitCode không hợp lệ"
    return dict(base=b[1], exposure=s8(b[2]), aura=b[3] & 3, halo=(b[3] >> 2) & 3, grain=(b[3] >> 4) & 3,
                warmth=s8(b[4]), hue=s8(b[5]), highlights=s8(b[6]), shadows=s8(b[7]), tone=s8(b[8]),
                color=s8(b[9]), warmBoost=b[10] & 3, coolBoost=(b[10] >> 2) & 3, sharpness=s8(b[11]),
                vignette=s8(b[12]))

out, seen, used = [], set(), {}
for line in open(sys.argv[1]):
    c = json.loads(line)
    code = None; name = c["title"].strip()
    if c["qr"]:
        m = re.search(r'bitCode=([^&]+)', c["qr"])
        if m: code = urllib.parse.unquote(m.group(1)).strip('#')
        n = re.search(r'&name=([^&]+)', c["qr"])
        if n:
            try: name = b64(urllib.parse.unquote(n.group(1))).decode()
            except Exception: pass
    if code is None:
        m = re.search(r'#(.+)#', c["code"])
        if m: code = m.group(1)
    if code is None:
        print("BỎ QUA (không có mã):", c["file"], file=sys.stderr); continue
    p = decode(b64(code))
    key = (name, tuple(p.values()))
    if key in seen: continue          # thẻ trùng hoàn toàn
    seen.add(key)
    # sửa lỗi chính tả hiển nhiên & tránh trùng tên
    group = GROUP.get(name, "Vintage")
    if name == "Lecia Classic": name = "Leica Classic 2"
    used[name] = used.get(name, 0) + 1
    if used[name] > 1: name = f"{name} {used[name]}"
    out.append(dict(name=name, group=group, **p))
json.dump(out, open(sys.argv[2], "w"), ensure_ascii=False, indent=1)
print(f"{len(out)} filter -> {sys.argv[2]}")
