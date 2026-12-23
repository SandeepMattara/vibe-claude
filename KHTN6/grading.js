let gradingState = null;
let gradingCurrent = null;

async function initGrading() {
  const sel = document.getElementById('gr-set');
  sel.innerHTML = '<option value="">Đang tải...</option>';
  document.getElementById('grading-result').innerHTML = '';
  try {
    const { sets } = await api('listSets');
    sets.sort((a, b) => b.examSetId.localeCompare(a.examSetId));
    sel.innerHTML = '<option value="">— Chọn bộ đề —</option>' + sets.map(s =>
      `<option value="${s.examSetId}">${s.title} · lớp ${s.cls.toUpperCase()} · ${s.count} bài nộp</option>`).join('');
  } catch (err) {
    sel.innerHTML = '<option value="">Không tải được danh sách</option>';
    document.getElementById('grading-result').innerHTML = `<div class="builder-error">${apiErrorText(err)}</div>`;
  }
}

function normalizeText(v) {
  return String(v || '').trim().toLowerCase().replace(/\s+/g, ' ');
}

async function resolveQuestions(setId) {
  const full = localStorage.getItem('fullset_' + setId);
  if (full) return JSON.parse(full);
  const key = localStorage.getItem('key_' + setId);
  if (!key) throw new Error('no_key');
  const pkg = (await api('getPackage', { examSetId: setId })).package;
  const keys = JSON.parse(key).keys;
  pkg.exams.forEach(e => e.questions.forEach(q => { q.answer = keys[q.id]; }));
  return pkg;
}

async function loadSubmissions() {
  const setId = document.getElementById('gr-set').value;
  if (!setId) return;
  await openGradingSet(setId, 'drive', async () => (await api('listSubmissions', { examSetId: setId })).files);
}

async function loadLocalSubmissions(fileList) {
  const files = [];
  for (const f of fileList) {
    try { files.push({ fileName: f.name, data: JSON.parse(await f.text()) }); } catch (e) {}
  }
  if (!files.length) return;
  const setId = files[0].data.examSetId;
  await openGradingSet(setId, 'local', async () => files.filter(f => f.data.examSetId === setId));
}

async function importKey(file) {
  if (!file) return;
  try {
    const k = JSON.parse(await file.text());
    if (!k.examSetId || !k.keys) throw new Error();
    localStorage.setItem('key_' + k.examSetId, JSON.stringify(k));
    showModal(`Đã nhập đáp án cho bộ đề ${k.examSetId}.`, null);
    if (gradingState?.setId === k.examSetId || document.getElementById('gr-set').value === k.examSetId) loadSubmissions();
  } catch (e) {
    showModal('File không phải key.json hợp lệ.', null);
  }
}

async function openGradingSet(setId, source, fetchFiles) {
  const out = document.getElementById('grading-result');
  out.innerHTML = '<div class="muted-box">Đang tải bài làm...</div>';
  let set, files;
  try {
    set = await resolveQuestions(setId);
    files = await fetchFiles();
  } catch (err) {
    out.innerHTML = `<div class="builder-error">${err.message === 'no_key'
      ? `Máy này không có đáp án của bộ đề ${setId}.\nHãy nhập file key.json (tải về lúc tạo đề) ở ô bên trên.`
      : apiErrorText(err)}</div>`;
    return;
  }

  const accepted = {};
  const rejected = [];
  for (const f of files) {
    if (!FILE_RE.test(f.fileName) || !f.data.student) { rejected.push({ f, why: 'Sai định dạng tên file' }); continue; }
    const code = f.fileName;
    const t = f.data.receivedAt || f.data.submittedAt || '';
    if (accepted[code]) {
      const keepNew = t < (accepted[code].data.receivedAt || accepted[code].data.submittedAt || '');
      rejected.push({ f: keepNew ? accepted[code] : f, why: 'Nộp nhiều lần (giữ bài sớm nhất)' });
      if (!keepNew) continue;
    }
    accepted[code] = f;
  }

  gradingState = {
    setId, source, set,
    items: Object.values(accepted).map(f => ({ ...f, grading: computeGrading(set, f.data, f.data.grading) })),
    rejected
  };
  renderGradingTable();
}

function examOf(set, examId) {
  return set.exams.find(e => e.examId === examId);
}

