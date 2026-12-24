let currentUser = null;
let LESSON = null;
let currentSubject = null;
let currentSlide = 0;
let summaryPage = 0;

let examActive = false;
let examQuestions = [];
let examAnswers = {};
let examStartTime = null;
let examTimerId = null;
let focusLossCount = 0;
let examLocked = false;
let examSubmitted = false;
let examDurationMin = EXAM_DURATION_MIN;
let officialExam = null;

// ======== ANTI-CHEAT ========
document.addEventListener('copy', e => { if (examActive) e.preventDefault(); });
document.addEventListener('cut', e => { if (examActive) e.preventDefault(); });
document.addEventListener('paste', e => { if (examActive) e.preventDefault(); });
document.addEventListener('contextmenu', e => { if (examActive) e.preventDefault(); });

document.addEventListener('visibilitychange', () => {
  if (!examActive || examLocked || examSubmitted) return;
  if (document.hidden) {
    focusLossCount++;
    if (focusLossCount === 1) {
      document.getElementById('exam-warning').classList.remove('hidden');
    } else if (focusLossCount >= 2) {
      lockAndSubmitExam();
    }
  }
});

// ======== NAVIGATION ========
function goTo(screenId) {
  document.querySelectorAll('.screen').forEach(s => s.classList.remove('active'));
  document.getElementById(screenId).classList.add('active');

  if (screenId === 'screen-subjects') renderSubjects();
  if (screenId === 'screen-lessons') renderLessonList();
  if (screenId === 'screen-home') renderLessonHome();
  if (screenId === 'screen-lesson') renderSlides();
  if (screenId === 'screen-summary') { summaryPage = 0; renderSummary(); }
  if (screenId === 'screen-review') renderReview();
  if (screenId === 'screen-builder') initBuilder();
  if (screenId === 'screen-saved') renderSavedSets();
  if (screenId === 'screen-classes') renderClassList();
  if (screenId === 'screen-drive-guide') renderDriveGuide();
  if (screenId === 'screen-official') renderOfficialList();
  if (screenId === 'screen-results') renderResultsList();
  if (screenId === 'screen-grading' && !gradingState) initGrading(); // giữ bộ đề đang chấm, không tải lại
}

// ======== LOGIN ========
function switchLoginTab(tab) {
  document.querySelectorAll('.tab-btn').forEach(b => b.classList.remove('active'));
  if (tab === 'student') {
    document.querySelectorAll('.tab-btn')[0].classList.add('active');
    document.getElementById('form-student').classList.remove('hidden');
    document.getElementById('form-teacher').classList.add('hidden');
  } else {
    document.querySelectorAll('.tab-btn')[1].classList.add('active');
    document.getElementById('form-student').classList.add('hidden');
    document.getElementById('form-teacher').classList.remove('hidden');
  }
}

function loginStudent(e) {
  e.preventDefault();
  const name = document.getElementById('inp-name').value.trim();
  const cls = document.getElementById('inp-class').value.trim().toLowerCase();
  const phone = document.getElementById('inp-phone').value.trim();
  if (!name || !cls || !phone) return false;
  currentUser = { role: 'student', name, class: cls, phone, id: `${cls}_khtn_${phone}` };
  document.getElementById('user-badge').textContent = `HS: ${name}`;
  updateExamButton();
  goTo('screen-subjects');
  return false;
}

function loginTeacher(e) {
  e.preventDefault();
  const code = document.getElementById('inp-teacher-code').value.trim();
  if (code !== TEACHER_CODE) {
    showModal('Mã giáo viên không đúng!', null);
    return false;
  }
  currentUser = { role: 'teacher', name: 'Giáo viên', code };
  document.getElementById('user-badge').textContent = 'GV';
  updateExamButton();
  goTo('screen-subjects');
  return false;
}

function quickLoginStudent() {
  currentUser = { role: 'student', name: 'Nguyen Van A', class: '6a1', phone: '0901234567', id: '6a1_khtn_0901234567' };
  document.getElementById('user-badge').textContent = 'HS: Nguyen Van A';
  updateExamButton();
  goTo('screen-subjects');
}

function quickLoginTeacher() {
  currentUser = { role: 'teacher', name: 'Giáo viên', code: TEACHER_CODE };
  document.getElementById('user-badge').textContent = 'GV';
  updateExamButton();
  goTo('screen-subjects');
}

function logout() {
  if (examActive) return;
  currentUser = null;
  currentSlide = 0;
  document.getElementById('form-student').reset();
  document.getElementById('form-teacher').reset();
  goTo('screen-login');
}

