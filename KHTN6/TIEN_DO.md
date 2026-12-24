# KHTN 6 — Tiến độ và hướng dẫn làm tiếp

Cập nhật: 2026-12-23 · Phiên bản app: **2026.12.23.6**

File này để mở phiên làm việc mới (với Claude hoặc người khác) mà không phải giải thích lại. Đọc hết rồi làm tiếp từ mục **"Chưa làm"**.

---

## 1. App là gì

Web app dạy **Khoa học tự nhiên lớp 6** (sách Kết nối tri thức). Chỉ giáo viên dùng để dạy nhiều lớp; học sinh dùng để học bài, ôn tập, làm bài kiểm tra.

- **Link chạy thật:** https://hungdaica02.github.io/vibe-claude/KHTN6/ (GitHub Pages, tự deploy khi push lên `main`, chờ 1–2 phút, nhấn Cmd+Shift+R)
- **Chạy trên máy:** mở `KHTN6/index.html` bằng trình duyệt (không cần server).
- **Repo:** `hungdaica02/vibe-claude`, thư mục `KHTN6/`. Workflow deploy: `.github/workflows/pages.yml` (deploy cả repo, `path: .`).
- **Công nghệ:** HTML/CSS/JS thuần, không framework, không build.

### Quyết định đã chốt (đừng bàn lại)
- **Làm web app, KHÔNG làm Flutter** (bản spec gốc là Flutter, đã đổi). Chấp nhận chống gian lận ở mức web.
- Chống gian lận khi làm bài: chặn copy/paste/cắt, chặn chuột phải; chuyển tab **lần 1 cảnh báo, lần 2 khoá + tự nộp**; ghi `focusLosses` vào bài nộp.
- Nộp bài theo **Cách A**: Google Apps Script web app chạy bằng tài khoản giáo viên, ai có link cũng gọi được, kèm mã bí mật chặn rác. Folder Drive riêng tư. Không dùng service account.
- Mỗi mã học sinh (lớp + môn + SĐT) chỉ nộp 1 lần; nộp sau bị từ chối, giữ bài đầu; dùng giờ máy chủ `receivedAt`.
- Gói đề gửi học sinh **không có đáp án**; đáp án chỉ ở máy giáo viên (localStorage + file key.json).
- Câu ôn tập cuối bài có đáp án, học sinh xem thoải mái. Ngân hàng đề thi là bộ riêng.
- Chấm: đưa về chữ thường rồi so khớp. Trắc nghiệm + điền chỗ trống chấm tự động; tự luận giáo viên chấm tay.
- In ấn = xuất PDF qua hộp thoại in của trình duyệt.
- Giao diện: dark theme, chữ to, phủ đầy màn hình; slide sơ đồ **tách riêng** slide chữ.
- Điện thoại: dùng **cùng 1 bản web**, CSS tự thu nhỏ chữ/khoảng đệm khi màn hình ≤ 600px (không làm bản mobile riêng).
- Mỗi lần push phải **tăng nhãn phiên bản** ở trang đăng nhập (`index.html`, `<div class="app-version">`), dạng `YYYY.MM.DD.N` (N = số build trong ngày, bắt đầu từ 1).

### Tài khoản demo
- Trang đăng nhập có 2 nút **Vào nhanh — Học sinh demo** (Nguyen Van A · 6a1 · 0901234567) và **Vào nhanh — Giáo viên demo**.
- Mã giáo viên hiện tại: `gv2024` (đang nằm trong `data.js`, ai xem mã nguồn cũng thấy — xem mục Chưa làm).

---

## 2. Cấu trúc thư mục

```
KHTN6/
  index.html        tất cả màn hình (mỗi màn hình là 1 <div class="screen">), nhãn phiên bản
  style.css         toàn bộ giao diện + @media print cho PDF
  data.js           SUBJECTS, LESSONS[] + registerLesson(), TEACHER_CODE, cấu hình bài thi thử
  app.js            đăng nhập, điều hướng goTo(), chọn môn/bài, slide, tóm tắt, ôn tập,
                    bài kiểm tra thử theo bài, bài kiểm tra chính thức (học sinh), nộp bài, vẽ sơ đồ
  builder.js        tạo đề (giáo viên): random, xem trước, in PDF, phát đề, tải package/key, "Đề đã tạo"
  grading.js        chấm bài (giáo viên): tải bài, chấm tự động, chấm tự luận, lưu điểm, in bài đã chấm
  api.js            gọi Apps Script; API_URL trống = chế độ demo (giả lập server trong localStorage)
  apps-script/
    Code.gs         mã Apps Script (dán vào script.google.com)
    HUONG_DAN.md    hướng dẫn triển khai Apps Script từng bước cho giáo viên
  lessons/b01.js … b55.js   55 bài (mỗi file gọi registerLesson({...}))
  Data/             giáo án gốc .docx của giáo viên (Lý / Hoá / Sinh)
  BAO_CAO_RA_SOAT.md        báo cáo rà soát nội dung 55 bài so với giáo án (đã bổ sung gì, cần GV xem gì)
  TIEN_DO.md        file này
  manifest.json     PWA
```

