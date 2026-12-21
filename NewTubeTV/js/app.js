(() => {
  const $ = id => document.getElementById(id);

  let currentTab = 'trending';
  let videos = [];
  let focusRow = 2;
  let focusCol = 0;
  let gridCols = 4;
  let searchOpen = false;
  let detailOpen = false;
  let qualityOpen = false;

  // Clock
  function updateClock() {
    const now = new Date();
    $('clock').textContent = now.toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' });
  }
  setInterval(updateClock, 10000);
  updateClock();

  // Init
  async function init() {
    await loadTab('trending');
    setTimeout(() => {
      $('splash').style.opacity = '0';
      setTimeout(() => {
        $('splash').classList.add('hidden');
        $('app').classList.remove('hidden');
        focusAt(2, 0);
      }, 500);
    }, 1500);
  }

  // Tabs
  const TAB_TYPES = {
    trending: null,
    music: 'Music',
    gaming: 'Gaming',
    news: 'News',
    films: 'Movies',
  };

  async function loadTab(tab) {
    currentTab = tab;
    document.querySelectorAll('.tab').forEach(t => t.classList.toggle('active', t.dataset.tab === tab));
    $('video-grid').innerHTML = '';
    $('loading').classList.remove('hidden');
    $('error-msg').classList.add('hidden');
    $('detail-view').classList.add('hidden');
    detailOpen = false;
    try {
      videos = await InvidiousAPI.getTrending(TAB_TYPES[tab]);
      renderGrid(videos);
    } catch (e) {
      $('error-msg').textContent = e.message;
      $('error-msg').classList.remove('hidden');
    }
    $('loading').classList.add('hidden');
  }

  function renderGrid(list) {
    const grid = $('video-grid');
    grid.innerHTML = '';
    list.forEach((v, i) => {
      const row = Math.floor(i / gridCols) + 2;
      const col = i % gridCols;
      const card = document.createElement('div');
      card.className = 'video-card focusable';
      card.dataset.row = row;
      card.dataset.col = col;
      card.dataset.videoId = v.id;
      card.tabIndex = 0;
      card.innerHTML = `
        <div class="thumb-wrap">
          <img class="card-thumb" src="${v.thumb}" alt="" loading="lazy" onerror="this.style.background='#333'">
          <div class="card-duration">${v.duration}</div>
        </div>
        <div class="card-info">
          <div class="card-title">${escapeHtml(v.title)}</div>
          <div class="card-channel">${escapeHtml(v.channel)}</div>
          <div class="card-stats">${v.views} · ${v.timeAgo}</div>
        </div>
      `;
      grid.appendChild(card);
    });
  }

  function escapeHtml(s) {
    const d = document.createElement('div');
    d.textContent = s;
    return d.innerHTML;
  }

  // Detail
  async function openDetail(videoId) {
    $('loading').classList.remove('hidden');
    try {
      const v = await InvidiousAPI.getVideo(videoId);
      $('detail-title').textContent = v.title;
      $('detail-meta').textContent = `${v.channel} · ${v.views} · ${v.published}`;
      $('detail-desc').innerHTML = v.description;
      $('content').classList.add('hidden');
      $('detail-view').classList.remove('hidden');
      detailOpen = true;

      $('btn-play').onclick = () => Player.open(v);
      $('btn-back-detail').onclick = closeDetail;

      const rGrid = $('related-grid');
      rGrid.innerHTML = '';
      (v.recommended || []).slice(0, 6).forEach((r, i) => {
        const card = document.createElement('div');
        card.className = 'video-card focusable';
        card.dataset.row = 102;
        card.dataset.col = i;
        card.dataset.videoId = r.id;
        card.tabIndex = 0;
        card.innerHTML = `
          <div class="thumb-wrap">
            <img class="card-thumb" src="${r.thumb}" alt="" loading="lazy">
            <div class="card-duration">${r.duration}</div>
          </div>
          <div class="card-info">
            <div class="card-title">${escapeHtml(r.title)}</div>
            <div class="card-channel">${escapeHtml(r.channel)}</div>
          </div>
        `;
        rGrid.appendChild(card);
      });

      focusRow = 100;
      focusCol = 0;
      focusAt(100, 0);
    } catch (e) {
      $('error-msg').textContent = 'Không thể tải video: ' + e.message;
      $('error-msg').classList.remove('hidden');
    }
    $('loading').classList.add('hidden');
  }

  function closeDetail() {
    $('detail-view').classList.add('hidden');
    $('content').classList.remove('hidden');
    detailOpen = false;
    focusRow = 2;
    focusCol = 0;
    focusAt(2, 0);
  }

  // Search
  let searchTimeout = null;

  function openSearch() {
    searchOpen = true;
    $('search-overlay').classList.remove('hidden');
    $('search-input').value = '';
    $('search-input').focus();
    $('search-suggestions').innerHTML = '';
  }

  function closeSearch() {
    searchOpen = false;
    $('search-overlay').classList.add('hidden');
    focusAt(0, 0);
  }

  async function doSearch(query) {
    if (!query.trim()) return;
    closeSearch();
    $('video-grid').innerHTML = '';
    $('loading').classList.remove('hidden');
    document.querySelectorAll('.tab').forEach(t => t.classList.remove('active'));
    try {
      videos = await InvidiousAPI.search(query);
      renderGrid(videos);
      $('search-text').textContent = `🔍 "${query}"`;
    } catch (e) {
      $('error-msg').textContent = e.message;
      $('error-msg').classList.remove('hidden');
    }
    $('loading').classList.add('hidden');
    focusRow = 2;
    focusCol = 0;
    focusAt(2, 0);
  }

  $('search-input').addEventListener('input', (e) => {
    clearTimeout(searchTimeout);
    const q = e.target.value;
    if (q.length < 2) { $('search-suggestions').innerHTML = ''; return; }
    searchTimeout = setTimeout(async () => {
      try {
        const sugs = await InvidiousAPI.getSuggestions(q);
        $('search-suggestions').innerHTML = sugs.slice(0, 6).map(s =>
          `<div class="suggestion focusable" tabindex="0">${escapeHtml(s)}</div>`
        ).join('');
        document.querySelectorAll('.suggestion').forEach(el => {
          el.addEventListener('click', () => doSearch(el.textContent));
        });
      } catch (e) {}
    }, 300);
  });

  $('search-input').addEventListener('keydown', (e) => {
    if (e.key === 'Enter') {
      doSearch($('search-input').value);
    } else if (e.key === 'Escape' || e.key === 'GoBack' || e.keyCode === 461) {
      closeSearch();
    }
  });

  // Focus / D-pad navigation
  function focusAt(row, col) {
    focusRow = row;
    focusCol = col;
    const all = document.querySelectorAll('.focusable');
    let target = null;
    let closest = null;
    let closestDist = Infinity;
    all.forEach(el => {
      if (el.closest('.hidden')) return;
      const r = parseInt(el.dataset.row);
      const c = parseInt(el.dataset.col);
      if (r === row && c === col) target = el;
      if (r === row) {
        const d = Math.abs(c - col);
        if (d < closestDist) { closestDist = d; closest = el; }
      }
    });
    const toFocus = target || closest;
    if (toFocus) {
      document.querySelectorAll('.focused').forEach(e => e.classList.remove('focused'));
      toFocus.classList.add('focused');
      toFocus.focus({ preventScroll: false });
      toFocus.scrollIntoView?.({ block: 'nearest', behavior: 'smooth' });
    }
  }

  function getMaxRow() {
    let max = 0;
    document.querySelectorAll('.focusable').forEach(el => {
      if (el.closest('.hidden')) return;
      max = Math.max(max, parseInt(el.dataset.row) || 0);
    });
    return max;
  }

  function getMaxCol(row) {
    let max = 0;
    document.querySelectorAll('.focusable').forEach(el => {
      if (el.closest('.hidden')) return;
      if (parseInt(el.dataset.row) === row) max = Math.max(max, parseInt(el.dataset.col) || 0);
    });
    return max;
  }

  // Player controls D-pad
  function handlePlayerKeys(key) {
    switch (key) {
      case 'ArrowLeft': Player.seekRelative(-10); break;
      case 'ArrowRight': Player.seekRelative(10); break;
      case 'ArrowUp': Player.showControls(); break;
      case 'ArrowDown': Player.showControls(); break;
      case 'Enter': Player.togglePlay(); break;
      case 'Escape': case 'GoBack': Player.close(); break;
      case 'MediaPlayPause': Player.togglePlay(); break;
      case 'MediaRewind': Player.seekRelative(-30); break;
      case 'MediaFastForward': Player.seekRelative(30); break;
    }
  }

  // Player button clicks
  $('btn-rw').addEventListener('click', () => Player.seekRelative(-10));
  $('btn-playpause').addEventListener('click', () => Player.togglePlay());
  $('btn-ff').addEventListener('click', () => Player.seekRelative(10));
  $('btn-sb-toggle').addEventListener('click', () => Player.toggleSB());
  $('btn-exit').addEventListener('click', () => Player.close());
  $('btn-quality').addEventListener('click', () => {
    $('quality-menu').classList.toggle('hidden');
  });

  // Global key handler
  document.addEventListener('keydown', (e) => {
    const key = e.key;
    const keyCode = e.keyCode;

    // webOS back button (keyCode 461)
    if (keyCode === 461 || key === 'GoBack') {
      e.preventDefault();
      if (Player.isOpen()) { Player.close(); return; }
      if (qualityOpen) { $('quality-menu').classList.add('hidden'); qualityOpen = false; return; }
      if (searchOpen) { closeSearch(); return; }
      if (detailOpen) { closeDetail(); return; }
      return;
    }

    if (Player.isOpen()) {
      e.preventDefault();
      handlePlayerKeys(key);
      return;
    }

    if (searchOpen) return;

    e.preventDefault();

    switch (key) {
      case 'ArrowUp': {
        let newRow = focusRow - 1;
        if (newRow < 0) newRow = 0;
        if (focusRow >= 2 && newRow === 1) { focusCol = Math.min(focusCol, getMaxCol(1)); }
        focusAt(newRow, focusCol);
        break;
      }
      case 'ArrowDown': {
        const maxR = getMaxRow();
        let newRow = focusRow + 1;
        if (newRow > maxR) newRow = maxR;
        focusAt(newRow, focusCol);
        break;
      }
      case 'ArrowLeft': {
        const newCol = Math.max(0, focusCol - 1);
        focusAt(focusRow, newCol);
        break;
      }
      case 'ArrowRight': {
        const maxC = getMaxCol(focusRow);
        const newCol = Math.min(maxC, focusCol + 1);
        focusAt(focusRow, newCol);
        break;
      }
      case 'Enter': {
        const focused = document.querySelector('.focused');
        if (!focused) break;
        if (focused.dataset.tab) {
          loadTab(focused.dataset.tab);
        } else if (focused.dataset.videoId) {
          openDetail(focused.dataset.videoId);
        } else if (focused.id === 'search-box') {
          openSearch();
        } else if (focused.id === 'btn-play') {
          focused.click();
        } else if (focused.id === 'btn-back-detail') {
          closeDetail();
        }
        break;
      }
    }
  });

  // Click on video cards
  document.addEventListener('click', (e) => {
    const card = e.target.closest('.video-card');
    if (card && card.dataset.videoId) {
      openDetail(card.dataset.videoId);
    }
  });

  // Search box click
  $('search-box').addEventListener('click', openSearch);

  init();
})();
