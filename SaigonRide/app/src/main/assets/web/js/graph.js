// Đồ thị đường (từ graph.json) + tìm đường A*.
// Lớp đường: 0 cao tốc/trục chính, 1 primary, 2 secondary, 3 tertiary, 4 nội khu, 5 hẻm/service
const CLASS_COST = [0.8, 0.85, 0.9, 1.0, 1.15, 1.5];
const CELL = 50;

export class RoadGraph {
  constructor(json) {
    const n = json.n.length / 2;
    this.n = n;
    this.x = new Float32Array(n); this.z = new Float32Array(n);
    for (let i = 0; i < n; i++) { this.x[i] = json.n[i * 2] / 10; this.z[i] = json.n[i * 2 + 1] / 10; }

    // Danh sách kề có hướng dạng CSR: adjStart[i]..adjStart[i+1]
    const e = json.e, m = e.length / 4, deg = new Uint32Array(n + 1);
    for (let k = 0; k < m; k++) { deg[e[k * 4]]++; if (!e[k * 4 + 3]) deg[e[k * 4 + 1]]++; }
    this.adjStart = new Uint32Array(n + 1);
    for (let i = 0; i < n; i++) this.adjStart[i + 1] = this.adjStart[i] + deg[i];
    const fill = this.adjStart.slice(0, n);
    const total = this.adjStart[n];
    this.adjTo = new Uint32Array(total); this.adjCls = new Uint8Array(total); this.adjLen = new Float32Array(total);
    const add = (a, b, cls) => {
      const p = fill[a]++;
      this.adjTo[p] = b; this.adjCls[p] = cls; this.adjLen[p] = Math.hypot(this.x[b] - this.x[a], this.z[b] - this.z[a]);
    };
    for (let k = 0; k < m; k++) {
      const a = e[k * 4], b = e[k * 4 + 1], cls = e[k * 4 + 2];
      add(a, b, cls);
      if (!e[k * 4 + 3]) add(b, a, cls);
    }

    this.grid = new Map();
    for (let i = 0; i < n; i++) {
      const key = `${Math.floor(this.x[i] / CELL)}_${Math.floor(this.z[i] / CELL)}`;
      let arr = this.grid.get(key);
      if (!arr) this.grid.set(key, (arr = []));
      arr.push(i);
    }
  }

  hasClass(i, maxCls) {
    for (let p = this.adjStart[i]; p < this.adjStart[i + 1]; p++) if (this.adjCls[p] <= maxCls) return true;
    return false;
  }

  nearest(x, z, maxCls = 5, maxR = 6) {
    const cx = Math.floor(x / CELL), cz = Math.floor(z / CELL);
    let best = -1, bd = Infinity;
    for (let r = 0; r <= maxR; r++) {
      for (let i = cx - r; i <= cx + r; i++)
        for (let j = cz - r; j <= cz + r; j++) {
          if (Math.max(Math.abs(i - cx), Math.abs(j - cz)) !== r) continue;
          for (const k of this.grid.get(`${i}_${j}`) || []) {
            if (!this.hasClass(k, maxCls)) continue;
            const d = (this.x[k] - x) ** 2 + (this.z[k] - z) ** 2;
            if (d < bd) { bd = d; best = k; }
          }
        }
      if (best >= 0 && r >= 1) break;
    }
    return best;
  }

  nodesNear(x, z, radius) {
    const out = [], r = Math.ceil(radius / CELL), cx = Math.floor(x / CELL), cz = Math.floor(z / CELL);
    for (let i = cx - r; i <= cx + r; i++)
      for (let j = cz - r; j <= cz + r; j++)
        for (const k of this.grid.get(`${i}_${j}`) || []) out.push(k);
    return out;
  }

  // A*: trả về danh sách điểm [{x,z}] hoặc null
  findPath(start, goal, maxCls = 5, ignoreOneway = false) {
    if (start < 0 || goal < 0) return null;
    const n = this.n, g = new Float32Array(n).fill(Infinity), from = new Int32Array(n).fill(-1), closed = new Uint8Array(n);
    const heap = new MinHeap();
    const gx = this.x[goal], gz = this.z[goal];
    const h = (i) => Math.hypot(this.x[i] - gx, this.z[i] - gz) * 0.8;
    g[start] = 0; heap.push(start, h(start));
    // Đi ngược một chiều: thêm cạnh ngược (tốn gấp 3) khi được phép
    const reverse = ignoreOneway ? this.reverseAdj() : null;
    while (heap.size) {
      const cur = heap.pop();
      if (cur === goal) break;
      if (closed[cur]) continue;
      closed[cur] = 1;
      const relax = (to, cost) => {
        const ng = g[cur] + cost;
        if (ng < g[to]) { g[to] = ng; from[to] = cur; heap.push(to, ng + h(to)); }
      };
      for (let p = this.adjStart[cur]; p < this.adjStart[cur + 1]; p++) {
        if (this.adjCls[p] > maxCls) continue;
        relax(this.adjTo[p], this.adjLen[p] * CLASS_COST[this.adjCls[p]]);
      }
      if (reverse) for (const [to, len] of reverse[cur] || []) relax(to, len * 3);
    }
    if (from[goal] < 0 && start !== goal) return null;
    const path = [];
    for (let i = goal; i >= 0; i = from[i]) { path.push({ x: this.x[i], z: this.z[i] }); if (i === start) break; }
    return path.reverse();
  }

  reverseAdj() {
    if (this._rev) return this._rev;
    const rev = [];
    for (let a = 0; a < this.n; a++)
      for (let p = this.adjStart[a]; p < this.adjStart[a + 1]; p++) {
        const b = this.adjTo[p];
        (rev[b] || (rev[b] = [])).push([a, this.adjLen[p]]);
      }
    return (this._rev = rev);
  }
}

class MinHeap {
  constructor() { this.ids = []; this.keys = []; }
  get size() { return this.ids.length; }
  push(id, key) {
    const ids = this.ids, keys = this.keys;
    let i = ids.length; ids.push(id); keys.push(key);
    while (i > 0) {
      const p = (i - 1) >> 1;
      if (keys[p] <= key) break;
      ids[i] = ids[p]; keys[i] = keys[p]; i = p;
    }
    ids[i] = id; keys[i] = key;
  }
  pop() {
    const ids = this.ids, keys = this.keys, top = ids[0];
    const lastId = ids.pop(), lastKey = keys.pop();
    if (ids.length) {
      let i = 0;
      const n = ids.length;
      while (true) {
        let c = i * 2 + 1;
        if (c >= n) break;
        if (c + 1 < n && keys[c + 1] < keys[c]) c++;
        if (keys[c] >= lastKey) break;
        ids[i] = ids[c]; keys[i] = keys[c]; i = c;
      }
      ids[i] = lastId; keys[i] = lastKey;
    }
    return top;
  }
}