function resetDemoExam() {
  showModal('Xoá kết quả bài làm để làm lại?', () => {
    localStorage.removeItem(examKey());
    updateExamButton();
  });
}

function updateExamButton() {
  document.getElementById('btn-reset-exam').classList.toggle('hidden', currentUser?.role !== 'student');
  const btn = document.getElementById('btn-exam');
  const done = localStorage.getItem(examKey());
  if (done) {
    btn.classList.add('exam-disabled');
    btn.innerHTML = '<span>✅</span> Đã làm bài';
  } else {
    btn.classList.remove('exam-disabled');
    btn.innerHTML = '<span>✍️</span> Làm bài kiểm tra';
  }
}

// ======== SUBJECT / LESSON PICKER ========
function examKey() {
  return 'exam_done_' + (currentUser?.id || '') + '_' + (LESSON?.id || '');
}

function renderSubjects() {
  document.getElementById('btn-builder').classList.toggle('hidden', currentUser?.role !== 'teacher');
  document.getElementById('btn-grading').classList.toggle('hidden', currentUser?.role !== 'teacher');
  document.getElementById('btn-official').classList.toggle('hidden', currentUser?.role !== 'student');
  document.getElementById('demo-note').classList.toggle('hidden', !isDemoMode());
  document.getElementById('subject-grid').innerHTML = SUBJECTS.map(s => {
    const n = LESSONS.filter(l => l.subject === s.id).length;
    return `<button class="subject-card" style="border-color:${s.color}" onclick="openSubject('${s.id}')">
      <span class="subject-icon">${s.icon}</span>
      <span class="subject-name" style="color:${s.color}">${s.name}</span>
      <span class="subject-count">${n} bài</span>
    </button>`;
  }).join('');
}

function openSubject(id) {
  currentSubject = SUBJECTS.find(s => s.id === id);
  goTo('screen-lessons');
}

function renderLessonList() {
  document.getElementById('lessons-title').textContent = currentSubject.name;
  const list = LESSONS.filter(l => l.subject === currentSubject.id).sort((a, b) => a.num - b.num);
  document.getElementById('lesson-list').innerHTML = list.map(l =>
    `<div class="lesson-card" onclick="openLesson('${l.id}')">
      <div class="lesson-num" style="background:${currentSubject.color}">${l.num}</div>
      <div>
        <div class="lesson-card-title">Bài ${l.num}: ${l.title}</div>
        <div class="lesson-card-sub">${l.chapter || ''}</div>
      </div>
      <span class="arrow">›</span>
    </div>`
  ).join('');
}

function openLesson(id) {
  LESSON = LESSONS.find(l => l.id === id);
  currentSlide = 0;
  Object.keys(reviewAnswered).forEach(k => delete reviewAnswered[k]);
  goTo('screen-home');
}

function renderLessonHome() {
  document.getElementById('home-lesson-title').textContent = `Bài ${LESSON.num}: ${LESSON.title}`;
  document.getElementById('home-lesson-sub').textContent = LESSON.chapter || '';
  document.getElementById('btn-bank').classList.toggle('hidden', currentUser?.role !== 'teacher');
  updateExamButton();
}