Thứ tự nạp script trong `index.html`: `data.js` → `api.js` → `lessons/b01..b55.js` → `app.js` → `builder.js` → `grading.js`.

---

## 3. Định dạng dữ liệu

### 3.1 Bài học — `lessons/bNN.js`
```js
registerLesson({
  "id": "b47", "num": 47, "subject": "ly",            // ly | hoa | sinh
  "title": "Một số dạng năng lượng",
  "chapter": "Chương IX — Năng lượng",
  "slides": [
    {"type":"title","title":"Bài 47","subtitle":"..."},
    {"type":"content","title":"I. ...","intro":"(tuỳ chọn)","bullets":["🔥 <b>Từ khoá</b> — ...", ...]},
    {"type":"diagram","title":"Sơ đồ: ...","diagram": { ... }}      // KHÔNG trộn bullets + diagram
  ],
  "summary_pages": [ {"title":"Tóm tắt (1/2)","items":[{"icon":"👁️","text":"..."}],"diagram":{...}}, {...} ],  // đúng 2 trang
  "review": [ {"text":"...","options":["A","B","C","D"],"answer":1,"explain":"..."} ],                       // đúng 10 câu
  "bank": [ {"id":"b47-q001","type":"single","level":1,"points":1,"text":"...","options":[...],"answer":2}, ... ] // đúng 62 câu: single 25 (5 khó), multi 10 (3 khó), fill 15 (5 khó), essay 12 (3 khó). Kiểm tra: node tools/check_bank.js
});
```
- **bank** mỗi bài: 8 `single` (answer = chỉ số), 3 `multi` (answer = mảng), 3 `fill` (answer = mảng đáp án chấp nhận, chữ thường, có cả bản không dấu), 1 `essay` (answer = đáp án mẫu, + `rubric`). `level` 1 dễ / 2 vừa / 3 khó.
- **Các kiểu sơ đồ** (app tự vẽ bằng HTML, hàm `renderDiagram` trong `app.js`):
  - `tree` `{center, items:[{icon,label,sub}]}`
  - `flow` `{rows:[{label?,from,to}]}`
  - `mindmap` `{center, branches:[{icon,label,children:[...]}]}`
  - `table` `{headers:[...], rows:[[...]]}`
  - `steps` `{steps:[{icon,title,text}]}`
  - `chart` `{title, unit, bars:[{label,value}]}` (chỉ dùng khi có số liệu thật)
- Phân môn theo thư mục giáo án: **Lý** = bài 1–8 và 40–55 (24 bài), **Hoá** = 9–17 (9 bài), **Sinh** = 18–39 (22 bài).
- Kiểm tra 1 file bài sau khi sửa:
  ```
  cd KHTN6 && node -e 'const fs=require("fs");let L;new Function("registerLesson",fs.readFileSync(process.argv[1],"utf8"))(l=>L=l);const t=L.bank.reduce((m,q)=>(m[q.type]=(m[q.type]||0)+1,m),{});console.log(L.id,"slides",L.slides.length,"review",L.review.length,"sum",L.summary_pages.length,JSON.stringify(t))' lessons/b47.js
  ```
  Phải ra: review 10, sum 2, bank `{"single":8,"multi":3,"fill":3,"essay":1}`.

### 3.2 Bộ đề (lưu ở máy giáo viên, localStorage `fullset_<examSetId>`)
`{examSetId, createdAt, publishedAt?, cls, subject, from, to, durationMin, hard, title, exams:[{examId:"d1", questions:[...câu từ bank, có answer...]}]}`
- `examSetId` = `{lop}_{mon}_b{tu}-b{den}_{yyyymmdd}`, ví dụ `6a1_ly_b40-b45_20261223`. Nếu đã có bộ đã phát cùng mã trong ngày thì thêm `-v2`, `-v3`.
- **package.json** (gửi học sinh, không đáp án): `{examSetId, cls, subject, from, to, title, durationMin, exams:[{examId, questions:[{id,type,text,options?,points}]}]}`
- **key.json** (chỉ giáo viên): `{examSetId, keys:{ "b47-q001": 2, "b47-q007": [0,2], ... }}`

