// Dựng 3D cho từng ô (chunk) 400 m từ dữ liệu đã xử lý sẵn bằng tools/build_data.py.
import * as THREE from '../three.module.min.js';
import { makeFacadeTexture, makeSignTexture, signUV, SIGN_COUNT } from './textures.js';
import { mergeParts, boxPart, cylPart, spherePart } from './geom.js';

const WALL_COLORS = [
  0xf3e3a1, 0xf6efe0, 0xcfe8d5, 0xf4c9c0, 0xc9dcef, 0xffffff,
  0xe9b98b, 0xd8d3c8, 0xf2d27a, 0xb9d7c5, 0xefd9e8, 0xe1e1d6,
];
const TALL_COLORS = [0xdfe6ec, 0xc8d6e2, 0xeeeeea, 0xb7c7d4];
const ROOF_COLORS = [0xd6d1c6, 0xb4553a, 0xc9c4b8, 0x9c4a34, 0xe0dbd0, 0x6f8f9c].map((h) => new THREE.Color(h)); // bê tông, ngói, tôn
const ROAD_COLORS = [0x4a4d52, 0x4f5257, 0x53565b, 0x585b60, 0x5e6166, 0x67696d, 0xa59a8a];
const SIDEWALK = new THREE.Color(0xb8b0a2);
const PARK = new THREE.Color(0x7fa65f), WATER = new THREE.Color(0x6f9fc0);

export class City {
  constructor(scene, meta) {
    this.scene = scene;
    this.meta = meta;
    this.chunks = new Map(); // key → {group, polys}
    this.loading = new Set();
    this.available = new Set(meta.chunks);
    this.queue = [];

    const facade = makeFacadeTexture();
    this.buildingMat = new THREE.MeshLambertMaterial({ map: facade, vertexColors: true });
    this.buildingMat.onBeforeCompile = (sh) => {
      sh.vertexShader = sh.vertexShader
        .replace('#include <common>', '#include <common>\nattribute float aStyle;\nvarying float vStyle;')
        .replace('#include <uv_vertex>', '#include <uv_vertex>\nvStyle = aStyle;');
      sh.fragmentShader = sh.fragmentShader
        .replace('#include <common>', '#include <common>\nvarying float vStyle;')
        .replace('#include <map_fragment>', `
          #ifdef USE_MAP
            if (vStyle >= 0.0) {
              float fl = floor(vMapUv.y);
              float halfV = fl < 0.5 ? 0.0 : 0.5;
              vec2 cuv = vec2((vStyle + clamp(fract(vMapUv.x), 0.02, 0.98)) / 8.0,
                              halfV + clamp(fract(vMapUv.y), 0.02, 0.98) * 0.5);
              diffuseColor *= texture2D(map, cuv);
            }
          #endif`);
    };
    this.flatMat = new THREE.MeshLambertMaterial({ vertexColors: true });
    this.signMat = new THREE.MeshLambertMaterial({ map: makeSignTexture(), side: THREE.DoubleSide, emissive: 0x222222 });
    this.wireMat = new THREE.LineBasicMaterial({ color: 0x1a1a1a });

    this.treeGeo = [
      mergeParts([cylPart(0.18, 0.25, 3, 6, 0, 1.5, 0, 0x6b4f3a), spherePart(2.4, 0, 4.4, 0, 0x4f8a3a, 1, 0.8, 1)]),
      mergeParts([cylPart(0.15, 0.22, 4, 6, 0, 2, 0, 0x5d4636), spherePart(1.8, 0, 5.2, 0, 0x5f9e45, 1, 1.2, 1)]),
      mergeParts([cylPart(0.25, 0.32, 5, 6, 0, 2.5, 0, 0x6b4f3a), spherePart(3.2, 0, 6.3, 0, 0x3f7a35, 1.1, 0.75, 1.1)]),
    ];
    this.poleGeo = mergeParts([
      boxPart(0.28, 8.5, 0.28, 0, 4.25, 0, 0x9c9a94),
      boxPart(1.6, 0.12, 0.12, 0, 7.6, 0, 0x5b5b5b),
      spherePart(0.55, 0, 6.6, 0.25, 0x1e1e1e, 1, 0.7, 1), // búi dây
      boxPart(0.5, 0.7, 0.4, 0, 5.6, 0.25, 0x6f706c), // hộp điện
    ]);
  }

  key(x, z) { const c = this.meta.chunk; return `${Math.floor(x / c)}_${Math.floor(z / c)}`; }

