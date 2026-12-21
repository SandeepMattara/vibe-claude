const InvidiousAPI = (() => {
  const INSTANCES = [
    'https://invidious.fdn.fr',
    'https://inv.nadeko.net',
    'https://invidious.nerdvpn.de',
    'https://inv.tux.pizza',
    'https://invidious.privacyredirect.com'
  ];

  let currentInstance = 0;

  function getBase() {
    return INSTANCES[currentInstance];
  }

  function rotateInstance() {
    currentInstance = (currentInstance + 1) % INSTANCES.length;
  }

  async function fetchJSON(path, retries = 3) {
    for (let i = 0; i < retries; i++) {
      try {
        const url = getBase() + path;
        const resp = await fetch(url, { signal: AbortSignal.timeout(10000) });
        if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
        return await resp.json();
      } catch (e) {
        console.warn(`API error (${getBase()}): ${e.message}`);
        rotateInstance();
      }
    }
    throw new Error('Tất cả server đều không phản hồi');
  }

  function formatViews(n) {
    if (!n) return '';
    if (n >= 1e9) return (n / 1e9).toFixed(1) + ' tỷ lượt xem';
    if (n >= 1e6) return (n / 1e6).toFixed(1) + ' triệu lượt xem';
    if (n >= 1e3) return (n / 1e3).toFixed(1) + ' nghìn lượt xem';
    return n + ' lượt xem';
  }

  function formatDuration(seconds) {
    if (!seconds) return '';
    const h = Math.floor(seconds / 3600);
    const m = Math.floor((seconds % 3600) / 60);
    const s = seconds % 60;
    if (h > 0) return `${h}:${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
    return `${m}:${String(s).padStart(2, '0')}`;
  }

  function formatTimeAgo(epoch) {
    if (!epoch) return '';
    const diff = Math.floor(Date.now() / 1000) - epoch;
    if (diff < 60) return 'vừa xong';
    if (diff < 3600) return Math.floor(diff / 60) + ' phút trước';
    if (diff < 86400) return Math.floor(diff / 3600) + ' giờ trước';
    if (diff < 2592000) return Math.floor(diff / 86400) + ' ngày trước';
    if (diff < 31536000) return Math.floor(diff / 2592000) + ' tháng trước';
    return Math.floor(diff / 31536000) + ' năm trước';
  }

  function bestThumb(thumbs) {
    if (!thumbs || !thumbs.length) return '';
    const hq = thumbs.find(t => t.quality === 'maxres' || t.quality === 'high');
    const med = thumbs.find(t => t.quality === 'medium');
    const pick = hq || med || thumbs[thumbs.length - 1];
    let url = pick.url;
    if (url.startsWith('//')) url = 'https:' + url;
    if (url.startsWith('/')) url = getBase() + url;
    return url;
  }

  function mapVideo(v) {
    return {
      id: v.videoId,
      title: v.title || '',
      channel: v.author || '',
      channelId: v.authorId || '',
      views: formatViews(v.viewCount),
      duration: formatDuration(v.lengthSeconds),
      durationSec: v.lengthSeconds || 0,
      timeAgo: v.publishedText || formatTimeAgo(v.published),
      thumb: bestThumb(v.videoThumbnails),
    };
  }

  async function getTrending(type) {
    const params = type ? `?type=${type}&region=VN` : '?region=VN';
    const data = await fetchJSON('/api/v1/trending' + params);
    return data.map(mapVideo);
  }

  async function search(query, page = 1) {
    const q = encodeURIComponent(query);
    const data = await fetchJSON(`/api/v1/search?q=${q}&page=${page}&type=video&region=VN`);
    return data.filter(v => v.type === 'video').map(mapVideo);
  }

  async function getSuggestions(query) {
    const q = encodeURIComponent(query);
    const data = await fetchJSON(`/api/v1/search/suggestions?q=${q}`);
    return data.suggestions || [];
  }

  async function getVideo(videoId) {
    const data = await fetchJSON(`/api/v1/videos/${videoId}`);
    return {
      id: data.videoId,
      title: data.title,
      channel: data.author,
      channelId: data.authorId,
      description: data.descriptionHtml || data.description || '',
      views: formatViews(data.viewCount),
      likes: data.likeCount,
      duration: formatDuration(data.lengthSeconds),
      durationSec: data.lengthSeconds,
      published: data.publishedText,
      thumb: bestThumb(data.videoThumbnails),
      streams: (data.adaptiveFormats || []).concat(data.formatStreams || []),
      recommended: (data.recommendedVideos || []).map(r => ({
        id: r.videoId,
        title: r.title || '',
        channel: r.author || '',
        thumb: bestThumb(r.videoThumbnails),
        views: formatViews(r.viewCount),
        duration: formatDuration(r.lengthSeconds),
        durationSec: r.lengthSeconds || 0,
      }))
    };
  }

  function getEmbedUrl(videoId) {
    return getBase() + '/embed/' + videoId + '?autoplay=1&quality=hd1080';
  }

  function getStreamUrl(videoId) {
    return getBase() + '/latest_version?id=' + videoId + '&itag=22';
  }

  return {
    getTrending, search, getSuggestions, getVideo,
    getEmbedUrl, getStreamUrl, getBase, rotateInstance
  };
})();