function scoreQuestion(q, ans) {
  if (q.type === 'essay') return null;
  if (ans === undefined) return 0;
  if (q.type === 'single') return ans === q.answer ? q.points : 0;
  if (q.type === 'multi') {
    const a = Array.isArray(ans) ? [...ans].sort((x, y) => x - y).join(',') : '';
    return a === [...q.answer].sort((x, y) => x - y).join(',') ? q.points : 0;
  }
  if (q.type === 'fill') return q.answer.map(normalizeText).includes(normalizeText(ans)) ? q.points : 0;
  return 0;
}

function computeGrading(set, data, prev) {
  const exam = examOf(set, data.examId);
  if (!exam) return null;
  const perQuestion = {};
  let earned = 0, max = 0, pendingEssay = 0;
  for (const q of exam.questions) {
    max += q.points;
    let s = scoreQuestion(q, data.answers[q.id]);
    if (q.type === 'essay') {
      const old = prev?.perQuestion?.[q.id];
      s = (old === undefined || old === null) ? null : old;
      if (s === null) pendingEssay++;
    }
    perQuestion[q.id] = s;
    earned += s || 0;
  }
  return {
    total: max ? Math.round(earned / max * 100) / 10 : 0,
    earned, maxPoints: max, perQuestion,
    note: prev?.note || '',
    pendingEssay,
    gradedAt: prev?.gradedAt || null,
    by: prev?.by || 'auto'
  };
}

function renderGradingTable() {
  const g = gradingState;
  const out = document.getElementById('grading-result');
  const items = [...g.items].sort((a, b) => a.data.student.name.localeCompare(b.data.student.name, 'vi'));
  const done = items.filter(i => i.data.grading && !i.grading.pendingEssay).length;
  const avg = items.length ? (items.reduce((s, i) => s + (i.grading?.total || 0), 0) / items.length).toFixed(2) : '-';

  out.innerHTML = `
    <div class="builder-stats">
      <b>${g.set.title || g.setId}</b> · nguồn: ${g.source === 'local' ? 'file trên máy' : isDemoMode() ? 'demo (lưu trong trình duyệt)' : 'Google Drive'}<br>
      ${items.length} bài hợp lệ · ${done} bài đã lưu điểm · điểm trung bình (tạm tính) ${avg}
      ${g.rejected.length ? `<br><span style="color:#fca5a5">Loại ${g.rejected.length} bài: ${g.rejected.map(r => `${r.f.fileName} (${r.why})`).join('; ')}</span>` : ''}
    </div>
    <div class="builder-actions">
      <button class="btn-primary" onclick="saveAllGrading()">💾 Lưu điểm tất cả</button>
      <button class="btn-secondary" onclick="printGraded(gradingState.items)">🖨️ In tất cả bài đã chấm</button>
    </div>
    ${items.length ? `<table class="gr-table">
      <tr><th>Học sinh</th><th>SĐT</th><th>Đề</th><th>Mất focus</th><th>Nộp lúc</th><th>Điểm /10</th><th>Trạng thái</th></tr>
      ${items.map(i => {
        const st = !i.grading ? '<span class="gr-badge gr-warn">Không khớp đề</span>'
          : i.grading.pendingEssay ? `<span class="gr-badge gr-wait">Chờ chấm ${i.grading.pendingEssay} câu tự luận</span>`
          : i.data.grading ? '<span class="gr-badge gr-ok">Đã lưu</span>'
          : '<span class="gr-badge gr-wait">Chưa lưu</span>';
        const focus = i.data.focusLosses ? `<span class="gr-badge gr-warn">${i.data.focusLosses}${i.data.locked ? ' · khoá' : ''}</span>` : '0';
        return `<tr class="clickable" onclick="openGradeDetail('${i.fileName}')">
          <td><b>${escapeHtml(i.data.student.name)}</b></td><td>${i.data.student.phone}</td><td>${(i.data.examId || '').toUpperCase()}</td>
          <td>${focus}</td><td>${fmtTime(i.data.receivedAt || i.data.submittedAt)}</td>
          <td><b>${i.grading ? i.grading.total : '-'}</b></td><td>${st}</td></tr>`;
      }).join('')}
    </table>` : '<div class="muted-box">Chưa có bài nộp nào.</div>'}`;
}