  // Gọi định kỳ: nạp ô quanh xe, bỏ ô ở xa
  update(px, pz, radius) {
    const c = this.meta.chunk, ci = Math.floor(px / c), cj = Math.floor(pz / c);
    const want = new Set();
    for (let i = ci - radius; i <= ci + radius; i++)
      for (let j = cj - radius; j <= cj + radius; j++) {
        const k = `${i}_${j}`;
        if (this.available.has(k)) want.add(k);
      }
    for (const [k, ch] of this.chunks) {
      const [i, j] = k.split('_').map(Number);
      if (Math.abs(i - ci) > radius + 1 || Math.abs(j - cj) > radius + 1) this.unload(k, ch);
    }
    const sorted = [...want].filter((k) => !this.chunks.has(k) && !this.loading.has(k))
      .sort((a, b) => dist2(a, ci, cj) - dist2(b, ci, cj));
    for (const k of sorted) { this.loading.add(k); this.load(k); }
  }

  async load(k) {
    try {
      const data = await (await fetch(`data/c_${k}.json`)).json();
      this.queue.push([k, data]);
    } catch (e) {
      console.warn('chunk', k, e);
      this.loading.delete(k);
    }
  }

  // Dựng tối đa 1 ô mỗi khung hình để không giật
  buildPending() {
    const item = this.queue.shift();
    if (!item) return 0;
    const [k, data] = item;
    this.loading.delete(k);
    if (!this.chunks.has(k)) {
      const ch = this.build(data);
      this.scene.add(ch.group);
      this.chunks.set(k, ch);
    }
    return this.queue.length + this.loading.size;
  }

  unload(k, ch) {
    this.scene.remove(ch.group);
    ch.group.traverse((o) => { if (o.geometry && !o.userData.shared) o.geometry.dispose(); });
    this.chunks.delete(k);
  }

  pendingCount() { return this.queue.length + this.loading.size; }

  // Va chạm: điểm (x,z) có nằm trong tòa nhà nào không
  insideBuilding(x, z) {
    const c = this.meta.chunk, ci = Math.floor(x / c), cj = Math.floor(z / c);
    for (let i = ci - 1; i <= ci + 1; i++)
      for (let j = cj - 1; j <= cj + 1; j++) {
        const ch = this.chunks.get(`${i}_${j}`);
        if (!ch) continue;
        for (const p of ch.polys) {
          if (x < p.minx || x > p.maxx || z < p.minz || z > p.maxz) continue;
          if (pointInPoly(x, z, p.pts)) return true;
        }
      }
    return false;
  }

