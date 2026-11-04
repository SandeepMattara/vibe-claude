// Texture vẽ bằng canvas: mặt tiền nhà (atlas 8 kiểu) và biển hiệu (atlas 16 tấm).
import * as THREE from '../three.module.min.js';

export const FACADE_STYLES = 8;
const CW = 128, CH = 128; // mỗi ô: nửa trên = 1 tầng lầu, nửa dưới = tầng trệt

function rand(seed) {
  let s = seed >>> 0;
  return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296);
}

function windowRect(g, x, y, w, h, glass = '#3c4a57') {
  g.fillStyle = '#e8e4da'; g.fillRect(x - 3, y - 3, w + 6, h + 6);
  g.fillStyle = glass; g.fillRect(x, y, w, h);
  g.fillStyle = 'rgba(255,255,255,0.18)'; g.fillRect(x + 2, y + 2, w * 0.35, h - 4);
}

function upperFloor(g, s, x0) {
  const r = rand(s * 97 + 3);
  g.fillStyle = '#ffffff'; g.fillRect(x0, 0, CW, CH);
  g.fillStyle = 'rgba(0,0,0,0.08)'; g.fillRect(x0, CH - 6, CW, 6); // gờ sàn
  switch (s) {
    case 0: // cửa lớn + lan can ban công
      windowRect(g, x0 + 24, 22, 80, 78);
      g.strokeStyle = '#2b2b2b'; g.lineWidth = 3;
      g.strokeRect(x0 + 16, 70, 96, 34);
      for (let i = 0; i < 12; i++) { g.beginPath(); g.moveTo(x0 + 20 + i * 8, 72); g.lineTo(x0 + 20 + i * 8, 104); g.stroke(); }
      break;
    case 1: // hai cửa sổ chớp xanh
      for (const wx of [18, 72]) {
        windowRect(g, x0 + wx, 26, 38, 64);
        g.fillStyle = '#2e7d5b'; g.fillRect(x0 + wx - 12, 26, 10, 64); g.fillRect(x0 + wx + 40, 26, 10, 64);
      }
      break;
    case 2: // cửa sổ + cục nóng máy lạnh
      windowRect(g, x0 + 20, 24, 60, 60);
      g.fillStyle = '#d9d9d9'; g.fillRect(x0 + 88, 70, 30, 24);
      g.fillStyle = '#9a9a9a'; g.beginPath(); g.arc(x0 + 103, 82, 9, 0, 7); g.fill();
      break;
    case 3: // ban công có cây và đồ phơi
      windowRect(g, x0 + 30, 18, 68, 70, '#4a3b2f');
      g.fillStyle = '#5a8f3c';
      for (let i = 0; i < 6; i++) { g.beginPath(); g.arc(x0 + 18 + i * 18, 92 + r() * 6, 8, 0, 7); g.fill(); }
      g.strokeStyle = '#333'; g.lineWidth = 2; g.beginPath(); g.moveTo(x0 + 10, 40); g.lineTo(x0 + 118, 40); g.stroke();
      for (let i = 0; i < 4; i++) { g.fillStyle = ['#e53935', '#1e88e5', '#fdd835', '#fafafa'][i]; g.fillRect(x0 + 20 + i * 24, 40, 14, 18 + r() * 10); }
      break;
    case 4: // kính xanh (cao ốc)
      g.fillStyle = '#5d7f99'; g.fillRect(x0, 0, CW, CH);
      g.fillStyle = '#9fb8c9';
      for (let i = 0; i < 4; i++) g.fillRect(x0 + i * 32 + 2, 4, 28, CH - 14);
      g.fillStyle = '#3a4f60'; g.fillRect(x0, CH - 10, CW, 10);
      break;
    case 5: // dải cửa sổ ngang
      g.fillStyle = '#34495a'; g.fillRect(x0, 34, CW, 52);
      g.fillStyle = 'rgba(255,255,255,0.15)'; for (let i = 0; i < 4; i++) g.fillRect(x0 + i * 32 + 3, 36, 2, 48);
      break;
    case 6: // lưới cửa vuông
      for (let i = 0; i < 3; i++) windowRect(g, x0 + 10 + i * 40, 30, 28, 50);
      break;
    default:
      break;
  }
}

