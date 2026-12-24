// ======== GỌI TÊN TRẢ BÀI ========
// Lưu theo lớp trong localStorage 'picker_<uid>': { called: [{i, name, at, score, mode}] }
let pkUid = null, pkRolling = false, pkMode = null;

const PK_MODES = [
  { id: 'slot',  ic: '🎰', c: '#3b82f6', nm: 'Máy quay số',     ds: 'Tên chạy thật nhanh rồi chậm dần, dừng lại ở một bạn.' },
  { id: 'wheel', ic: '🎡', c: '#f59e0b', nm: 'Vòng quay',       ds: 'Vòng quay chia ô theo tên cả lớp, kim dừng ở ô nào gọi bạn đó.' },
  { id: 'cards', ic: '🃏', c: '#8b5cf6', nm: 'Lật thẻ bí mật',  ds: 'Thẻ úp chớp ngẫu nhiên một hồi, rồi lật thẻ cuối cùng ra tên.' },
  { id: 'bomb',  ic: '💣', c: '#ef4444', nm: 'Chuyền bom',      ds: 'Bom nhảy ngẫu nhiên qua tên cả lớp, chậm dần rồi nổ ở bạn cuối cùng.' },
  { id: 'rocket', ic: '🚀', c: '#f97316', nm: 'Phóng tên lửa',   ds: 'Đếm ngược 3-2-1, tên lửa cả lớp bay lên hạ xuống, chiếc bay cao nhất được gọi.' },
  { id: 'tube',  ic: '🧪', c: '#22c55e', nm: 'Ống nghiệm',      ds: 'Tên sủi lên thành bọt khí, sủi mạnh dần rồi một bọt nổ “bùm” ra tên.' },
  { id: 'micro', ic: '🔬', c: '#a855f7', nm: 'Kính hiển vi',    ds: 'Tên trôi mờ như tế bào dưới kính, chỉnh nét dần rồi rõ hẳn ở một bạn.' },
  { id: 'solar', ic: '🪐', c: '#eab308', nm: 'Hệ Mặt Trời',     ds: 'Tên là hành tinh quay quanh Mặt Trời, chậm dần, dừng ở vạch sáng thì được gọi.' },
  { id: 'magnet', ic: '🧲', c: '#e11d48', nm: 'Nam châm',        ds: 'Nam châm lướt qua hút thử vài tên rồi nhả, cuối cùng hút dính một bạn.' },
];