  build(data) {
    const group = new THREE.Group();
    const polys = [];
    const rnd = mulberry(data.b.length * 131 + data.r.length);

    // ---------- Tòa nhà + biển hiệu ----------
    const B = new GeoBuf(true);
    const S = new GeoBuf(false);
    for (const b of data.b) {
      const h = b[0], style = b[1], tall = h > 30;
      const col = new THREE.Color(tall ? TALL_COLORS[b[2] % TALL_COLORS.length] : WALL_COLORS[b[2]]);
      const roof = ROOF_COLORS[tall ? (b[2] % 2) * 4 : b[2] % ROOF_COLORS.length];
      const n = (b.length - 3) / 2;
      const pts = new Float32Array(n * 2);
      let minx = 1e9, maxx = -1e9, minz = 1e9, maxz = -1e9;
      for (let i = 0; i < n; i++) {
        const x = b[3 + i * 2] / 10, z = b[4 + i * 2] / 10;
        pts[i * 2] = x; pts[i * 2 + 1] = z;
        minx = Math.min(minx, x); maxx = Math.max(maxx, x); minz = Math.min(minz, z); maxz = Math.max(maxz, z);
      }
      polys.push({ pts, minx, maxx, minz, maxz });
      let area = 0;
      for (let i = 0; i < n; i++) { const j = (i + 1) % n; area += pts[i * 2] * pts[j * 2 + 1] - pts[j * 2] * pts[i * 2 + 1]; }
      const flip = area > 0;

      let signDone = tall || rnd() > 0.65;
      for (let i = 0; i < n; i++) {
        const j = (i + 1) % n;
        const x0 = pts[i * 2], z0 = pts[i * 2 + 1], x1 = pts[j * 2], z1 = pts[j * 2 + 1];
        const len = Math.hypot(x1 - x0, z1 - z0);
        if (len < 0.05) continue;
        let nx = -(z1 - z0) / len, nz = (x1 - x0) / len; // pháp tuyến ra ngoài (khi area < 0)
        if (flip) { nx = -nx; nz = -nz; }
        const u1 = Math.max(1, Math.round(len / 4)), v1 = h / 3.2;
        const a = [x0, 0, z0], bb = [x1, 0, z1], c = [x1, h, z1], d = [x0, h, z0];
        const ua = [0, 0], ub = [u1, 0], uc = [u1, v1], ud = [0, v1];
        if (!flip) B.tri(a, bb, c, ua, ub, uc, nx, 0, nz, col, style), B.tri(a, c, d, ua, uc, ud, nx, 0, nz, col, style);
        else B.tri(a, c, bb, ua, uc, ub, nx, 0, nz, col, style), B.tri(a, d, c, ua, ud, uc, nx, 0, nz, col, style);

        // biển hiệu trên tường đủ dài
        if (!signDone && len > 3.5 && len < 30 && rnd() < 0.5) {
          signDone = true;
          const idx = Math.floor(rnd() * SIGN_COUNT);
          const mx = (x0 + x1) / 2 + nx * 0.12, mz = (z0 + z1) / 2 + nz * 0.12;
          const w = Math.min(len * 0.85, 9), dx = (x1 - x0) / len, dz = (z1 - z0) / len;
          const [u0, v0, uu1, vv1] = signUV(idx, false);
          const yb = 3.0, yt = 3.0 + Math.min(1.2, w / 6);
          const p0 = [mx - dx * w / 2, yb, mz - dz * w / 2], p1 = [mx + dx * w / 2, yb, mz + dz * w / 2];
          const p2 = [p1[0], yt, p1[2]], p3 = [p0[0], yt, p0[2]];
          // mặt nhìn từ ngoài: đọc chữ đúng chiều từ trái sang phải
          const L = flip ? [p1, p0, p3, p2] : [p0, p1, p2, p3];
          S.quad(L, [[u0, v0], [uu1, v0], [uu1, vv1], [u0, vv1]], nx, nz);
          if (h > 9 && rnd() < 0.5) { // biển dọc nhô ra
            const [a0, b0, a1, b1] = signUV((idx + 5) % SIGN_COUNT, true);
            const bx = (x0 + x1) / 2 + dx * (w / 2 - 0.3), bz = (z0 + z1) / 2 + dz * (w / 2 - 0.3);
            const q0 = [bx + nx * 0.2, 4.5, bz + nz * 0.2], q1 = [bx + nx * 1.1, 4.5, bz + nz * 1.1];
            S.quad([q0, q1, [q1[0], 8.2, q1[2]], [q0[0], 8.2, q0[2]]], [[a0, b0], [a1, b0], [a1, b1], [a0, b1]], dx, dz);
          }
        }
      }
      // mái
      const contour = [];
      for (let i = 0; i < n; i++) contour.push(new THREE.Vector2(pts[i * 2], pts[i * 2 + 1]));
      const tris = THREE.ShapeUtils.triangulateShape(contour, []);
      for (const [ia, ib, ic] of tris) {
        const a = [pts[ia * 2], h, pts[ia * 2 + 1]], bq = [pts[ib * 2], h, pts[ib * 2 + 1]], c = [pts[ic * 2], h, pts[ic * 2 + 1]];
        const cross = (bq[2] - a[2]) * (c[0] - a[0]) - (bq[0] - a[0]) * (c[2] - a[2]);
        if (cross >= 0) B.tri(a, bq, c, [0, 0], [0, 0], [0, 0], 0, 1, 0, roof, -1);
        else B.tri(a, c, bq, [0, 0], [0, 0], [0, 0], 0, 1, 0, roof, -1);
      }
    }
    if (B.count) group.add(new THREE.Mesh(B.geometry(), this.buildingMat));
    if (S.count) group.add(new THREE.Mesh(S.geometry(), this.signMat));

    // ---------- Đường, vỉa hè, vạch kẻ, công viên ----------
    const R = new GeoBuf(false, true);
    const widths = this.meta.roadWidth;
    for (const a of data.a) {
      const contour = [];
      for (let i = 1; i < a.length; i += 2) contour.push(new THREE.Vector2(a[i] / 10, a[i + 1] / 10));
      const y = a[0] === 2 ? 0.015 : 0.01;
      const col = a[0] === 2 ? WATER : PARK;
      for (const [ia, ib, ic] of THREE.ShapeUtils.triangulateShape(contour, [])) {
        R.flatTri(contour[ia], contour[ib], contour[ic], y, col);
      }
    }
    for (const r of data.r) {
      const cls = r[0];
      if (cls <= 4) ribbon(R, r, widths[cls] + 3.6, 0.03, SIDEWALK);
    }
    for (const r of data.r) {
      const cls = r[0];
      ribbon(R, r, widths[cls], 0.05 + (6 - cls) * 0.012, new THREE.Color(ROAD_COLORS[cls]));
      if (cls <= 3) dashes(R, r, 0.05 + (6 - cls) * 0.012 + 0.01);
    }
    if (R.count) group.add(new THREE.Mesh(R.geometry(), this.flatMat));

    // ---------- Cây ----------
    const byType = [[], [], []];
    for (let i = 0; i < data.t.length; i += 3) byType[data.t[i + 2]].push(data.t[i] / 10, data.t[i + 1] / 10);
    const m = new THREE.Matrix4(), q = new THREE.Quaternion(), s = new THREE.Vector3(), p = new THREE.Vector3(), up = new THREE.Vector3(0, 1, 0);
    byType.forEach((arr, ti) => {
      if (!arr.length) return;
      const inst = new THREE.InstancedMesh(this.treeGeo[ti], this.flatMat, arr.length / 2);
      inst.userData.shared = true;
      for (let i = 0; i < arr.length / 2; i++) {
        const sc = 0.8 + rnd() * 0.5;
        q.setFromAxisAngle(up, rnd() * 6.28); s.set(sc, sc * (0.85 + rnd() * 0.3), sc); p.set(arr[i * 2], 0, arr[i * 2 + 1]);
        inst.setMatrixAt(i, m.compose(p, q, s));
      }
      inst.computeBoundingSphere();
      group.add(inst);
    });

    // ---------- Cột điện + dây điện ----------
    let poleCount = 0;
    for (const line of data.p) poleCount += line.length / 2;
    if (poleCount) {
      const inst = new THREE.InstancedMesh(this.poleGeo, this.flatMat, poleCount);
      inst.userData.shared = true;
      const wire = [];
      let k = 0;
      for (const line of data.p) {
        for (let i = 0; i < line.length; i += 2) {
          const x = line[i] / 10, z = line[i + 1] / 10;
          const nx = i + 2 < line.length ? line[i + 2] / 10 : x, nz = i + 2 < line.length ? line[i + 3] / 10 : z;
          q.setFromAxisAngle(up, Math.atan2(nx - x, nz - z));
          inst.setMatrixAt(k++, m.compose(p.set(x, 0, z), q, s.set(1, 1, 1)));
          if (i + 2 < line.length) catenaries(wire, x, z, nx, nz, rnd);
        }
      }
      inst.computeBoundingSphere();
      group.add(inst);
      const wg = new THREE.BufferGeometry();
      wg.setAttribute('position', new THREE.Float32BufferAttribute(wire, 3));
      group.add(new THREE.LineSegments(wg, this.wireMat));
    }

    return { group, polys };
  }
}

