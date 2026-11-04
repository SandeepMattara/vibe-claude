"""Tải dữ liệu OSM khu trung tâm TP.HCM theo từng ô nhỏ (Overpass API).
Chạy: python3 tools/fetch_osm.py   → lưu vào data_raw/tile_*.json
Dữ liệu © OpenStreetMap contributors (ODbL)."""
import json, os, time, urllib.parse, urllib.request

LAT0, LAT1 = 10.750, 10.800
LON0, LON1 = 106.670, 106.725
STEP = 0.0125
URLS = ["https://overpass-api.de/api/interpreter", "https://overpass.kumi.systems/api/interpreter"]
OUT = os.path.join(os.path.dirname(__file__), "..", "data_raw")

QUERY = """[out:json][timeout:180];
(way["building"]({b});way["highway"]({b});way["leisure"="park"]({b});
 way["natural"="water"]({b});node["natural"="tree"]({b}););
out body;>;out skel qt;"""

def fetch(bbox):
    data = urllib.parse.urlencode({"data": QUERY.format(b=bbox)}).encode()
    for attempt in range(6):
        url = URLS[attempt % len(URLS)]
        try:
            req = urllib.request.Request(url, data, headers={"User-Agent": "SaigonRide/0.1 (hobby game)", "Accept": "*/*"})
            with urllib.request.urlopen(req, timeout=240) as r:
                body = r.read()
            if b'"elements"' in body[:400]:
                return body
        except Exception as e:
            print("  lỗi:", e)
        time.sleep(5 + attempt * 5)
    raise SystemExit("Không tải được " + bbox)

lat = LAT0
while lat < LAT1 - 1e-9:
    lon = LON0
    while lon < LON1 - 1e-9:
        bbox = f"{lat:.4f},{lon:.4f},{min(lat+STEP,LAT1):.4f},{min(lon+STEP,LON1):.4f}"
        path = os.path.join(OUT, f"tile_{lat:.4f}_{lon:.4f}.json")
        if not os.path.exists(path):
            print("Tải", bbox)
            body = fetch(bbox)
            open(path, "wb").write(body)
            time.sleep(2)
        lon += STEP
    lat += STEP
print("Xong")
