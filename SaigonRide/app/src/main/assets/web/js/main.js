// Saigon Ride — vòng lặp chính: xe, camera, điều khiển, bản đồ, tự lái.
import * as THREE from '../three.module.min.js';
import { City } from './city.js';
import { RoadGraph } from './graph.js';
import { VEHICLES, makeVehicleMesh } from './vehicles.js';
import { Traffic } from './traffic.js';

const $ = (id) => document.getElementById(id);
const SKY = 0xcfe0ea;

// ---------- Renderer, cảnh, ánh sáng ----------
const canvas = $('view');
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 1.6));
const scene = new THREE.Scene();
scene.background = new THREE.Color(SKY);
scene.fog = new THREE.Fog(SKY, 120, 620);
const camera = new THREE.PerspectiveCamera(65, 1, 0.5, 900);
scene.add(new THREE.HemisphereLight(0xeaf4ff, 0x8a8170, 1.3));
const sun = new THREE.DirectionalLight(0xfff1d6, 1.4);
sun.position.set(-0.5, 1, 0.35);
scene.add(sun);

function resize() {
  const w = window.innerWidth, h = window.innerHeight;
  renderer.setSize(w, h, false);
  camera.aspect = w / h;
  camera.updateProjectionMatrix();
}
window.addEventListener('resize', resize);
resize();

// ---------- Trạng thái người chơi ----------
const state = {
  kind: 'moto', x: 0, z: 0, heading: 0, speed: 0,
  limit: 0.8, hold: false, camMode: 'third',
  lookYaw: 0, lookPitch: 0,
  route: null, routeIdx: 0, auto: false, destName: '',
};
const input = { left: false, right: false, gas: false, brake: false };

let city, graph, traffic, meta, vehicleMesh, routeMesh, ground;
const flatMat = new THREE.MeshLambertMaterial({ vertexColors: true });

// ---------- Tải dữ liệu ----------
async function boot() {
  const setLoad = (p, t) => { $('loadFill').style.width = `${Math.round(p * 100)}%`; if (t) $('loadText').textContent = t; };
  setLoad(0.05, 'Đang tải thông tin bản đồ…');
  meta = await (await fetch('data/meta.json')).json();
  setLoad(0.15, 'Đang tải mạng lưới đường…');
  graph = new RoadGraph(await (await fetch('data/graph.json')).json());

  // Mặt đất 2 km chia lưới nhỏ, đi theo xe. Không dùng 1 tấm khổng lồ: tam giác quá lớn
  // bị nội suy độ sâu sai và che mất mặt đường.
  ground = new THREE.Mesh(new THREE.PlaneGeometry(2000, 2000, 40, 40), new THREE.MeshLambertMaterial({ color: 0x6f6c63 }));
  ground.rotation.x = -Math.PI / 2;
  ground.position.y = -0.1;
  scene.add(ground);

  city = new City(scene, meta);
  traffic = new Traffic(scene, graph, flatMat, meta.roadWidth);

  // Xuất phát ở Chợ Bến Thành (hoặc địa danh đầu tiên)
  const start = meta.landmarks.find((l) => l.name.includes('Bến Thành')) || meta.landmarks[0];
  if (start) {
    const nd = start.node;
    state.x = graph.x[nd]; state.z = graph.z[nd];
    // quay đầu theo hướng cạnh đầu tiên
    const p = graph.adjStart[nd];
    if (p < graph.adjStart[nd + 1]) { const to = graph.adjTo[p]; state.heading = Math.atan2(-(graph.x[to] - state.x), -(graph.z[to] - state.z)); }
  } else {
    state.x = (meta.bounds[0] + meta.bounds[2]) / 2; state.z = (meta.bounds[1] + meta.bounds[3]) / 2;
  }
  // Tham số test trên máy tính: index.html?x=..&z=..&h=..&cam=top
  const q = new URLSearchParams(location.search);
  if (q.has('x')) { state.x = Number(q.get('x')); state.z = Number(q.get('z')); }
  if (q.has('h')) state.heading = Number(q.get('h'));
  if (q.has('cam')) state.camMode = q.get('cam');
  setVehicle(q.get('v') || localStorageGet('vehicle') || 'moto');

  city.update(state.x, state.z, 1);
  setLoad(0.25, 'Đang dựng thành phố 3D…');
  const total = city.pendingCount();
  while (city.pendingCount() > 0) {
    await new Promise((r) => setTimeout(r, 0));
    city.buildPending();
    setLoad(0.25 + 0.7 * (1 - city.pendingCount() / Math.max(1, total)));
  }
  buildMapImage();
  buildLandmarkList();
  traffic.update(0, state.x, state.z, true);
  if (q.has('dest')) { const l = meta.landmarks[Number(q.get('dest'))]; planRoute({ x: l.x, z: l.z }, l.name); }
  setLoad(1, 'Xong!');
  $('loading').style.display = 'none';
  last = performance.now();
  requestAnimationFrame(loop);
}