function renderDiagram(d) {
  if (!d) return '';
  if (d.kind === 'tree') {
    return `<div class="dg-tree">
      <div class="dg-center">${d.center}</div>
      <div class="dg-items">${d.items.map(it =>
        `<div class="dg-item"><div class="dg-icon">${it.icon || ''}</div><div class="dg-label">${it.label}</div>${it.sub ? `<div class="dg-sub">${it.sub}</div>` : ''}</div>`
      ).join('')}</div>
    </div>`;
  }
  if (d.kind === 'flow') {
    const hasLabel = d.rows.some(r => r.label);
    return `<div class="dg-flow ${hasLabel ? 'with-label' : ''}">${d.rows.map(r =>
      `${hasLabel ? `<div class="dg-rlabel">${r.label || ''}</div>` : ''}<div class="dg-from">${r.from}</div><div class="dg-arrow">➜</div><div class="dg-to">${r.to}</div>`
    ).join('')}</div>`;
  }
  if (d.kind === 'mindmap') {
    return `<div class="dg-tree">
      <div class="dg-center">${d.center}</div>
      <div class="dg-mm">${d.branches.map(b =>
        `<div class="dg-branch"><div class="dg-branch-head">${b.icon || ''} ${b.label}</div>
          <ul>${(b.children || []).map(c => `<li>${c}</li>`).join('')}</ul></div>`
      ).join('')}</div>
    </div>`;
  }
  if (d.kind === 'table') {
    return `<table class="dg-table"><thead><tr>${d.headers.map(h => `<th>${h}</th>`).join('')}</tr></thead>
      <tbody>${d.rows.map(r => `<tr>${r.map(c => `<td>${c}</td>`).join('')}</tr>`).join('')}</tbody></table>`;
  }
  if (d.kind === 'steps') {
    return `<div class="dg-steps">${d.steps.map((st, i) =>
      `<div class="dg-step"><div class="dg-step-num">${i + 1}</div><div class="dg-icon">${st.icon || ''}</div>
        <div class="dg-label">${st.title}</div>${st.text ? `<div class="dg-sub">${st.text}</div>` : ''}</div>`
    ).join('')}</div>`;
  }
  if (d.kind === 'chart') {
    const max = Math.max(...d.bars.map(b => b.value));
    return `<div class="dg-chart">${d.title ? `<div class="dg-chart-title">${d.title}</div>` : ''}${d.bars.map(b =>
      `<div class="dg-bar-row"><div class="dg-bar-label">${b.label}</div>
        <div class="dg-bar-track"><div class="dg-bar" style="width:${max ? (b.value / max * 100) : 0}%"></div></div>
        <div class="dg-bar-val">${b.value}${d.unit ? ' ' + d.unit : ''}</div></div>`
    ).join('')}</div>`;
  }
  return '';
}

// ======== SLIDES ========
function renderSlides() {
  const container = document.getElementById('slide-container');
  const slide = LESSON.slides[currentSlide];
  let html = '';

  if (slide.type === 'title') {
    html = `<div class="slide slide-type-title">
      <h2>${slide.title}</h2>
      <p>${slide.subtitle}</p>
    </div>`;
  } else if (slide.type === 'diagram') {
    const diagramSvg = renderDiagram(slide.diagram);
    html = `<div class="slide">
      <h3>${slide.title}</h3>
      <div class="slide-diagram">${diagramSvg}</div>
    </div>`;
  } else {
    html = `<div class="slide">
      <h3>${slide.title}</h3>
      ${slide.intro ? `<p style="margin-bottom:18px;color:var(--text2);font-size:1.1rem">${slide.intro}</p>` : ''}
      <ul>${slide.bullets.map(b => `<li>${b}</li>`).join('')}</ul>
    </div>`;
  }

  container.innerHTML = html;
  document.getElementById('slide-title').textContent = slide.title || 'Bài giảng';
  document.getElementById('slide-counter').textContent = `${currentSlide + 1}/${LESSON.slides.length}`;
  document.getElementById('btn-prev').disabled = currentSlide === 0;
  document.getElementById('btn-next').disabled = currentSlide === LESSON.slides.length - 1;

  const dots = document.getElementById('slide-dots');
  dots.innerHTML = LESSON.slides.map((_, i) =>
    `<div class="dot ${i === currentSlide ? 'active' : ''}" onclick="goToSlide(${i})"></div>`
  ).join('');
}

function prevSlide() { if (currentSlide > 0) { currentSlide--; renderSlides(); } }
function nextSlide() { if (currentSlide < LESSON.slides.length - 1) { currentSlide++; renderSlides(); } }
function goToSlide(i) { currentSlide = i; renderSlides(); }

// ======== SUMMARY (paginated) ========
function renderSummary() {
  const page = LESSON.summary_pages[summaryPage];
  const el = document.getElementById('summary-content');

  let html = `<h3 style="font-size:1.3rem;color:#7dd3fc;margin-bottom:20px">${page.title}</h3>`;
  html += page.items.map(item =>
    `<div class="summary-item">
      <div class="summary-num">${item.icon}</div>
      <div class="summary-text">${item.text}</div>
    </div>`
  ).join('');

  if (page.diagram) {
    html += `<div class="summary-diagram">${renderDiagram(page.diagram)}</div>`;
  }

  el.innerHTML = html;

  document.getElementById('btn-sum-prev').disabled = summaryPage === 0;
  document.getElementById('btn-sum-next').disabled = summaryPage === LESSON.summary_pages.length - 1;
  document.getElementById('sum-counter').textContent = `${summaryPage + 1}/${LESSON.summary_pages.length}`;
}

