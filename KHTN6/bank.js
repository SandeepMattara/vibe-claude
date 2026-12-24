// ===== Ngân hàng câu hỏi: giáo viên xem, sửa, thêm, xoá câu; lưu thẳng vào lessons/bNN.js trên GitHub =====
const BANK_TYPES = { single: 'Trắc nghiệm 1 đáp án', multi: 'Trắc nghiệm nhiều đáp án', fill: 'Điền chỗ trống', essay: 'Tự luận' };
const BANK_LEVELS = { 1: 'Dễ', 2: 'Vừa', 3: 'Khó' };
const BANK_OVERRIDE_MIN = 15; // GitHub Pages cần 1–2 phút để cập nhật: trong lúc đó dùng bản vừa lưu trên máy

let bankDraft = null;   // bản sao bank đang sửa
let bankEditIdx = -1;   // -1 = thêm mới

// Dùng bản vừa lưu (chưa kịp lên GitHub Pages)
LESSONS.forEach(l => {
  try {
    const o = JSON.parse(localStorage.getItem('bank_override_' + l.id) || 'null');
    if (o && Date.now() - o.at < BANK_OVERRIDE_MIN * 60000) l.bank = o.bank;
    else localStorage.removeItem('bank_override_' + l.id);
  } catch (e) {}
});

