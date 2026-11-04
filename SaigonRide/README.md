# Saigon Ride 🛵

Game lái xe đạp, xe máy hoặc xe buýt dạo quanh trung tâm TP.HCM bằng bản đồ 3D dựng từ OpenStreetMap.

## Có gì trong game

- **Khu vực:** khoảng 5,5 × 6 km trung tâm, gồm Q1, Q3, một phần Q4, Q5, Q10, Bình Thạnh, Phú Nhuận và Landmark 81.
- **3 loại xe:** xe đạp, xe máy, xe buýt. Mỗi xe có tốc độ, độ bốc và độ quay riêng. Thanh trượt chỉnh tốc độ tối đa.
- **Lái tự do:** ◀ ▶ để rẽ, giữ **GA** để chạy, **PHANH** để giảm tốc (giữ tiếp để lùi), **⏸ Dừng** để đứng lại.
- **Chỉ đường và tự lái:** bấm **🗺 Bản đồ** (hoặc chạm vào minimap), rồi chạm vào một điểm hay chọn địa danh. Game tìm đường bằng thuật toán A* và xe tự chạy theo. Bấm ◀ ▶ bất kỳ lúc nào để chuyển sang lái tay.
- **Nhìn xung quanh:** vuốt trên màn hình. **↺ Nhìn thẳng** để quay về hướng xe. **🎥 Góc nhìn** đổi giữa ngôi thứ 3 và thứ nhất.
- **Cảnh Sài Gòn tự sinh:** nhà phố sơn màu, mái ngói/tôn, biển hiệu (tên quán giả), cây vỉa hè, cột điện, "mì dây điện", khoảng 160 xe máy NPC chạy quanh.
- **Va chạm:** khi lái tay, xe không chui được vào trong nhà.

## Cấu trúc thư mục

```
SaigonRide/
├─ tools/fetch_osm.py      tải dữ liệu OSM (Overpass) theo ô → data_raw/
├─ tools/build_data.py     chuyển OSM thành dữ liệu game (chia ô 400 m, chiều cao, cây, cột điện, đồ thị đường)
├─ app/src/main/java/...   MainActivity: WebView toàn màn hình
└─ app/src/main/assets/web
   ├─ index.html           giao diện, nút bấm
   ├─ three.module.min.js  Three.js 0.170 (MIT)
   ├─ js/main.js           vòng lặp game, lái xe, camera, bản đồ, tự lái
   ├─ js/city.js           dựng 3D từng ô: nhà, đường, cây, cột, dây, biển hiệu
   ├─ js/graph.js          đồ thị đường + A*
   ├─ js/traffic.js        xe máy NPC
   ├─ js/vehicles.js       thông số và mô hình 3 loại xe
   ├─ js/textures.js       texture mặt tiền và biển hiệu vẽ bằng code
   └─ data/                dữ liệu đã xử lý (do build_data.py tạo ra)
```

## Build và cài lên điện thoại

```bash
cd "SaigonRide"
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
./gradlew assembleRelease
adb install -r app/build/outputs/apk/release/SaigonRide.apk
```

> Trên vivo: phải bật **Tùy chọn nhà phát triển → Cài đặt qua USB**, nếu không `adb install` sẽ bị chặn.

## Chạy thử trên máy tính

```bash
cd app/src/main/assets/web && python3 -m http.server 8765
```

Mở http://localhost:8765. Điều khiển bằng phím mũi tên hoặc WASD, phím Space để phanh.

Tham số test:
- `?x=..&z=..&h=..`: vị trí và hướng xuất phát
- `&cam=first|top`: góc camera
- `&v=bike|moto|bus`: loại xe
- `&dest=<số>`: tự tìm đường tới địa danh thứ n

## Mở rộng vùng bản đồ

1. Sửa `LAT0/LAT1/LON0/LON1` trong `tools/fetch_osm.py`.
2. Chạy `python3 tools/fetch_osm.py`, sau đó `python3 tools/build_data.py`.
3. Build lại APK.

Mỗi km² tốn khoảng 0,5 MB dữ liệu. Game chỉ nạp các ô quanh xe (5 × 5 ô), nên khu rộng hơn vẫn chạy mượt, chỉ làm APK nặng thêm.

## Chỉnh tay chiều cao tòa nhà

OSM ở HCM thiếu chiều cao cho khoảng 80% tòa nhà. `build_data.py` xử lý theo thứ tự:

1. Dùng `height` hoặc `building:levels` nếu OSM có.
2. Nếu tên tòa khớp bảng `NAME_HEIGHT` (Bitexco, Landmark 81…), dùng chiều cao trong bảng.
3. Còn lại thì random theo loại nhà và diện tích. Kết quả cố định theo ID nên mỗi lần build ra giống nhau.

Muốn chỉnh tòa nào, thêm tên tòa vào `NAME_HEIGHT` rồi chạy lại script.

## Bản quyền dữ liệu

Dữ liệu bản đồ © OpenStreetMap contributors, giấy phép ODbL. Dòng credit luôn hiện ở đáy màn hình. Tên quán trên biển hiệu là tên giả.