// ---------- tiện ích hình học ----------
class GeoBuf {
  constructor(withStyle, flatNormalUp = false) {
    this.pos = []; this.nor = []; this.col = []; this.uv = []; this.sty = withStyle ? [] : null; this.count = 0; this.flatUp = flatNormalUp;
  }
  tri(a, b, c, ua, ub, uc, nx, ny, nz, col, style) {
    this.pos.push(...a, ...b, ...c);
    for (let i = 0; i < 3; i++) { this.nor.push(nx, ny, nz); this.col.push(col.r, col.g, col.b); this.sty.push(style); }
    this.uv.push(...ua, ...ub, ...uc);
    this.count += 3;
  }
  quad(P, U, nx, nz) {
    for (const i of [0, 1, 2, 0, 2, 3]) { this.pos.push(...P[i]); this.uv.push(...U[i]); this.nor.push(nx, 0, nz); }
    this.count += 6;
  }
  flatTri(a, b, c, y, col) {
    // luôn quay mặt lên trên
    const cross = (b.y - a.y) * (c.x - a.x) - (b.x - a.x) * (c.y - a.y);
    const order = cross >= 0 ? [a, b, c] : [a, c, b];
    for (const v of order) { this.pos.push(v.x, y, v.y); this.col.push(col.r, col.g, col.b); this.nor.push(0, 1, 0); }
    this.count += 3;
  }
  geometry() {
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(this.pos, 3));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(this.nor, 3));
    if (this.col.length) g.setAttribute('color', new THREE.Float32BufferAttribute(this.col, 3));
    if (this.uv.length) g.setAttribute('uv', new THREE.Float32BufferAttribute(this.uv, 2));
    if (this.sty) g.setAttribute('aStyle', new THREE.Float32BufferAttribute(this.sty, 1));
    g.computeBoundingSphere();
    return g;
  }
}