function localStorageGet(k) { try { return localStorage.getItem(k); } catch { return null; } }
function localStorageSet(k, v) { try { localStorage.setItem(k, v); } catch { /* bỏ qua */ } }

// ---------- Xe ----------
function setVehicle(kind) {
  state.kind = kind;
  localStorageSet('vehicle', kind);
  if (vehicleMesh) { scene.remove(vehicleMesh); vehicleMesh.geometry.dispose(); }
  vehicleMesh = makeVehicleMesh(kind, flatMat);
  scene.add(vehicleMesh);
  document.querySelectorAll('#vehicles button').forEach((b) => b.classList.toggle('on', b.dataset.v === kind));
  state.speed = Math.min(state.speed, maxSpeed());
  updateLimitLabel();
  if (state.route && state.destName) planRoute(state.route[state.route.length - 1], state.destName);
}

const maxSpeed = () => VEHICLES[state.kind].maxKmh / 3.6 * state.limit;
function updateLimitLabel() { $('limitVal').textContent = Math.round(VEHICLES[state.kind].maxKmh * state.limit); }

// ---------- Tìm đường ----------
function planRoute(dest, name) {
  const v = VEHICLES[state.kind];
  const s = graph.nearest(state.x, state.z, v.maxCls), g = graph.nearest(dest.x, dest.z, v.maxCls);
  let path = graph.findPath(s, g, v.maxCls) || graph.findPath(s, g, 5) || graph.findPath(s, g, 5, true);
  if (!path || path.length < 2) { showBanner('Không tìm được đường tới đó 😢', 3000); return; }
  path.unshift({ x: state.x, z: state.z });
  state.route = path; state.routeIdx = 1; state.destName = name || 'điểm đã chọn';
  state.auto = true;
  drawRouteMesh();
  $('btnAuto').style.display = ''; $('btnCancel').style.display = '';
  refreshAutoBtn();
  showBanner(`Đã tìm đường tới ${state.destName}: ${fmtDist(routeRemaining())}`, 2500);
}

function clearRoute() {
  state.route = null; state.auto = false;
  if (routeMesh) { scene.remove(routeMesh); routeMesh.geometry.dispose(); routeMesh = null; }
  $('btnAuto').style.display = 'none'; $('btnCancel').style.display = 'none';
}