function prevSummary() { if (summaryPage > 0) { summaryPage--; renderSummary(); } }
function nextSummary() { if (summaryPage < LESSON.summary_pages.length - 1) { summaryPage++; renderSummary(); } }

// ======== REVIEW (instant feedback) ========
const reviewAnswered = {};

function renderReview() {
  const el = document.getElementById('review-content');
  el.innerHTML = LESSON.review.map((q, qi) => {
    const letters = ['A', 'B', 'C', 'D'];
    const answered = reviewAnswered[qi] !== undefined;
    const sel = reviewAnswered[qi];

    return `<div class="question-card" id="review-q-${qi}">
      <div class="question-num">Câu ${qi + 1} / ${LESSON.review.length}</div>
      <div class="question-text">${q.text}</div>
      <div class="options">
        ${q.options.map((opt, oi) => {
          let cls = '';
          let disabled = '';
          if (answered) {
            disabled = 'style="pointer-events:none"';
            if (oi === q.answer) cls = 'correct';
            else if (oi === sel) cls = 'wrong';
          }
          return `<button class="option-btn ${cls}" onclick="selectReview(${qi},${oi})" data-q="${qi}" data-o="${oi}" ${disabled}>
            <div class="option-letter">${letters[oi]}</div>
            <span>${opt}</span>
          </button>`;
        }).join('')}
      </div>
      <div class="explain-box ${answered ? 'show' : ''}" id="review-explain-${qi}">${q.explain}</div>
    </div>`;
  }).join('');

  updateReviewScore();
}

function selectReview(qi, oi) {
  if (reviewAnswered[qi] !== undefined) return;
  reviewAnswered[qi] = oi;

  const q = LESSON.review[qi];
  document.querySelectorAll(`[data-q="${qi}"]`).forEach(btn => {
    const o = parseInt(btn.dataset.o);
    if (o === q.answer) btn.classList.add('correct');
    else if (o === oi) btn.classList.add('wrong');
    btn.style.pointerEvents = 'none';
  });
  document.getElementById(`review-explain-${qi}`).classList.add('show');
  updateReviewScore();
}

function updateReviewScore() {
  const total = LESSON.review.length;
  const answered = Object.keys(reviewAnswered).length;
  let correct = 0;
  for (const qi in reviewAnswered) {
    if (reviewAnswered[qi] === LESSON.review[qi].answer) correct++;
  }
  if (answered > 0) {
    document.getElementById('review-score').textContent = `${correct}/${answered}`;
  } else {
    document.getElementById('review-score').textContent = '';
  }
}

function resetReview() {
  Object.keys(reviewAnswered).forEach(k => delete reviewAnswered[k]);
  renderReview();
}

// ======== EXAM ========
function startExam() {
  if (!currentUser || currentUser.role !== 'student') {
    showModal('Chỉ học sinh mới có thể làm bài kiểm tra.', null);
    return;
  }
  const done = localStorage.getItem(examKey());
  if (done) {
    showModal('Bạn đã làm bài kiểm tra rồi. Mỗi mã chỉ được làm 1 lần.', null);
    return;
  }

  showModal(
    `Bạn sắp bắt đầu bài kiểm tra ${EXAM_DURATION_MIN} phút.\n\n⚠️ Lưu ý:\n• Không được chuyển tab hoặc thoát app\n• Vi phạm lần 1: cảnh báo\n• Vi phạm lần 2: bài tự nộp và bị khoá\n• Mỗi mã chỉ làm 1 lần\n\nBắt đầu?`,
    () => { beginExam(); }
  );
}

function beginExam(questions, durationMin, official) {
  officialExam = official || null;
  examDurationMin = durationMin || EXAM_DURATION_MIN;
  examQuestions = questions || pickExamQuestions(EXAM_QUESTION_COUNT);
  examAnswers = {};
  examStartTime = new Date();
  focusLossCount = 0;
  examLocked = false;
  examSubmitted = false;
  examActive = true;

  document.getElementById('exam-warning').classList.add('hidden');
  renderExam();
  goTo('screen-exam');
  startTimer();
}

function pickExamQuestions(count) {
  const shuffled = [...LESSON.bank].sort(() => Math.random() - 0.5);
  return shuffled.slice(0, Math.min(count, shuffled.length));
}

