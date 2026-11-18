# PROMPT: Thêm Lịch Gia Đình + Lịch Công Giáo + Lịch Phật giáo (Phase 1) và Vận mệnh theo hồ sơ gia đình (Phase 2) và Kỷ niệm/mốc thời gian/tiện ích cuộc sống (Phase 3) cho app "Sắp Tết"

> **Phạm vi các phase**
> - **Phase 1** (mục 3 đến 8): Lịch Gia Đình, Lịch Công Giáo, Lịch Phật giáo. **Làm và nộp trước.**
> - **Phase 2** (mục 9): các tính năng vận mệnh/xem ngày gắn với hồ sơ người thân của Phase 1. **Chỉ bắt đầu sau khi Phase 1 chạy ổn.**
> - **Phase 3** (mục 10): chuẩn bị Tết, đếm ngày và mốc kỷ niệm, lịch hạn giấy tờ, lịch nghỉ lễ, nhập nhanh và tiện ích iOS, gia phả và dòng họ, lễ hội và văn hóa. **Làm sau Phase 1, có thể xen kẽ với Phase 2.**
> - Phase 2 phụ thuộc dữ liệu `Person` và `FamilyEvent` của Phase 1, nên không phá vỡ cấu trúc đó khi làm Phase 1.

## 1. Bối cảnh
Bạn là senior Flutter/iOS engineer. Ứng dụng **Sắp Tết** (Flutter, nộp App Store) là lịch âm/dương cá nhân của người Việt, đã có:
- Lịch tháng âm/dương, widget màn hình chính (hiển thị lịch thiết bị, ngày lễ, thời tiết; widget lớn tương tác được)
- Đếm ngược Tết và ngày lễ (5 năm), "Ngày xửa ngày xưa", "Lịch bloc", tử vi, phong tục Tết
- Người dùng tự thêm sự kiện/việc cần làm

App từng bị Apple từ chối **Guideline 4.3(a) (spam/giống app khác)**. Mục tiêu của đợt này: thêm tính năng **cá nhân hóa và đặc thù Việt Nam**, thật sự hoạt động trong bản nộp, để app khác biệt rõ với các app lịch âm thông thường.

## 2. Nguyên tắc chung
- Tái dùng component lịch tháng, widget tháng, dịch vụ thời tiết và bộ chuyển đổi âm/dương **đang có**. Không viết lại.
- Mọi dữ liệu cá nhân lưu **trên máy** (SQLite/Drift hoặc Isar). Không gửi lên server.
- Ngày âm lịch lặp hằng năm: lưu **(ngày, tháng, cờ nhuận) âm** và quy đổi sang dương cho từng năm khi hiển thị/lên lịch nhắc.
- Không để màn hình "Coming soon". Tính năng chưa xong thì **ẩn** bằng feature flag.
- Không scrape nội dung có bản quyền.
- Tiếng Việt làm ngôn ngữ chính; dùng i18n/arb, không hard-code chuỗi.

## 3. Tính năng A: Lịch Gia Đình (Phase 1)

### 3.1 Yêu cầu gốc
- Nút thêm ngày; chọn **loại** sự kiện: đám giỗ, đám cưới, đám hỏi, sinh nhật, kỷ niệm, khác... Mỗi loại có **icon và màu riêng**.
- Người dùng nhập và tạo danh sách ngày. Các ngày hiển thị lên **lịch tháng giống lịch dương hiện tại**, có thời tiết như hiện tại.
- Có **widget tháng** tương tự widget hiện có, chỉ khác nguồn sự kiện là dữ liệu Lịch Gia Đình.

### 3.2 Mở rộng
**Loại sự kiện** (icon riêng cho từng loại): giỗ, giỗ đầu, giỗ hết (mãn tang), cưới, hỏi, sinh nhật, kỷ niệm ngày cưới, đầy tháng/thôi nôi, rửa tội, thêm sức, bổn mạng, lễ gia tiên (mùng 1/rằm), khác (người dùng tự đặt tên và chọn icon).

**Hồ sơ người thân (Person)**: tên, quan hệ (ông nội, bà ngoại, cha, mẹ, vợ/chồng, con...), tên thánh (tùy chọn, Công Giáo), pháp danh (tùy chọn, Phật giáo), ngày sinh (chọn âm hoặc dương), ngày mất (chọn âm hoặc dương), con giáp, tuổi mụ, ghi chú. Sự kiện có thể liên kết với một Person; sinh nhật và giỗ **tự sinh ra** từ hồ sơ, không phải nhập tay.

