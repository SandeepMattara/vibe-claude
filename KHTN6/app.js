let currentUser = null;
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

  if (screenId === 'screen-lesson') renderSlides();
  if (screenId === 'screen-summary') { summaryPage = 0; renderSummary(); }
  if (screenId === 'screen-review') renderReview();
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
  goTo('screen-home');
  return false;
}

function loginTeacher(e) {
  e.preventDefault();
  const code = document.getElementById('inp-teacher-code').value.trim();
  if (code !== TEACHER_CODE) {
    showModal('Mã giáo viên không đúng!', null);
    return false;
  }
  currentUser = { role: 'teacher', name: 'Giáo viên' };
  document.getElementById('user-badge').textContent = 'GV';
  updateExamButton();
  goTo('screen-home');
  return false;
}

function quickLoginStudent() {
  currentUser = { role: 'student', name: 'Nguyen Van A', class: '6a1', phone: '0901234567', id: '6a1_khtn_0901234567' };
  document.getElementById('user-badge').textContent = 'HS: Nguyen Van A';
  updateExamButton();
  goTo('screen-home');
}

function quickLoginTeacher() {
  currentUser = { role: 'teacher', name: 'Giáo viên' };
  document.getElementById('user-badge').textContent = 'GV';
  updateExamButton();
  goTo('screen-home');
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
    localStorage.removeItem('exam_done_' + currentUser.id);
    updateExamButton();
  });
}

function updateExamButton() {
  document.getElementById('btn-reset-exam').classList.toggle('hidden', currentUser?.role !== 'student');
  const btn = document.getElementById('btn-exam');
  const done = localStorage.getItem('exam_done_' + (currentUser?.id || ''));
  if (done) {
    btn.classList.add('exam-disabled');
    btn.innerHTML = '<span>✅</span> Đã làm bài';
  } else {
    btn.classList.remove('exam-disabled');
    btn.innerHTML = '<span>✍️</span> Làm bài kiểm tra';
  }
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
    const diagramSvg = DIAGRAMS[slide.diagram] || '';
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

  if (page.diagram && DIAGRAMS[page.diagram]) {
    html += `<div class="summary-diagram">${DIAGRAMS[page.diagram]}</div>`;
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
  const done = localStorage.getItem('exam_done_' + currentUser.id);
  if (done) {
    showModal('Bạn đã làm bài kiểm tra rồi. Mỗi mã chỉ được làm 1 lần.', null);
    return;
  }

  showModal(
    `Bạn sắp bắt đầu bài kiểm tra ${EXAM_DURATION_MIN} phút.\n\n⚠️ Lưu ý:\n• Không được chuyển tab hoặc thoát app\n• Vi phạm lần 1: cảnh báo\n• Vi phạm lần 2: bài tự nộp và bị khoá\n• Mỗi mã chỉ làm 1 lần\n\nBắt đầu?`,
    () => { beginExam(); }
  );
}

function beginExam() {
  examQuestions = pickExamQuestions(EXAM_QUESTION_COUNT);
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
  const shuffled = [...EXAM_BANK].sort(() => Math.random() - 0.5);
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
  const endTime = new Date(examStartTime.getTime() + EXAM_DURATION_MIN * 60 * 1000);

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
  const result = gradeExam();
  saveResult(result);
  goTo('screen-locked');
}

function submitExam(timeout) {
  if (examSubmitted) return;
  examSubmitted = true;
  examActive = false;
  clearInterval(examTimerId);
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
  localStorage.setItem('exam_done_' + currentUser.id, JSON.stringify(result));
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