function renderExam() {
  const el = document.getElementById('exam-content');
  const letters = ['A', 'B', 'C', 'D', 'E', 'F'];

  el.innerHTML = examQuestions.map((q, qi) => {
    let badge = '', inputHtml = '';

    if (q.type === 'single') {
      badge = '<span class="question-type-badge badge-single">Trắc nghiệm</span>';
      inputHtml = `<div class="options">${q.options.map((opt, oi) =>
        `<button class="option-btn" onclick="selectExam(${qi},${oi},'single')" data-eq="${qi}" data-eo="${oi}">
          <div class="option-letter">${letters[oi]}</div><span>${opt}</span>
        </button>`
      ).join('')}</div>`;
    } else if (q.type === 'multi') {
      badge = '<span class="question-type-badge badge-multi">Nhiều đáp án</span>';
      inputHtml = `<div class="options">${q.options.map((opt, oi) =>
        `<button class="option-btn" onclick="selectExam(${qi},${oi},'multi')" data-eq="${qi}" data-eo="${oi}">
          <div class="checkbox-mark"></div><span>${opt}</span>
        </button>`
      ).join('')}</div>`;
    } else if (q.type === 'fill') {
      badge = '<span class="question-type-badge badge-fill">Điền chỗ trống</span>';
      inputHtml = `<input class="fill-input" placeholder="Nhập đáp án..." oninput="fillExam(${qi},this.value)" data-eq="${qi}">`;
    } else if (q.type === 'essay') {
      badge = '<span class="question-type-badge badge-essay">Tự luận</span>';
      inputHtml = `<textarea class="essay-textarea" placeholder="Viết câu trả lời..." oninput="fillExam(${qi},this.value)" data-eq="${qi}"></textarea>`;
    }

    return `<div class="question-card">
      <div class="question-num">Câu ${qi + 1} <span style="color:var(--text2);font-weight:400">(${q.points} điểm)</span></div>
      ${badge}
      <div class="question-text">${q.text}</div>
      ${inputHtml}
    </div>`;
  }).join('');

  updateExamProgress();
}

function selectExam(qi, oi, type) {
  if (examLocked || examSubmitted) return;

  if (type === 'single') {
    examAnswers[qi] = oi;
    document.querySelectorAll(`[data-eq="${qi}"]`).forEach(btn => {
      btn.classList.toggle('selected', parseInt(btn.dataset.eo) === oi);
    });
  } else if (type === 'multi') {
    if (!examAnswers[qi]) examAnswers[qi] = [];
    const idx = examAnswers[qi].indexOf(oi);
    if (idx >= 0) examAnswers[qi].splice(idx, 1);
    else examAnswers[qi].push(oi);
    document.querySelectorAll(`[data-eq="${qi}"]`).forEach(btn => {
      const o = parseInt(btn.dataset.eo);
      btn.classList.toggle('selected', examAnswers[qi].includes(o));
    });
  }
  updateExamProgress();
}

function fillExam(qi, val) {
  if (examLocked || examSubmitted) return;
  examAnswers[qi] = val;
  updateExamProgress();
}

function updateExamProgress() {
  let answered = 0;
  examQuestions.forEach((_, qi) => {
    const a = examAnswers[qi];
    if (a !== undefined && a !== '' && (!Array.isArray(a) || a.length > 0)) answered++;
  });
  document.getElementById('exam-progress').textContent = `${answered}/${examQuestions.length} câu đã trả lời`;
}

// ======== TIMER ========
function startTimer() {
  const endTime = new Date(examStartTime.getTime() + examDurationMin * 60 * 1000);

  examTimerId = setInterval(() => {
    const now = new Date();
    const diff = endTime - now;
    if (diff <= 0) {
      clearInterval(examTimerId);
      submitExam(true);
      return;
    }
    const min = Math.floor(diff / 60000);
    const sec = Math.floor((diff % 60000) / 1000);
    document.getElementById('exam-timer').textContent =
      `${String(min).padStart(2, '0')}:${String(sec).padStart(2, '0')}`;

    if (diff < 60000) {
      document.getElementById('exam-timer').style.animation = 'pulse 1s infinite';
    }
  }, 1000);
}

// ======== SUBMIT ========
function confirmExitExam() {
  showModal('Bạn muốn thoát? Bài làm sẽ được tự động nộp.', () => submitExam(false));
}

function confirmSubmitExam() {
  let answered = 0;
  examQuestions.forEach((_, qi) => {
    const a = examAnswers[qi];
    if (a !== undefined && a !== '' && (!Array.isArray(a) || a.length > 0)) answered++;
  });

  const unanswered = examQuestions.length - answered;
  const msg = unanswered > 0
    ? `Bạn còn ${unanswered} câu chưa trả lời. Vẫn nộp bài?`
    : 'Nộp bài kiểm tra?';
  showModal(msg, () => submitExam(false));
}