**Tự sinh các mốc sau khi mất** (theo phong tục phổ biến, người dùng bật/tắt và chỉnh từng mốc, vì mỗi vùng khác nhau):
- Cúng tuần (mỗi 7 ngày đến 49 ngày), 49 ngày, 100 ngày, giỗ đầu (tròn 1 năm), giỗ hết/mãn tang (tròn 2 năm), sau đó giỗ hằng năm.
- Hiển thị "giỗ lần thứ N" và tuổi lúc mất.

**Quy tắc ngày âm đặc biệt** (cho người dùng cấu hình, có mặc định):
- Ngày mất/sinh rơi vào **tháng nhuận**: mặc định dùng tháng thường cùng số, cho phép chọn "theo tháng nhuận khi năm đó có".
- Ngày **30 âm** khi tháng chỉ có 29 ngày: mặc định lùi về ngày 29.

**Nhắc nhở**: nhắc trước 7 ngày, 1 ngày, đúng ngày, giờ tùy chỉnh. iOS giới hạn khoảng **64 thông báo chờ**: chỉ lên lịch cho cửa sổ 6 đến 12 tháng tới, ưu tiên sự kiện gần nhất, và **nạp lại mỗi lần mở app** (và qua background refresh nếu có). Không dùng thông báo lặp hằng năm cho ngày âm.

**Chi tiết mỗi sự kiện**: giờ, địa điểm (kèm nút mở bản đồ), người chủ trì, ghi chú, **checklist chuẩn bị** (mâm cúng, đồ lễ) và **phân công người phụ trách**. Có mẫu checklist theo loại sự kiện (giỗ, cưới, hỏi).

**Thiệp chia sẻ**: tạo ảnh đẹp (giỗ, cưới, hỏi, sinh nhật) gồm ngày âm, ngày dương, giờ, địa điểm; chia sẻ qua Zalo/Messenger/Share Sheet.

**Sổ mừng / sổ lễ**: ghi nhận ai mừng bao nhiêu, mình mừng ai bao nhiêu, theo từng sự kiện, kèm tổng kết và tìm kiếm theo tên để nhớ đáp lễ. Dữ liệu chỉ ở trên máy.

**Tích hợp iOS**: widget tháng Lịch Gia Đình, widget màn hình khóa/StandBy đếm ngược đến sự kiện gần nhất, App Intents/Siri ("Khi nào giỗ ông nội?"), tùy chọn xuất ngày dương tương ứng sang Apple Calendar (EventKit), xuất/nhập sao lưu file JSON; iCloud sync là bước sau.

### 3.3 Mô hình dữ liệu gợi ý
- `Person(id, name, relation, saintName?, dharmaName?, birth{calType,d,m,y,leap}, death{...}?, note)`
- `FamilyEvent(id, type, title, personId?, date{calType,d,m,y?,leap}, repeatYearly, time?, location?, note, reminders[], checklist[], generatedFrom?)`
- `LedgerEntry(id, eventId, name, amount, direction[given|received], note)`
- `EventType(id, nameVi, iconKey, colorHex)`

## 4. Tính năng B: Lịch Công Giáo (Phase 1)

### 4.1 Yêu cầu gốc
- Hiển thị danh sách các ngày lễ Công Giáo trong năm, mapping lên **lịch tháng giống lịch dương hiện tại**, có thời tiết.
- Có **"Lời Chúa hôm nay"** (nguồn từ "Giờ Thánh Lễ"), hiển thị thêm **một dòng label** ở dưới lịch.
- **Widget tháng chỉ hiện 2 tuần** trong tháng; phần chỗ của 2 tuần còn lại dùng để hiển thị **Lời Chúa hôm nay**.

### 4.2 Mở rộng
**Engine lịch phụng vụ (tự tính bằng Dart, không cần nguồn ngoài):**
- Tính ngày Phục Sinh (thuật toán Gregorian computus), từ đó suy ra các lễ di động: Thứ Tư Lễ Tro, Chúa Nhật Lễ Lá, Tam Nhật Vượt Qua, Chúa Thăng Thiên, Hiện Xuống, Chúa Ba Ngôi, Mình Máu Thánh Chúa, Thánh Tâm, Chúa Kitô Vua; Mùa Vọng, Giáng Sinh, Mùa Chay, Mùa Phục Sinh, Mùa Thường Niên.
- Lễ cố định: lễ trọng, lễ kính, lễ nhớ, kèm **lễ riêng của Giáo hội Việt Nam** (đối chiếu lịch phụng vụ của Hội đồng Giám mục Việt Nam).
- Mỗi ngày có: mùa phụng vụ, cấp bậc lễ, **màu phụng vụ** (xanh, tím, trắng, đỏ, hồng), chu kỳ Chúa Nhật **năm A/B/C** và chu kỳ ngày thường **năm I/II** (kiểm chứng công thức trước khi dùng: năm phụng vụ bắt đầu từ Mùa Vọng; 2025-26 là năm A, 2026-27 là năm B).
- Viết **unit test** cho Phục Sinh và các lễ di động nhiều năm (ít nhất 2020 đến 2035).

