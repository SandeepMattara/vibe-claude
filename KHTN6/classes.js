const SHEETJS_URL = 'https://cdn.sheetjs.com/xlsx-0.20.3/package/dist/xlsx.full.min.js';
const CLASS_COLS = [
  { key: 'name', label: 'Họ và tên', width: '34%' },
  { key: 'dob', label: 'Ngày sinh', width: '16%' },
  { key: 'gender', label: 'Giới tính', width: '12%' },
  { key: 'phone', label: 'SĐT (mã HS)', width: '20%' }
];
let editingClass = null;
let classSaveTimer = null;

function loadClasses() {
  if (localStorage.getItem('classes') === null) seedDemoClass();
  return JSON.parse(localStorage.getItem('classes') || '{}');
}

// Lớp 7/1 mẫu để test (tên học sinh giả), chỉ tạo khi trình duyệt chưa có danh sách lớp nào
function seedDemoClass() {
  const ho = ['Nguyễn', 'Trần', 'Lê', 'Phạm', 'Hoàng', 'Võ', 'Đặng', 'Bùi', 'Đỗ', 'Huỳnh'];
  const dem = ['Minh', 'Gia', 'Ngọc', 'Thanh', 'Quốc', 'Bảo', 'Khánh', 'Hoài', 'Đức', 'Phương'];
  const ten = [['An', 'Nam'], ['Bình', 'Nam'], ['Chi', 'Nữ'], ['Dũng', 'Nam'], ['Giang', 'Nữ'], ['Hà', 'Nữ'], ['Hải', 'Nam'], ['Hân', 'Nữ'],
    ['Huy', 'Nam'], ['Khang', 'Nam'], ['Lan', 'Nữ'], ['Linh', 'Nữ'], ['Long', 'Nam'], ['Mai', 'Nữ'], ['My', 'Nữ'], ['Nhi', 'Nữ'],
    ['Phát', 'Nam'], ['Phúc', 'Nam'], ['Quân', 'Nam'], ['Quỳnh', 'Nữ'], ['Sơn', 'Nam'], ['Tâm', 'Nữ'], ['Thảo', 'Nữ'], ['Thịnh', 'Nam'],
    ['Trang', 'Nữ'], ['Trí', 'Nam'], ['Tú', 'Nam'], ['Uyên', 'Nữ'], ['Vy', 'Nữ'], ['Yến', 'Nữ']];
  const students = ten.map(([t, g], k) => ({
    name: `${ho[k % ho.length]} ${dem[(k * 3) % dem.length]} ${t}`,
    dob: `${String(1 + (k * 7) % 28).padStart(2, '0')}/${String(1 + (k * 5) % 12).padStart(2, '0')}/2014`,
    gender: g, phone: '09' + String(10000000 + k * 1234567).slice(0, 8),
  }));
  const now = new Date().toISOString();
  localStorage.setItem('classes', JSON.stringify({ demo71: { uid: 'demo71', name: '7/1', code: '71', year: '2026-2027', school: 'Lớp mẫu để test',
    students, source: 'mẫu', createdAt: now, updatedAt: now } }));
}

function storeClass(c) {
  const all = loadClasses();
  c.updatedAt = new Date().toISOString();
  all[c.uid] = c;
  localStorage.setItem('classes', JSON.stringify(all));
}