function lockAndSubmitExam() {
  examLocked = true;
  examActive = false;
  clearInterval(examTimerId);
  if (officialExam) {
    examSubmitted = true;
    document.getElementById('btn-locked-next').onclick = () => goTo('screen-submitted');
    document.getElementById('btn-locked-next').textContent = 'Xem trạng thái nộp bài';
    goTo('screen-locked');
    submitOfficial();
    return;
  }
  document.getElementById('btn-locked-next').onclick = () => goTo('screen-result');
  document.getElementById('btn-locked-next').textContent = 'Xem kết quả';
  const result = gradeExam();
  saveResult(result);
  goTo('screen-locked');
}

function submitExam(timeout) {
  if (examSubmitted) return;
  examSubmitted = true;
  examActive = false;
  clearInterval(examTimerId);
  if (officialExam) {
    goTo('screen-submitted');
    submitOfficial();
    return;
  }
  const result = gradeExam();
  saveResult(result);
  renderResult(result, timeout);
  goTo('screen-result');
}

function gradeExam() {
  let totalPoints = 0;
  let earnedPoints = 0;
  const perQuestion = {};

  examQuestions.forEach((q, qi) => {
    totalPoints += q.points;
    const userAns = examAnswers[qi];
    let score = 0;

    if (q.type === 'single') {
      if (userAns === q.answer) score = q.points;
    } else if (q.type === 'multi') {
      if (Array.isArray(userAns) && Array.isArray(q.answer)) {
        const correct = [...q.answer].sort().join(',');
        const user = [...userAns].sort().join(',');
        if (correct === user) score = q.points;
      }
    } else if (q.type === 'fill') {
      if (typeof userAns === 'string') {
        const normalized = userAns.trim().toLowerCase();
        if (q.answer.includes(normalized)) score = q.points;
      }
    } else if (q.type === 'essay') {
      score = -1;
    }

    perQuestion[q.id] = score;
    if (score > 0) earnedPoints += score;
  });

  const scale10 = totalPoints > 0 ? Math.round((earnedPoints / totalPoints) * 10 * 10) / 10 : 0;

  return {
    student: currentUser,
    examQuestions,
    answers: examAnswers,
    perQuestion,
    earned: earnedPoints,
    total: totalPoints,
    score10: scale10,
    focusLosses: focusLossCount,
    startedAt: examStartTime.toISOString(),
    submittedAt: new Date().toISOString(),
    locked: examLocked
  };
}

function saveResult(result) {
  localStorage.setItem(examKey(), JSON.stringify(result));
  localStorage.setItem('last_result', JSON.stringify(result));
  updateExamButton();
}

