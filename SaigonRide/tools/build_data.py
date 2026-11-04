"""Chuyển dữ liệu OSM thô (data_raw/tile_*.json) thành dữ liệu game:
  app/src/main/assets/web/data/meta.json   — thông tin chung, danh sách ô, địa danh
  app/src/main/assets/web/data/graph.json  — đồ thị đường để tìm đường A*
  app/src/main/assets/web/data/c_I_J.json  — từng ô 400 m: tòa nhà, đường, cây, cột điện, công viên
Tọa độ lưu bằng decimet (số nguyên) so với gốc, trục x = Đông, z = Nam (giống Three.js).
Chạy: python3 tools/build_data.py"""
import glob, json, math, os, random

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "app/src/main/assets/web/data")
LAT0, LON0 = 10.775, 106.6975
CHUNK = 400.0
M_LAT = 110540.0
M_LON = 111320.0 * math.cos(math.radians(LAT0))

def xz(lon, lat):
    return ((lon - LON0) * M_LON, -(lat - LAT0) * M_LAT)

# Lớp đường: (bề rộng m, đi xe được)
ROAD_CLASS = {
    "motorway": 0, "trunk": 0, "motorway_link": 0, "trunk_link": 0,
    "primary": 1, "primary_link": 1,
    "secondary": 2, "secondary_link": 2,
    "tertiary": 3, "tertiary_link": 3,
    "residential": 4, "unclassified": 4, "living_street": 4, "road": 4,
    "service": 5,
    "pedestrian": 6, "footway": 6, "path": 6, "cycleway": 6, "steps": 6, "track": 6,
}
ROAD_WIDTH = [16, 14, 11, 9, 6, 4, 3]

# Tòa nổi bật thiếu chiều cao trong OSM (số liệu ước lượng công khai, có thể chỉnh)
NAME_HEIGHT = {
    "landmark 81": 461, "bitexco": 262, "vietcombank": 206, "saigon centre": 195,
    "times square": 160, "saigon trade center": 145, "sunwah": 90, "nhà thờ đức bà": 30,
    "notre-dame": 30, "chợ bến thành": 12, "ben thanh market": 12, "bưu điện": 18,
}

LANDMARKS = [
    ("Chợ Bến Thành", 10.7725, 106.6980), ("Nhà thờ Đức Bà", 10.7798, 106.6990),
    ("Bưu điện Thành phố", 10.7799, 106.7000), ("Dinh Độc Lập", 10.7770, 106.6953),
    ("Phố đi bộ Nguyễn Huệ", 10.7740, 106.7038), ("Nhà hát Thành phố", 10.7765, 106.7031),
    ("Bitexco", 10.7716, 106.7044), ("Bến Bạch Đằng", 10.7745, 106.7065),
    ("Phố Tây Bùi Viện", 10.7672, 106.6936), ("Công viên Tao Đàn", 10.7745, 106.6925),
    ("Hồ Con Rùa", 10.7827, 106.6957), ("Thảo Cầm Viên", 10.7875, 106.7050),
    ("Chợ Tân Định", 10.7895, 106.6905), ("Chùa Vĩnh Nghiêm", 10.7905, 106.6830),
    ("Landmark 81", 10.7950, 106.7219), ("Ngã sáu Phù Đổng", 10.7700, 106.6905),
]

def dm(v): return int(round(v * 10))

def area(pts):
    a = 0.0
    for i in range(len(pts)):
        x0, z0 = pts[i]; x1, z1 = pts[(i + 1) % len(pts)]
        a += x0 * z1 - x1 * z0
    return a / 2

def pip(px, pz, pts):
    inside = False
    j = len(pts) - 1
    for i in range(len(pts)):
        xi, zi = pts[i]; xj, zj = pts[j]
        if (zi > pz) != (zj > pz) and px < (xj - xi) * (pz - zi) / (zj - zi + 1e-12) + xi:
            inside = not inside
        j = i
    return inside

def height_for(wid, tags, pts):
    name = (tags.get("name", "") + " " + tags.get("name:en", "")).lower()
    for k, h in NAME_HEIGHT.items():
        if k in name and "height" not in tags:
            return float(h)
    try:
        return float(tags["height"].replace("m", "").strip())
    except Exception:
        pass
    try:
        return float(tags["building:levels"]) * 3.2 + 0.6
    except Exception:
        pass
    rnd = random.Random(wid)
    a = abs(area(pts))
    t = tags.get("building", "yes")
    if t in ("house", "residential", "terrace", "detached"):
        floors = rnd.randint(2, 5)
    elif t in ("commercial", "retail"):
        floors = rnd.randint(3, 7)
    elif t in ("office", "apartments", "hotel"):
        floors = rnd.randint(10, 24) if a > 800 else rnd.randint(5, 11)
    elif t in ("roof", "kiosk", "shed", "garage"):
        return 3.5
    else:
        floors = rnd.randint(2, 5) if a < 150 else rnd.randint(3, 7) if a < 700 else rnd.randint(4, 12)
    return floors * 3.2 + 0.6