**Tên thánh và bổn mạng**: người dùng nhập tên thánh cho từng người trong Lịch Gia Đình; app nhắc lễ bổn mạng, ngày rửa tội, thêm sức. Đây là cầu nối giữa hai lịch.

**Nhắc ngày chay kiêng thịt**: Thứ Tư Lễ Tro, Thứ Sáu Mùa Chay, Thứ Sáu Tuần Thánh; có thể bật/tắt. Có thể thêm lời nhắc lễ cầu hồn (tháng 11) từ Lịch Gia Đình: gợi ý xin lễ cho người đã mất.

**Lời Chúa hôm nay (xử lý bản quyền):**
- Dùng interface `LectionaryProvider` để thay nguồn dễ dàng.
- Mặc định **chỉ hiển thị tham chiếu bài đọc** (ví dụ "Ga 3,16-21") và nút mở link sang trang nguồn.
- Chỉ hiển thị toàn văn khi có **giấy phép/văn bản cho phép** của nguồn hoặc dùng bản dịch có giấy phép sử dụng rõ ràng. **Không scrape trái phép.**
- App tải trước và lưu cache theo ngày; widget **chỉ đọc cache** (App Group), cập nhật mỗi ngày một lần, không gọi mạng trực tiếp trong widget.

**Widget tháng Công Giáo**: hiện 2 tuần (tuần hiện tại và tuần kế tiếp), phần dưới là "Lời Chúa hôm nay" (tham chiếu + dòng trích ngắn nếu được phép); chạm một ngày để mở chi tiết lễ trong app. Hiển thị thời tiết và màu phụng vụ.

**Gợi ý tích hợp**: nút mở giờ lễ gần nhà (nếu có app/nguồn Giờ Thánh Lễ), đếm ngược Mùa Vọng/Mùa Chay.

## 5. Tính năng C: Lịch Phật giáo (Phase 1)

### 5.1 Yêu cầu
- Lịch tháng hiển thị ngày lễ vía, mùng 1, rằm và ngày ăn chay của Phật giáo, **giống lịch dương hiện tại**, có thời tiết, và **widget tháng** tương tự.
- Dùng cùng kiến trúc Event Source với Lịch Công Giáo; chỉ khác nguồn sự kiện.
- Toàn bộ ngày lễ tính theo **âm lịch**, nên chỉ cần **bảng dữ liệu cố định** (JSON, có version) cộng với bộ chuyển đổi âm/dương đã có. Không cần thuật toán phức tạp.

### 5.2 Dữ liệu ngày lễ (âm lịch)
Bảng dưới là các ngày phổ biến trong Phật giáo Việt Nam. **Phải đối chiếu với lịch chính thống của Giáo hội Phật giáo Việt Nam trước khi đưa vào app**, ghi nguồn đối chiếu trong file dữ liệu, và có test quy đổi sang dương lịch cho nhiều năm.

| Ngày âm | Lễ |
|---|---|
| mùng 1 và 15 hằng tháng | Ngày sám hối, đi chùa, tụng kinh (nhiều người ăn chay) |
| 01/01 | Vía Phật Di Lặc |
| 08/02 | Phật Thích Ca xuất gia |
| 15/02 | Phật Thích Ca nhập Niết Bàn |
| 19/02 | Vía Quán Thế Âm Bồ Tát đản sinh |
| 21/02 | Vía Phổ Hiền Bồ Tát |
| 04/04 | Vía Văn Thù Sư Lợi Bồ Tát |
| 15/04 | **Phật Đản** (kèm lễ tắm Phật) |
| 19/06 | Vía Quán Thế Âm thành đạo |
| 15/07 | **Vu Lan** (báo hiếu) |
| 30/07 | Vía Địa Tạng Vương Bồ Tát |
| 19/09 | Vía Quán Thế Âm xuất gia |
| 17/11 | Vía Phật A Di Đà |
| 08/12 | **Lễ Thành Đạo** |

Thêm: **Phật lịch** của năm (thường bằng năm dương cộng 544, ví dụ 2026 là PL 2570; xác nhận với nguồn chính thống) và **mùa An cư kiết hạ** (khoảng 15/4 đến 15/7 âm). Mỗi ngày lễ có phân loại (Phật, Bồ Tát, sự kiện chung, ngày chay) và icon/màu riêng.

