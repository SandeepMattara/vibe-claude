// Ghép nhiều khối đơn giản (hộp, trụ, cầu) thành 1 geometry có màu theo đỉnh — dùng cho cây, cột, xe.
import * as THREE from '../three.module.min.js';

function colored(geo, color, x, y, z) {
  const g = geo.index ? geo.toNonIndexed() : geo;
  g.translate(x, y, z);
  const c = new THREE.Color(color), n = g.attributes.position.count, arr = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) { arr[i * 3] = c.r; arr[i * 3 + 1] = c.g; arr[i * 3 + 2] = c.b; }
  g.setAttribute('color', new THREE.BufferAttribute(arr, 3));
  g.deleteAttribute('uv');
  return g;
}

export const boxPart = (w, h, d, x, y, z, color) => colored(new THREE.BoxGeometry(w, h, d), color, x, y, z);

export const cylPart = (rt, rb, h, seg, x, y, z, color) => colored(new THREE.CylinderGeometry(rt, rb, h, seg), color, x, y, z);

export function spherePart(r, x, y, z, color, sx = 1, sy = 1, sz = 1) {
  const g = new THREE.IcosahedronGeometry(r, 1);
  g.scale(sx, sy, sz);
  return colored(g, color, x, y, z);
}

// Bánh xe: trụ nằm ngang theo trục x
export function wheelPart(r, w, x, y, z, color = 0x1b1b1b) {
  const g = new THREE.CylinderGeometry(r, r, w, 12);
  g.rotateZ(Math.PI / 2);
  return colored(g, color, x, y, z);
}

export function mergeParts(parts) {
  let total = 0;
  for (const p of parts) total += p.attributes.position.count;
  const pos = new Float32Array(total * 3), nor = new Float32Array(total * 3), col = new Float32Array(total * 3);
  let o = 0;
  for (const p of parts) {
    pos.set(p.attributes.position.array, o * 3);
    nor.set(p.attributes.normal.array, o * 3);
    col.set(p.attributes.color.array, o * 3);
    o += p.attributes.position.count;
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  g.setAttribute('normal', new THREE.BufferAttribute(nor, 3));
  g.setAttribute('color', new THREE.BufferAttribute(col, 3));
  g.computeBoundingSphere();
  return g;
}