function escapeHtml(s) {
  return String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

function fmtTime(t) {
  return t ? new Date(t).toLocaleString('vi-VN') : '-';
}

function formatStudentAnswer(q, a) {
  if (a === undefined || a === '' || (Array.isArray(a) && !a.length)) return '<i style="color:var(--text2)">(bỏ trống)</i>';
  if (q.type === 'single') return LETTERS[a];
  if (q.type === 'multi') return a.map(i => LETTERS[i]).join(', ');
  return escapeHtml(a);
}

function openGradeDetail(fileName) {
  gradingCurrent = gradingState.items.find(i => i.fileName === fileName);
  const { data, grading } = gradingCurrent;
  if (!grading) { showModal('Bài này không khớp với mã đề nào trong bộ đề.', null); return; }
  const exam = examOf(gradingState.set, data.examId);
  document.getElementById('gd-title').textContent = `${data.student.name} · ${data.examId.toUpperCase()}`;

  const cards = exam.questions.map((q, qi) => {
    const a = data.answers[q.id];
    const s = grading.perQuestion[q.id];
    let body = '';
    if (q.options) {
      body = `<div class="options">${q.options.map((o, oi) => {
        const isKey = q.type === 'single' ? oi === q.answer : q.answer.includes(oi);
        const chosen = q.type === 'single' ? a === oi : Array.isArray(a) && a.includes(oi);
        const cls = isKey ? 'correct' : chosen ? 'wrong' : '';
        return `<div class="option-btn ${cls}" style="pointer-events:none"><div class="option-letter">${LETTERS[oi]}</div><span>${o}${chosen ? ' &nbsp;← HS chọn' : ''}</span></div>`;
      }).join('')}</div>`;
    } else if (q.type === 'fill') {
      body = `<div class="explain-box show">Học sinh: <b>${formatStudentAnswer(q, a)}</b><br>Đáp án chấp nhận: ${q.answer.join(' / ')}</div>`;
    } else {
      body = `<div class="explain-box show" style="color:var(--text)"><b>Bài làm:</b><br>${formatStudentAnswer(q, a)}</div>
        <div class="explain-box show"><b>Đáp án mẫu:</b> ${q.answer}${q.rubric ? `<br><b>Biểu điểm:</b> ${q.rubric}` : ''}</div>
        <div class="essay-grade">Điểm (tối đa ${q.points}):
          <input type="number" min="0" max="${q.points}" step="0.25" value="${s ?? ''}" oninput="setEssayScore('${q.id}', this.value, ${q.points})"></div>`;
    }
    const tag = q.type === 'essay'
      ? (s === null ? '<span class="gr-badge gr-wait">Chưa chấm</span>' : `<span class="gr-badge gr-ok">${s}/${q.points}</span>`)
      : `<span class="gr-badge ${s > 0 ? 'gr-ok' : 'gr-warn'}">${s}/${q.points}</span>`;
    return `<div class="question-card">
      <div style="display:flex;justify-content:space-between;align-items:center"><div class="question-num">Câu ${qi + 1}</div><span id="gd-tag-${q.id}">${tag}</span></div>
      <div class="question-text">${q.text}</div>${body}</div>`;
  }).join('');

  document.getElementById('gd-content').innerHTML = `
    <div class="builder-stats">Lớp ${data.student.class.toUpperCase()} · SĐT ${data.student.phone} · nộp lúc ${fmtTime(data.receivedAt || data.submittedAt)}
      · mất focus ${data.focusLosses || 0} lần${data.locked ? ' (bị khoá, tự nộp)' : ''}</div>
    ${cards}
    <div class="question-card"><div class="question-num">Nhận xét của giáo viên</div>
      <textarea class="gr-note" oninput="gradingCurrent.grading.note = this.value">${escapeHtml(grading.note)}</textarea></div>`;
  updateDetailScore();
  goTo('screen-grade-detail');
}

function setEssayScore(qid, val, max) {
  const g = gradingCurrent.grading;
  const v = val === '' ? null : Math.min(max, Math.max(0, parseFloat(val) || 0));
  g.perQuestion[qid] = v;
  document.getElementById('gd-tag-' + qid).innerHTML = v === null
    ? '<span class="gr-badge gr-wait">Chưa chấm</span>' : `<span class="gr-badge gr-ok">${v}/${max}</span>`;
  recomputeTotals(g);
  updateDetailScore();
}

function recomputeTotals(g) {
  g.earned = Object.values(g.perQuestion).reduce((s, v) => s + (v || 0), 0);
  g.pendingEssay = Object.values(g.perQuestion).filter(v => v === null).length;
  g.total = g.maxPoints ? Math.round(g.earned / g.maxPoints * 100) / 10 : 0;
}

function updateDetailScore() {
  const g = gradingCurrent.grading;
  document.getElementById('gd-score').textContent = `${g.total}/10${g.pendingEssay ? ' (tạm)' : ''}`;
}

function gradingBlock(g) {
  return {
    total: g.total, earned: g.earned, maxPoints: g.maxPoints,
    perQuestion: g.perQuestion, note: g.note,
    gradedAt: new Date().toISOString(),
    by: gradingState.set.exams.some(e => e.questions.some(q => q.type === 'essay' && g.perQuestion[q.id] != null)) ? 'auto+teacher' : 'auto'
  };
}

async function saveItem(item) {
  const block = gradingBlock(item.grading);
  if (gradingState.source === 'drive') {
    await api('saveGrading', { examSetId: gradingState.setId, fileName: item.fileName, grading: block });
  } else {
    downloadJSON({ ...item.data, grading: block }, item.fileName);
  }
  item.data.grading = block;
  item.grading.gradedAt = block.gradedAt;
}

async function saveOneGrading() {
  const item = gradingCurrent;
  const warn = item.grading.pendingEssay ? `\n\nCòn ${item.grading.pendingEssay} câu tự luận chưa chấm (tính 0 điểm tạm).` : '';
  try {
    await saveItem(item);
    showModal(`Đã lưu điểm ${item.grading.total}/10 cho ${item.data.student.name}${gradingState.source === 'local' ? ' (đã tải file về máy)' : isDemoMode() ? ' (chế độ demo)' : ' lên Google Drive'}.${warn}`, null);
    renderGradingTable();
  } catch (err) {
    showModal(apiErrorText(err), null);
  }
}

async function saveAllGrading() {
  const items = gradingState.items.filter(i => i.grading);
  const pending = items.filter(i => i.grading.pendingEssay).length;
  showModal(`Lưu điểm cho ${items.length} bài?${pending ? `\n\n${pending} bài còn câu tự luận chưa chấm, sẽ lưu với tự luận tạm tính 0 điểm. Có thể chấm và lưu lại sau.` : ''}`, async () => {
    let ok = 0;
    const fails = [];
    for (const i of items) {
      try { await saveItem(i); ok++; } catch (err) { fails.push(i.data.student.name); }
    }
    renderGradingTable();
    showModal(`Đã lưu ${ok}/${items.length} bài.${fails.length ? `\nLỗi: ${fails.join(', ')}` : ''}`, null);
  });
}

function printGraded(items) {
  const set = gradingState.set;
  const html = items.filter(i => i.grading).map(i => {
    const exam = examOf(set, i.data.examId);
    const g = i.grading;
    return `<div class="pr-exam">
      <div class="pr-head"><div>Họ tên: <b>${escapeHtml(i.data.student.name)}</b><br>Lớp: ${i.data.student.class.toUpperCase()} · SĐT: ${i.data.student.phone}</div>
        <div style="text-align:right">Mã đề: ${i.data.examId.toUpperCase()}<br>Điểm: <b>${g.total}/10</b>${g.pendingEssay ? ' (chưa chấm hết tự luận)' : ''}</div></div>
      <div class="pr-title">BÀI KIỂM TRA ĐÃ CHẤM — ${escapeHtml(set.title || set.examSetId)}</div>
      ${exam.questions.map((q, qi) => {
        const s = g.perQuestion[q.id];
        const key = q.type === 'fill' ? q.answer[0] : q.type === 'essay' ? q.answer : formatAnswer(q);
        return `<div class="pr-q"><b>Câu ${qi + 1}</b> (${s ?? '?'}/${q.points} điểm). ${q.text}
          ${q.options ? `<div class="pr-opts">${q.options.map((o, oi) => `<div>${LETTERS[oi]}. ${o}</div>`).join('')}</div>` : ''}
          <div class="pr-key">Học sinh: ${formatStudentAnswer(q, i.data.answers[q.id])} &nbsp;|&nbsp; Đáp án: ${key}</div></div>`;
      }).join('')}
      ${g.note ? `<div class="pr-sec">Nhận xét: <span style="font-weight:400">${escapeHtml(g.note)}</span></div>` : ''}
    </div>`;
  }).join('');
  document.getElementById('print-area').innerHTML = html;
  window.print();
}