### 5.3 Chức năng
- **Hiển thị Phật lịch** cạnh năm dương và âm.
- **Ngày ăn chay do người dùng chọn:** 2 ngày, 4 ngày, 6 ngày, 10 ngày mỗi tháng, hoặc tự chọn từng ngày (mỗi người, mỗi chùa khác nhau). Nhắc nhở theo lựa chọn đó.
- **Nhắc nhở:** đi chùa mùng 1 và rằm, ngày vía, ngày chay; dùng cùng cơ chế nhắc và giới hạn thông báo iOS như Lịch Gia Đình.
- **Đếm ngược** đến Phật Đản, Vu Lan, Thành Đạo; hiển thị mùa An cư.
- **"Lời Phật dạy hôm nay"** (một câu ngắn kèm nguồn) và **gợi ý kinh nên tụng theo ngày** (chỉ ghi tên kinh). Dùng interface `ContentProvider`; mặc định chỉ hiển thị nội dung **bạn có quyền sử dụng** hoặc tự biên soạn, và chỉ ghi tên kinh kèm nguồn. Không scrape bản dịch có bản quyền.
- **Chuông chánh niệm và đồng hồ thiền** nhỏ gọn, chạy offline.
- **Chọn truyền thống** (Bắc tông là mặc định; Nam tông, Khất sĩ là tùy chọn): lưu thiết lập, chỉ bật bộ dữ liệu riêng của truyền thống nào khi dữ liệu đã được kiểm chứng. Không nhồi dữ liệu chưa chắc chắn.
- **Widget tháng Phật giáo:** tương tự widget tháng hiện có, đánh dấu ngày lễ vía và ngày chay, kèm dòng "Lời Phật dạy hôm nay" nếu có nội dung hợp lệ.

### 5.4 Nối với Lịch Gia Đình
- **Pháp danh** trong hồ sơ người thân (xem mục 3).
- Các mốc **cúng thất, cầu siêu** (49 ngày, 100 ngày, giỗ đầu, giỗ hết) dùng lại từ Lịch Gia Đình; cho phép thêm nhắc "lễ cầu siêu", "cúng dường".
- **Chùa quen:** người dùng nhập tên chùa, ngày lễ hội của chùa, ngày giỗ Tổ hoặc Hòa thượng của chùa; app nhắc như một sự kiện gia đình.

### 5.5 Lưu ý
- Đây là nội dung tín ngưỡng: **chính xác và tôn trọng** là ưu tiên. Ghi nguồn lịch đối chiếu, có dòng "một số ngày có thể khác tùy truyền thống từng chùa", và có nút báo lỗi nội dung.
- Không để màn hình trống hay "Coming soon" trong bản nộp.

## 6. Kiến trúc
- Một **Event Source** chung (interface) cho: lịch thiết bị, Lịch Gia Đình, Lịch Công Giáo, Lịch Phật giáo. Lịch tháng và widget chỉ nhận danh sách sự kiện từ source được chọn.
- Dữ liệu cho widget iOS đặt trong **App Group** (JSON), widget WidgetKit đọc từ đó. Với Android, tương tự bằng cơ chế widget hiện có.
- Dễ mở rộng: thêm source mới không cần sửa UI lịch.

## 7. Tiêu chí hoàn thành Phase 1 (acceptance)
- Thêm/sửa/xóa sự kiện gia đình, mỗi loại hiện đúng icon trên lịch tháng và widget.
- Ngày giỗ âm lịch quy đổi đúng sang dương cho năm hiện tại và 4 năm sau; đã test trường hợp tháng nhuận và ngày 30.
- Thông báo lên lịch không vượt giới hạn iOS và được nạp lại khi mở app.
- Lịch Công Giáo hiển thị đúng lễ di động (có test) và màu phụng vụ.
- Widget Công Giáo hiện 2 tuần + dòng Lời Chúa, chạy được khi offline (dùng cache).
- Không còn màn hình trống hay "sắp ra mắt" trong bản build.
- Lịch Phật giáo hiển thị đúng ngày lễ vía, mùng 1, rằm, ngày chay (theo lựa chọn người dùng) và Phật lịch; quy đổi âm sang dương đã test cho nhiều năm.
- Widget Phật giáo chạy được khi offline và hiển thị đúng ngày lễ vía/ngày chay.
- Pháp danh lưu được trong hồ sơ người thân; mốc cúng thất dùng lại từ Lịch Gia Đình.
- Không có nội dung có bản quyền được hiển thị mà chưa có giấy phép.

## 8. Thứ tự thực hiện Phase 1
1. Lịch Gia Đình lõi: Person, FamilyEvent, loại + icon, lịch tháng, nhắc nhở, widget.
2. Mốc sau khi mất tự sinh, thiệp chia sẻ, checklist.
3. Engine phụng vụ Công Giáo + test, lịch tháng và widget 2 tuần.
4. Tên thánh/bổn mạng, ngày chay, Lời Chúa (tham chiếu trước).
5. Lịch Phật giáo: bảng dữ liệu ngày lễ vía + test quy đổi, lịch tháng, ngày chay do người dùng chọn, nhắc nhở, widget, pháp danh, chùa quen.
6. Sổ mừng, Siri/App Intents, iCloud, xuất Apple Calendar.

