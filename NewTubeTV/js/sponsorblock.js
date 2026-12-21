const SponsorBlock = (() => {
  const API = 'https://sponsor.ajay.app/api';
  let enabled = true;
  let segments = [];
  let lastSkipped = '';

  async function fetchSegments(videoId) {
    segments = [];
    if (!enabled) return [];
    try {
      const cats = ['sponsor', 'selfpromo', 'interaction', 'intro', 'outro', 'music_offtopic'];
      const url = `${API}/skipSegments?videoID=${videoId}&categories=${JSON.stringify(cats)}`;
      const resp = await fetch(url, { signal: AbortSignal.timeout(5000) });
      if (resp.status === 404) return [];
      if (!resp.ok) return [];
      segments = await resp.json();
      return segments;
    } catch (e) {
      console.warn('SponsorBlock error:', e.message);
      return [];
    }
  }

  function getSegments() { return segments; }

  function checkSkip(currentTime) {
    if (!enabled || !segments.length) return null;
    for (const seg of segments) {
      const [start, end] = seg.segment;
      const key = `${start}-${end}`;
      if (currentTime >= start && currentTime < end - 0.5 && lastSkipped !== key) {
        lastSkipped = key;
        return { skipTo: end, category: seg.category };
      }
    }
    return null;
  }

  function getCategoryLabel(cat) {
    const labels = {
      sponsor: 'Nhà tài trợ',
      selfpromo: 'Tự quảng cáo',
      interaction: 'Tương tác',
      intro: 'Giới thiệu',
      outro: 'Kết thúc',
      music_offtopic: 'Nhạc nền',
    };
    return labels[cat] || cat;
  }

  function toggle() {
    enabled = !enabled;
    return enabled;
  }

  function isEnabled() { return enabled; }

  function resetSkipped() { lastSkipped = ''; }

  return { fetchSegments, getSegments, checkSkip, getCategoryLabel, toggle, isEnabled, resetSkipped };
})();