### 3.3 Bài nộp — file `{lop}_{mon}_{sdt}.json`, ví dụ `6a1_ly_0901234567.json`
```json
{ "student": {"name","class","subject","phone"}, "examSetId", "examId": "d2",
  "startedAt", "submittedAt", "receivedAt", "focusLosses": 1, "locked": false,
  "answers": { "b47-q001": 2, "b47-q007": [0,2], "b47-q010": "hoá học" },
  "grading": null }
```
Khi chấm, `grading` = `{total (thang 10), earned, maxPoints, perQuestion:{id: điểm | null nếu tự luận chưa chấm}, note, gradedAt, by: "auto" | "auto+teacher"}`. `answers` giữ nguyên.

### 3.4 Google Drive (khi đã triển khai Apps Script)
```
AppDayHoc/ (ID 1wzHtt1kIRc3JnKNC-ndH5awv5dXZPQtY, chứa cả Danh Sach Lop)
  _packages/{examSetId}.json       gói đề đã phát (server xoá answer/rubric lần nữa cho chắc)
  {examSetId}/                     mỗi bộ đề 1 thư mục
    {lop}_{mon}_{sdt}.json         bài nộp
```
Script Properties: (không cần đặt tay; Apps Script không kiểm tra mã nào — chỉ giáo viên dùng) `BAINOP_FOLDER_ID` (tuỳ chọn, mặc định thư mục AppDayHoc), `ACTIVE` (map `{lop}_{mon}` → examSetId đang phát).

API (đều là POST JSON, `Content-Type: text/plain`): `publish`*, `listActive`, `getPackage`, `status`, `submit`, `listSets`*, `listSubmissions`*, `saveGrading`*, `returnSet`* (phát bài: chỉ khi mọi bài đã chấm xong, lưu `_packages/<id>.return.json` gồm returnedAt + key), `listClassSets`, `getResult` (học sinh xem lại bài khi đã phát) (*dành cho giáo viên, không kiểm tra mã). `api.js` có bản giả lập `localApi` cùng hợp đồng.

---

## 4. Đã làm

### Giai đoạn 1 — Bài giảng (xong)
- Đăng nhập học sinh (tên, lớp, SĐT) / giáo viên (mã), có nút vào nhanh demo.
- Chọn môn (Lý/Hoá/Sinh) → danh sách bài → trang bài: Xem bài giảng, Tóm tắt, Ôn tập, Kiểm tra thử.
- **55/55 bài** đã chuyển từ giáo án sang `lessons/`, đã **rà soát lần 2** so với toàn bộ giáo án ("thà dư hơn thiếu"): tổng ~1.005 slide, 436 slide sơ đồ, mỗi bài 13–28 slide. Chi tiết từng bài trong `BAO_CAO_RA_SOAT.md`.
- Slide: điều hướng nút/phím ←→/chấm; slide sơ đồ phủ màn hình không phải cuộn.
- Tóm tắt 2 trang (trang 2 là mindmap tổng kết).
- Ôn tập 10 câu: bấm là hiện đúng (xanh) / sai (đỏ) + giải thích, nút Làm lại.
- Kiểm tra thử theo từng bài (10 câu random từ bank, 15 phút, chống gian lận, chấm ngay, có nút "Reset bài làm (demo)").

### Responsive điện thoại (xong, 2026.12.23.6)
- Khối `@media screen and (max-width: 600px)` ở **cuối `style.css`**: thu nhỏ chữ, khoảng đệm, nút cho mọi màn hình (đăng nhập, chọn môn, slide, mọi kiểu sơ đồ, tóm tắt, ôn tập, kiểm tra, tạo đề, chấm bài). Desktop và bản in PDF không đổi.
- Trên điện thoại ẩn dãy chấm slide (`.slide-dots`), chỉ còn số trang ở góc trên; bảng rộng (`.dg-table`, `.gr-table`) cuộn ngang.
- Lưu ý: `rem` tính theo thẻ `html` (16px), **không** theo `body` (18px) → muốn đổi cỡ chữ trên mobile phải ghi đè từng selector trong khối này. `.slide ul li` mạnh hơn `.dg-branch li` nên đã ghi đè bằng `.slide .dg-branch li`.
- Đã kiểm tra bằng ảnh chụp khổ 390px (cỡ iPhone 12–15) và trên điện thoại thật. Thêm màn hình/thành phần mới thì nhớ bổ sung cỡ chữ mobile vào khối này.

