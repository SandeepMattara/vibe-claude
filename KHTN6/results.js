// ======== HỌC SINH: BÀI KIỂM TRA ĐÃ LÀM (xem lại bài đã được giáo viên phát) ========
async function renderResultsList() {
  const el = document.getElementById('results-list');
  el.innerHTML = '<div class="muted-box">Đang tải...</div>';
  try {
    const { list } = await api('listClassSets', { cls: currentUser.class });
    const rows = (await Promise.all(list.map(async m => {
      const r = await api('getResult', { examSetId: m.examSetId, fileName: studentFileName(m.subject) });
      return r.submitted ? { m, r } : null;
    }))).filter(Boolean).sort((a, b) => b.m.examSetId.slice(-8).localeCompare(a.m.examSetId.slice(-8)));
    if (!rows.length) { el.innerHTML = '<div class="muted-box">Em chưa nộp bài kiểm tra nào.</div>'; return; }
    el.innerHTML = rows.map(({ m, r }) => `<div class="official-card">
      <div class="info"><div class="t">${escapeHtml(m.title)}</div>
        <div class="s">${r.returned ? `Giáo viên phát bài lúc ${fmtTime(r.returnedAt)}` : 'Đã nộp · giáo viên chưa phát bài'}</div></div>
      ${r.returned
        ? `<span class="gr-badge gr-ok">${r.submission.grading.total}/10</span>
           <button class="btn-primary" onclick="openResult('${m.examSetId}', '${m.subject}')">Xem lại bài</button>
           <button class="btn-secondary" onclick="saveResultPdf('${m.examSetId}', '${m.subject}', this)">⬇️ Lưu PDF</button>`
        : '<span class="gr-badge gr-wait">Chờ chấm</span>'}
    </div>`).join('');
  } catch (err) {
    el.innerHTML = `<div class="muted-box">${escapeHtml(apiErrorText(err))}</div>`;
  }
}

async function openResult(examSetId, subject) {
  let r;
  try { r = await api('getResult', { examSetId, fileName: studentFileName(subject) }); }
  catch (err) { showModal(apiErrorText(err), null); return; }
  if (!r.returned) { showModal('Giáo viên chưa phát bài này.', null); return; }
  const s = r.submission, g = s.grading, exam = r.package.exams.find(e => e.examId === s.examId);
  if (!exam) { showModal('Không tìm thấy đề của bài làm này.', null); return; }
  document.getElementById('rv-title').textContent = r.package.title;
  document.getElementById('rv-score').textContent = `${g.total}/10`;

  const ansText = (q, a) => {
    if (a === undefined || a === '' || (Array.isArray(a) && !a.length)) return '<i>(bỏ trống)</i>';
    if (q.type === 'single') return LETTERS[a];
    if (q.type === 'multi') return a.map(i => LETTERS[i]).join(', ');
    return escapeHtml(a);
  };
  const cards = exam.questions.map((q, qi) => {
    const a = s.answers[q.id], key = r.key[q.id], pts = g.perQuestion[q.id] ?? 0;
    const full = pts >= q.points;
    let body = '';
    if (q.options) {
      body = `<div class="options">${q.options.map((o, oi) => {
        const isKey = key !== undefined && (q.type === 'single' ? oi === key : (key || []).includes(oi));
        const chosen = q.type === 'single' ? a === oi : Array.isArray(a) && a.includes(oi);
        return `<div class="option-btn ${isKey ? 'correct' : chosen ? 'wrong' : ''}" style="pointer-events:none">
          <div class="option-letter">${LETTERS[oi]}</div><span>${escapeHtml(o)}${chosen ? ' &nbsp;← em chọn' : ''}</span></div>`;
      }).join('')}</div>`;
    } else if (q.type === 'fill') {
      body = `<div class="explain-box show rv-ans">Em trả lời: <b class="${full ? 'ok' : 'bad'}">${ansText(q, a)}</b>
        ${key ? `<br>Đáp án đúng: <b>${escapeHtml([].concat(key).join(' / '))}</b>` : ''}</div>`;
    } else {
      body = `<div class="explain-box show" style="color:var(--text)"><b>Bài làm của em:</b><br>${ansText(q, a)}</div>
        ${key ? `<div class="explain-box show"><b>Đáp án mẫu:</b> ${escapeHtml(key)}</div>` : ''}`;
    }
    return `<div class="question-card">
      <div style="display:flex;justify-content:space-between;align-items:center"><div class="question-num">Câu ${qi + 1}</div>
        <span class="gr-badge ${full ? 'gr-ok' : pts > 0 ? 'gr-wait' : 'gr-warn'}">${pts}/${q.points} điểm</span></div>
      <div class="question-text">${escapeHtml(q.text)}</div>${body}</div>`;
  }).join('');

  document.getElementById('rv-content').innerHTML = `
    <div class="rv-head"><div class="rv-big">${g.total}<small>/10</small></div>
      <div>${escapeHtml(s.student.name)} · lớp ${escapeHtml(s.student.class.toUpperCase())} · đề ${escapeHtml(s.examId.toUpperCase())}<br>
        <span style="color:var(--text2)">Nộp lúc ${fmtTime(s.receivedAt || s.submittedAt)} · ${g.earned}/${g.maxPoints} điểm thành phần</span></div></div>
    ${g.note ? `<div class="rv-note"><b>Nhận xét của giáo viên:</b><br>${escapeHtml(g.note)}</div>` : ''}
    ${cards}`;
  goTo('screen-result-view');
}