## 9. PHASE 2: Vận mệnh và xem ngày gắn với hồ sơ gia đình

### 9.1 Định hướng
Không làm tử vi/bói toán chung chung. Mọi tính năng Phase 2 **dùng hồ sơ người thân (`Person`) và sự kiện (`FamilyEvent`) đã có** để cá nhân hóa, nhằm khác biệt với các app lịch âm và app tử vi thông thường. Tử vi hiện có của app vẫn giữ là phần bổ trợ.

### 9.2 Tính năng ưu tiên cao
1. **Chọn ngày tốt theo tuổi cho sự kiện.** Khi tạo đám cưới, đám hỏi, khai trương, động thổ, nhập nhà, xuất hành, app đề xuất danh sách ngày và giờ phù hợp trong khoảng thời gian người dùng chọn, dựa trên tuổi của những người liên quan (chọn từ hồ sơ). Mỗi gợi ý có **lý do dễ hiểu** (ví dụ ngày hợp/xung, giờ hoàng đạo). Chạm một ngày để tạo sự kiện ngay trong Lịch Gia Đình.
2. **Xem tuổi hợp/xung.** So sánh hai hoặc nhiều người (vợ chồng, làm ăn, sinh con) dựa trên con giáp, mệnh, cung phi lấy từ hồ sơ. Hiển thị kết quả và giải thích ngắn.
3. **"Hôm nay của tôi."** Thẻ cá nhân hóa theo tuổi của người dùng (hoặc người thân được chọn): ngày tốt/xấu với mình, giờ hoàng đạo, việc nên làm và nên tránh, hướng xuất hành. Làm thành **widget màn hình chính và màn hình khóa**; chạy offline.
4. **Xem tuổi làm nhà, cưới hỏi.** Kim lâu, hoang ốc, tam tai và các mục tra cứu quen thuộc, tính theo năm và tuổi.
5. **Vận hạn năm và nhắc cúng sao.** Sao chiếu mệnh theo tuổi và năm, kèm **nhắc ngày cúng sao giải hạn** theo lịch âm (dùng cùng cơ chế nhắc nhở của Phase 1, giữ giới hạn thông báo iOS).

### 9.3 Tính năng ưu tiên vừa (làm sau các mục trên)
- **Lá số tử vi cho từng người thân** trong hồ sơ. Luận giải bằng AI là **tùy chọn**, có nhãn "nội dung do AI tạo", có nút báo lỗi nội dung.
- **Phong thủy nhẹ:** màu và hướng hợp mệnh, số may mắn.
- **Nội dung phong tục theo dịp:** cúng ông Công ông Táo, giao thừa, Rằm, Đoan Ngọ, Trung Thu, văn khấn, mâm cúng; gắn vào checklist của sự kiện. Tận dụng nội dung từ hai website của bạn.
- **Nhật ký kỷ niệm theo sự kiện:** đính kèm ảnh và ghi chú cho từng lần giỗ, cưới, sinh nhật; xem lại theo năm. Dữ liệu lưu trên máy.
- **Nông lịch, tiết khí:** gợi ý theo mùa.

### 9.4 Kiến trúc cho Phase 2
- Tách thành **rule engine** độc lập (`FortuneRuleSet`, tính offline bằng Dart), bộ quy tắc đặt trong **file dữ liệu có version** (JSON) để cập nhật mà không phải sửa code.
- Các bộ quy tắc (hợp/xung, kim lâu, hoang ốc, tam tai, sao hạn, giờ hoàng đạo...) có nhiều trường phái. Dùng bộ quy tắc phổ biến và **đối chiếu với nguồn đáng tin**, ghi rõ nguồn, và có test đối chiếu với một số trường hợp mẫu. Không tự bịa quy tắc.
- Tái dùng `Person`, `FamilyEvent`, engine quy đổi âm/dương, thông báo và widget từ Phase 1. Thêm mới tối thiểu: `LuckyDateQuery`, `CompatibilityResult`, `YearlyFortune`.

### 9.5 Ràng buộc bắt buộc
- Hiển thị rõ: **"Nội dung chỉ mang tính tham khảo, giải trí."** Không hứa hẹn về sức khỏe, tiền bạc, hôn nhân.
- Ngày sinh, giờ sinh là dữ liệu cá nhân: ưu tiên xử lý **trên máy**. Nếu gửi lên server hoặc dịch vụ AI thì phải xin đồng ý trước, và khai báo trong chính sách quyền riêng tư và App Privacy.
- Không thêm bình luận/cộng đồng ở giai đoạn này (tránh yêu cầu kiểm duyệt nội dung người dùng tạo).
- Không để màn hình trống hay "sắp ra mắt": tính năng chưa xong thì ẩn bằng feature flag.

