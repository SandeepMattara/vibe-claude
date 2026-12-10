{{flutter_js}}
{{flutter_build_config}}

// Offline do sw.js tự viết lo (scripts/gen_sw.sh sinh danh sách file khi build),
// không dùng service worker mặc định của Flutter.
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.register('sw.js').catch((e) => console.warn('SW lỗi', e));
}
_flutter.loader.load();