function renderResult(result, timeout) {
  const el = document.getElementById('result-content');
  const letters = ['A', 'B', 'C', 'D', 'E', 'F'];

  let metaHtml = `<span class="result-tag">⏱ ${formatDuration(result.startedAt, result.submittedAt)}</span>`;
  if (result.focusLosses > 0) {
    metaHtml += `<span class="result-tag warn">⚠️ Mất focus: ${result.focusLosses} lần</span>`;
  }
  if (timeout) metaHtml += `<span class="result-tag warn">⏰ Hết giờ</span>`;
  if (result.locked) metaHtml += `<span class="result-tag warn">🔒 Bị khoá</span>`;

  let hasEssay = false;
  let detailHtml = '';

  result.examQuestions.forEach((q, qi) => {
    const userAns = result.answers[qi];
    const qScore = result.perQuestion[q.id];
    const isEssay = q.type === 'essay';
    if (isEssay) hasEssay = true;

    let ansHtml = '';
    if (q.type === 'single') {
      ansHtml = q.options.map((opt, oi) => {
        let cls = '';
        if (oi === q.answer) cls = 'correct';
        else if (oi === userAns) cls = 'wrong';
        return `<div class="option-btn ${cls}" style="pointer-events:none">
          <div class="option-letter">${letters[oi]}</div><span>${opt}</span>
        </div>`;
      }).join('');
    } else if (q.type === 'multi') {
      ansHtml = q.options.map((opt, oi) => {
        let cls = '';
        if (q.answer.includes(oi)) cls = 'correct';
        else if (Array.isArray(userAns) && userAns.includes(oi)) cls = 'wrong';
        return `<div class="option-btn ${cls}" style="pointer-events:none">
          <div class="checkbox-mark">${q.answer.includes(oi) ? '✓' : ''}</div><span>${opt}</span>
        </div>`;
      }).join('');
    } else if (q.type === 'fill') {
      const correct = qScore > 0;
      ansHtml = `<div style="padding:14px 18px;border-radius:12px;background:${correct ? 'var(--green-bg)' : 'var(--red-bg)'};border:2px solid ${correct ? 'var(--green)' : 'var(--red)'};font-size:1.1rem">
        Đáp án của bạn: <b>${userAns || '(chưa trả lời)'}</b>
        ${!correct ? `<br>Đáp án đúng: <b>${q.answer[0]}</b>` : ''}
      </div>`;
    } else if (q.type === 'essay') {
      ansHtml = `<div style="padding:14px 18px;border-radius:12px;background:var(--bg);border:2px solid var(--border);font-size:1.1rem">
        <div style="color:var(--text2);font-size:0.95rem;margin-bottom:8px">Bài làm:</div>
        ${userAns || '<i style="color:var(--text2)">(chưa trả lời)</i>'}
      </div>
      <div style="margin-top:12px;padding:14px 18px;border-radius:12px;background:#0c1a2e;border-left:4px solid var(--primary);font-size:1.05rem">
        <div style="color:var(--primary);font-weight:700;margin-bottom:8px">Đáp án mẫu:</div>
        ${q.answer}
      </div>`;
    }

    const scoreColor = isEssay ? 'var(--yellow)' : (qScore > 0 ? 'var(--green)' : 'var(--red)');
    const scoreText = isEssay ? 'Chấm tay' : `${qScore}/${q.points}`;

    detailHtml += `<div class="question-card">
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px">
        <div class="question-num">Câu ${qi + 1}</div>
        <span style="color:${scoreColor};font-weight:700;font-size:1.05rem">${scoreText}</span>
      </div>
      <div class="question-text">${q.text}</div>
      <div class="options" style="pointer-events:none">${ansHtml}</div>
    </div>`;
  });

  el.innerHTML = `
    <div class="result-header">
      <div class="result-score">${result.score10}</div>
      <div class="result-label">điểm / 10${hasEssay ? ' (chưa tính tự luận)' : ''}</div>
      <div class="result-meta">${metaHtml}</div>
    </div>
    <div style="margin-top:20px">${detailHtml}</div>
  `;
}

function formatDuration(start, end) {
  const ms = new Date(end) - new Date(start);
  const min = Math.floor(ms / 60000);
  const sec = Math.floor((ms % 60000) / 1000);
  return `${min} phút ${sec} giây`;
}

// ======== OFFICIAL EXAM (from published package) ========
function studentFileName(subject) {
  return `${currentUser.class}_${subject}_${currentUser.phone}.json`;
}

async function renderOfficialList() {
  const el = document.getElementById('official-list');
  if (localStorage.getItem('pending_submission')) {
    el.innerHTML = `<div class="official-card"><div class="info"><div class="t">Có bài làm chưa gửi được</div>
      <div class="s">Bài đã làm xong nhưng lúc nộp bị mất mạng.</div></div>
      <button class="btn-primary" onclick="goTo('screen-submitted'); sendPending();">Gửi lại bài</button></div>`;
    return;
  }
  el.innerHTML = '<div class="muted-box">Đang tải danh sách bài kiểm tra...</div>';
  try {
    const { list } = await api('listActive', { cls: currentUser.class });
    if (!list.length) {
      el.innerHTML = `<div class="muted-box">Lớp ${currentUser.class.toUpperCase()} chưa có bài kiểm tra nào được phát.</div>`;
      return;
    }
    const rows = await Promise.all(list.map(async m => {
      const { submitted } = await api('status', { examSetId: m.examSetId, fileName: studentFileName(m.subject) });
      return { m, submitted };
    }));
    el.innerHTML = rows.map(({ m, submitted }) => `<div class="official-card">
      <div class="info"><div class="t">${m.title}</div>
        <div class="s">${m.durationMin} phút · mã đề ${m.examSetId}</div></div>
      ${submitted
        ? '<span class="gr-badge gr-ok">Đã nộp</span>'
        : `<button class="btn-primary" onclick="startOfficialExam('${m.examSetId}')">Làm bài</button>`}
    </div>`).join('');
  } catch (err) {
    el.innerHTML = `<div class="muted-box">${apiErrorText(err)}</div>`;
  }
}