### 9.6 Tiêu chí hoàn thành Phase 2
- Tạo sự kiện cưới/khai trương và nhận được danh sách ngày gợi ý kèm lý do, chọn xong tạo được sự kiện.
- Xem tuổi hợp/xung giữa hai hồ sơ cho ra kết quả nhất quán, có test mẫu.
- Widget "Hôm nay của tôi" hiển thị đúng và chạy được khi offline.
- Nhắc cúng sao lên lịch đúng ngày âm, không vượt giới hạn thông báo iOS.
- Có dòng "chỉ mang tính tham khảo" ở các màn hình liên quan; nội dung AI (nếu có) có nhãn và nút báo lỗi.

### 9.7 Thứ tự thực hiện Phase 2
1. Rule engine + file dữ liệu quy tắc + test.
2. Chọn ngày tốt theo tuổi cho sự kiện (nối vào Lịch Gia Đình).
3. "Hôm nay của tôi" + widget.
4. Tuổi hợp/xung, xem tuổi làm nhà/cưới hỏi.
5. Vận hạn năm và nhắc cúng sao.
6. Các mục ưu tiên vừa ở 9.3.

## 10. PHASE 3: Kỷ niệm, mốc thời gian và tiện ích cuộc sống

### 10.1 Định hướng
Câu chuyện nhất quán của app: **"lịch cá nhân của người Việt, xoay quanh gia đình và các dịp lễ"**. Phase 3 mở rộng thành bộ tiện ích quanh lịch, ngày và kỷ niệm. Dùng lại tối đa: `Person`, `FamilyEvent`, engine quy đổi âm/dương, hệ thống nhắc nhở, widget và Event Source của Phase 1. Mỗi nhóm A đến G dưới đây phải **ship độc lập được** (feature flag), nhóm nào chưa xong thì ẩn, không để màn hình trống hay "Coming soon".

### 10.2 Nhóm A: Chuẩn bị Tết (hợp tên app, ưu tiên cao nhất)
- **Dòng thời gian chuẩn bị Tết** theo âm lịch: 23 tháng Chạp (ông Công ông Táo), dọn nhà và trang trí, mua sắm, gói bánh chưng/bánh tét, tất niên, giao thừa, mùng 1 đến mùng 3. Mỗi mốc có **checklist mẫu** mà người dùng chỉnh được; tận dụng nội dung phong tục Tết đã có.
- **Ngân sách Tết:** hạng mục chi tiêu, dự kiến và thực tế, tổng kết.
- **Quản lý lì xì:** ghi lì xì cho ai bao nhiêu và nhận từ ai (có thể liên kết với hồ sơ người thân); dữ liệu lưu trên máy.
- **Kế hoạch thăm họ hàng, chúc Tết:** danh sách nhà cần đến theo từng ngày mùng, địa điểm, ghi chú, nút mở bản đồ.
- **Nhắc lịch về quê:** người dùng nhập ngày mở bán vé tàu/xe để được nhắc (không scrape dữ liệu vé).
- **Ngày tốt và hướng xuất hành đầu năm, khai bút, mở hàng** theo tuổi từng người: dùng rule engine của Phase 2; nếu Phase 2 chưa xong thì ẩn mục này.
- **Đếm ngược Tết** bằng widget màn hình khóa, StandBy và Live Activity.

### 10.3 Nhóm B: Đếm ngày và mốc kỷ niệm cá nhân
- **Bộ đếm** (`Countdown`): tiêu đề, ngày (âm hoặc dương), kiểu "đã qua" hoặc "còn lại", hiển thị theo ngày/tuần/tháng/năm. Dùng cho ngày yêu nhau, ngày cưới, tuổi con, du lịch, thi cử, nghỉ hưu, ngày dự sinh (chỉ là đếm ngược đến ngày người dùng nhập, **không tính toán hay khuyến nghị sức khỏe**).
- **Mốc tròn tự nhắc:** 100 ngày, 365 ngày, 1000 ngày, 10.000 ngày tuổi... kèm **thiệp chia sẻ**.
- **"Ngày này năm xưa của gia đình":** nhắc lại sự kiện và ảnh của chính gia đình, mỗi năm một lần. Ảnh chọn bằng trình chọn ảnh của hệ thống (không xin quyền toàn bộ thư viện) và lưu trên máy.
- **Nhật ký ngắn theo ngày**, hiển thị kèm ngày âm.