function classCode(name) {
  return String(name || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd').replace(/[^a-z0-9]/g, '');
}

// ======== List ========
function renderClassList() {
  const el = document.getElementById('class-list');
  const list = Object.values(loadClasses()).sort((a, b) => (b.updatedAt || '').localeCompare(a.updatedAt || ''));
  el.innerHTML = list.length ? list.map(c => `<div class="official-card">
      <div class="info" onclick="openClass('${c.uid}')" style="cursor:pointer">
        <div class="t">Lớp ${escapeHtml(c.name)} <span class="bd-tag">mã ${escapeHtml(c.code)}</span></div>
        <div class="s">${c.year ? `Năm học ${escapeHtml(c.year)} · ` : ''}${c.students.length} học sinh
          · ${c.students.filter(s => /^\d{10}$/.test(s.phone || '')).length} có SĐT · sửa lúc ${new Date(c.updatedAt).toLocaleString('vi-VN')}</div>
      </div>
      <button class="btn-secondary" onclick="openPicker('${c.uid}')">🎲 Gọi tên</button>
      <button class="btn-secondary" onclick="openClass('${c.uid}')">Xem / Sửa</button>
      <button class="btn-secondary btn-danger" onclick="deleteClass('${c.uid}')">Xoá</button>
    </div>`).join('')
    : '<div class="muted-box">Chưa có lớp nào. Bấm "Nhập từ Excel" hoặc "Tạo lớp trống".</div>';
}

function newEmptyClass() {
  const c = { uid: 'c' + Date.now(), name: 'Lớp mới', code: '', year: '', school: '', students: [{ name: '', dob: '', gender: '', phone: '' }], createdAt: new Date().toISOString() };
  storeClass(c);
  openClass(c.uid);
}

function deleteClass(uid) {
  const c = loadClasses()[uid];
  showModal(`Xoá danh sách lớp ${c.name} (${c.students.length} học sinh)?`, () => {
    const all = loadClasses();
    delete all[uid];
    localStorage.setItem('classes', JSON.stringify(all));
    goTo('screen-classes');
  });
}

// ======== Import Excel ========
function loadSheetJS() {
  if (window.XLSX) return Promise.resolve();
  return new Promise((resolve, reject) => {
    const s = document.createElement('script');
    s.src = SHEETJS_URL;
    s.onload = resolve;
    s.onerror = () => reject(new Error('Không tải được thư viện đọc Excel. Kiểm tra kết nối mạng.'));
    document.head.appendChild(s);
  });
}

async function importClassExcel(file) {
  if (!file) return;
  document.getElementById('class-file').value = '';
  try {
    await loadSheetJS();
    importClassBuffer(await file.arrayBuffer(), file.name, 'excel');
  } catch (err) {
    showModal(err.message, null);
  }
}

function importClassBuffer(buf, fileName, source) {
  const wb = XLSX.read(buf, { type: 'array', cellDates: false });
  const rows = XLSX.utils.sheet_to_json(wb.Sheets[wb.SheetNames[0]], { header: 1, raw: false, defval: '' });
  const c = parseClassRows(rows, fileName);
  if (source) c.source = source + ': ' + fileName;
  const done = () => {
    storeClass(c);
    showModal(`Đã nhập lớp ${c.name}: ${c.students.length} học sinh.\n\nKiểm tra lại bảng và điền cột SĐT (dùng làm mã đăng nhập của học sinh).`, null);
    openClass(c.uid);
  };
  const old = Object.values(loadClasses()).find(o => o.name === c.name);
  if (!old) return done();
  // Lớp đã có: OK = ghi đè (giữ SĐT đã nhập theo tên), Huỷ = tạo bản mới
  showModal(`Lớp ${c.name} đã có trong app (${old.students.length} học sinh).\n\nBấm OK để GHI ĐÈ lớp cũ (giữ lại SĐT đã nhập), hoặc Huỷ để tạo BẢN MỚI.`, () => {
    const phones = Object.fromEntries(old.students.filter(s => s.phone).map(s => [s.name, s.phone]));
    c.students.forEach(s => { if (!s.phone && phones[s.name]) s.phone = phones[s.name]; });
    c.uid = old.uid; c.createdAt = old.createdAt;
    done();
  });
  const cancel = document.getElementById('modal-cancel'), ok = document.getElementById('modal-ok'), okFn = ok.onclick;
  const restore = () => { cancel.onclick = closeModal; };
  cancel.onclick = () => { restore(); closeModal(); c.name += ' (mới)'; c.uid = 'c' + Date.now(); done(); };
  ok.onclick = () => { restore(); okFn(); };
}

// ===== Chọn file danh sách lớp từ Google Drive (qua Apps Script) =====
async function openDriveClassPicker() {
  const box = document.getElementById('drive-class-list');
  box.classList.remove('hidden');
  box.innerHTML = '<div class="muted-box">Đang tải danh sách file trên Drive…</div>';
  try {
    const r = await api('listClassFiles');
    box.innerHTML = `<div class="drive-head">☁️ Thư mục “Danh Sach Lop” trên Drive${isDemoMode() ? ' <span class="bd-tag">demo</span>' : ''}
        <button class="btn-secondary" onclick="document.getElementById('drive-class-list').classList.add('hidden')">Đóng</button></div>` +
      (r.files.length ? r.files.map(f => `<div class="official-card">
        <div class="info"><div class="t">📄 ${escapeHtml(f.name)}</div><div class="s">sửa lúc ${new Date(f.modified).toLocaleString('vi-VN')}</div></div>
        <button class="btn-primary" onclick="importDriveClass('${f.id}', this)">Nhập lớp này</button></div>`).join('')
        : '<div class="muted-box">Thư mục chưa có file Excel nào.</div>');
  } catch (err) {
    box.innerHTML = `<div class="muted-box">${escapeHtml(apiErrorText(err))}</div>`;
  }
}

async function importDriveClass(id, btn) {
  btn.disabled = true; const t = btn.textContent; btn.textContent = 'Đang tải…';
  try {
    const [r] = await Promise.all([api('getClassFile', { fileId: id }), loadSheetJS()]);
    const bin = atob(r.base64), buf = new Uint8Array(bin.length);
    for (let k = 0; k < bin.length; k++) buf[k] = bin.charCodeAt(k);
    importClassBuffer(buf, r.name, 'drive');
  } catch (err) {
    showModal(apiErrorText(err), null);
  } finally { btn.disabled = false; btn.textContent = t; }
}

function parseClassRows(rows, fileName) {
  const norm = v => String(v ?? '').trim();
  const low = v => norm(v).toLowerCase();
  const headerIdx = rows.findIndex(r => r.some(v => /họ.*tên|^họ$/.test(low(v))));
  if (headerIdx < 0) throw new Error('Không tìm thấy hàng tiêu đề có cột "Họ tên" trong file.');
  const header = rows[headerIdx].map(low);
  const find = re => header.findIndex(h => re.test(h));
  const col = {
    full: find(/họ.*tên/),
    last: find(/^họ( và tên đệm| đệm| và đệm)?$/),
    first: find(/^tên$/),
    dob: find(/ngày.*sinh|năm sinh/),
    gender: find(/giới|phái|nam\/nữ/),
    phone: find(/sđt|điện thoại|phone|số đt/)
  };

  const title = rows.slice(0, headerIdx).flat().map(norm).filter(Boolean);
  const titleText = title.join(' ');
  const m = titleText.match(/lớp\s*:?\s*([0-9]+\s*[\/.\-]?\s*[0-9a-z]*)/i);
  const name = m ? m[1].replace(/\s+/g, '') : fileName.replace(/\.[^.]+$/, '');
  const y = titleText.match(/năm học\s*:?\s*(\d{4}\s*-\s*\d{4})/i);
  const school = title.find(t => /^(thcs|trường|th |thpt)/i.test(t)) || '';

  const students = [];
  for (const r of rows.slice(headerIdx + 1)) {
    let full = col.full >= 0 ? norm(r[col.full]) : '';
    if (col.first >= 0 && col.last >= 0 && col.first !== col.full) full = `${norm(r[col.last])} ${norm(r[col.first])}`.trim();
    if (!full || /^tổng|^cộng/i.test(full)) continue;
    students.push({
      name: full.replace(/\s+/g, ' '),
      dob: col.dob >= 0 ? norm(r[col.dob]) : '',
      gender: col.gender >= 0 ? norm(r[col.gender]) : '',
      phone: col.phone >= 0 ? norm(r[col.phone]).replace(/\D/g, '') : ''
    });
  }
  if (!students.length) throw new Error('File không có học sinh nào dưới hàng tiêu đề.');
  return {
    uid: 'c' + Date.now(), name, code: classCode(name), year: y ? y[1].replace(/\s/g, '') : '', school,
    students, source: fileName, createdAt: new Date().toISOString()
  };
}

// ======== Edit (Excel-like grid) ========
function openClass(uid) {
  editingClass = loadClasses()[uid];
  goTo('screen-class-edit');
  renderClassEditor();
}

function renderClassEditor() {
  const c = editingClass;
  document.getElementById('ce-title').textContent = `Lớp ${c.name}`;
  document.getElementById('ce-name').value = c.name;
  document.getElementById('ce-code').value = c.code;
  document.getElementById('ce-year').value = c.year || '';
  renderClassGrid();
}

function renderClassGrid() {
  const c = editingClass;
  const phones = {};
  c.students.forEach(s => { if (s.phone) phones[s.phone] = (phones[s.phone] || 0) + 1; });
  document.getElementById('ce-grid').innerHTML = `
    <table class="xl-grid">
      <colgroup><col style="width:56px">${CLASS_COLS.map(k => `<col style="width:${k.width}">`).join('')}<col style="width:56px"></colgroup>
      <thead><tr><th>STT</th>${CLASS_COLS.map(k => `<th>${k.label}</th>`).join('')}<th></th></tr></thead>
      <tbody>${c.students.map((s, i) => `<tr>
        <td class="xl-num">${i + 1}</td>
        ${CLASS_COLS.map((k, j) => {
          const bad = k.key === 'phone' && s.phone && (!/^\d{10}$/.test(s.phone) || phones[s.phone] > 1);
          return `<td class="${bad ? 'xl-bad' : ''}"><input data-r="${i}" data-c="${j}" value="${escapeHtml(s[k.key])}"
            oninput="editClassCell(${i}, '${k.key}', this)" onkeydown="gridKey(event, ${i}, ${j})"
            ${k.key === 'phone' ? 'inputmode="numeric"' : ''} title="${bad ? (phones[s.phone] > 1 ? 'SĐT bị trùng' : 'SĐT phải đủ 10 số') : ''}"></td>`;
        }).join('')}
        <td class="xl-del"><button onclick="deleteClassRow(${i})" title="Xoá dòng">✕</button></td>
      </tr>`).join('')}</tbody>
    </table>`;
  updateClassStats();
}

function updateClassStats() {
  const c = editingClass;
  const withPhone = c.students.filter(s => /^\d{10}$/.test(s.phone || '')).length;
  document.getElementById('ce-stats').textContent =
    `${c.students.length} học sinh · ${withPhone} có SĐT hợp lệ · ${c.students.filter(s => /nữ/i.test(s.gender)).length} nữ`;
}

function editClassCell(i, key, input) {
  let v = input.value;
  if (key === 'phone') { v = v.replace(/\D/g, '').slice(0, 11); if (v !== input.value) input.value = v; }
  editingClass.students[i][key] = v;
  if (key === 'phone') {
    const phones = editingClass.students.map(s => s.phone);
    input.parentElement.classList.toggle('xl-bad', !!v && (!/^\d{10}$/.test(v) || phones.filter(p => p === v).length > 1));
  }
  scheduleClassSave();
}

function editClassMeta() {
  const c = editingClass;
  c.name = document.getElementById('ce-name').value.trim() || 'Lớp mới';
  const codeInput = document.getElementById('ce-code');
  c.code = classCode(codeInput.value);
  if (codeInput.value !== c.code) codeInput.value = c.code;
  c.year = document.getElementById('ce-year').value.trim();
  document.getElementById('ce-title').textContent = `Lớp ${c.name}`;
  scheduleClassSave();
}

function scheduleClassSave() {
  const st = document.getElementById('ce-saved');
  st.textContent = 'Đang lưu...';
  clearTimeout(classSaveTimer);
  classSaveTimer = setTimeout(() => {
    storeClass(editingClass);
    updateClassStats();
    st.textContent = '✓ Đã lưu';
  }, 400);
}

function addClassRow(atIndex) {
  const i = atIndex ?? editingClass.students.length;
  editingClass.students.splice(i, 0, { name: '', dob: '', gender: '', phone: '' });
  renderClassGrid();
  scheduleClassSave();
  focusCell(i, 0);
}

function deleteClassRow(i) {
  const s = editingClass.students[i];
  const doDelete = () => {
    editingClass.students.splice(i, 1);
    renderClassGrid();
    scheduleClassSave();
  };
  if (s.name || s.phone) showModal(`Xoá học sinh "${s.name || s.phone}" khỏi danh sách?`, doDelete);
  else doDelete();
}

function focusCell(r, c) {
  const el = document.querySelector(`#ce-grid input[data-r="${r}"][data-c="${c}"]`);
  if (el) { el.focus(); el.select(); }
}

function gridKey(e, r, c) {
  const n = editingClass.students.length;
  if (e.key === 'Enter' || e.key === 'ArrowDown') {
    e.preventDefault();
    if (r === n - 1 && e.key === 'Enter') addClassRow();
    else focusCell(Math.min(n - 1, r + 1), c);
  } else if (e.key === 'ArrowUp') {
    e.preventDefault(); focusCell(Math.max(0, r - 1), c);
  } else if (e.key === 'ArrowRight' && e.target.selectionStart === e.target.value.length) {
    focusCell(r, Math.min(CLASS_COLS.length - 1, c + 1));
  } else if (e.key === 'ArrowLeft' && e.target.selectionStart === 0) {
    focusCell(r, Math.max(0, c - 1));
  }
}

async function exportClassExcel() {
  const c = editingClass;
  try {
    await loadSheetJS();
    const aoa = [
      [c.school || ''], [`DANH SÁCH HỌC SINH LỚP ${c.name}`], [c.year ? `Năm học: ${c.year}` : ''], [],
      ['STT', ...CLASS_COLS.map(k => k.label)],
      ...c.students.map((s, i) => [i + 1, s.name, s.dob, s.gender, s.phone])
    ];
    const ws = XLSX.utils.aoa_to_sheet(aoa);
    ws['!cols'] = [{ wch: 6 }, { wch: 30 }, { wch: 14 }, { wch: 10 }, { wch: 14 }];
    const wb = XLSX.utils.book_new();
    XLSX.utils.book_append_sheet(wb, ws, 'Danh sách');
    XLSX.writeFile(wb, `Danh_sach_lop_${c.code || 'moi'}.xlsx`);
  } catch (err) {
    showModal(err.message, null);
  }
}

// ===== Hướng dẫn kết nối Drive =====
function renderDriveGuide() {
  const url = localStorage.getItem('api_url') || '';
  document.getElementById('guide-url').value = url || CONFIG_API_URL;
  document.getElementById('guide-token').value = localStorage.getItem('gh_token') || '';
  const sh = document.getElementById('guide-shared');
  sh.innerHTML = CONFIG_API_URL ? '🟢 Cả lớp đang dùng link: <code>' + CONFIG_API_URL.slice(0, 60) + '…</code>' : '⚪ Chưa có link chung: máy học sinh đang ở chế độ demo.';
  sh.className = 'guide-status ' + (CONFIG_API_URL ? 'ok' : '');
  const m = APPS_SCRIPT_CODE.match(/DEFAULT_BAINOP_FOLDER_ID = '([\w-]+)'[\s\S]*DEFAULT_CLASS_FOLDER_ID = '([\w-]+)'/);
  document.getElementById('guide-bainop').value = localStorage.getItem('folder_bainop') || m[1];
  document.getElementById('guide-classdir').value = localStorage.getItem('folder_class') || m[2];
  document.getElementById('guide-status').innerHTML = isDemoMode()
    ? '⚪ Đang ở <b>chế độ demo</b>: chưa kết nối Google Drive.'
    : '🟢 Đã kết nối Apps Script' + (url ? '' : ' (gắn cố định trong api.js)') + '.';
  document.getElementById('guide-status').className = 'guide-status ' + (isDemoMode() ? '' : 'ok');
}

async function copyAppsScript(btn) {
  try {
    const id = el => { const v = document.getElementById(el).value.trim(); const f = v.match(/folders\/([\w-]+)/) || v.match(/[?&]id=([\w-]+)/); return f ? f[1] : v; };
    const bainop = id('guide-bainop'), classdir = id('guide-classdir');
    if (!/^[\w-]{20,}$/.test(bainop) || !/^[\w-]{20,}$/.test(classdir)) { showModal('ID thư mục chưa đúng. Mở thư mục trên Drive, chép đoạn sau /folders/ trên thanh địa chỉ.', null); return; }
    localStorage.setItem('folder_bainop', bainop); localStorage.setItem('folder_class', classdir);
    const code = APPS_SCRIPT_CODE
      .replace(/(DEFAULT_BAINOP_FOLDER_ID = ')[\w-]+'/, `$1${bainop}'`)
      .replace(/(DEFAULT_CLASS_FOLDER_ID = ')[\w-]+'/, `$1${classdir}'`)
      .replace(/PROPS\.getProperty\('(BAINOP|CLASS)_FOLDER_ID'\) \|\| /g, '');
    try { await navigator.clipboard.writeText(code); }
    catch (e) { // file:// có thể chặn clipboard API: dùng cách chép cũ
      const t = document.createElement('textarea'); t.value = code; document.body.appendChild(t); t.select();
      const ok = document.execCommand('copy'); t.remove(); if (!ok) throw e;
    }
    btn.textContent = '✓ Đã chép mã — sang bước 2';
  } catch (e) {
    showModal('Trình duyệt không cho chép tự động. Mở file KHTN6/apps-script/Code.gs, chọn tất cả rồi chép.', null);
  }
}

const GH_REPO = 'hungdaica02/vibe-claude', GH_PATH = 'KHTN6/config.js';

async function publishApiUrl(btn) {
  const url = document.getElementById('guide-url').value.trim();
  const token = document.getElementById('guide-token').value.trim();
  if (!/^https:\/\/script\.google\.com\/macros\/s\/[\w-]+\/exec$/.test(url)) { showModal('Dán URL Apps Script vào ô ở bước 4 trước (dạng https://script.google.com/macros/s/…/exec).', null); return; }
  if (!token) { showModal('Chưa có mã truy cập GitHub. Làm theo 5 bước ở trên để tạo mã.', null); return; }
  btn.disabled = true; btn.textContent = '⏳ Đang lưu…';
  try {
    try { const r = await (await fetch(url)).json(); if (!r.ok) throw 0; }
    catch (e) { throw new Error('Không gọi được URL Apps Script. Kiểm tra bước 3: “Người có quyền truy cập” phải là “Bất kỳ ai”.'); }
    const api = 'https://api.github.com/repos/' + GH_REPO + '/contents/' + GH_PATH;
    const headers = { Authorization: 'Bearer ' + token, Accept: 'application/vnd.github+json' };
    const cur = await fetch(api + '?ref=main', { headers });
    if (cur.status === 401) throw new Error('Mã GitHub sai hoặc đã hết hạn.');
    if (cur.status === 404) { // chưa có file config.js, hoặc mã không vào được repo
      const repo = await fetch('https://api.github.com/repos/' + GH_REPO, { headers });
      if (!repo.ok) throw new Error('Mã GitHub không có quyền vào repo vibe-claude (bước 3 chọn repo vibe-claude).');
    }
    const sha = cur.ok ? (await cur.json()).sha : undefined;
    const text = "// Link Apps Script dùng chung cho mọi máy (giáo viên + học sinh).\n// Sửa bằng nút \"Lưu cho cả lớp\" trong app (Kết nối Google Drive), hoặc sửa tay trên GitHub.\nconst CONFIG_API_URL = '" + url + "';\n";
    const put = await fetch(api, { method: 'PUT', headers, body: JSON.stringify({
      message: 'KHTN6: cap nhat link Apps Script (tu app)', branch: 'main', sha,
      content: btoa(unescape(encodeURIComponent(text))) }) });
    if (put.status === 403) throw new Error('Mã GitHub chưa có quyền ghi: ở bước 4 chọn Contents → Read and write.');
    if (!put.ok) throw new Error('GitHub báo lỗi ' + put.status + '.');
    localStorage.setItem('gh_token', token);
    localStorage.setItem('api_url', url);
    showModal('Đã lưu link cho cả lớp! Máy này dùng Drive ngay; khoảng 1–2 phút nữa, học sinh tải lại trang là nộp bài được lên Drive.', null);
    document.getElementById('modal-ok').onclick = () => location.reload();
  } catch (e) {
    showModal(e.message || 'Lỗi mạng, thử lại.', null);
  } finally {
    btn.disabled = false; btn.textContent = '🌐 Lưu cho cả lớp';
  }
}

function forgetToken() {
  localStorage.removeItem('gh_token');
  document.getElementById('guide-token').value = '';
  showModal('Đã xoá mã GitHub khỏi máy này.', null);
}

