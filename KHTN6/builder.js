const TYPE_ORDER = ['single', 'multi', 'fill', 'essay'];
const TYPE_LABEL = {
  single: 'Trắc nghiệm (chọn 1 đáp án đúng)',
  multi: 'Trắc nghiệm (chọn tất cả đáp án đúng)',
  fill: 'Điền vào chỗ trống',
  essay: 'Tự luận'
};
const SUBJECT_SHORT = { ly: 'Lý', hoa: 'Hoá', sinh: 'Sinh' };
const LETTERS = ['A', 'B', 'C', 'D', 'E', 'F'];
let builtSet = null;

function initBuilder() {
  const subj = document.getElementById('bd-subject');
  if (!subj.options.length) {
    subj.innerHTML = SUBJECTS.map(s => `<option value="${s.id}">${s.icon} ${s.name}</option>`).join('');
    subj.addEventListener('change', fillLessonRange);
    document.querySelectorAll('#screen-builder input, #screen-builder select').forEach(el => el.addEventListener('input', updateBuilderTotal));
    fillLessonRange();
  }
  updateBuilderTotal();
}

function fillLessonRange() {
  const subject = document.getElementById('bd-subject').value;
  const sorted = LESSONS.filter(l => l.subject === subject).sort((a, b) => a.num - b.num);
  const opts = sorted.map(l => `<option value="${l.num}">Bài ${l.num} — ${l.title}</option>`).join('');
  document.getElementById('bd-from').innerHTML = opts;
  document.getElementById('bd-to').innerHTML = opts;
  document.getElementById('bd-to').value = sorted[Math.min(4, sorted.length - 1)].num;
  document.getElementById('builder-result').innerHTML = '';
  updateBuilderTotal();
}

function readBuilderConfig() {
  const num = id => Math.max(0, parseInt(document.getElementById(id).value) || 0);
  let a = num('bd-from'), b = num('bd-to');
  if (a > b) [a, b] = [b, a];
  return {
    subject: document.getElementById('bd-subject').value,
    cls: document.getElementById('bd-class').value.trim().toLowerCase().replace(/[^a-z0-9]/g, '') || '6a1',
    duration: num('bd-duration') || 45,
    from: a, to: b,
    counts: { single: num('bd-single'), multi: num('bd-multi'), fill: num('bd-fill'), essay: num('bd-essay') },
    hard: num('bd-hard'),
    nOptions: { single: num('bd-opt-single') || 4, multi: num('bd-opt-multi') || 4 },
    nExams: Math.min(20, Math.max(1, num('bd-count')))
  };
}

function updateBuilderTotal() {
  const c = readBuilderConfig();
  const total = TYPE_ORDER.reduce((s, t) => s + c.counts[t], 0);
  const lessons = LESSONS.filter(l => l.subject === c.subject && l.num >= c.from && l.num <= c.to).length;
  document.getElementById('bd-total').textContent = `Tổng: ${total} câu / đề · ${lessons} bài trong khoảng · ${c.nExams} đề`;
}