### 10.4 Nhóm C: Lịch hạn giấy tờ và việc nhà
- **Mục nhắc hạn** (`DeadlineItem`): loại (đăng kiểm xe, bảo hiểm, bằng lái, hộ chiếu, CCCD, hợp đồng, bảo hành, thay dầu xe, điện, nước, internet, học phí, trả góp, tiền họ/hụi, khác), ngày hết hạn hoặc quy tắc lặp (hằng tháng, hằng năm, tùy chỉnh), mức nhắc sớm (30, 7, 1 ngày), ghi chú, ảnh chụp tùy chọn.
- **Quyền riêng tư:** chỉ lưu **tên giấy tờ và ngày hết hạn**. **Không lưu số CCCD, số hộ chiếu, số tài khoản đầy đủ.** Ảnh chỉ lưu trong sandbox của app, có tùy chọn khóa bằng Face ID/Touch ID.
- Dùng lại bộ lên lịch thông báo (giữ giới hạn iOS) và hiển thị lên lịch tháng như một lớp riêng.

### 10.5 Nhóm D: Ngày nghỉ và kế hoạch năm
- **Lịch nghỉ lễ và làm bù từng năm**: lưu trong file dữ liệu có version, có thể cập nhật bằng file JSON từ website của bạn (chỉ cập nhật **dữ liệu**, không cập nhật code), có bản dự phòng offline. Phải đối chiếu với thông báo chính thức của Chính phủ.
- **Gợi ý "cầu nối" ngày nghỉ:** từ danh sách ngày nghỉ và cuối tuần, tính cách xin ít ngày phép nhất để có kỳ nghỉ liên tục dài nhất; hiển thị các đề xuất và cho thêm vào lịch.
- **Theo dõi phép năm:** tổng số ngày, đã dùng, còn lại.
- **Lịch năm học** cho học sinh và phụ huynh (khai giảng, nghỉ lễ, nghỉ hè, thi cử): dữ liệu có version, người dùng chỉnh được, đối chiếu nguồn chính thống.

### 10.6 Nhóm E: Nhập nhanh và tiện ích iOS
- **Nhập nhanh bằng câu tiếng Việt**, ví dụ "giỗ ông nội 15/3 âm", "sinh nhật mẹ 2/9", "họp 9h sáng mai". Dùng **bộ phân tích theo quy tắc chạy offline** (không bắt buộc AI), có màn hình xem trước để người dùng xác nhận trước khi lưu.
- **Share Extension:** nhận văn bản từ Zalo/Messages/Notes để tạo sự kiện.
- **Live Activities, StandBy, widget màn hình khóa; Apple Watch** (làm sau).
- **Siri/App Intents, Spotlight** (index sự kiện), **Focus filter** (lọc lịch theo chế độ tập trung).
- **Công cụ tính ngày:** cộng/trừ ngày, khoảng cách giữa hai ngày, tuổi mụ, đổi âm-dương hàng loạt.
- **Xuất lịch gia đình** sang Apple Calendar (EventKit) và file .ics.

### 10.7 Nhóm F: Gia đình mở rộng và dòng họ
- **Gia phả đơn giản:** sơ đồ cây từ các quan hệ trong `Person` (cha mẹ, vợ/chồng, con); từ đó tự sinh sinh nhật và ngày giỗ.
- **Lịch dòng họ:** giỗ tổ, họp họ, danh sách đóng góp và quỹ họ (sổ ghi đơn giản, lưu trên máy).
- **Chia sẻ lịch gia đình** cho người thân ở chế độ chỉ xem, qua iCloud hoặc file/link xuất ra. Không làm cộng đồng công khai hay bình luận.
- **Thiệp mời** đám cưới, đám hỏi, giỗ: mẫu thiệp có ngày âm dương, giờ, địa điểm, link bản đồ, đếm ngược; chia sẻ ảnh qua Share Sheet.
- **Xác nhận tham dự (RSVP):** tùy chọn, **làm cuối cùng**, cần backend; phải xin đồng ý, thu thập tối thiểu dữ liệu, có cách xóa dữ liệu, khai báo trong chính sách quyền riêng tư. Nếu chưa sẵn sàng thì ẩn.

### 10.8 Nhóm G: Lễ hội, mùa vụ, văn hóa
- **Lịch lễ hội Việt Nam theo âm lịch** (lễ hội chùa, đình, các vùng miền): mô tả ngắn, địa điểm, lọc theo vùng và tháng, nút thêm vào lịch. Dữ liệu tự biên soạn, đối chiếu nguồn.
- **Tiết khí, nông lịch, mùa trái cây, món ăn theo mùa** (nội dung riêng của bạn).
- **Mở rộng Lịch bloc:** mỗi tờ có ca dao, tục ngữ, thành ngữ, món theo mùa; **xuất tờ lịch thành ảnh/PDF** để in và chia sẻ. Dùng nội dung tự biên soạn hoặc thuộc phạm vi công cộng, không chép từ bản tổng hợp có bản quyền.
- **Con nước và thủy triều** (ven biển, miền Tây): **chỉ làm khi có nguồn dữ liệu có giấy phép và đáng tin**, đặt cuối cùng, sau feature flag.

