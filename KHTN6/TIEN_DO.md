# KHTN 6 — Tiến độ và hướng dẫn làm tiếp

Cập nhật: 2026-12-24 · Phiên bản app: **2026.12.24.30**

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
- Nộp bài theo **Cách A**: Google Apps Script web app chạy bằng tài khoản giáo viên, ai có link cũng gọi được. **Đã bỏ mã bí mật và bỏ kiểm tra mã giáo viên ở Apps Script** (giáo viên chọn: chỉ một mình dùng). Folder Drive riêng tư (AppDayHoc đã chuyển riêng tư). Không dùng service account.
- **Không làm AI gợi ý điểm** (giáo viên đã bỏ). Không cần thống kê theo lớp.
- Link Apps Script dùng chung nằm trong `config.js`, giáo viên tự cập nhật bằng nút trong app (ghi lên GitHub bằng mã token của giáo viên).
- Mỗi mã học sinh (lớp + môn + SĐT) chỉ nộp 1 lần; nộp sau bị từ chối, giữ bài đầu; dùng giờ máy chủ `receivedAt`.
- Gói đề gửi học sinh **không có đáp án**; đáp án ở máy giáo viên (localStorage). Khi **Phát bài** (đã chấm xong hết), đáp án được gửi kèm để học sinh xem lại bài.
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
  config.js         CONFIG_API_URL = link Apps Script dùng chung (app tự ghi qua GitHub API)
  api.js            gọi Apps Script; API_URL = localStorage api_url || CONFIG_API_URL; trống = chế độ demo
  classes.js        danh sách lớp (Excel/Drive, bảng sửa như Excel, lớp demo 7/1), màn hình Kết nối Google Drive
  picker.js         Gọi tên (9 kiểu: slot, vòng quay, lật thẻ, chuyền bom, tên lửa, ống, micro, hệ mặt trời, nam châm)
  bank.js           Ngân hàng câu hỏi: sửa/thêm/xoá câu, lưu thẳng lessons/bNN.js lên GitHub
  results.js        học sinh: Bài kiểm tra đã làm, xem lại bài đã phát
  pdf.js            lưu PDF (html2pdf), lưu cả thư mục (File System Access / zip dự phòng)
  apps-script/
    Code.gs         mã Apps Script (dán vào script.google.com)
    code-gs.js      Code.gs bọc thành chuỗi APPS_SCRIPT_CODE (để nút chép chạy cả khi mở file://) — sửa Code.gs thì tạo lại file này
    HUONG_DAN.md    hướng dẫn triển khai Apps Script từng bước cho giáo viên
  tools/check_bank.js  kiểm tra ngân hàng câu hỏi (node tools/check_bank.js [b01 ...])
  lessons/b01.js … b55.js   55 bài (mỗi file gọi registerLesson({...}))
  Data/             giáo án gốc .docx (Lý / Hoá / Sinh) + file Excel danh sách lớp demo (dữ liệu giả)
  BAO_CAO_RA_SOAT.md        báo cáo rà soát nội dung 55 bài so với giáo án (đã bổ sung gì, cần GV xem gì)
  TIEN_DO.md        file này
  manifest.json     PWA
```

Thứ tự nạp script trong `index.html`: `data.js` → `config.js` → `api.js` → `lessons/b01..b55.js` → `app.js` → `builder.js` → `grading.js` → … → `apps-script/code-gs.js` → `classes.js` → `bank.js` → `picker.js` → `results.js` → `pdf.js`.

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
ID thư mục bài nộp và thư mục Danh Sach Lop (`1g84rE-mby3j6A7nBxp58GfQWkIoMkziX`) được **gắn sẵn vào mã** khi bấm “Chép mã Code.gs” (bước 1 màn hình Kết nối Google Drive có 2 ô nhập ID/link). Script Properties chỉ còn `ACTIVE` (map `{lop}_{mon}` → examSetId đang phát), script tự ghi.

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

### Phần làm thêm ngày 2026-12-24 (xong, đã chạy thật với Drive)
- **Danh sách lớp:** nhập Excel, chọn file từ Drive (thư mục Danh Sach Lop), bảng sửa như Excel (thêm/xoá/sửa dòng), lớp demo 7/1 có sẵn.
- **Gọi tên** 9 kiểu mini game, không lặp lại, lịch sử đã gọi + điểm miệng, nút xoá lịch sử.
- **Ngân hàng 62 câu/bài × 55 bài:** 25 trắc nghiệm 1 đáp án (5 khó), 10 nhiều đáp án (3 khó), 15 điền chỗ trống (5 khó), 12 tự luận (3 khó).
- **Chấm bài:** nhớ bộ đề đang chấm (không tải lại khi quay ra), nút Tải lại; dấu ✓ xanh/khoanh đỏ trên bài đã chấm; **Báo cáo điểm** (Excel + PDF, chọn chỗ lưu); lưu PDF từng bài / tất cả vào thư mục tổng “KHTN6 - Bài đã chấm”.
- **Phát bài:** chỉ khi mọi bài đã chấm xong; học sinh có mục **📚 Bài kiểm tra đã làm**, xem lại bài + điểm (chỉ xem), lưu PDF.
- **Kết nối Google Drive** (nút ở menu giáo viên): hướng dẫn 5 bước; bước 1 nhập ID 2 thư mục (tự gắn vào mã); bước 4 dán link Apps Script + mã GitHub → **🌐 Lưu cho cả lớp** ghi `config.js` lên GitHub → mọi máy dùng Drive thật. Link hiện tại đã lưu.
- **🗂️ Ngân hàng câu hỏi** (trang bài, chỉ giáo viên): lọc theo loại/mức, sửa/thêm/xoá câu, kiểm tra dữ liệu, **💾 Lưu lên GitHub** (loading + thông báo). Bản vừa lưu dùng ngay trên máy đó 15 phút (localStorage `bank_override_<id>`) trong lúc chờ GitHub Pages.
- Mã GitHub lưu ở localStorage `gh_token` (chỉ máy giáo viên). Các commit “(tu app)” trên GitHub là do app tạo → trước khi push từ máy luôn `git pull`.

## 5. Chưa làm (làm tiếp từ đây)

### Việc tiếp theo ngay
1. **Mã giáo viên bí mật** (giáo viên hẹn làm sau): hiện `TEACHER_CODE = "gv2024"` lộ trong `data.js` và nút "Vào nhanh — Giáo viên demo" ai cũng bấm được. Cần: đổi mã / bỏ khỏi client, ẩn nút vào nhanh giáo viên ở bản thật.
2. Không còn việc bắt buộc khác. Toàn luồng phát đề → nộp → chấm → phát bài đã được giáo viên chạy thật trên Drive.

### Nội dung cần giáo viên quyết định (chi tiết trong `BAO_CAO_RA_SOAT.md`)
- Bài 52: giáo án ghi "sao chổi là tiểu hành tinh" — sai kiến thức, app đang giữ theo giáo án; đề xuất sửa thành "sao chổi và tiểu hành tinh là hai loại thiên thể khác nhau".
- Bài 32: giáo án xếp mốc bánh mì lẫn giữa nấm túi và nấm tiếp hợp.
- Bài 44: giáo án ghi ma sát trượt "thúc đẩy" chuyển động (nghi nhầm).
- Bài 54: số liệu khoảng cách AU/chu kì các hành tinh lấy theo giá trị chuẩn, cần đối chiếu SGK. Bài 34: biểu đồ số loài thực vật mới có 2 cột.
- Nhiều chỗ "nội dung bổ sung ngoài giáo án" và đáp án bài tập dựa trên hình SGK cần đối chiếu.
- Toàn bộ câu hỏi ôn tập và ngân hàng đề do AI soạn. Giáo viên đã chọn **không duyệt toàn bộ**; gặp câu sai thì sửa bằng 🗂️ Ngân hàng câu hỏi trong app.

### Hạn chế đã biết / có thể làm thêm
- **Chưa có ảnh thật** (hình SGK: kính hiển vi, tế bào, nấm, thực vật, động vật, hình bài tập) — chỉ có sơ đồ chữ + emoji. Muốn thêm: cho mỗi slide trường `image` và thư mục ảnh; lưu ý bản quyền vì repo đang công khai.
- **Repo công khai:** thư mục `Data/` (giáo án gốc) và `BAO_CAO_RA_SOAT.md` đang nằm trên GitHub công khai. Nếu không muốn công khai giáo án: xoá khỏi repo + thêm vào `.gitignore` (lịch sử git vẫn còn nếu không viết lại lịch sử).
- Kiểm tra thử theo bài vẫn dùng localStorage để khoá "1 lần/mã" (chỉ trên máy đó) — là tính năng luyện tập, không phải bài chính thức.
- Bỏ bớt lựa chọn (3 hoặc 2) chỉ bỏ đáp án sai theo thứ tự cố định; câu nhiều đáp án có nhiều đáp án đúng hơn số lựa chọn thì giữ nguyên.
- Đáp án/bộ đề chỉ ở máy tạo đề (localStorage). Đổi máy/xoá dữ liệu trình duyệt = mất → luôn tải `key.json` dự phòng.
- Chrome không cho chọn thẳng thư mục Desktop/Home khi lưu cả thư mục PDF → chọn một thư mục con; huỷ chọn thì tải file zip.
- Đổi tài khoản Google: làm lại 5 bước Kết nối Google Drive (link Apps Script mới) rồi bấm Lưu cho cả lớp; dữ liệu cũ phải tự chép sang Drive mới.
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