def main():
    nodes, ways = {}, {}
    trees_osm = []
    for f in sorted(glob.glob(os.path.join(ROOT, "data_raw", "tile_*.json"))):
        for e in json.load(open(f))["elements"]:
            if e["type"] == "node":
                nodes[e["id"]] = (e["lon"], e["lat"])
                if e.get("tags", {}).get("natural") == "tree":
                    trees_osm.append(e["id"])
            elif e["type"] == "way" and "tags" in e:
                ways[e["id"]] = e
    print("nodes", len(nodes), "ways", len(ways))

    chunks = {}
    def ck(x, z):
        key = (math.floor(x / CHUNK), math.floor(z / CHUNK))
        if key not in chunks:
            chunks[key] = {"b": [], "r": [], "t": [], "p": [], "a": []}
        return chunks[key]

    # --- Tòa nhà ---
    bgrid = {}  # lưới 25 m để kiểm tra điểm nằm trong nhà
    buildings = 0
    for wid, w in ways.items():
        t = w["tags"]
        if "building" not in t or w["nodes"][0] != w["nodes"][-1]:
            continue
        pts = [xz(*nodes[n]) for n in w["nodes"][:-1] if n in nodes]
        if len(pts) < 3 or abs(area(pts)) < 6:
            continue
        if area(pts) > 0:  # chuẩn hóa chiều để JS dựng tường quay ra ngoài
            pts.reverse()
        h = height_for(wid, t, pts)
        cx = sum(p[0] for p in pts) / len(pts); cz = sum(p[1] for p in pts) / len(pts)
        rnd = random.Random(wid * 7)
        tall = h > 30
        style = rnd.randint(4, 6) if tall else rnd.randint(0, 3)  # 0-3 nhà phố, 4-6 cao tầng
        color = rnd.randint(0, 11)
        flat = [round(h, 1), style, color]
        for x, z in pts:
            flat += [dm(x), dm(z)]
        ck(cx, cz)["b"].append(flat)
        minx = min(p[0] for p in pts); maxx = max(p[0] for p in pts)
        minz = min(p[1] for p in pts); maxz = max(p[1] for p in pts)
        for gx in range(math.floor(minx / 25), math.floor(maxx / 25) + 1):
            for gz in range(math.floor(minz / 25), math.floor(maxz / 25) + 1):
                bgrid.setdefault((gx, gz), []).append(pts)
        buildings += 1

    def in_building(x, z):
        for pts in bgrid.get((math.floor(x / 25), math.floor(z / 25)), ()):
            if pip(x, z, pts):
                return True
        return False

    # --- Công viên, mặt nước ---
    for wid, w in ways.items():
        t = w["tags"]
        kind = 1 if t.get("leisure") == "park" else 2 if t.get("natural") == "water" else 0
        if not kind or w["nodes"][0] != w["nodes"][-1]:
            continue
        pts = [xz(*nodes[n]) for n in w["nodes"][:-1] if n in nodes]
        if len(pts) < 3:
            continue
        cx = sum(p[0] for p in pts) / len(pts); cz = sum(p[1] for p in pts) / len(pts)
        flat = [kind]
        for x, z in pts:
            flat += [dm(x), dm(z)]
        ck(cx, cz)["a"].append(flat)

    # --- Đường + đồ thị ---
    node_index, gnodes, gedges = {}, [], []
    degree = {}
    road_ways = []
    for wid, w in ways.items():
        hw = w["tags"].get("highway")
        if hw not in ROAD_CLASS or w["tags"].get("area") == "yes":
            continue
        ids = [n for n in w["nodes"] if n in nodes]
        if len(ids) < 2:
            continue
        road_ways.append((wid, w, ROAD_CLASS[hw], ids))
        for n in ids:
            degree[n] = degree.get(n, 0) + 1

    def gid(n):
        if n not in node_index:
            node_index[n] = len(gnodes) // 2
            x, z = xz(*nodes[n]); gnodes.extend([dm(x), dm(z)])
        return node_index[n]

    for wid, w, cls, ids in road_ways:
        t = w["tags"]
        pts = [xz(*nodes[n]) for n in ids]
        # Vẽ: cắt polyline theo ô (theo trung điểm từng đoạn)
        cur_key, cur = None, None
        for i in range(len(pts) - 1):
            (x0, z0), (x1, z1) = pts[i], pts[i + 1]
            key = (math.floor((x0 + x1) / 2 / CHUNK), math.floor((z0 + z1) / 2 / CHUNK))
            if key != cur_key:
                cur = [cls, dm(x0), dm(z0)]
                ck((x0 + x1) / 2, (z0 + z1) / 2)["r"].append(cur)
                cur_key = key
            cur += [dm(x1), dm(z1)]
        # Đồ thị
        if cls <= 5:
            ow = t.get("oneway")
            oneway = 1 if ow in ("yes", "1", "true") or t.get("junction") == "roundabout" else -1 if ow == "-1" else 0
            for i in range(len(ids) - 1):
                a, b = gid(ids[i]), gid(ids[i + 1])
                if oneway == -1:
                    a, b = b, a
                gedges.extend([a, b, cls, 1 if oneway else 0])
        # Cảnh: cây, cột điện
        if 1 <= cls <= 4:
            rnd = random.Random(wid)
            half = ROAD_WIDTH[cls] / 2
            junctions = [xz(*nodes[n]) for n in ids if degree.get(n, 0) > 1]
            def near_junction(x, z, r=7):
                return any((x - jx) ** 2 + (z - jz) ** 2 < r * r for jx, jz in junctions)
            pole_line = []
            carry_tree, carry_pole = rnd.uniform(0, 6), 8.0
            for i in range(len(pts) - 1):
                (x0, z0), (x1, z1) = pts[i], pts[i + 1]
                L = math.hypot(x1 - x0, z1 - z0)
                if L < 0.5:
                    continue
                dx, dz = (x1 - x0) / L, (z1 - z0) / L
                nx, nz = -dz, dx
                d = carry_tree
                while d < L:
                    for side in (-1, 1):
                        off = half + 1.8 + rnd.uniform(-0.3, 0.3)
                        tx, tz = x0 + dx * d + nx * off * side, z0 + dz * d + nz * off * side
                        if rnd.random() < 0.8 and not near_junction(tx, tz) and not in_building(tx, tz):
                            ck(tx, tz)["t"] += [dm(tx), dm(tz), rnd.randint(0, 2)]
                    d += rnd.uniform(9, 14)
                carry_tree = d - L
                if cls >= 2:
                    d = carry_pole
                    while d < L:
                        off = half + 0.7
                        px, pz = x0 + dx * d + nx * off, z0 + dz * d + nz * off
                        if not in_building(px, pz):
                            pole_line += [dm(px), dm(pz)]
                        d += 32
                    carry_pole = d - L
            if len(pole_line) >= 4:
                ck(pole_line[0] / 10, pole_line[1] / 10)["p"].append(pole_line)

    for n in trees_osm:
        x, z = xz(*nodes[n])
        ck(x, z)["t"] += [dm(x), dm(z), 0]

    # --- Địa danh: gắn vào nút đường gần nhất ---
    landmarks = []
    for name, lat, lon in LANDMARKS:
        x, z = xz(lon, lat)
        best, bd = -1, 1e18
        for i in range(0, len(gnodes), 2):
            d = (gnodes[i] / 10 - x) ** 2 + (gnodes[i + 1] / 10 - z) ** 2
            if d < bd:
                best, bd = i // 2, d
        if bd < 300 ** 2:
            landmarks.append({"name": name, "x": round(x, 1), "z": round(z, 1), "node": best})

    os.makedirs(OUT, exist_ok=True)
    for f in glob.glob(os.path.join(OUT, "*.json")):
        os.remove(f)
    for (i, j), c in chunks.items():
        json.dump(c, open(os.path.join(OUT, f"c_{i}_{j}.json"), "w"), separators=(",", ":"))
    json.dump({"n": gnodes, "e": gedges}, open(os.path.join(OUT, "graph.json"), "w"), separators=(",", ":"))
    xs = gnodes[0::2]; zs = gnodes[1::2]
    meta = {
        "origin": [LAT0, LON0], "chunk": CHUNK,
        "bounds": [min(xs) / 10, min(zs) / 10, max(xs) / 10, max(zs) / 10],
        "chunks": sorted(f"{i}_{j}" for i, j in chunks),
        "roadWidth": ROAD_WIDTH, "landmarks": landmarks,
    }
    json.dump(meta, open(os.path.join(OUT, "meta.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    print(f"buildings={buildings} graphNodes={len(gnodes)//2} edges={len(gedges)//4} chunks={len(chunks)} landmarks={len(landmarks)}")

if __name__ == "__main__":
    main()
