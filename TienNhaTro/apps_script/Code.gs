/**
 * Tiền Nhà Trọ – cầu nối giữa app và Google Sheet.
 *
 * Cài đặt (1 lần):
 *  1. Mở Google Sheet → Extensions → Apps Script.
 *  2. Xoá hết code mặc định, dán toàn bộ file này vào, bấm Save.
 *  3. Deploy → New deployment → loại "Web app"
 *       Execute as: Me
 *       Who has access: Anyone
 *     → Deploy → cấp quyền → copy "Web app URL" (…/exec).
 *  4. Trong app: nút ⚙ → dán URL đó.
 *
 * Lưu ý: ai có URL này đều ghi được vào sheet, đừng chia sẻ URL.
 */

var TZ = Session.getScriptTimeZone();
var PAID_COL = 'M'; // cột "Đã nhận" (ô tick) ở cả 4 tab
var NCOLS = 13; // đọc A..M

function doGet(e) {
  var p = e.parameter || {};
  if (p.action === 'pull') return json_(pull_(p.sheet));
  return json_({ ok: true, name: SpreadsheetApp.getActive().getName() });
}

function doPost(e) {
  var body = JSON.parse(e.postData.contents);
  if (body.action === 'push') return json_(push_(body));
  if (body.action === 'setupPaid') return json_(setupPaid_(body));
  return json_({ ok: false, error: 'unknown action' });
}

/** Đọc 1 tab: đơn giá ở C1, dữ liệu từ dòng 4. */
function pull_(sheetName) {
  var sh = SpreadsheetApp.getActive().getSheetByName(sheetName);
  if (!sh) return { ok: false, error: 'Không thấy tab ' + sheetName };
  var last = sh.getLastRow();
  var rows = [];
  if (last >= 4) {
    var values = sh.getRange(4, 1, last - 3, NCOLS).getValues();
    for (var i = 0; i < values.length; i++) {
      var v = values[i];
      if (v[0] === '' || v[2] === '') continue;
      rows.push({
        row: i + 4,
        cells: v.map(function (x) {
          return x instanceof Date ? Utilities.formatDate(x, TZ, 'yyyy-MM-dd') : x;
        }),
      });
    }
  }
  return { ok: true, price: sh.getRange('C1').getValue(), rows: rows };
}

/**
 * Ghi dữ liệu. Mỗi item: { id, row (null = thêm dòng mới), cells: { A: {date:'yyyy-MM-dd'}, B: 123, E: '=C{r}-D{r}' } }
 * Trả về số dòng đã ghi cho từng item.
 */
function push_(body) {
  var lock = LockService.getScriptLock();
  lock.waitLock(20000);
  try {
    var ss = SpreadsheetApp.getActive();
    var results = [];
    body.sheets.forEach(function (s) {
      var sh = ss.getSheetByName(s.sheet);
      if (!sh) throw new Error('Không thấy tab ' + s.sheet);
      var next = lastDataRow_(sh) + 1;
      s.items.forEach(function (it) {
        var r = it.row || next++;
        Object.keys(it.cells).forEach(function (col) {
          var v = it.cells[col];
          var cell = sh.getRange(col + r);
          if (typeof v === 'boolean') {
            cell.insertCheckboxes();
            cell.setValue(v);
          } else if (v && typeof v === 'object' && v.date) {
            var d = v.date.split('-');
            cell.setValue(new Date(+d[0], +d[1] - 1, +d[2]));
          } else if (typeof v === 'string' && v.charAt(0) === '=') {
            cell.setFormula(v.replace(/\{r\}/g, r));
          } else {
            cell.setValue(v);
          }
        });
        // Copy định dạng từ dòng phía trên cho dòng mới.
        if (!it.row && r > 4) {
          sh.getRange(r - 1, 1, 1, 9).copyTo(sh.getRange(r, 1, 1, 9), SpreadsheetApp.CopyPasteType.PASTE_FORMAT, false);
        }
        results.push({ id: it.id, row: r });
      });
    });
    return { ok: true, results: results };
  } finally {
    lock.releaseLock();
  }
}

/**
 * Tạo cột "Đã nhận" (1 lần): tiêu đề ở M3, ô tick cho mọi dòng có dữ liệu.
 * Dòng có ngày trước body.before (yyyy-MM-dd) → tick sẵn; ô đã có giá trị thì giữ nguyên.
 */
function setupPaid_(body) {
  var ss = SpreadsheetApp.getActive();
  var p = body.before.split('-');
  var before = new Date(+p[0], +p[1] - 1, +p[2]);
  var done = [];
  body.sheets.forEach(function (name) {
    var sh = ss.getSheetByName(name);
    if (!sh) return;
    var last = lastDataRow_(sh);
    sh.getRange(PAID_COL + '3').setValue('Đã nhận').setFontWeight('bold').setHorizontalAlignment('center');
    if (last < 4) return;
    var dates = sh.getRange(4, 1, last - 3, 1).getValues();
    var paid = sh.getRange(PAID_COL + '4:' + PAID_COL + last);
    var cur = paid.getValues();
    var out = dates.map(function (d, i) {
      if (cur[i][0] === true || cur[i][0] === false) return [cur[i][0]];
      if (d[0] === '') return [''];
      var dt = d[0] instanceof Date ? d[0] : null;
      return [dt ? dt < before : true];
    });
    paid.insertCheckboxes();
    paid.setValues(out);
    done.push(name);
  });
  return { ok: true, sheets: done };
}

/** Dòng cuối có dữ liệu ở cột A (bỏ qua các ô định dạng trống bên dưới). */
function lastDataRow_(sh) {
  var a = sh.getRange('A1:A' + Math.max(sh.getLastRow(), 1)).getValues();
  for (var i = a.length - 1; i >= 0; i--) if (a[i][0] !== '') return i + 1;
  return 3;
}

function json_(o) {
  return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON);
}