### 10.9 Kiến trúc và ràng buộc chung
- **Lớp lịch (layers):** mỗi nhóm là một Event Source (`TetPlanSource`, `CountdownSource`, `DeadlineSource`, `HolidaySource`, `FestivalSource`, cộng các nguồn của Phase 1). Lịch tháng cho **bật/tắt từng lớp**; widget chọn được lớp hiển thị.
- **Tránh rối giao diện:** lần đầu mở app có màn hình chọn **mối quan tâm** (gia đình, Công Giáo, Phật giáo, việc nhà/giấy tờ, lễ hội...) để chỉ hiện tab liên quan; các mục còn lại nằm trong menu "Thêm", chia nhóm.
- **Dữ liệu trên máy** (SQLite/Drift hoặc Isar); có xuất/nhập sao lưu JSON, và có chức năng xóa toàn bộ dữ liệu.
- **Dữ liệu tham chiếu có version** (JSON): lễ nghỉ, lễ hội, lịch năm học, nội dung Lịch bloc... cập nhật được mà không phải phát hành bản mới, và luôn có bản offline đi kèm.
- Mọi dữ liệu cá nhân nhạy cảm (giấy tờ, tiền, ảnh) lưu cục bộ, khai báo đúng trong chính sách quyền riêng tư và App Privacy.
- Giữ giới hạn thông báo iOS (cửa sổ 6 đến 12 tháng, nạp lại khi mở app) cho tất cả các loại nhắc nhở.
- Không có tính năng nào hiển thị khi chưa chạy được; không scrape nội dung có bản quyền.

### 10.10 Tiêu chí hoàn thành Phase 3
- Tạo được kế hoạch Tết với checklist, ngân sách, lì xì và kế hoạch thăm họ hàng; widget đếm ngược Tết chạy đúng.
- Bộ đếm và các mốc tròn (100, 1000, 10.000 ngày) tính đúng; thiệp chia sẻ tạo được.
- Mục hạn giấy tờ nhắc đúng mức sớm, không lưu số giấy tờ đầy đủ.
- Lịch nghỉ lễ đúng với dữ liệu chính thức; gợi ý cầu nối cho kết quả hợp lý và có test.
- Nhập nhanh hiểu được các câu mẫu, hiển thị xem trước trước khi lưu.
- Lớp lịch bật/tắt được trên lịch tháng và widget.
- Xuất .ics/Apple Calendar và sao lưu/khôi phục JSON hoạt động; xóa dữ liệu hoạt động.

### 10.11 Thứ tự thực hiện Phase 3
1. Nền tảng: lớp lịch (layers), màn hình chọn mối quan tâm, sao lưu/xuất dữ liệu.
2. Nhóm A: Chuẩn bị Tết.
3. Nhóm B: Đếm ngày và mốc kỷ niệm.
4. Nhóm C: Lịch hạn giấy tờ và việc nhà.
5. Nhóm E: Nhập nhanh, Live Activities, Siri/Spotlight, xuất .ics.
6. Nhóm D: Lịch nghỉ lễ và cầu nối ngày nghỉ, lịch năm học.
7. Nhóm F: Gia phả, lịch dòng họ, chia sẻ, thiệp mời (RSVP để cuối).
8. Nhóm G: Lễ hội, nông lịch, mở rộng Lịch bloc (con nước chỉ khi có dữ liệu có giấy phép).

## 11. Ghi chú cho App Review (viết bằng tiếng Anh khi nộp)
- **Phase 1:** cách vào Lịch Gia Đình, ví dụ thêm một ngày giỗ có mốc tự sinh và xem widget; cách vào Lịch Công Giáo và Lịch Phật giáo (xem ngày lễ vía, chọn ngày ăn chay, thêm widget); dữ liệu lưu cục bộ; nguồn nội dung và giấy phép.
- **Phase 2:** cách tạo hồ sơ người thân, thử "chọn ngày tốt" cho một đám cưới, xem "Hôm nay của tôi"; nêu rõ nội dung chỉ mang tính tham khảo, dữ liệu sinh được xử lý trên máy (hoặc cách xin đồng ý nếu dùng dịch vụ AI).
- **Phase 3:** cách mở từng nhóm trong menu "Thêm" hoặc theo mối quan tâm đã chọn (Chuẩn bị Tết, đếm ngày, nhắc hạn giấy tờ, lịch nghỉ lễ, nhập nhanh); nêu rõ dữ liệu lưu cục bộ, không lưu số giấy tờ đầy đủ, dữ liệu tham chiếu được cập nhật bằng file dữ liệu (không phải code).
