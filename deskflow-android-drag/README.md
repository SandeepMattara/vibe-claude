# Deskflow Android: bản sửa có kéo thả

Dùng chuột và bàn phím của Mac để điều khiển tablet Android. Kéo chuột qua mép màn hình Mac là con trỏ sang tablet, kéo ngược lại là về Mac. Tablet vẫn chạy Android bình thường, không phải màn hình phụ.

- **Mac:** [Deskflow](https://github.com/deskflow/deskflow), chạy làm server.
- **Tablet:** [deskflow-android](https://github.com/jglanz/deskflow-android) bản v1.0.14 (giấy phép MIT), chạy làm client. Bản này đã được sửa để kéo thả được.
- **Kết nối:** qua cáp USB bằng `adb reverse`, không cần Wi-Fi.

Đã thử trên: Mac M2 (macOS 27), tablet POCO Pad M1 (HyperOS).

## Chuyển qua lại: màn hình thứ 3 ↔ Android

Bấm đúp **`Chuyen man hinh tablet.app`**. App báo chế độ hiện tại và cho chọn:

- **🖥 Màn hình thứ 3:** tablet thành màn hình phụ của Mac, dùng [Side Screen](https://github.com/tranvuongquocdat/SideScreen). App tắt Deskflow (cả Accessibility trên tablet, để con trỏ Android không đè lên hình), bật Side Screen trên Mac, tự bấm **Connect** trên tablet, rồi đặt tablet ngoài cùng bên phải.
- **📱 Android:** tablet chạy Android, dùng chuột và bàn phím Mac qua Deskflow. App tắt Side Screen hai bên, rồi làm các bước giống `Ket-noi-tablet.command`.

Mỗi lần chuyển mất khoảng 10 giây. Xong sẽ có thông báo góc màn hình; nếu thất bại sẽ có hộp thoại ghi lý do.

Phần chạy thật nằm trong thư mục `switcher/`, nên app phải nằm cạnh thư mục đó:

| File | Là gì |
|---|---|
| `switcher/chuyen-che-do.sh` | Script chính: `mac`, `android`, `status`. Chạy được trực tiếp từ Terminal |
| `switcher/xep-man-hinh` (+ `.swift`) | Đặt màn hình Side Screen ngoài cùng bên phải. Trên máy khác, biên dịch lại bằng `swiftc -O -o xep-man-hinh xep-man-hinh.swift` |
| `switcher/Chuyen man hinh tablet.applescript` | Mã nguồn của app. Tạo lại app bằng `osacompile -o "Chuyen man hinh tablet.app" "switcher/Chuyen man hinh tablet.applescript"` |

Chế độ màn hình thứ 3 cần cài Side Screen trên Mac (file `.dmg` trên trang GitHub Releases) và trên tablet (Google Play, hoặc cài file APK bằng `adb install`). Lần đầu, cấp quyền **Screen Recording** cho Side Screen trên Mac.

## Dùng hằng ngày (chỉ chế độ Android)

Cắm tablet vào Mac, rồi **bấm đúp `Ket-noi-tablet.command`**. Script sẽ:

1. Tìm tablet đang cắm (bỏ qua emulator).
2. Nối cổng 24800 qua cáp (`adb reverse`).
3. Cấp lại quyền vẽ đè và Accessibility nếu MIUI đã đặt lại, và bật lại con trỏ nếu nó đang mất.
4. Mở Deskflow trên Mac (nếu chưa chạy) và app Deskflow trên tablet.
5. Chờ đến khi kết nối xong rồi tự đóng cửa sổ. Nếu chưa kết nối được, script giữ cửa sổ mở và ghi gợi ý cách xử lý.

Lần đầu mở file, nếu macOS chặn, bấm chuột phải vào file → **Open**. Nếu file mất quyền chạy sau khi chép sang máy khác, chạy `chmod +x Ket-noi-tablet.command`.

## Nội dung thư mục

| Đường dẫn | Là gì |
|---|---|
| `Ket-noi-tablet.command` | Bấm đúp để kết nối tablet mỗi lần cắm cáp |
| `apk/DeskflowAndroid-drag-debug.apk` | App tablet đã build sẵn, cài thẳng được |
| `source/` | Mã nguồn deskflow-android v1.0.14 đã sửa |
| `drag-patch.diff` | Chỉ phần đã sửa so với bản gốc, để áp lên bản mới hơn |
| `mac-config/Deskflow.conf` | Cấu hình Deskflow trên Mac, đặt ở `~/Library/Deskflow/` |
| `mac-config/deskflow-server.conf` | Bố cục màn hình: tablet nằm bên phải Mac |

## Những gì đã sửa

File chính: `source/app/src/main/java/org/tfv/deskflow/services/GlobalInputService.kt`

1. **Kéo thả bằng chuột trái.** App gốc chỉ biết "chạm" khi nhả chuột, không kéo được. Bản sửa ghi lại đường đi của chuột trong lúc giữ nút, rồi phát lại thành một thao tác chạm liền mạch khi nhả nút:
   - Giữ yên rồi nhả: chạm nhanh. Nếu giữ từ 450 ms trở lên thì thành giữ lâu (long-press).
   - Giữ rồi di chuột: vuốt hoặc kéo theo đúng đường đã đi.
   - Giữ yên khoảng 1 giây rồi mới di chuột: kéo icon. Khoảng giữ ban đầu được tái tạo, nên launcher nhận ra là long-press.
   - Đánh đổi: thao tác chỉ thực hiện **sau khi nhả chuột**, không bám theo thời gian thực. Cách bám thời gian thực (`continueStroke`) bị MIUI huỷ liên tục nên đã bỏ.
2. **Con trỏ biến mất sau khi dịch vụ Accessibility khởi động lại.** Bản sửa luôn gắn lại con trỏ mỗi lần dịch vụ kết nối (hàm `setupMousePointer`).
3. **Lỗi build.** Thêm cờ `-opt-in=kotlin.concurrent.atomics.ExperimentalAtomicApi` vào `app/build.gradle.kts`. Thiếu cờ này thì mã gốc không build được.

## Cài trên máy mới

### 1. Mac

1. Tải Deskflow bản macOS từ trang [releases](https://github.com/deskflow/deskflow/releases). Đã dùng bản v1.27.0, file `deskflow-*-macos-arm64.dmg`. Kéo app vào Applications.
2. Mở Deskflow một lần cho nó tạo thư mục `~/Library/Deskflow/`, rồi thoát app.
3. Chép 2 file trong `mac-config/` vào `~/Library/Deskflow/`, rồi sửa cho đúng máy mới:
   - Tìm tên máy bằng lệnh `scutil --get LocalHostName`. Tên đầy đủ là tên đó thêm `.local`, ví dụ `HungDaiCa.local`.
   - Thay `HungDaiCa.local` bằng tên máy mới ở cả hai file: dòng `computerName=`, nhóm `[computer_...]` và `name=` trong `Deskflow.conf`, và phần `links` trong `deskflow-server.conf`.
   - Sửa dòng `externalConfigFile=` cho đúng đường dẫn `/Users/<user>/Library/Deskflow/deskflow-server.conf` của máy mới.
   - Nếu tablet nằm bên trái Mac, đổi `right =` thành `left =` và ngược lại.
4. Mở Deskflow. Cấp quyền **Accessibility** cho Deskflow trong System Settings → Privacy & Security → Accessibility, rồi mở lại app.
5. Cần có `adb`: `brew install --cask android-platform-tools`, hoặc dùng `adb` có sẵn trong Android SDK.

Cấu hình này cho server chỉ nghe ở `127.0.0.1:24800` và tắt TLS. Server không mở ra mạng LAN, chỉ nhận kết nối đi qua cáp USB.

### 2. Tablet

1. Bật **Developer options**: vào Settings → About, bấm 7 lần vào "OS version". Sau đó bật **USB debugging**. Với máy Xiaomi/POCO, bật thêm **Install via USB**.
2. Cắm cáp vào Mac. Trên tablet, chọn **Allow** khi được hỏi có tin máy tính này không.
3. Cài app và cấp quyền (thay `<SERIAL>` bằng mã thiết bị lấy từ `adb devices`):

```bash
S=<SERIAL>
adb -s $S install apk/DeskflowAndroid-drag-debug.apk     # Xiaomi: bấm Install trên tablet khi được hỏi
adb -s $S shell appops set org.tfv.deskflow SYSTEM_ALERT_WINDOW allow
adb -s $S shell pm grant org.tfv.deskflow android.permission.POST_NOTIFICATIONS
adb -s $S shell settings put secure enabled_accessibility_services org.tfv.deskflow/org.tfv.deskflow.services.GlobalInputService
adb -s $S shell settings put secure accessibility_enabled 1
adb -s $S shell ime enable org.tfv.deskflow/.services.VirtualKeyboardService
adb -s $S reverse tcp:24800 tcp:24800
```

4. Mở app Deskflow trên tablet, bấm biểu tượng bánh răng và nhập:
   - **Screen Name:** `Deskflow-Android` (để mặc định, phải trùng với tên trong cấu hình Mac)
   - **Host:** `127.0.0.1` (kiểm tra đủ 3 dấu chấm)
   - **Port:** `24800`
   - **TLS:** tắt

   Bấm **Save**. App sẽ báo **CONNECTED**.

## Lỗi hay gặp

| Triệu chứng | Cách sửa |
|---|---|
| Tablet không kết nối sau khi rút/cắm cáp hoặc khởi động lại | Bấm đúp `Ket-noi-tablet.command` |
| Không thấy con trỏ trên tablet | Bấm đúp `Ket-noi-tablet.command`. Script tự cấp lại quyền vẽ đè và bật lại Accessibility |
| Mac log báo `unrecognised client name` | Screen Name trên tablet không trùng với tên trong `Deskflow.conf` |
| Mac báo `unknown computer name` | Thiếu nhóm `[computer_<tên>]` có dòng `name=<tên>` trong `Deskflow.conf`. Từ bản 1.27, Deskflow không đọc danh sách màn hình trong `section: screens` nữa |
| Tablet báo `UnresolvedAddressException` | Host bị gõ sai, ví dụ `127.0.01` |
| Không gõ được ô Host trên tablet | Đổi bàn phím về Gboard trong lúc nhập |

Log trên Mac nằm ở `~/Library/Deskflow/deskflow.log`. Log trên tablet xem bằng:

```bash
adb logcat --pid=$(adb shell pidof org.tfv.deskflow)
```

## Build lại từ mã nguồn

Cần JDK 17 và Android SDK (compileSdk 36).

```bash
cd source
echo "sdk.dir=$HOME/Library/Android/sdk" > local.properties
JAVA_HOME=<đường-dẫn-JDK-17> ./gradlew :app:assembleDebug
# file ra: app/build/outputs/apk/debug/app-debug.apk
```

Bản debug được ký bằng khoá debug của từng máy. Nếu tablet đang có app ký bằng khoá khác (bản gốc, hoặc bản build trên máy khác), phải gỡ app cũ trước bằng `adb uninstall org.tfv.deskflow`, rồi cài lại và cấp quyền lại.
