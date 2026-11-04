// Xe máy NPC chạy ngẫu nhiên theo đồ thị đường quanh người chơi.
import * as THREE from '../three.module.min.js';
import { motoGeometry } from './vehicles.js';
import { mulberry } from './city.js';

const COLORS = [0xd32f2f, 0x1976d2, 0x388e3c, 0xfbc02d, 0xeeeeee, 0x424242, 0x8e24aa, 0xf57c00, 0x00897b, 0xc2185b];

export class Traffic {
  constructor(scene, graph, material, roadWidth, count = 160) {
    this.g = graph; this.roadWidth = roadWidth;
    this.rnd = mulberry(42);
    this.mesh = new THREE.InstancedMesh(motoGeometry(0xffffff, 0xdddddd), material, count);
    this.mesh.frustumCulled = false;
    const c = new THREE.Color();
    for (let i = 0; i < count; i++) this.mesh.setColorAt(i, c.setHex(COLORS[i % COLORS.length]));
    scene.add(this.mesh);
    this.npcs = Array.from({ length: count }, () => ({ a: -1, b: -1, t: 0, len: 1, cls: 4, speed: 8, lane: 1.5, alive: false }));
    this.dummy = new THREE.Object3D();
  }

  spawn(n, px, pz, minR) {
    const g = this.g, near = g.nodesNear(px, pz, 260);
    for (let tries = 0; tries < 12 && near.length; tries++) {
      const a = near[Math.floor(this.rnd() * near.length)];
      const d = Math.hypot(g.x[a] - px, g.z[a] - pz);
      if (d < minR || d > 260) continue;
      const p = this.pickEdge(a, -1);
      if (p < 0) continue;
      n.a = a; n.b = g.adjTo[p]; n.cls = g.adjCls[p]; n.len = Math.max(0.5, g.adjLen[p]); n.t = this.rnd() * n.len;
      n.speed = 6 + this.rnd() * 6;
      const half = this.roadWidth[n.cls] / 2;
      n.lane = 0.8 + this.rnd() * Math.max(0.3, half - 1.2);
      n.alive = true;
      return;
    }
    n.alive = false;
  }

  pickEdge(node, avoid) {
    const g = this.g, s = g.adjStart[node], e = g.adjStart[node + 1];
    const opts = [];
    for (let p = s; p < e; p++) if (g.adjCls[p] <= 4 && g.adjTo[p] !== avoid) opts.push(p);
    if (!opts.length) for (let p = s; p < e; p++) if (g.adjCls[p] <= 4) opts.push(p);
    return opts.length ? opts[Math.floor(this.rnd() * opts.length)] : -1;
  }

  update(dt, px, pz, firstFrame) {
    const g = this.g, dm = this.dummy;
    this.npcs.forEach((n, i) => {
      if (!n.alive) this.spawn(n, px, pz, firstFrame ? 5 : 140);
      if (!n.alive) { dm.position.set(0, -100, 0); dm.updateMatrix(); this.mesh.setMatrixAt(i, dm.matrix); return; }
      const ax = g.x[n.a], az = g.z[n.a], bx = g.x[n.b], bz = g.z[n.b];
      const dx = (bx - ax) / n.len, dz = (bz - az) / n.len;
      const x = ax + dx * n.t - dz * n.lane, z = az + dz * n.t + dx * n.lane;
      // tránh tông người chơi: chậm lại nếu người chơi ở ngay phía trước
      const rx = px - x, rz = pz - z, ahead = rx * dx + rz * dz;
      const blocked = ahead > 0 && ahead < 6 && Math.abs(rx * -dz + rz * dx) < 1.5;
      n.t += (blocked ? 0 : n.speed) * dt;
      while (n.t >= n.len) {
        n.t -= n.len;
        const p = this.pickEdge(n.b, n.a);
        if (p < 0) { n.alive = false; break; }
        n.a = n.b; n.b = g.adjTo[p]; n.cls = g.adjCls[p]; n.len = Math.max(0.5, g.adjLen[p]);
        n.lane = Math.min(n.lane, Math.max(0.6, this.roadWidth[n.cls] / 2 - 0.6));
      }
      if (Math.hypot(x - px, z - pz) > 300) n.alive = false;
      dm.position.set(x, 0, z);
      dm.rotation.set(0, Math.atan2(-dx, -dz), 0);
      dm.updateMatrix();
      this.mesh.setMatrixAt(i, dm.matrix);
    });
    this.mesh.instanceMatrix.needsUpdate = true;
  }
}