### Giai đoạn 2 — Tạo đề (xong)
- Màn hình chọn môn (giáo viên): 2 nút **📝 Tạo đề** | **📚 Đề đã tạo**, và **✅ Chấm bài**.
- Form tạo đề chia nhóm thu gọn/mở rộng, mỗi mục 1 hàng: môn, lớp, thời gian, từ bài–đến bài (theo môn), số câu từng loại, **số lựa chọn riêng cho trắc nghiệm 1 đáp án và nhiều đáp án** (4/3/2, mặc định 4), số câu khó tối thiểu, số đề (≤20).
- Random: chia đều theo bài, ưu tiên câu ít dùng nhất để các đề ít trùng, đảm bảo đủ câu khó, báo lỗi nếu ngân hàng không đủ câu.
- Xem trước chi tiết từng câu (đủ lựa chọn, đáp án tô xanh ✓, nhãn bài/loại/điểm/khó), mỗi đề thu gọn được.
- In PDF: **đề không đáp án** và **đề kèm đáp án + biểu điểm**, theo mẫu đề trắc nghiệm chuẩn (đầu trang trường/lớp, tiêu đề, "ĐỀ 1", hướng dẫn từng phần, "Câu 1:", A–D thụt lề, lựa chọn ngắn xếp 2 cột).
- Tải `package.json`, `key.json`. **Phát đề cho lớp** (gửi gói đề không đáp án lên server).
- **Đề đã tạo:** tự lưu mỗi bộ đề khi tạo (tạo lại nhiều lần chỉ ghi đè bản nháp), xem lại, in lại, phát, xoá (cảnh báo nếu đã phát).

### Giai đoạn 3 — Làm bài, nộp, chấm (xong phần app; chưa nối Drive thật)
- Học sinh: nút **✍️ Bài kiểm tra của lớp** → danh sách đề đang phát cho lớp mình (hiện "Đã nộp" nếu đã nộp) → làm bài: random 1 đề trong gói, tính giờ theo đề, chống gian lận → nộp qua API. Mất mạng thì giữ bài trên máy (`pending_submission`) và có nút "Gửi lại bài".
- Server (Apps Script / giả lập): kiểm tra mã bí mật, kiểm tra tên file đúng định dạng và khớp lớp/môn của bộ đề, chặn nộp trùng (giữ bài đầu, có LockService), ghi `receivedAt`.
- Giáo viên **Chấm bài**: chọn bộ đề (từ server) **hoặc mở nhiều file bài làm từ máy**; nhập `key.json` nếu máy này không tạo đề; loại bài sai tên/nộp nhiều lần (giữ bài sớm nhất); bảng điểm (tên, SĐT, mã đề, mất focus, giờ nộp, điểm/10, trạng thái); xem từng bài (đáp án HS vs đáp án đúng), nhập điểm tự luận (bước 0,25), nhận xét; **Lưu điểm** từng bài / **Lưu điểm tất cả** (Drive: ghi vào chính file; file từ máy: tải file đã chấm về); **In bài đã chấm** (PDF từng HS hoặc tất cả).
- Đã test tự động toàn luồng bằng trình duyệt headless (tạo → phát → HS làm → nộp → nộp trùng bị chặn → chấm → lưu), không lỗi.
- **Hiện đang chạy chế độ demo** (`API_URL` trống trong `api.js`): đề và bài nộp lưu trong localStorage của trình duyệt đang dùng → muốn test phải dùng cùng 1 trình duyệt cho cả GV và HS.

---

## 5. Chưa làm (làm tiếp từ đây)

### Việc tiếp theo ngay
1. **Triển khai Apps Script thật** — giáo viên làm theo `apps-script/HUONG_DAN.md` (~10 phút), lấy URL web app → dán vào `const API_URL = '';` trong `api.js` → tăng phiên bản → push. Sau đó test thật: phát đề từ máy GV, HS làm trên điện thoại khác, chấm, kiểm tra file trên Drive.
2. **Mã giáo viên bí mật** (spec để cuối): hiện `TEACHER_CODE = "gv2024"` lộ trong `data.js` và nút "Vào nhanh — Giáo viên demo" ai cũng bấm được. Cần: bỏ mã khỏi client, kiểm tra mã ở phía Apps Script (thêm action `checkTeacher`), bỏ/ẩn nút vào nhanh giáo viên ở bản thật, đổi `TEACHER_CODE` trong Script Properties.
3. **Nút "AI gợi ý điểm"** cho câu tự luận ở màn hình chấm (giáo viên luôn duyệt lại). Cần quyết định gọi AI qua đâu (không nhúng khoá API vào web công khai — có thể gọi qua Apps Script giữ khoá trong Script Properties).

