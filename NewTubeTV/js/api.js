const YouTubeAPI = (() => {
  const API_KEY = 'AIzaSyDCU8hByM-4DrUqRUYnGn-3llEO78bcxq8';
  const BASE = 'https://www.googleapis.com/youtube/v3';

  async function fetchJSON(url) {
    const resp = await fetch(url, { signal: AbortSignal.timeout(10000) });
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
    return resp.json();
  }

  function formatViews(n) {
    if (!n) return '';
    n = parseInt(n);
    if (n >= 1e9) return (n / 1e9).toFixed(1) + ' tỷ lượt xem';
    if (n >= 1e6) return (n / 1e6).toFixed(1) + ' triệu lượt xem';
    if (n >= 1e3) return (n / 1e3).toFixed(1) + 'K lượt xem';
    return n + ' lượt xem';
  }

  function formatDuration(iso) {
    if (!iso) return '';
    const m = iso.match(/PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?/);
    if (!m) return '';
    const h = parseInt(m[1] || 0);
    const min = parseInt(m[2] || 0);
    const sec = parseInt(m[3] || 0);
    if (h > 0) return `${h}:${String(min).padStart(2,'0')}:${String(sec).padStart(2,'0')}`;
    return `${min}:${String(sec).padStart(2,'0')}`;
  }

  function durationToSeconds(iso) {
    if (!iso) return 0;
    const m = iso.match(/PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?/);
    if (!m) return 0;
    return (parseInt(m[1]||0))*3600 + (parseInt(m[2]||0))*60 + parseInt(m[3]||0);
  }

  function timeAgo(dateStr) {
    if (!dateStr) return '';
    const diff = (Date.now() - new Date(dateStr).getTime()) / 1000;
    if (diff < 3600) return Math.floor(diff / 60) + ' phút trước';
    if (diff < 86400) return Math.floor(diff / 3600) + ' giờ trước';
    if (diff < 2592000) return Math.floor(diff / 86400) + ' ngày trước';
    if (diff < 31536000) return Math.floor(diff / 2592000) + ' tháng trước';
    return Math.floor(diff / 31536000) + ' năm trước';
  }

  function mapItem(item, details) {
    const snippet = item.snippet || {};
    const stats = details || {};
    const contentDetails = item.contentDetails || {};
    const thumbs = snippet.thumbnails || {};
    const thumb = (thumbs.high || thumbs.medium || thumbs.default || {}).url || '';
    return {
      id: typeof item.id === 'string' ? item.id : (item.id && item.id.videoId) || '',
      title: snippet.title || '',
      channel: snippet.channelTitle || '',
      channelId: snippet.channelId || '',
      views: formatViews(stats.viewCount),
      duration: formatDuration(contentDetails.duration),
      durationSec: durationToSeconds(contentDetails.duration),
      timeAgo: timeAgo(snippet.publishedAt),
      thumb: thumb,
      description: snippet.description || '',
    };
  }

  async function enrichWithDetails(items) {
    const ids = items.map(i => typeof i.id === 'string' ? i.id : i.id.videoId).filter(Boolean);
    if (!ids.length) return items.map(i => mapItem(i, {}));
    const url = `${BASE}/videos?part=contentDetails,statistics&id=${ids.join(',')}&key=${API_KEY}`;
    try {
      const data = await fetchJSON(url);
      const detailMap = {};
      (data.items || []).forEach(d => {
        detailMap[d.id] = { ...d.statistics, ...d.contentDetails };
      });
      return items.map(i => {
        const vid = typeof i.id === 'string' ? i.id : i.id.videoId;
        return mapItem(i, detailMap[vid] || {});
      });
    } catch (e) {
      return items.map(i => mapItem(i, {}));
    }
  }

  const CATEGORY_IDS = {
    trending: null,
    music: '10',
    gaming: '20',
    news: '25',
    films: '1',
  };

  async function getTrending(type) {
    let url = `${BASE}/videos?part=snippet,contentDetails,statistics&chart=mostPopular&regionCode=VN&maxResults=20&key=${API_KEY}`;
    if (type && CATEGORY_IDS[type]) {
      url += `&videoCategoryId=${CATEGORY_IDS[type]}`;
    }
    const data = await fetchJSON(url);
    return (data.items || []).map(i => mapItem(i, { ...i.statistics, ...i.contentDetails }));
  }

  async function search(query, pageToken) {
    let url = `${BASE}/search?part=snippet&type=video&q=${encodeURIComponent(query)}&regionCode=VN&maxResults=20&key=${API_KEY}`;
    if (pageToken) url += `&pageToken=${pageToken}`;
    const data = await fetchJSON(url);
    const items = (data.items || []).filter(i => i.id && i.id.videoId);
    const enriched = await enrichWithDetails(items);
    return { videos: enriched, nextPageToken: data.nextPageToken || null };
  }

  async function getVideo(videoId) {
    const url = `${BASE}/videos?part=snippet,contentDetails,statistics&id=${videoId}&key=${API_KEY}`;
    const data = await fetchJSON(url);
    const item = data.items && data.items[0];
    if (!item) throw new Error('Video không tìm thấy');
    const v = mapItem(item, { ...item.statistics, ...item.contentDetails });

    const relUrl = `${BASE}/search?part=snippet&type=video&relatedToVideoId=${videoId}&maxResults=10&key=${API_KEY}`;
    let recommended = [];
    try {
      const relData = await fetchJSON(relUrl);
      const relItems = (relData.items || []).filter(i => i.id && i.id.videoId);
      recommended = await enrichWithDetails(relItems);
    } catch (e) {}

    return { ...v, recommended };
  }

  async function getSuggestions(query) {
    try {
      const url = `https://suggestqueries.google.com/complete/search?client=firefox&ds=yt&q=${encodeURIComponent(query)}`;
      const resp = await fetch(url, { signal: AbortSignal.timeout(3000) });
      const data = await resp.json();
      return data[1] || [];
    } catch (e) {
      return [];
    }
  }

  return { getTrending, search, getVideo, getSuggestions };
})();