function drawRouteMesh() {
  if (routeMesh) { scene.remove(routeMesh); routeMesh.geometry.dispose(); }
  const pos = [], r = state.route, hw = 0.9, y = 0.2;
  for (let i = 0; i + 1 < r.length; i++) {
    const a = r[i], b = r[i + 1], L = Math.hypot(b.x - a.x, b.z - a.z);
    if (L < 0.01) continue;
    const nx = -(b.z - a.z) / L * hw, nz = (b.x - a.x) / L * hw;
    pos.push(a.x + nx, y, a.z + nz, b.x - nx, y, b.z - nz, b.x + nx, y, b.z + nz);
    pos.push(a.x + nx, y, a.z + nz, a.x - nx, y, a.z - nz, b.x - nx, y, b.z - nz);
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  routeMesh = new THREE.Mesh(g, new THREE.MeshBasicMaterial({ color: 0x2196f3, transparent: true, opacity: 0.75, side: THREE.DoubleSide, depthWrite: false }));
  scene.add(routeMesh);
}

function routeRemaining() {
  if (!state.route) return 0;
  const r = state.route;
  let d = Math.hypot(r[state.routeIdx].x - state.x, r[state.routeIdx].z - state.z);
  for (let i = state.routeIdx; i + 1 < r.length; i++) d += Math.hypot(r[i + 1].x - r[i].x, r[i + 1].z - r[i].z);
  return d;
}

const fmtDist = (m) => (m >= 1000 ? `${(m / 1000).toFixed(1)} km` : `${Math.round(m)} m`);

// ---------- Vật lý xe ----------
function angleDiff(a, b) { let d = a - b; while (d > Math.PI) d -= 2 * Math.PI; while (d < -Math.PI) d += 2 * Math.PI; return d; }

function stepVehicle(dt) {
  const v = VEHICLES[state.kind];
  let steer = (input.right ? 1 : 0) - (input.left ? 1 : 0);
  if (steer && state.auto) { state.auto = false; refreshAutoBtn(); showBanner('Đã chuyển sang tự lái tay', 1500); }

  let target;
  if (state.auto && state.route) {
    // Bám tuyến: tiến dần tới điểm trên tuyến, giảm tốc ở khúc cua
    const r = state.route;
    while (state.routeIdx < r.length - 1) {
      const p = r[state.routeIdx], q = r[state.routeIdx + 1];
      const d = Math.hypot(p.x - state.x, p.z - state.z);
      const segx = q.x - p.x, segz = q.z - p.z, proj = (state.x - p.x) * segx + (state.z - p.z) * segz;
      if (d < 3 || proj > 0) state.routeIdx++; else break;
    }
    const look = lookAhead(6 + state.speed * 0.6);
    const want = Math.atan2(-(look.x - state.x), -(look.z - state.z));
    const diff = angleDiff(want, state.heading);
    steer = THREE.MathUtils.clamp(-diff * 2.5, -1, 1);
    const far = lookAhead(18), turn = Math.abs(angleDiff(Math.atan2(-(far.x - state.x), -(far.z - state.z)), state.heading));
    target = maxSpeed() * THREE.MathUtils.clamp(1.1 - turn * 0.9, 0.25, 1);
    const remain = routeRemaining();
    if (remain < 25) target = Math.min(target, remain * 0.35);
    if (remain < 4) {
      state.auto = false; refreshAutoBtn(); target = 0;
      showBanner(`🎉 Đã tới ${state.destName}!`, 4000);
      clearRoute();
    }
  } else {
    target = input.gas ? maxSpeed() : 0;
  }
  if (state.hold) target = 0;

  if (input.brake && !state.auto) {
    state.speed = state.speed > 0.2 ? Math.max(0, state.speed - v.brake * dt) : Math.max(-2.5, state.speed - 1.2 * dt); // lùi chậm
  } else if (state.speed < target) {
    state.speed = Math.min(target, state.speed + v.accel * dt);
  } else {
    const decel = state.auto || state.hold ? v.brake : 0.8; // nhả ga thì trôi chậm lại
    state.speed = state.speed < 0 ? Math.min(0, state.speed + 2 * dt) : Math.max(target, state.speed - decel * dt);
  }

  const grip = Math.min(1, Math.abs(state.speed) / 3);
  state.heading -= steer * v.steer * grip * Math.sign(state.speed || 1) * dt;

  const fx = -Math.sin(state.heading), fz = -Math.cos(state.heading);
  const nx = state.x + fx * state.speed * dt, nz = state.z + fz * state.speed * dt;
  const probe = Math.sign(state.speed) * (v.radius + 0.5);
  const blocked = !state.auto && city.insideBuilding(nx + fx * probe, nz + fz * probe) && !city.insideBuilding(state.x, state.z);
  if (blocked) {
    if (Math.abs(state.speed) > 4) showBanner('Bốp! Đụng tường rồi 😅', 1200);
    state.speed = 0;
  } else {
    state.x = nx; state.z = nz;
  }
}

function lookAhead(dist) {
  const r = state.route;
  let px = state.x, pz = state.z, left = dist;
  for (let i = state.routeIdx; i < r.length; i++) {
    const d = Math.hypot(r[i].x - px, r[i].z - pz);
    if (d >= left) return { x: px + (r[i].x - px) * left / d, z: pz + (r[i].z - pz) * left / d };
    left -= d; px = r[i].x; pz = r[i].z;
  }
  return r[r.length - 1];
}

// ---------- Camera ----------
const camPos = new THREE.Vector3(), camTarget = new THREE.Vector3();
let camInit = false;
function updateCamera(dt) {
  const v = VEHICLES[state.kind];
  vehicleMesh.position.set(state.x, 0, state.z);
  vehicleMesh.rotation.set(0, state.heading, 0);
  const yaw = state.heading + state.lookYaw;
  const fx = -Math.sin(yaw), fz = -Math.cos(yaw);
  if (state.camMode === 'top') {
    camera.position.set(state.x, 70, state.z + 45);
    camera.lookAt(state.x, 0, state.z);
    return;
  }
  if (state.camMode === 'first') {
    vehicleMesh.visible = state.kind === 'bus' ? false : true;
    const hx = -Math.sin(state.heading), hz = -Math.cos(state.heading);
    const off = state.kind === 'bus' ? 4.5 : 0.1;
    camera.position.set(state.x + hx * off, v.eye, state.z + hz * off);
    camTarget.set(camera.position.x + fx * 10, v.eye + Math.tan(state.lookPitch) * 10 - 0.6, camera.position.z + fz * 10);
    camera.lookAt(camTarget);
    camInit = false;
    return;
  }
  vehicleMesh.visible = true;
  const [dist, height] = v.chase;
  const want = new THREE.Vector3(state.x - fx * dist, height + Math.max(0, state.lookPitch) * 8, state.z - fz * dist);
  if (!camInit) { camPos.copy(want); camInit = true; }
  camPos.lerp(want, 1 - Math.exp(-dt * 6));
  // camera không chui vào tường: kéo lại gần xe nếu điểm camera nằm trong nhà
  if (city.insideBuilding(camPos.x, camPos.z)) camPos.lerp(new THREE.Vector3(state.x, height, state.z), 0.6);
  camera.position.copy(camPos);
  camTarget.set(state.x + fx * 6, v.eye * 0.8 + Math.tan(state.lookPitch) * 6, state.z + fz * 6);
  camera.lookAt(camTarget);
}

// ---------- Minimap + bản đồ lớn ----------
let mapImg, mapScale = 0.35; // px trên 1 m của ảnh bản đồ
function buildMapImage() {
  const [x0, z0, x1, z1] = meta.bounds;
  const c = document.createElement('canvas');
  c.width = Math.ceil((x1 - x0) * mapScale) + 20; c.height = Math.ceil((z1 - z0) * mapScale) + 20;
  const g = c.getContext('2d');
  g.fillStyle = '#e9e6df'; g.fillRect(0, 0, c.width, c.height);
  g.lineCap = 'round';
  const widths = [3.2, 2.8, 2.4, 2, 1.2, 0.8], colors = ['#f2a33a', '#f6c35b', '#f8d77d', '#ffffff', '#ffffff', '#f4f2ee'];
  for (let cls = 5; cls >= 0; cls--) {
    g.strokeStyle = colors[cls]; g.lineWidth = widths[cls];
    g.beginPath();
    for (let a = 0; a < graph.n; a++)
      for (let p = graph.adjStart[a]; p < graph.adjStart[a + 1]; p++) {
        if (graph.adjCls[p] !== cls) continue;
        const b = graph.adjTo[p];
        if (b < a && hasEdge(b, a)) continue; // vẽ 1 lần cho đường 2 chiều
        g.moveTo((graph.x[a] - x0) * mapScale + 10, (graph.z[a] - z0) * mapScale + 10);
        g.lineTo((graph.x[b] - x0) * mapScale + 10, (graph.z[b] - z0) * mapScale + 10);
      }
    g.stroke();
  }
  mapImg = c;
}
function hasEdge(a, b) { for (let p = graph.adjStart[a]; p < graph.adjStart[a + 1]; p++) if (graph.adjTo[p] === b) return true; return false; }
const toMap = (x, z) => [(x - meta.bounds[0]) * mapScale + 10, (z - meta.bounds[1]) * mapScale + 10];

const mini = $('mini'), mg = mini.getContext('2d');
function drawMini() {
  const W = mini.width, H = mini.height, zoom = 2.2; // phóng to ảnh bản đồ
  mg.save();
  mg.fillStyle = '#e9e6df'; mg.fillRect(0, 0, W, H);
  mg.translate(W / 2, H / 2);
  mg.rotate(state.heading); // xoay theo hướng xe (hướng đi luôn hướng lên)
  mg.scale(zoom, zoom);
  const [px, py] = toMap(state.x, state.z);
  mg.drawImage(mapImg, -px, -py);
  if (state.route) drawRoute(mg, -px, -py, 2.5 / zoom * 2);
  mg.restore();
  // mũi tên xe
  mg.fillStyle = '#e53935';
  mg.beginPath(); mg.moveTo(W / 2, H / 2 - 12); mg.lineTo(W / 2 + 8, H / 2 + 9); mg.lineTo(W / 2, H / 2 + 4); mg.lineTo(W / 2 - 8, H / 2 + 9); mg.closePath(); mg.fill();
}

function drawRoute(g, ox, oy, w) {
  g.strokeStyle = '#1e88e5'; g.lineWidth = w; g.lineJoin = 'round';
  g.beginPath();
  state.route.forEach((p, i) => { const [x, y] = toMap(p.x, p.z); i ? g.lineTo(x + ox, y + oy) : g.moveTo(x + ox, y + oy); });
  g.stroke();
}

const big = $('bigCanvas');
let bigView = { s: 1, ox: 0, oy: 0 };
function openBigMap() {
  $('bigMap').style.display = 'block';
  const side = 264, W = window.innerWidth - side - 36, H = window.innerHeight - 24;
  const dpr = Math.min(2, window.devicePixelRatio);
  big.style.width = `${W}px`; big.style.height = `${H}px`;
  big.width = W * dpr; big.height = H * dpr;
  const s = Math.min(big.width / mapImg.width, big.height / mapImg.height);
  bigView = { s, ox: (big.width - mapImg.width * s) / 2, oy: (big.height - mapImg.height * s) / 2, dpr };
  drawBig();
}
function drawBig() {
  const g = big.getContext('2d'), { s, ox, oy } = bigView;
  g.fillStyle = '#d8d4cb'; g.fillRect(0, 0, big.width, big.height);
  g.save(); g.translate(ox, oy); g.scale(s, s);
  g.drawImage(mapImg, 0, 0);
  if (state.route) drawRoute(g, 0, 0, 4 / s);
  g.fillStyle = '#6d4c41'; g.font = `${12 / s}px sans-serif`;
  for (const l of meta.landmarks) {
    const [x, y] = toMap(l.x, l.z);
    g.beginPath(); g.arc(x, y, 4 / s, 0, 7); g.fill();
    g.fillText(l.name, x + 6 / s, y + 4 / s);
  }
  const [px, py] = toMap(state.x, state.z);
  g.fillStyle = '#e53935'; g.beginPath(); g.arc(px, py, 7 / s, 0, 7); g.fill();
  g.restore();
}
big.addEventListener('pointerup', (e) => {
  const r = big.getBoundingClientRect(), { s, ox, oy, dpr } = bigView;
  const mx = ((e.clientX - r.left) * dpr - ox) / s, my = ((e.clientY - r.top) * dpr - oy) / s;
  const x = (mx - 10) / mapScale + meta.bounds[0], z = (my - 10) / mapScale + meta.bounds[1];
  planRoute({ x, z }, 'điểm đã chọn');
  $('bigMap').style.display = 'none';
});

function buildLandmarkList() {
  const box = $('landmarks');
  for (const l of meta.landmarks) {
    const b = document.createElement('button');
    b.textContent = `📍 ${l.name}`;
    b.onclick = () => { planRoute({ x: l.x, z: l.z }, l.name); $('bigMap').style.display = 'none'; };
    box.appendChild(b);
  }
}

// ---------- Thông báo ----------
let bannerTimer = 0;
function showBanner(text, ms) {
  const b = $('banner');
  b.textContent = text; b.style.display = 'block';
  bannerTimer = ms;
}

// ---------- Điều khiển ----------
function holdButton(id, key) {
  const el = $(id);
  const on = (e) => { e.preventDefault(); input[key] = true; el.classList.add('pressed'); el.setPointerCapture?.(e.pointerId); };
  const off = () => { input[key] = false; el.classList.remove('pressed'); };
  el.addEventListener('pointerdown', on);
  el.addEventListener('pointerup', off);
  el.addEventListener('pointercancel', off);
  el.addEventListener('lostpointercapture', off);
}
holdButton('left', 'left'); holdButton('right', 'right'); holdButton('gas', 'gas'); holdButton('brake', 'brake');

document.querySelectorAll('#vehicles button').forEach((b) => b.addEventListener('click', () => setVehicle(b.dataset.v)));
$('limit').addEventListener('input', (e) => { state.limit = Number(e.target.value); updateLimitLabel(); });
$('btnStop').addEventListener('click', () => { state.hold = !state.hold; $('btnStop').classList.toggle('on', state.hold); $('btnStop').textContent = state.hold ? '▶ Đi tiếp' : '⏸ Dừng'; });
$('btnCam').addEventListener('click', () => { state.camMode = state.camMode === 'third' ? 'first' : 'third'; });
$('btnLook').addEventListener('click', () => { state.lookYaw = 0; state.lookPitch = 0; });
$('btnMap').addEventListener('click', openBigMap);
mini.addEventListener('click', openBigMap);
$('btnCloseMap').addEventListener('click', () => { $('bigMap').style.display = 'none'; });
$('btnAuto').addEventListener('click', () => { state.auto = !state.auto; refreshAutoBtn(); });
$('btnCancel').addEventListener('click', clearRoute);
function refreshAutoBtn() { $('btnAuto').classList.toggle('on', state.auto); $('btnAuto').textContent = state.auto ? '🤖 Đang tự lái' : '🤖 Tự lái'; }

// Vuốt trên màn hình để nhìn quanh
const drags = new Map();
canvas.addEventListener('pointerdown', (e) => { drags.set(e.pointerId, [e.clientX, e.clientY]); canvas.setPointerCapture(e.pointerId); });
canvas.addEventListener('pointermove', (e) => {
  const p = drags.get(e.pointerId);
  if (!p) return;
  state.lookYaw = THREE.MathUtils.clamp(state.lookYaw - (e.clientX - p[0]) * 0.006, -Math.PI * 0.95, Math.PI * 0.95);
  state.lookPitch = THREE.MathUtils.clamp(state.lookPitch - (e.clientY - p[1]) * 0.004, -0.5, 0.9);
  drags.set(e.pointerId, [e.clientX, e.clientY]);
});
const endDrag = (e) => drags.delete(e.pointerId);
canvas.addEventListener('pointerup', endDrag);
canvas.addEventListener('pointercancel', endDrag);
canvas.addEventListener('dblclick', () => { state.lookYaw = 0; state.lookPitch = 0; });

// Bàn phím (khi chạy trên máy tính)
const KEYS = { ArrowLeft: 'left', a: 'left', ArrowRight: 'right', d: 'right', ArrowUp: 'gas', w: 'gas', ArrowDown: 'brake', s: 'brake', ' ': 'brake' };
window.addEventListener('keydown', (e) => { if (KEYS[e.key]) { input[KEYS[e.key]] = true; e.preventDefault(); } });
window.addEventListener('keyup', (e) => { if (KEYS[e.key]) input[KEYS[e.key]] = false; });

// ---------- Vòng lặp ----------
let last = 0, chunkTimer = 0, miniTimer = 0, guideTimer = 0;
function loop(now) {
  const dt = Math.min(0.05, (now - last) / 1000);
  last = now;

  stepVehicle(dt);
  updateCamera(dt);
  traffic.update(dt, state.x, state.z, false);

  if ((chunkTimer -= dt) <= 0) {
    chunkTimer = 0.4;
    city.update(state.x, state.z, 2);
    ground.position.set(Math.round(state.x / 50) * 50, -0.1, Math.round(state.z / 50) * 50);
  }
  city.buildPending();

  $('speed').textContent = Math.round(Math.abs(state.speed) * 3.6);
  if ((miniTimer -= dt) <= 0) { miniTimer = 1 / 20; drawMini(); }
  if (state.route && (guideTimer -= dt) <= 0) {
    guideTimer = 1;
    if (bannerTimer <= 0) { const b = $('banner'); b.style.display = 'block'; b.textContent = `➡ ${state.destName}: còn ${fmtDist(routeRemaining())}`; }
  }
  if (bannerTimer > 0 && (bannerTimer -= dt * 1000) <= 0 && !state.route) $('banner').style.display = 'none';

  renderer.render(scene, camera);
  requestAnimationFrame(loop);
}

boot().catch((e) => { $('loadText').textContent = `Lỗi: ${e.message}`; console.error(e); });