### Nội dung cần giáo viên quyết định (chi tiết trong `BAO_CAO_RA_SOAT.md`)
- Bài 52: giáo án ghi "sao chổi là tiểu hành tinh" — sai kiến thức, app đang giữ theo giáo án; đề xuất sửa thành "sao chổi và tiểu hành tinh là hai loại thiên thể khác nhau".
- Bài 32: giáo án xếp mốc bánh mì lẫn giữa nấm túi và nấm tiếp hợp.
- Bài 44: giáo án ghi ma sát trượt "thúc đẩy" chuyển động (nghi nhầm).
- Bài 54: số liệu khoảng cách AU/chu kì các hành tinh lấy theo giá trị chuẩn, cần đối chiếu SGK. Bài 34: biểu đồ số loài thực vật mới có 2 cột.
- Nhiều chỗ "nội dung bổ sung ngoài giáo án" và đáp án bài tập dựa trên hình SGK cần đối chiếu.
- Toàn bộ câu hỏi ôn tập và ngân hàng đề do AI soạn — giáo viên nên duyệt trước khi dùng thật, nhất là đáp án.

### Hạn chế đã biết / có thể làm thêm
- **Chưa có ảnh thật** (hình SGK: kính hiển vi, tế bào, nấm, thực vật, động vật, hình bài tập) — chỉ có sơ đồ chữ + emoji. Muốn thêm: cho mỗi slide trường `image` và thư mục ảnh; lưu ý bản quyền vì repo đang công khai.
- **Repo công khai:** thư mục `Data/` (giáo án gốc) và `BAO_CAO_RA_SOAT.md` đang nằm trên GitHub công khai. Nếu không muốn công khai giáo án: xoá khỏi repo + thêm vào `.gitignore` (lịch sử git vẫn còn nếu không viết lại lịch sử).
- Kiểm tra thử theo bài vẫn dùng localStorage để khoá "1 lần/mã" (chỉ trên máy đó) — là tính năng luyện tập, không phải bài chính thức.
- Học sinh không thấy điểm bài chính thức sau khi nộp (đáp án không có ở máy HS). Có thể thêm: giáo viên "công bố điểm" để HS xem.
- Bỏ bớt lựa chọn (3 hoặc 2) chỉ bỏ đáp án sai theo thứ tự cố định; câu nhiều đáp án có nhiều đáp án đúng hơn số lựa chọn thì giữ nguyên.
- Đáp án/bộ đề chỉ ở máy tạo đề (localStorage). Đổi máy/xoá dữ liệu trình duyệt = mất → luôn tải `key.json` dự phòng.
- Chưa có chính sách quyền riêng tư (cần nếu lên App Store vì thu thập tên + SĐT học sinh). Spec gốc có ý lên App Store/TestFlight/APK — với web app thì chỉ là PWA; muốn lên store cần bọc native (Capacitor) hoặc viết lại.
- Spec gốc có "nội dung bài giảng tải từ Apps Script/Drive rồi lưu offline" — hiện nội dung nằm sẵn trong app (55 file JS), chưa có cập nhật nội dung từ Drive và chưa có service worker offline.

---

## 6. Cách làm việc / test

- Sửa xong mở `KHTN6/index.html` để xem; push lên `main` để deploy; **nhớ tăng nhãn phiên bản**.
- Xem giao diện điện thoại trên máy tính: DevTools → bật chế độ thiết bị (Ctrl+Shift+M) → chọn iPhone. Chrome headless không cho cửa sổ hẹp hơn 512px, muốn chụp khổ 390px phải nhúng app vào `<iframe style="width:390px">`.
- Repo đã đổi tên tài khoản từ `SandeepMattara` thành `hungdaica02`; remote ở máy là `git@github-sandeep:hungdaica02/vibe-claude.git`.
- Nếu deploy GitHub Pages báo lỗi `No artifacts named "github-pages"` là lỗi tạm thời của GitHub → chạy lại workflow hoặc push commit kế tiếp.
- Test trình duyệt tự động đã dùng `puppeteer-core` với Chrome cài sẵn (`/Applications/Google Chrome.app`), gọi thẳng các hàm global (`quickLoginTeacher()`, `goTo(...)`, `buildExams()`, `publishSet()`, `confirmSubmitExam()`, `saveOneGrading()`…). Script test nằm ngoài repo, viết lại khi cần.
- Xoá dữ liệu demo: DevTools → Application → Local Storage → xoá các khoá `mock_drive`, `fullset_*`, `key_*`, `exam_done_*`, `pending_submission`.
- Người dùng giao tiếp bằng tiếng Việt, muốn trả lời ngắn gọn, giao diện chữ to rõ, hay gửi ảnh chụp màn hình để báo lỗi layout.