function pkState() { return JSON.parse(localStorage.getItem('picker_' + pkUid) || '{"called":[]}'); }
function pkSave(st) { localStorage.setItem('picker_' + pkUid, JSON.stringify(st)); }
function pkStudents() {
  const c = loadClasses()[pkUid];
  return c ? c.students.map((s, i) => ({ ...s, i })).filter(s => (s.name || '').trim()) : [];
}
const pkSleep = ms => new Promise(r => setTimeout(r, ms));
const pkShuffle = a => { a = a.slice(); for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
const pkShort = n => { const w = n.trim().split(/\s+/); return w.length > 2 ? w.slice(-2).join(' ') : n; };

function openPicker(uid) {
  const list = Object.values(loadClasses()).sort((a, b) => (b.updatedAt || '').localeCompare(a.updatedAt || ''));
  if (!list.length) { showModal('Chưa có danh sách lớp. Vào "👥 Danh sách lớp" để nhập từ Excel trước.'); return; }
  pkUid = uid && loadClasses()[uid] ? uid : (pkUid && loadClasses()[pkUid] ? pkUid : list[0].uid);
  document.getElementById('pk-class').innerHTML = list.map(c =>
    `<option value="${c.uid}" ${c.uid === pkUid ? 'selected' : ''}>Lớp ${escapeHtml(c.name)} (${c.students.length})</option>`).join('');
  goTo('screen-picker');
  showPickerModes();
}

function showPickerModes() {
  if (pkRolling) return;
  pkMode = null;
  document.getElementById('pk-modes').innerHTML = PK_MODES.map(m => `<button class="pk-mode" style="--c:${m.c}" onclick="choosePickerMode('${m.id}')">
      <div class="ic">${m.ic}</div><div class="nm">${m.nm}</div><div class="ds">${m.ds}</div></button>`).join('');
  document.getElementById('pk-modes').classList.remove('hidden');
  document.getElementById('pk-play').classList.add('hidden');
  renderPickerHistory();
}

function choosePickerMode(id) {
  pkMode = PK_MODES.find(m => m.id === id);
  document.getElementById('pk-modes').classList.add('hidden');
  document.getElementById('pk-play').classList.remove('hidden');
  document.getElementById('pk-mode-title').textContent = pkMode.ic + ' ' + pkMode.nm;
  pkPrepare();
}

function pickerClassChanged() {
  if (pkRolling) return;
  pkUid = document.getElementById('pk-class').value;
  if (pkMode) pkPrepare(); else renderPickerHistory();
}

function pkPool() {
  const all = pkStudents();
  if (!document.getElementById('pk-norepeat').checked) return all;
  const done = new Set(pkState().called.map(c => c.i));
  return all.filter(s => !done.has(s.i));
}

// Vẽ trạng thái chờ của từng kiểu
function pkPrepare() {
  const st = document.getElementById('pk-stage');
  st.innerHTML = ''; st.onclick = null;
  document.getElementById('pk-result').textContent = '';
  const btn = document.getElementById('pk-spin');
  btn.textContent = { slot: '🎰 Quay', cards: '🃏 Chọn thẻ', wheel: '🎡 Quay', bomb: '💣 Châm ngòi', rocket: '🚀 Phóng', tube: '🧪 Đun nóng', micro: '🔬 Soi kính', solar: '🪐 Quay', magnet: '🧲 Hút tên' }[pkMode.id] || '';
  const pool = pkPool();
  if (pkMode.id === 'slot') st.innerHTML = '<div class="pk-name" id="pk-name">Bấm “Quay” để gọi tên</div><div class="pk-sub" id="pk-sub"></div>';
  if (pkMode.id === 'wheel') { st.innerHTML = '<div class="pk-wheelbox"><canvas id="pk-wheel" width="800" height="800"></canvas><div class="pk-pointer"></div></div>'; pkDrawWheel(pool, 0); }
  if (PKX[pkMode.id]) PKX[pkMode.id].prep(st, pool);
  if (pkMode.id === 'bomb') st.innerHTML = `<div style="text-align:center;width:100%"><div class="pk-bomb">💣</div><div class="pk-chips">${pool.map(s => `<span class="pk-chip">${escapeHtml(pkShort(s.name))}</span>`).join('')}</div></div>`;
  if (pkMode.id === 'cards') {
    const order = pkShuffle(pool);
    st.innerHTML = `<div class="pk-cards">${order.map((s, k) => `<div class="pk-card" data-i="${s.i}"><div class="in"><div class="f">${k + 1}</div><div class="b">${escapeHtml(pkShort(s.name))}</div></div></div>`).join('')}</div>`;
      }
  if (!pool.length) document.getElementById('pk-result').textContent = 'Cả lớp đã được gọi hết — bấm “Làm lại từ đầu”.';
  renderPickerHistory();
}

async function spinPicker() {
  if (pkRolling || !pkMode) return;
  const pool = pkPool();
  if (!pool.length) {
    showModal('Cả lớp đã được gọi hết. Bắt đầu lượt mới?', () => { resetPicker(true); spinPicker(); });
    return;
  }
  const winner = pool[Math.floor(Math.random() * pool.length)];
  pkRolling = true; document.getElementById('pk-spin').disabled = true;
  document.getElementById('pk-result').textContent = '';
  try {
    const run = ({ slot: pkSlot, wheel: pkWheel, cards: pkCards, bomb: pkBomb })[pkMode.id] || PKX[pkMode.id].run;
    await run(pool, winner);
  }
  finally { pkRolling = false; document.getElementById('pk-spin').disabled = false; }
  pkFinish(winner);
}

function pkFinish(winner) {
  const r = document.getElementById('pk-result');
  r.textContent = '🎉 ' + winner.name; r.classList.remove('pop'); void r.offsetWidth; r.classList.add('pop');
  const st = pkState();
  st.called.unshift({ i: winner.i, name: winner.name, at: new Date().toISOString(), score: '', mode: pkMode.nm });
  pkSave(st);
  renderPickerHistory();
}

// 1. Máy quay số
async function pkSlot(pool, winner) {
  const all = pkStudents(), el = document.getElementById('pk-name'), sub = document.getElementById('pk-sub');
  el.className = 'pk-name rolling'; sub.textContent = '';
  let delay = 40, t = 0;
  while (t < 2600) { el.textContent = all[Math.floor(Math.random() * all.length)].name; await pkSleep(delay); t += delay; delay *= 1.12; }
  el.textContent = winner.name; el.className = 'pk-name win';
  sub.textContent = [winner.gender, winner.dob].filter(Boolean).join(' · ');
}

// 2. Vòng quay
const PK_COLORS = ['#ef4444', '#f59e0b', '#10b981', '#3b82f6', '#8b5cf6', '#ec4899', '#14b8a6', '#f97316'];
function pkDrawWheel(pool, rot) {
  const cv = document.getElementById('pk-wheel'); if (!cv) return;
  const g = cv.getContext('2d'), n = Math.max(pool.length, 1), R = 390, seg = 2 * Math.PI / n;
  g.clearRect(0, 0, 800, 800); g.save(); g.translate(400, 400); g.rotate(rot);
  for (let k = 0; k < n; k++) {
    g.beginPath(); g.moveTo(0, 0); g.arc(0, 0, R, k * seg, (k + 1) * seg); g.closePath();
    g.fillStyle = PK_COLORS[k % PK_COLORS.length]; g.fill(); g.strokeStyle = '#0f172a'; g.lineWidth = 2; g.stroke();
    if (!pool[k]) continue;
    g.save(); g.rotate(k * seg + seg / 2); g.fillStyle = '#fff'; g.textAlign = 'right'; g.textBaseline = 'middle';
    g.font = `bold ${Math.max(12, Math.min(30, 600 / n))}px sans-serif`; g.fillText(pkShort(pool[k].name), R - 16, 0); g.restore();
  }
  g.restore();
  g.beginPath(); g.arc(400, 400, 40, 0, 2 * Math.PI); g.fillStyle = '#0f172a'; g.fill(); g.strokeStyle = '#fbbf24'; g.lineWidth = 6; g.stroke();
}
function pkWheel(pool, winner) {
  const n = pool.length, seg = 2 * Math.PI / n, k = pool.indexOf(winner);
  // Kim ở trên cùng (-90°): xoay sao cho giữa ô k nằm dưới kim
  const target = -Math.PI / 2 - (k * seg + seg / 2) + (Math.random() - .5) * seg * .7 + 2 * Math.PI * 7;
  const dur = 5000, t0 = performance.now();
  return new Promise(res => {
    const f = now => {
      const p = Math.min((now - t0) / dur, 1), e = 1 - Math.pow(1 - p, 4);
      pkDrawWheel(pool, target * e);
      p < 1 ? requestAnimationFrame(f) : res();
    };
    requestAnimationFrame(f);
  });
}

// 4. Lật thẻ bí mật: thẻ chớp ngẫu nhiên, chậm dần rồi lật thẻ cuối cùng
async function pkCards(pool, winner) {
  pkPrepare(); // xếp lại thẻ úp cho lượt mới
  const cards = [...document.querySelectorAll('#pk-stage .pk-card:not(.flip)')];
  const win = cards.find(c => +c.dataset.i === winner.i);
  let delay = 60, last = null;
  for (let k = 0; k < 26; k++) {
    const c = k === 25 ? win : cards[Math.floor(Math.random() * cards.length)];
    if (last) last.classList.remove('lit');
    c.classList.add('lit'); last = c;
    await pkSleep(delay); if (k > 14) delay *= 1.2;
  }
  await pkSleep(300);
  win.classList.remove('lit'); win.classList.add('flip');
  await pkSleep(700);
}

// 5. Chuyền bom: bom nhảy ngẫu nhiên qua cả lớp, chậm dần, nổ ở người cuối cùng
async function pkBomb(pool, winner) {
  const st = document.getElementById('pk-stage');
  st.innerHTML = `<div style="text-align:center;width:100%"><div class="pk-bomb" id="pk-bomb">💣</div><div class="pk-chips">${pool.map(s => `<span class="pk-chip" data-i="${s.i}">${escapeHtml(pkShort(s.name))}</span>`).join('')}</div></div>`;
  const chips = [...st.querySelectorAll('.pk-chip')], win = chips.find(c => +c.dataset.i === winner.i);
  let delay = 60, last = null;
  for (let k = 0; k < 30; k++) {
    const c = k === 29 ? win : chips[Math.floor(Math.random() * chips.length)];
    if (last) last.classList.remove('hot');
    c.classList.add('hot'); last = c;
    await pkSleep(delay); if (k > 17) delay *= 1.2;
  }
  const b = document.getElementById('pk-bomb'); b.textContent = '💥'; b.classList.add('boom');
  win.classList.remove('hot'); win.classList.add('win');
  await pkSleep(400);
}

function resetPicker(silent) {
  const go = () => { pkSave({ called: [] }); if (pkMode) pkPrepare(); else renderPickerHistory(); };
  if (silent === true) go(); else showModal('Xoá danh sách đã gọi của lớp này và bắt đầu lại?', go);
}

function setPickerScore(k, v) {
  const st = pkState(); if (st.called[k]) { st.called[k].score = v; pkSave(st); }
}

function renderPickerHistory() {
  const st = pkState(), total = pkStudents().length;
  const called = new Set(st.called.map(c => c.i)).size;
  document.getElementById('pk-left').textContent = `Đã gọi ${called}/${total} · còn ${Math.max(total - called, 0)} bạn`;
  document.getElementById('pk-history').innerHTML = st.called.length ? st.called.map((c, k) => `<div class="pk-item">
      <span class="n">${st.called.length - k}. ${escapeHtml(c.name)}</span>
      <span class="t">${c.mode ? escapeHtml(c.mode) + ' · ' : ''}${new Date(c.at).toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' })} ${new Date(c.at).toLocaleDateString('vi-VN')}</span>
      <input placeholder="Điểm" value="${escapeHtml(c.score || '')}" oninput="setPickerScore(${k}, this.value)">
    </div>`).join('') : '<div class="muted-box">Chưa gọi bạn nào.</div>';
}

// ======== 5 KIỂU KHOA HỌC (dùng cả danh sách lớp) ========
const pkName = s => escapeHtml(pkShort(s.name));
const pkRand = (a, b) => a + Math.random() * (b - a);
const PKX = {
  // Phóng tên lửa: các tên nảy lên những độ cao ngẫu nhiên, vòng cuối người thắng bay cao nhất
  rocket: {
    prep(st, pool) {
      st.innerHTML = `<div class="pk-arena pk-sky"><div class="pk-count" id="pk-count"></div>
        <div class="pk-rockets">${pool.map(s => `<span class="pk-rk" data-i="${s.i}"><b>🚀</b>${pkName(s)}</span>`).join('')}</div></div>`;
    },
    async run(pool, winner) {
      const st = document.getElementById('pk-stage'); PKX.rocket.prep(st, pool);
      const cnt = document.getElementById('pk-count'), rks = [...st.querySelectorAll('.pk-rk')];
      for (const t of ['3', '2', '1', '🔥']) { cnt.textContent = t; cnt.classList.remove('pop'); void cnt.offsetWidth; cnt.classList.add('pop'); await pkSleep(600); }
      cnt.textContent = '';
      let d = 260;
      for (let r = 0; r < 9; r++) {
        rks.forEach(e => e.style.transform = `translateY(${-pkRand(0, 160)}px)`);
        await pkSleep(d); d *= 1.12;
      }
      rks.forEach(e => { const w = +e.dataset.i === winner.i; e.style.transform = w ? 'translateY(-240px) scale(1.6)' : 'translateY(0)'; e.classList.toggle('dim', !w); e.classList.toggle('win', w); });
      await pkSleep(900);
    }
  },
  // Ống nghiệm: bọt khí mang tên sủi lên nhanh dần, cuối cùng một bọt to nổ ra tên
  tube: {
    prep(st) { st.innerHTML = '<div class="pk-arena"><div class="pk-tube" id="pk-tube"><div class="pk-liquid"></div></div><div class="pk-flame">🔥</div></div>'; },
    async run(pool, winner) {
      const st = document.getElementById('pk-stage'); PKX.tube.prep(st);
      const tube = document.getElementById('pk-tube');
      let gap = 260, t = 0;
      while (t < 4200) {
        const s = pool[Math.floor(Math.random() * pool.length)], b = document.createElement('span');
        b.className = 'pk-bubble'; b.textContent = pkShort(s.name);
        b.style.left = pkRand(5, 60) + '%'; b.style.animationDuration = pkRand(1.2, 2) + 's';
        tube.appendChild(b); setTimeout(() => b.remove(), 2100);
        await pkSleep(gap); t += gap; gap = Math.max(60, gap * 0.9);
      }
      await pkSleep(700);
      const big = document.createElement('div'); big.className = 'pk-bigbubble'; big.textContent = '💥 ' + winner.name;
      tube.appendChild(big); await pkSleep(900);
    }
  },
  // Kính hiển vi: tên trôi mờ, chỉnh nét dần rồi phóng to người thắng ra giữa
  micro: {
    prep(st, pool) {
      st.innerHTML = `<div class="pk-arena"><div class="pk-lens" id="pk-lens">${pool.map(s =>
        `<span class="pk-cell" data-i="${s.i}" style="left:${pkRand(8, 78)}%;top:${pkRand(8, 86)}%;animation-delay:-${pkRand(0, 6)}s">${pkName(s)}</span>`).join('')}</div></div>`;
    },
    async run(pool, winner) {
      const st = document.getElementById('pk-stage'); PKX.micro.prep(st, pool);
      const lens = document.getElementById('pk-lens');
      for (let b = 10; b >= 0; b -= 0.5) { lens.style.filter = `blur(${b}px)`; await pkSleep(110); }
      st.querySelectorAll('.pk-cell').forEach(c => {
        if (+c.dataset.i === winner.i) { c.classList.add('focus'); c.style.left = '50%'; c.style.top = '50%'; }
        else c.classList.add('dim');
      });
      await pkSleep(1200);
    }
  },
  // Hệ Mặt Trời: tên xếp trên 3 quỹ đạo, cả hệ quay chậm dần, người thắng dừng ở vạch sáng phía trên
  solar: {
    layout(pool) {
      const rings = [0.42, 0.66, 0.9], per = Math.ceil(pool.length / 3);
      return pool.map((s, k) => { const r = Math.floor(k / per), n = Math.min(per, pool.length - r * per); return { s, r: rings[r], a: ((k % per) / n) * 2 * Math.PI + r * 0.5 }; });
    },
    prep(st, pool) {
      st.innerHTML = `<div class="pk-arena"><div class="pk-solar" id="pk-solar"><div class="pk-beam"></div>
        ${[0.42, 0.66, 0.9].map(r => `<div class="pk-orbit" style="width:${r * 100}%;height:${r * 100}%"></div>`).join('')}
        <div class="pk-sun">☀️</div>
        ${PKX.solar.layout(pool).map(o => `<span class="pk-planet" data-i="${o.s.i}" data-r="${o.r}" data-a="${o.a}">${pkName(o.s)}</span>`).join('')}</div></div>`;
      PKX.solar.place(0);
    },
    place(rot) {
      document.querySelectorAll('.pk-planet').forEach(p => {
        const a = +p.dataset.a + rot, r = +p.dataset.r * 50;
        p.style.left = (50 + r * Math.cos(a)) + '%'; p.style.top = (50 + r * Math.sin(a)) + '%';
      });
    },
    run(pool, winner) {
      const st = document.getElementById('pk-stage'); PKX.solar.prep(st, pool);
      const wp = st.querySelector(`.pk-planet[data-i="${winner.i}"]`), a0 = +wp.dataset.a;
      let target = -Math.PI / 2 - a0; target = ((target % (2 * Math.PI)) + 2 * Math.PI) % (2 * Math.PI) + 2 * Math.PI * 4;
      const dur = 5500, t0 = performance.now();
      return new Promise(res => {
        const f = now => {
          const p = Math.min((now - t0) / dur, 1), e = 1 - Math.pow(1 - p, 4);
          PKX.solar.place(target * e);
          if (p < 1) requestAnimationFrame(f); else { wp.classList.add('win'); setTimeout(res, 600); }
        };
        requestAnimationFrame(f);
      });
    }
  },
  // Nam châm: lướt qua vài tên, hút thử rồi nhả, cuối cùng hút dính một bạn
  magnet: {
    prep(st, pool) {
      st.innerHTML = `<div class="pk-arena"><div class="pk-field" id="pk-field">${pool.map(s =>
        `<span class="pk-iron" data-i="${s.i}" style="left:${pkRand(4, 84)}%;top:${pkRand(6, 90)}%">${pkName(s)}</span>`).join('')}
        <div class="pk-magnet" id="pk-mag">🧲</div></div></div>`;
    },
    async run(pool, winner) {
      const st = document.getElementById('pk-stage'); PKX.magnet.prep(st, pool);
      const mag = document.getElementById('pk-mag'), irons = [...st.querySelectorAll('.pk-iron')];
      const go = el => { mag.style.left = el.style.left; mag.style.top = `calc(${el.style.top} - 48px)`; };
      for (let k = 0; k < 6; k++) {
        const el = irons[Math.floor(Math.random() * irons.length)];
        go(el); await pkSleep(650 + k * 80);
        el.classList.add('pull'); await pkSleep(350); el.classList.remove('pull');
      }
      const w = irons.find(e => +e.dataset.i === winner.i);
      go(w); await pkSleep(900);
      w.classList.add('stuck'); irons.forEach(e => e !== w && e.classList.add('dim'));
      mag.style.left = '46%'; mag.style.top = 'calc(40% - 48px)'; w.style.left = '46%'; w.style.top = '40%';
      await pkSleep(1000);
    }
  },
};