function shuffle(arr) {
  const a = [...arr];
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

function trimOptions(q, n) {
  if (q.type !== 'single' && q.type !== 'multi') return q;
  if (q.options.length <= n) return q;
  const correct = q.type === 'single' ? [q.answer] : q.answer;
  if (correct.length > n) return q;
  const wrong = q.options.map((_, i) => i).filter(i => !correct.includes(i));
  const keep = new Set([...correct, ...wrong.slice(0, n - correct.length)]);
  const idx = q.options.map((_, i) => i).filter(i => keep.has(i));
  const remap = i => idx.indexOf(i);
  return {
    ...q,
    options: idx.map(i => q.options[i]),
    answer: q.type === 'single' ? remap(q.answer) : q.answer.map(remap).sort((x, y) => x - y)
  };
}

function buildExams() {
  const c = readBuilderConfig();
  const lessons = LESSONS.filter(l => l.subject === c.subject && l.num >= c.from && l.num <= c.to).sort((a, b) => a.num - b.num);
  const total = TYPE_ORDER.reduce((s, t) => s + c.counts[t], 0);
  const errors = [];
  if (!lessons.length) errors.push('Không có bài nào trong khoảng đã chọn.');
  if (!total) errors.push('Số câu mỗi đề phải lớn hơn 0.');

  const pools = {};
  for (const t of TYPE_ORDER) {
    pools[t] = lessons.map(l => l.bank.filter(q => q.type === t).map(q => ({ ...q, lesson: l.id, lessonNum: l.num })));
    const have = pools[t].reduce((s, p) => s + p.length, 0);
    if (c.counts[t] > have) errors.push(`${TYPE_LABEL[t]}: cần ${c.counts[t]} câu nhưng ngân hàng chỉ có ${have} câu.`);
  }
  const hardAvail = TYPE_ORDER.reduce((s, t) => s + (c.counts[t] ? pools[t].flat().filter(q => q.level === 3).length : 0), 0);
  if (c.hard > total) errors.push(`Số câu khó (${c.hard}) lớn hơn tổng số câu (${total}).`);
  else if (c.hard > hardAvail) errors.push(`Cần ${c.hard} câu khó nhưng ngân hàng chỉ có ${hardAvail} câu khó với các loại đã chọn.`);
  if (errors.length) {
    document.getElementById('builder-result').innerHTML = `<div class="builder-error">${errors.join('\n')}</div>`;
    return;
  }

  const usage = {};
  const exams = [];
  for (let e = 0; e < c.nExams; e++) {
    const picked = [];
    const used = new Set();
    const slots = [];
    for (const t of TYPE_ORDER) {
      const order = shuffle(lessons.map((_, i) => i));
      for (let k = 0; k < c.counts[t]; k++) slots.push({ t, li: order[k % order.length] });
    }
    let hardLeft = c.hard;
    const remainingSlots = () => slots.length - picked.length;
    for (const slot of shuffle(slots)) {
      let cands = pools[slot.t][slot.li].filter(q => !used.has(q.id));
      if (!cands.length) cands = pools[slot.t].flat().filter(q => !used.has(q.id));
      const mustHard = hardLeft > 0 && hardLeft >= remainingSlots();
      const wantHard = hardLeft > 0;
      let pref = cands.filter(q => wantHard ? q.level === 3 : q.level !== 3);
      if (wantHard && !pref.length) {
        pref = pools[slot.t].flat().filter(q => !used.has(q.id) && q.level === 3);
        if (!pref.length || !mustHard) pref = cands;
      }
      if (!pref.length) pref = cands;
      const minUse = Math.min(...pref.map(q => usage[q.id] || 0));
      const best = shuffle(pref.filter(q => (usage[q.id] || 0) === minUse))[0];
      used.add(best.id);
      usage[best.id] = (usage[best.id] || 0) + 1;
      if (best.level === 3) hardLeft--;
      picked.push(trimOptions(best, c.nOptions[best.type]));
    }
    const ordered = TYPE_ORDER.flatMap(t => shuffle(picked.filter(q => q.type === t)));
    exams.push({ examId: 'd' + (e + 1), questions: ordered });
  }

  const pad = n => 'b' + String(n).padStart(2, '0');
  const d = new Date();
  const ymd = `${d.getFullYear()}${String(d.getMonth() + 1).padStart(2, '0')}${String(d.getDate()).padStart(2, '0')}`;
  const subjName = SUBJECTS.find(x => x.id === c.subject).name;
  const baseId = `${c.cls}_${c.subject}_${pad(c.from)}-${pad(c.to)}_${ymd}`;
  builtSet = {
    examSetId: uniqueSetId(baseId),
    createdAt: new Date().toISOString(),
    cls: c.cls, subject: c.subject, from: c.from, to: c.to, durationMin: c.duration, hard: c.hard,
    title: `Kiểm tra ${subjName} — Bài ${c.from} đến Bài ${c.to}`,
    exams
  };
  saveSetLocally(builtSet);
  renderBuilderResult();
}

function uniqueSetId(baseId) {
  const draft = builtSet && !builtSet.publishedAt && builtSet.examSetId.split('-v')[0] === baseId;
  if (draft && localStorage.getItem('fullset_' + builtSet.examSetId)) return builtSet.examSetId;
  if (!localStorage.getItem('fullset_' + baseId)) return baseId;
  let n = 2;
  while (localStorage.getItem(`fullset_${baseId}-v${n}`)) n++;
  return `${baseId}-v${n}`;
}

function renderBuilderResult(targetId = 'builder-result') {
  const s = builtSet;
  const allIds = s.exams.flatMap(e => e.questions.map(q => q.id));
  const uniq = new Set(allIds).size;
  const perLesson = {};
  allIds.forEach(id => { const n = parseInt(id.slice(1, 3)); perLesson[n] = (perLesson[n] || 0) + 1; });
  const pts = s.exams[0].questions.reduce((t, q) => t + q.points, 0);

  document.getElementById(targetId).innerHTML = `
    <div class="builder-stats">
      <b>Mã bộ đề:</b> ${s.examSetId}<br>
      <b>${s.exams.length} đề</b> · ${s.exams[0].questions.length} câu/đề · ${pts} điểm/đề (quy về thang 10 khi chấm) · ${s.durationMin} phút<br>
      <b>Độ trùng:</b> ${uniq} câu khác nhau trên tổng ${allIds.length} lượt câu<br>
      <b>Trải đều theo bài:</b> ${Object.keys(perLesson).sort((a, b) => a - b).map(n => `B${n}: ${perLesson[n]}`).join(' · ')}
    </div>
    <div class="builder-actions">
      <button class="btn-primary" style="background:var(--green)" onclick="publishSet()">📤 Phát đề cho lớp ${s.cls.toUpperCase()}</button>
      <button class="btn-primary" onclick="printExams(false)">🖨️ In đề (PDF)</button>
      <button class="btn-primary" onclick="printExams(true)">🖨️ In đề + đáp án (PDF)</button>
      <button class="btn-secondary" onclick="downloadPackage()">⬇️ Tải gói đề (package.json)</button>
      <button class="btn-secondary" onclick="downloadKey()">⬇️ Tải đáp án (key.json)</button>
    </div>
    ${s.exams.map((e, i) => `<details class="bd-sec" ${i === 0 ? 'open' : ''}>
      <summary>Đề ${i + 1} · ${e.questions.length} câu</summary>
      <div class="bd-body">${e.questions.map((q, qi) => previewQuestion(q, qi)).join('')}</div>
    </details>`).join('')}`;
}

const TYPE_SHORT = { single: '1 đáp án', multi: 'Nhiều đáp án', fill: 'Điền chỗ trống', essay: 'Tự luận' };

function previewQuestion(q, qi) {
  let body = '';
  if (q.options) {
    const isKey = oi => q.type === 'single' ? oi === q.answer : q.answer.includes(oi);
    body = `<div class="pv-opts">${q.options.map((o, oi) =>
      `<div class="pv-opt ${isKey(oi) ? 'pv-key' : ''}"><b>${LETTERS[oi]}.</b> ${o}${isKey(oi) ? ' ✓' : ''}</div>`).join('')}</div>`;
  } else if (q.type === 'fill') {
    body = `<div class="pv-ans">Đáp án: <b>${q.answer.join(' / ')}</b></div>`;
  } else {
    body = `<div class="pv-ans"><b>Đáp án mẫu:</b> ${q.answer}${q.rubric ? `<br><b>Biểu điểm:</b> ${q.rubric}` : ''}</div>`;
  }
  return `<div class="pv-q">
    <div class="pv-head">Câu ${qi + 1}: ${q.text}</div>
    <div class="pv-tags"><span class="bd-tag">Bài ${q.lessonNum}</span><span class="bd-tag">${TYPE_SHORT[q.type]}</span><span class="bd-tag">${q.points} điểm</span>${q.level === 3 ? '<span class="bd-tag bd-hard">khó</span>' : ''}</div>
    ${body}
  </div>`;
}

function formatAnswer(q) {
  if (q.type === 'single') return LETTERS[q.answer];
  if (q.type === 'multi') return q.answer.map(i => LETTERS[i]).join(', ');
  if (q.type === 'fill') return q.answer[0];
  return q.answer;
}

function printOptions(q) {
  const short = q.options.every(o => o.replace(/<[^>]+>/g, '').length <= 28);
  return `<div class="pr-opts ${short ? 'two' : ''}">${q.options.map((o, i) => `<div><b>${LETTERS[i]}.</b><span>${o}</span></div>`).join('')}</div>`;
}

const SECTION_INTRO = {
  single: 'Em hãy chọn phương án trả lời đúng nhất cho mỗi câu hỏi sau:',
  multi: 'Em hãy chọn TẤT CẢ các phương án đúng cho mỗi câu hỏi sau:',
  fill: 'Em hãy điền từ hoặc cụm từ thích hợp vào chỗ trống:',
  essay: 'Em hãy trả lời các câu hỏi sau:'
};

function printExams(withKey) {
  const s = builtSet;
  const subjName = SUBJECTS.find(x => x.id === s.subject).name;
  const html = s.exams.map((e, ei) => {
    let n = 0;
    const sections = TYPE_ORDER.map((t, ti) => {
      const qs = e.questions.filter(q => q.type === t);
      if (!qs.length) return '';
      return `<div class="pr-sec">PHẦN ${['I', 'II', 'III', 'IV'][ti]}. ${TYPE_LABEL[t].toUpperCase()}</div>
        <div class="pr-intro"><i>${SECTION_INTRO[t]}</i></div>` + qs.map(q => {
        n++;
        let body = '';
        if (q.options) body = printOptions(q);
        if (q.type === 'essay' && !withKey) body = '<div class="pr-lines"></div>'.repeat(6);
        const key = withKey
          ? `<div class="pr-key">→ Đáp án: <b>${formatAnswer(q)}</b>${q.rubric ? `<br>→ Biểu điểm: ${q.rubric}` : ''}</div>`
          : '';
        return `<div class="pr-q">Câu ${n}: ${q.text.replace(/_{2,}/g, "……………………")} <i>(${q.points} điểm)</i>${body}${key}</div>`;
      }).join('');
    }).join('');
    return `<div class="pr-exam">
      <div class="pr-head">
        <div class="pr-left">TRƯỜNG ............................<br>LỚP ${s.cls.toUpperCase()}</div>
        <div class="pr-right">ĐỀ KIỂM TRA KHTN 6 — ${subjName.toUpperCase()}<br>Thời gian làm bài: ${s.durationMin} phút</div>
      </div>
      <div class="pr-title">Đề kiểm tra Bài ${s.from} đến Bài ${s.to}</div>
      <div class="pr-code">ĐỀ ${ei + 1}${withKey ? ' — ĐÁP ÁN' : ''}</div>
      ${withKey ? '' : '<div class="pr-student">Họ và tên: ........................................................ Lớp: ............ Điểm: ............</div>'}
      ${sections}
      <div class="pr-foot"><span>${s.examSetId}</span><span>Mã đề ${e.examId.toUpperCase()}</span></div>
    </div>`;
  }).join('');
  document.getElementById('print-area').innerHTML = html;
  window.print();
}

function downloadJSON(obj, name) {
  const blob = new Blob([JSON.stringify(obj, null, 2)], { type: 'application/json' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = name;
  a.click();
  URL.revokeObjectURL(a.href);
}

function packageOf(s) {
  return {
    examSetId: s.examSetId, cls: s.cls, subject: s.subject, from: s.from, to: s.to,
    title: s.title, durationMin: s.durationMin,
    exams: s.exams.map(e => ({
      examId: e.examId,
      questions: e.questions.map(q => {
        const out = { id: q.id, type: q.type, text: q.text, points: q.points };
        if (q.options) out.options = q.options;
        return out;
      })
    }))
  };
}

function downloadPackage() {
  downloadJSON(packageOf(builtSet), `${builtSet.examSetId}_package.json`);
}

function saveSetLocally(s) {
  localStorage.setItem('fullset_' + s.examSetId, JSON.stringify(s));
}

async function publishSet() {
  const s = builtSet;
  showModal(`Phát bộ đề "${s.title}" cho lớp ${s.cls.toUpperCase()}?\n\nHọc sinh lớp này sẽ thấy bài kiểm tra ngay. Nếu lớp đang có đề cùng môn thì đề mới sẽ thay thế. Đáp án chỉ lưu trên máy này.`, async () => {
    try {
      saveSetLocally(s);
      await api('publish', { package: packageOf(s) });
      s.publishedAt = new Date().toISOString();
      saveSetLocally(s);
      showModal(`Đã phát đề cho lớp ${s.cls.toUpperCase()}.\nMã bộ đề: ${s.examSetId}\n\nNên bấm "Tải đáp án (key.json)" để giữ một bản dự phòng.`, null);
    } catch (err) {
      showModal(apiErrorText(err), null);
    }
  });
}

function downloadKey() {
  const s = builtSet;
  saveSetLocally(s);
  const keys = {};
  s.exams.forEach(e => e.questions.forEach(q => { keys[q.id] = q.answer; }));
  downloadJSON({ examSetId: s.examSetId, keys }, `${s.examSetId}_key.json`);
}

// ======== Saved sets ========
function savedSets() {
  return Object.keys(localStorage).filter(k => k.startsWith('fullset_'))
    .map(k => JSON.parse(localStorage.getItem(k)))
    .sort((a, b) => (b.createdAt || '').localeCompare(a.createdAt || ''));
}

function renderSavedSets() {
  const el = document.getElementById('saved-list');
  const sets = savedSets();
  if (!sets.length) {
    el.innerHTML = '<div class="muted-box">Chưa có đề nào. Bấm "Tạo đề" để tạo bộ đề đầu tiên.</div>';
    return;
  }
  el.innerHTML = sets.map(s => `<div class="official-card">
    <div class="info" onclick="openSavedSet('${s.examSetId}')" style="cursor:pointer">
      <div class="t">${s.title}</div>
      <div class="s">Lớp ${s.cls.toUpperCase()} · ${s.exams.length} đề · ${s.exams[0].questions.length} câu/đề · ${s.durationMin} phút
        · tạo lúc ${s.createdAt ? new Date(s.createdAt).toLocaleString('vi-VN') : '-'}</div>
      <div class="s">${s.examSetId} ${s.publishedAt ? '<span class="gr-badge gr-ok">Đã phát</span>' : '<span class="gr-badge gr-wait">Chưa phát</span>'}</div>
    </div>
    <button class="btn-secondary" onclick="openSavedSet('${s.examSetId}')">Xem</button>
    <button class="btn-secondary btn-danger" onclick="deleteSavedSet('${s.examSetId}')">Xoá</button>
  </div>`).join('');
}

function openSavedSet(id) {
  builtSet = JSON.parse(localStorage.getItem('fullset_' + id));
  document.getElementById('saved-title').textContent = builtSet.title;
  goTo('screen-saved-detail');
  renderBuilderResult('saved-result');
}

function deleteSavedSet(id) {
  const s = JSON.parse(localStorage.getItem('fullset_' + id));
  const warn = s.publishedAt
    ? '\n\n⚠️ Bộ đề này đã phát cho học sinh. Xoá đi thì máy này mất đáp án để chấm, hãy chắc chắn đã tải key.json. Học sinh vẫn thấy đề cho tới khi phát đề mới cùng môn.'
    : '';
  showModal(`Xoá bộ đề "${s.title}" (${id})?${warn}`, () => {
    localStorage.removeItem('fullset_' + id);
    if (builtSet?.examSetId === id) builtSet = null;
    goTo('screen-saved');
  });
}