function bankEsc(s) { return String(s ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;'); }

function openBank() {
  bankDraft = JSON.parse(JSON.stringify(LESSON.bank || []));
  goTo('screen-bank');
  renderBank();
}

function bankDirty() { return JSON.stringify(bankDraft) !== JSON.stringify(LESSON.bank || []); }

function bankBack() {
  if (bankDirty()) showModal('Có thay đổi chưa lưu lên GitHub. Bỏ thay đổi và thoát?', () => goTo('screen-home'));
  else goTo('screen-home');
}

function renderBank() {
  document.getElementById('bank-title').textContent = `Ngân hàng câu hỏi — Bài ${LESSON.num}`;
  const ft = document.getElementById('bank-f-type').value, fl = document.getElementById('bank-f-level').value;
  const counts = Object.keys(BANK_TYPES).map(t => {
    const qs = bankDraft.filter(q => q.type === t);
    return `${BANK_TYPES[t]}: <b>${qs.length}</b> (${qs.filter(q => q.level === 3).length} khó)`;
  }).join(' · ');
  const dirty = bankDirty();
  document.getElementById('bank-summary').innerHTML = `Tổng <b>${bankDraft.length}</b> câu — ${counts}` +
    (dirty ? ' <span class="bank-dirty">● Chưa lưu</span>' : '');
  const letters = 'ABCDEFGH';
  const html = bankDraft.map((q, i) => ({ q, i })).filter(({ q }) => (!ft || q.type === ft) && (!fl || String(q.level) === fl)).map(({ q, i }) => {
    let ans = '';
    if (q.type === 'single' || q.type === 'multi') {
      const ok = [].concat(q.answer);
      ans = `<ol class="bank-opts">${q.options.map((o, oi) => `<li class="${ok.includes(oi) ? 'ok' : ''}">${letters[oi]}. ${o}${ok.includes(oi) ? ' ✓' : ''}</li>`).join('')}</ol>`;
    } else if (q.type === 'fill') ans = `<div class="bank-key">Đáp án chấp nhận: ${q.answer.map(bankEsc).join(' | ')}</div>`;
    else ans = `<div class="bank-key">Đáp án mẫu: ${bankEsc(q.answer)}</div>${q.rubric ? `<div class="bank-key">Thang điểm: ${bankEsc(q.rubric)}</div>` : ''}`;
    return `<div class="bank-q">
      <div class="bank-q-head"><span class="bank-id">${q.id}</span>
        <span class="bank-tag">${BANK_TYPES[q.type]}</span><span class="bank-tag lv${q.level}">${BANK_LEVELS[q.level]}</span>
        <span class="bank-tag">${q.points} điểm</span>
        <span class="bank-act"><button class="btn-secondary" onclick="editBankQ(${i})">✏️ Sửa</button>
        <button class="btn-secondary btn-danger" onclick="deleteBankQ(${i})">🗑️</button></span></div>
      <div class="bank-text">${q.text}</div>${ans}</div>`;
  }).join('');
  document.getElementById('bank-list').innerHTML = html || '<p class="guide-note">Không có câu nào.</p>';
}

function deleteBankQ(i) {
  showModal(`Xoá câu ${bankDraft[i].id}?`, () => { bankDraft.splice(i, 1); renderBank(); });
}

function nextBankId() {
  const max = Math.max(0, ...bankDraft.concat(LESSON.bank || []).map(q => +(q.id.split('-q')[1] || 0)));
  return `${LESSON.id}-q${String(max + 1).padStart(3, '0')}`;
}

function editBankQ(i) {
  bankEditIdx = i;
  const q = i >= 0 ? bankDraft[i] : { type: document.getElementById('bank-f-type').value || 'single', level: 1, points: 1, text: '', options: ['', '', '', ''], answer: 0 };
  document.getElementById('be-title').textContent = i >= 0 ? `Sửa câu ${q.id}` : 'Thêm câu mới';
  document.getElementById('be-type').value = q.type;
  document.getElementById('be-level').value = q.level;
  document.getElementById('be-points').value = q.points;
  document.getElementById('be-text').value = q.text;
  document.getElementById('be-type').disabled = i >= 0; // đổi loại câu = xoá rồi thêm mới
  renderBankAnswer(q);
  goTo('screen-bank-edit');
}

function bankTypeChanged() {
  const t = document.getElementById('be-type').value;
  renderBankAnswer({ type: t, options: ['', '', '', ''], answer: t === 'multi' ? [] : t === 'fill' ? [] : t === 'essay' ? '' : 0 });
}

function renderBankAnswer(q) {
  const el = document.getElementById('be-answer');
  if (q.type === 'single' || q.type === 'multi') {
    const ok = [].concat(q.answer), inp = q.type === 'single' ? 'radio' : 'checkbox';
    el.innerHTML = `<p class="guide-note">Đánh dấu ${q.type === 'single' ? 'đáp án đúng' : 'TẤT CẢ đáp án đúng'}.</p>
      <div id="be-opts">${q.options.map((o, oi) => bankOptRow(inp, o, ok.includes(oi))).join('')}</div>
      <button class="btn-secondary" onclick="addBankOpt()">➕ Thêm lựa chọn</button>`;
  } else if (q.type === 'fill') {
    el.innerHTML = `<p class="guide-note">Câu hỏi dùng <b>___</b> cho chỗ trống. Mỗi dòng là một đáp án được chấp nhận (không phân biệt hoa thường).</p>
      <textarea id="be-fill" rows="3">${bankEsc((q.answer || []).join('\n'))}</textarea>`;
  } else {
    el.innerHTML = `<label class="be-lbl">Đáp án mẫu</label><textarea id="be-essay" rows="4">${bankEsc(q.answer)}</textarea>
      <label class="be-lbl">Thang điểm (tuỳ chọn)</label><textarea id="be-rubric" rows="2">${bankEsc(q.rubric || '')}</textarea>`;
  }
}

function bankOptRow(inp, val, checked) {
  return `<div class="be-opt"><input type="${inp}" name="be-ok" ${checked ? 'checked' : ''}>
    <input class="be-opt-text" value="${bankEsc(val)}" placeholder="Nội dung lựa chọn">
    <button class="btn-secondary btn-danger" onclick="this.parentNode.remove()">✕</button></div>`;
}

function addBankOpt() {
  const box = document.getElementById('be-opts');
  if (box.children.length >= 8) return;
  box.insertAdjacentHTML('beforeend', bankOptRow(document.getElementById('be-type').value === 'single' ? 'radio' : 'checkbox', '', false));
}

function saveBankQ() {
  const type = document.getElementById('be-type').value;
  const q = {
    id: bankEditIdx >= 0 ? bankDraft[bankEditIdx].id : nextBankId(), type,
    level: +document.getElementById('be-level').value, points: +document.getElementById('be-points').value,
    text: document.getElementById('be-text').value.trim()
  };
  const err = m => { showModal(m, null); return; };
  if (!q.text) return err('Chưa nhập nội dung câu hỏi.');
  if (!(q.points > 0)) return err('Điểm phải lớn hơn 0.');
  if (type === 'single' || type === 'multi') {
    const rows = [...document.querySelectorAll('#be-opts .be-opt')];
    q.options = rows.map(r => r.querySelector('.be-opt-text').value.trim());
    const ok = rows.map((r, i) => r.querySelector('[name=be-ok]').checked ? i : -1).filter(i => i >= 0);
    if (q.options.length < 2) return err('Cần ít nhất 2 lựa chọn.');
    if (q.options.some(o => !o)) return err('Có lựa chọn đang để trống.');
    if (!ok.length) return err('Chưa đánh dấu đáp án đúng.');
    if (type === 'multi' && ok.length < 2) return err('Câu nhiều đáp án cần ít nhất 2 đáp án đúng.');
    q.answer = type === 'single' ? ok[0] : ok;
  } else if (type === 'fill') {
    if (!q.text.includes('___')) return err('Câu điền chỗ trống cần có ___ trong nội dung.');
    q.answer = [...new Set(document.getElementById('be-fill').value.split('\n').map(s => s.trim().toLowerCase()).filter(Boolean))];
    if (!q.answer.length) return err('Chưa nhập đáp án.');
  } else {
    q.answer = document.getElementById('be-essay').value.trim();
    const rb = document.getElementById('be-rubric').value.trim();
    if (!q.answer) return err('Chưa nhập đáp án mẫu.');
    if (rb) q.rubric = rb;
  }
  if (bankEditIdx >= 0) bankDraft[bankEditIdx] = q;
  else {
    const order = Object.keys(BANK_TYPES), at = bankDraft.findIndex(x => order.indexOf(x.type) > order.indexOf(type));
    bankDraft.splice(at < 0 ? bankDraft.length : at, 0, q);
  }
  goTo('screen-bank');
  renderBank();
}

async function saveBankToGitHub(btn) {
  const token = localStorage.getItem('gh_token');
  if (!token) { showModal('Chưa có mã GitHub trên máy này. Vào ☁️ Kết nối Google Drive → bước 4, dán mã rồi bấm Lưu cho cả lớp một lần.', null); return; }
  if (!bankDirty()) { showToast('ℹ️ Chưa có thay đổi nào để lưu. Sửa, thêm hoặc xoá câu trước.'); return; }
  btn.disabled = true; btn.textContent = '⏳ Đang lưu…';
  document.getElementById('loading-msg').textContent = 'Đang lưu lên GitHub…';
  document.getElementById('loading').classList.remove('hidden');
  try {
    const api = `https://api.github.com/repos/${GH_REPO}/contents/KHTN6/lessons/${LESSON.id}.js`;
    const headers = { Authorization: 'Bearer ' + token, Accept: 'application/vnd.github+json' };
    const cur = await fetch(api + '?ref=main', { headers, cache: 'no-store' });
    if (cur.status === 401) throw new Error('Mã GitHub sai hoặc đã hết hạn. Tạo mã mới ở ☁️ Kết nối Google Drive → bước 4.');
    if (!cur.ok) throw new Error('Không đọc được file bài trên GitHub (lỗi ' + cur.status + ').');
    const file = await cur.json();
    const text = decodeURIComponent(escape(atob(file.content.replace(/\n/g, ''))));
    const lesson = JSON.parse(text.slice(text.indexOf('(') + 1, text.lastIndexOf(')')));
    lesson.bank = bankDraft;
    const out = 'registerLesson(' + JSON.stringify(lesson, null, 1) + ');' + text.slice(text.lastIndexOf(';') + 1);
    const put = await fetch(api, { method: 'PUT', headers, body: JSON.stringify({
      message: `KHTN6: sua ngan hang cau hoi ${LESSON.id} (tu app)`, branch: 'main', sha: file.sha,
      content: btoa(unescape(encodeURIComponent(out))) }) });
    if (put.status === 403) throw new Error('Mã GitHub chưa có quyền ghi (Contents → Read and write).');
    if (put.status === 409) throw new Error('File vừa bị thay đổi ở nơi khác. Thử lưu lại.');
    if (!put.ok) throw new Error('GitHub báo lỗi ' + put.status + '.');
    LESSON.bank = JSON.parse(JSON.stringify(bankDraft));
    localStorage.setItem('bank_override_' + LESSON.id, JSON.stringify({ at: Date.now(), bank: LESSON.bank }));
    renderBank();
    showToast('✅ Đã lưu thành công! Máy khác tải lại trang sau 1–2 phút sẽ thấy câu mới.');
  } catch (e) {
    showModal(e.message || 'Lỗi mạng, thử lại.', null);
  } finally {
    document.getElementById('loading').classList.add('hidden');
    btn.textContent = '💾 Lưu lên GitHub';
    btn.disabled = false;
  }
}

function showToast(msg) {
  const t = document.getElementById('toast');
  t.textContent = msg; t.classList.remove('hidden');
  clearTimeout(showToast.timer);
  showToast.timer = setTimeout(() => t.classList.add('hidden'), 4000);
}
