const Player = (() => {
  let iframe = null;
  let videoData = null;
  let controlsTimeout = null;
  let progressInterval = null;
  let currentTime = 0;
  let duration = 0;
  let playing = false;
  let sbCheckInterval = null;

  const $ = id => document.getElementById(id);

  function open(video) {
    videoData = video;
    const overlay = $('player-overlay');
    const container = $('player');
    overlay.classList.remove('hidden');

    const embedUrl = InvidiousAPI.getEmbedUrl(video.id);
    container.innerHTML = `<iframe src="${embedUrl}" allow="autoplay; encrypted-media; fullscreen" allowfullscreen></iframe>`;
    iframe = container.querySelector('iframe');

    $('player-title-bar').textContent = video.title;
    duration = video.durationSec || 0;
    currentTime = 0;
    playing = true;

    updatePlayPauseBtn();
    showControls();
    loadSponsorSegments(video.id);
    startProgressTracking();
  }

  async function loadSponsorSegments(videoId) {
    const segs = await SponsorBlock.fetchSegments(videoId);
    renderSegments(segs);
  }

  function renderSegments(segs) {
    const container = $('sponsor-segments');
    container.innerHTML = '';
    if (!duration || !segs.length) return;
    segs.forEach(seg => {
      const [start, end] = seg.segment;
      const left = (start / duration) * 100;
      const width = ((end - start) / duration) * 100;
      const el = document.createElement('div');
      el.className = 'sb-segment';
      el.style.left = left + '%';
      el.style.width = width + '%';
      el.title = SponsorBlock.getCategoryLabel(seg.category);
      container.appendChild(el);
    });
  }

  function startProgressTracking() {
    clearInterval(progressInterval);
    progressInterval = setInterval(() => {
      if (!playing) return;
      currentTime += 0.5;
      if (currentTime > duration && duration > 0) currentTime = duration;
      updateProgress();
      checkSponsorSkip();
    }, 500);
  }

  function checkSponsorSkip() {
    if (!SponsorBlock.isEnabled()) return;
    const skip = SponsorBlock.checkSkip(currentTime);
    if (skip) {
      currentTime = skip.skipTo;
      seekTo(skip.skipTo);
      showSkipNotification(skip.category);
    }
  }

  function showSkipNotification(category) {
    const el = $('sb-notification');
    $('sb-notification-text').textContent =
      'Đã bỏ qua: ' + SponsorBlock.getCategoryLabel(category);
    el.classList.remove('hidden');
    el.style.animation = 'none';
    void el.offsetHeight;
    el.style.animation = '';
    setTimeout(() => el.classList.add('hidden'), 3000);
  }

  function updateProgress() {
    if (!duration) return;
    const pct = (currentTime / duration) * 100;
    $('progress-played').style.width = pct + '%';
    $('time-current').textContent = formatTime(currentTime);
    $('time-total').textContent = formatTime(duration);
  }

  function formatTime(s) {
    s = Math.floor(s);
    const h = Math.floor(s / 3600);
    const m = Math.floor((s % 3600) / 60);
    const sec = s % 60;
    if (h > 0) return `${h}:${String(m).padStart(2,'0')}:${String(sec).padStart(2,'0')}`;
    return `${m}:${String(sec).padStart(2,'0')}`;
  }

  function seekTo(time) {
    if (iframe && iframe.contentWindow) {
      try {
        iframe.contentWindow.postMessage(JSON.stringify({
          event: 'command', func: 'seekTo', args: [time, true]
        }), '*');
      } catch (e) {}
    }
    currentTime = time;
    updateProgress();
  }

  function seekRelative(delta) {
    const newTime = Math.max(0, Math.min(duration, currentTime + delta));
    seekTo(newTime);
    showControls();
  }

  function togglePlay() {
    playing = !playing;
    if (iframe && iframe.contentWindow) {
      try {
        const cmd = playing ? 'playVideo' : 'pauseVideo';
        iframe.contentWindow.postMessage(JSON.stringify({
          event: 'command', func: cmd, args: []
        }), '*');
      } catch (e) {}
    }
    updatePlayPauseBtn();
    showControls();
  }

  function updatePlayPauseBtn() {
    $('btn-playpause').textContent = playing ? '⏸ Tạm dừng' : '▶ Tiếp tục';
  }

  function showControls() {
    $('player-controls').classList.remove('hidden');
    clearTimeout(controlsTimeout);
    controlsTimeout = setTimeout(() => {
      if (playing) $('player-controls').classList.add('hidden');
    }, 5000);
  }

  function hideControls() {
    $('player-controls').classList.add('hidden');
  }

  function toggleSB() {
    const on = SponsorBlock.toggle();
    $('btn-sb-toggle').textContent = on ? '🚫 SponsorBlock: BẬT' : '🚫 SponsorBlock: TẮT';
    if (on && videoData) loadSponsorSegments(videoData.id);
    else $('sponsor-segments').innerHTML = '';
    SponsorBlock.resetSkipped();
  }

  function close() {
    $('player-overlay').classList.add('hidden');
    $('player').innerHTML = '';
    iframe = null;
    playing = false;
    clearInterval(progressInterval);
    clearTimeout(controlsTimeout);
    SponsorBlock.resetSkipped();
  }

  function isOpen() {
    return !$('player-overlay').classList.contains('hidden');
  }

  return {
    open, close, isOpen,
    seekRelative, togglePlay, showControls, hideControls, toggleSB
  };
})();