function ribbon(R, r, w, y, col) {
  const hw = w / 2;
  for (let i = 1; i + 3 < r.length; i += 2) {
    const ax = r[i] / 10, az = r[i + 1] / 10, bx = r[i + 2] / 10, bz = r[i + 3] / 10;
    const len = Math.hypot(bx - ax, bz - az);
    if (len < 0.01) continue;
    const nx = -(bz - az) / len * hw, nz = (bx - ax) / len * hw;
    const A = new THREE.Vector2(ax + nx, az + nz), B = new THREE.Vector2(bx + nx, bz + nz);
    const C = new THREE.Vector2(bx - nx, bz - nz), D = new THREE.Vector2(ax - nx, az - nz);
    R.flatTri(A, B, C, y, col); R.flatTri(A, C, D, y, col);
  }
  // đĩa tròn ở mỗi đỉnh để lấp khe ở khúc cua/giao lộ
  for (let i = 1; i < r.length; i += 2) {
    const cx = r[i] / 10, cz = r[i + 1] / 10, O = new THREE.Vector2(cx, cz);
    for (let k = 0; k < 10; k++) {
      const a0 = k / 10 * Math.PI * 2, a1 = (k + 1) / 10 * Math.PI * 2;
      R.flatTri(O, new THREE.Vector2(cx + Math.cos(a0) * hw, cz + Math.sin(a0) * hw), new THREE.Vector2(cx + Math.cos(a1) * hw, cz + Math.sin(a1) * hw), y, col);
    }
  }
}

const DASH = new THREE.Color(0xf2f2f2);
function dashes(R, r, y) {
  let carry = 0;
  for (let i = 1; i + 3 < r.length; i += 2) {
    const ax = r[i] / 10, az = r[i + 1] / 10, bx = r[i + 2] / 10, bz = r[i + 3] / 10;
    const len = Math.hypot(bx - ax, bz - az);
    if (len < 0.01) continue;
    const dx = (bx - ax) / len, dz = (bz - az) / len, nx = -dz * 0.08, nz = dx * 0.08;
    let d = carry;
    while (d + 3 < len) {
      const sx = ax + dx * d, sz = az + dz * d, ex = sx + dx * 3, ez = sz + dz * 3;
      const A = new THREE.Vector2(sx + nx, sz + nz), B = new THREE.Vector2(ex + nx, ez + nz), C = new THREE.Vector2(ex - nx, ez - nz), D = new THREE.Vector2(sx - nx, sz - nz);
      R.flatTri(A, B, C, y, DASH); R.flatTri(A, C, D, y, DASH);
      d += 9;
    }
    carry = Math.max(0, d - len);
  }
}

// 4–7 sợi dây võng giữa 2 cột — "mì dây" Sài Gòn
function catenaries(out, x0, z0, x1, z1, rnd) {
  const n = 4 + Math.floor(rnd() * 4);
  const L = Math.hypot(x1 - x0, z1 - z0);
  if (L < 2 || L > 80) return;
  const nx = -(z1 - z0) / L, nz = (x1 - x0) / L;
  for (let w = 0; w < n; w++) {
    const off = (w - n / 2) * 0.12, h = 6.2 + rnd() * 1.3, sag = 0.4 + rnd() * 1.2;
    let px = x0 + nx * off, pz = z0 + nz * off, py = h;
    for (let k = 1; k <= 10; k++) {
      const t = k / 10;
      const x = x0 + (x1 - x0) * t + nx * off, z = z0 + (z1 - z0) * t + nz * off, y = h - sag * 4 * t * (1 - t);
      out.push(px, py, pz, x, y, z);
      px = x; py = y; pz = z;
    }
  }
}

function pointInPoly(x, z, pts) {
  let inside = false;
  const n = pts.length / 2;
  for (let i = 0, j = n - 1; i < n; j = i++) {
    const xi = pts[i * 2], zi = pts[i * 2 + 1], xj = pts[j * 2], zj = pts[j * 2 + 1];
    if ((zi > z) !== (zj > z) && x < (xj - xi) * (z - zi) / (zj - zi) + xi) inside = !inside;
  }
  return inside;
}

function dist2(k, ci, cj) { const [i, j] = k.split('_').map(Number); return (i - ci) ** 2 + (j - cj) ** 2; }

export function mulberry(a) {
  return () => { a |= 0; a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}