function groundFloor(g, s, x0) {
  const y0 = CH, r = rand(s * 31 + 7);
  g.fillStyle = '#ffffff'; g.fillRect(x0, y0, CW, CH);
  if (s >= 4) { // sảnh kính cao ốc
    g.fillStyle = '#2f3e48'; g.fillRect(x0 + 4, y0 + 18, CW - 8, CH - 18);
    g.fillStyle = 'rgba(255,240,200,0.35)'; g.fillRect(x0 + 8, y0 + 24, CW - 16, 40);
    return;
  }
  if (r() < 0.45) { // cửa cuốn
    g.fillStyle = '#9ea3a6'; g.fillRect(x0 + 6, y0 + 20, CW - 12, CH - 20);
    g.fillStyle = '#7f8487'; for (let i = 0; i < 18; i++) g.fillRect(x0 + 6, y0 + 22 + i * 6, CW - 12, 2);
  } else { // cửa hàng đang mở: tối bên trong, hàng hóa nhiều màu
    g.fillStyle = '#2a211b'; g.fillRect(x0 + 6, y0 + 20, CW - 12, CH - 20);
    const colors = ['#e53935', '#fb8c00', '#fdd835', '#43a047', '#1e88e5', '#8e24aa', '#f5f5f5'];
    for (let i = 0; i < 26; i++) {
      g.fillStyle = colors[(r() * colors.length) | 0];
      g.fillRect(x0 + 10 + r() * (CW - 26), y0 + 30 + r() * 70, 6 + r() * 10, 6 + r() * 12);
    }
    g.fillStyle = 'rgba(255,230,160,0.5)'; g.fillRect(x0 + 6, y0 + 20, CW - 12, 4); // đèn
  }
  g.fillStyle = 'rgba(0,0,0,0.25)'; g.fillRect(x0, y0 + 12, CW, 8); // mái hiên
}

export function makeFacadeTexture() {
  const c = document.createElement('canvas');
  c.width = CW * FACADE_STYLES; c.height = CH * 2;
  const g = c.getContext('2d');
  for (let s = 0; s < FACADE_STYLES; s++) { upperFloor(g, s, s * CW); groundFloor(g, s, s * CW); }
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.generateMipmaps = false;
  t.minFilter = THREE.LinearFilter;
  return t;
}

// Tên quán giả (không dùng thương hiệu thật)
const SIGNS = [
  'PHỞ BA HÙNG', 'CƠM TẤM CÔ SÁU', 'TẠP HÓA MINH ANH', 'SỬA XE TƯ LONG',
  'BÁNH MÌ CÔ BA', 'CÀ PHÊ SỮA ĐÁ', 'NHÀ THUỐC TÂM AN', 'HỦ TIẾU NAM VANG',
  'TIỆM VÀNG KIM HẢI', 'TRÀ SỮA BÉ NA', 'ĐIỆN THOẠI TÍN PHÁT', 'QUÁN NHẬU 79',
  'NHA KHOA SÀI GÒN', 'GẠO MINH PHÁT', 'SPA THU HÀ', 'KHÁCH SẠN HOA SEN',
];
const SIGN_BG = ['#c62828', '#1565c0', '#2e7d32', '#f9a825', '#6a1b9a', '#ef6c00', '#00838f', '#ad1457'];
export const SIGN_COUNT = SIGNS.length;

export function makeSignTexture() {
  // 16 biển ngang (cột trái, 512×64) + 16 biển dọc (cột phải, 64×256)
  const c = document.createElement('canvas');
  c.width = 1024; c.height = 1024;
  const g = c.getContext('2d');
  SIGNS.forEach((name, i) => {
    const bg = SIGN_BG[i % SIGN_BG.length];
    const fg = (i % SIGN_BG.length) === 3 ? '#b71c1c' : '#fff';
    // ngang
    const y = i * 64;
    g.fillStyle = bg; g.fillRect(0, y, 512, 64);
    g.fillStyle = 'rgba(255,255,255,0.85)'; g.fillRect(0, y, 512, 3); g.fillRect(0, y + 61, 512, 3);
    g.fillStyle = fg; g.font = 'bold 38px Roboto, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillText(name, 256, y + 33, 490);
    // dọc
    const x = 512 + (i % 8) * 64, yy = Math.floor(i / 8) * 512;
    g.fillStyle = bg; g.fillRect(x + 2, yy, 60, 512);
    g.fillStyle = fg; g.font = 'bold 40px Roboto, sans-serif';
    const words = name.split(' ');
    words.forEach((w, k) => {
      g.save(); g.translate(x + 32, yy + 40 + k * (470 / words.length)); g.font = `bold ${Math.min(40, 260 / w.length)}px Roboto, sans-serif`;
      g.fillText(w, 0, 10); g.restore();
    });
  });
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 4;
  return t;
}

// UV (u0, v0, u1, v1) của biển i trong atlas (flipY: v = 1 - y/1024)
export function signUV(i, vertical) {
  if (!vertical) return [0, 1 - (i * 64 + 64) / 1024, 0.5, 1 - (i * 64) / 1024];
  const x = 512 + (i % 8) * 64, y = Math.floor(i / 8) * 512;
  return [x / 1024, 1 - (y + 512) / 1024, (x + 64) / 1024, 1 - y / 1024];
}