async function startOfficialExam(examSetId) {
  let pkg;
  try {
    pkg = (await api('getPackage', { examSetId })).package;
  } catch (err) {
    showModal(apiErrorText(err), null);
    return;
  }
  showModal(
    `${pkg.title}\nThời gian: ${pkg.durationMin} phút.\n\n⚠️ Lưu ý:\n• Không được chuyển tab hoặc thoát app\n• Vi phạm lần 1: cảnh báo\n• Vi phạm lần 2: bài tự nộp và bị khoá\n• Mỗi mã chỉ làm và nộp 1 lần\n\nBắt đầu?`,
    () => {
      const exam = pkg.exams[Math.floor(Math.random() * pkg.exams.length)];
      beginExam(exam.questions, pkg.durationMin, { examSetId: pkg.examSetId, examId: exam.examId, subject: pkg.subject });
    }
  );
}

function buildSubmission() {
  const answers = {};
  examQuestions.forEach((q, qi) => {
    const a = examAnswers[qi];
    if (a === undefined || a === '' || (Array.isArray(a) && !a.length)) return;
    answers[q.id] = Array.isArray(a) ? [...a].sort((x, y) => x - y) : a;
  });
  return {
    examSetId: officialExam.examSetId,
    fileName: studentFileName(officialExam.subject),
    submission: {
      student: { name: currentUser.name, class: currentUser.class, subject: officialExam.subject, phone: currentUser.phone },
      examId: officialExam.examId,
      startedAt: examStartTime.toISOString(),
      submittedAt: new Date().toISOString(),
      focusLosses: focusLossCount,
      locked: examLocked,
      answers
    }
  };
}

async function submitOfficial() {
  const payload = buildSubmission();
  localStorage.setItem('pending_submission', JSON.stringify(payload));
  await sendPending();
}

async function sendPending() {
  const raw = localStorage.getItem('pending_submission');
  if (!raw) return;
  const payload = JSON.parse(raw);
  const title = document.getElementById('submitted-title');
  const msg = document.getElementById('submitted-msg');
  const icon = document.getElementById('submitted-icon');
  const retry = document.getElementById('btn-retry-submit');
  icon.textContent = '⏳'; title.textContent = 'Đang gửi bài...'; title.style.color = 'var(--text)';
  msg.textContent = 'Vui lòng không đóng ứng dụng.'; retry.classList.add('hidden');
  try {
    const res = await api('submit', payload);
    localStorage.removeItem('pending_submission');
    icon.textContent = '✅'; title.textContent = 'Đã nộp bài thành công'; title.style.color = 'var(--green)';
    msg.textContent = `Máy chủ đã nhận bài lúc ${new Date(res.receivedAt).toLocaleString('vi-VN')}. Giáo viên sẽ chấm và thông báo điểm.`;
  } catch (err) {
    if (err.message === 'duplicate') {
      localStorage.removeItem('pending_submission');
      icon.textContent = '⚠️'; title.textContent = 'Bài không được nhận'; title.style.color = 'var(--yellow)';
      msg.textContent = apiErrorText(err);
      return;
    }
    icon.textContent = '📶'; title.textContent = 'Chưa gửi được bài'; title.style.color = 'var(--red)';
    msg.textContent = `${apiErrorText(err)}\nBài làm đã được lưu trên máy. Kiểm tra mạng rồi bấm "Gửi lại bài".`;
    retry.classList.remove('hidden');
  }
}

function retrySubmit() { sendPending(); }

// ======== MODAL ========
function showModal(msg, onOk) {
  document.getElementById('modal-msg').textContent = msg;
  document.getElementById('modal').classList.remove('hidden');
  const okBtn = document.getElementById('modal-ok');
  const cancelBtn = document.getElementById('modal-cancel');

  if (onOk) {
    cancelBtn.classList.remove('hidden');
    okBtn.onclick = () => { closeModal(); onOk(); };
  } else {
    cancelBtn.classList.add('hidden');
    okBtn.onclick = closeModal;
  }
}

function closeModal() {
  document.getElementById('modal').classList.add('hidden');
}

// ======== INIT ========
document.addEventListener('keydown', e => {
  if (document.querySelector('#screen-lesson.active')) {
    if (e.key === 'ArrowLeft') prevSlide();
    if (e.key === 'ArrowRight') nextSlide();
  }
  if (document.querySelector('#screen-summary.active')) {
    if (e.key === 'ArrowLeft') prevSummary();
    if (e.key === 'ArrowRight') nextSummary();
  }
});