// Lưu bài đã chấm của học sinh thành PDF (cùng mẫu với bản in của giáo viên)
async function saveResultPdf(examSetId, subject, btn) {
  btn.disabled = true;
  try {
    const r = await api('getResult', { examSetId, fileName: studentFileName(subject) });
    if (!r.returned) throw new Error('Giáo viên chưa phát bài này.');
    const s = r.submission, g = s.grading, exam = r.package.exams.find(e => e.examId === s.examId);
    const ans = (q, a) => (a === undefined || a === '' || (Array.isArray(a) && !a.length)) ? '(bỏ trống)'
      : q.type === 'single' ? LETTERS[a] : q.type === 'multi' ? a.map(i => LETTERS[i]).join(', ') : escapeHtml(a);
    const keyText = (q, k) => k === undefined ? '' : q.type === 'single' ? LETTERS[k] : q.type === 'multi' ? k.map(i => LETTERS[i]).join(', ')
      : q.type === 'fill' ? escapeHtml([].concat(k)[0]) : escapeHtml(k);
    const html = `<div class="pr-exam">
      <div class="pr-head"><div>Họ tên: <b>${escapeHtml(s.student.name)}</b><br>Lớp: ${escapeHtml(s.student.class.toUpperCase())}</div>
        <div style="text-align:right">Mã đề: ${escapeHtml(s.examId.toUpperCase())}<br>Điểm: <b>${g.total}/10</b></div></div>
      <div class="pr-title">BÀI KIỂM TRA ĐÃ CHẤM — ${escapeHtml(r.package.title)}</div>
      ${exam.questions.map((q, qi) => `<div class="pr-q"><b>Câu ${qi + 1}</b> (${g.perQuestion[q.id] ?? 0}/${q.points} điểm). ${escapeHtml(q.text)}
        ${q.options ? `<div class="pr-opts">${q.options.map((o, oi) => `<div>${LETTERS[oi]}. ${escapeHtml(o)}</div>`).join('')}</div>` : ''}
        <div class="pr-key">Bài làm: ${ans(q, s.answers[q.id])} &nbsp;|&nbsp; Đáp án: ${keyText(q, r.key[q.id])}</div></div>`).join('')}
      ${g.note ? `<div class="pr-sec">Nhận xét: <span style="font-weight:400">${escapeHtml(g.note)}</span></div>` : ''}
    </div>`;
    await savePdf(html, `${r.package.title} - ${s.student.name}.pdf`);
  } catch (err) { showModal(err.message && !API_ERRORS[err.message] ? err.message : apiErrorText(err), null); }
  finally { btn.disabled = false; }
}
