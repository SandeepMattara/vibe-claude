// Thông số + mô hình low-poly cho 3 loại xe. Xe hướng về -z (phía trước).
import * as THREE from '../three.module.min.js';
import { mergeParts, boxPart, spherePart, wheelPart } from './geom.js';

export const VEHICLES = {
  bike: {
    name: 'Xe đạp', maxKmh: 25, accel: 1.2, brake: 3.5, steer: 1.4, eye: 1.65,
    chase: [4.5, 2.2], maxCls: 5, radius: 0.5,
  },
  moto: {
    name: 'Xe máy', maxKmh: 60, accel: 3.0, brake: 6.0, steer: 1.25, eye: 1.45,
    chase: [5.5, 2.4], maxCls: 5, radius: 0.6,
  },
  bus: {
    name: 'Xe buýt', maxKmh: 50, accel: 1.0, brake: 3.0, steer: 0.55, eye: 2.9,
    chase: [16, 6], maxCls: 4, radius: 1.6,
  },
};

function rider(y, shirt) {
  return [
    boxPart(0.42, 0.6, 0.28, 0, y + 0.3, 0.05, shirt),
    spherePart(0.16, 0, y + 0.78, 0.02, 0xd9a77b),
    spherePart(0.19, 0, y + 0.86, 0.04, 0xf5f5f5, 1, 0.75, 1.05), // mũ bảo hiểm
    boxPart(0.12, 0.55, 0.12, 0.13, y + 0.3, -0.32, shirt), // tay
    boxPart(0.12, 0.55, 0.12, -0.13, y + 0.3, -0.32, shirt),
    boxPart(0.15, 0.6, 0.15, 0.12, y - 0.2, -0.1, 0x37474f), // chân
    boxPart(0.15, 0.6, 0.15, -0.12, y - 0.2, -0.1, 0x37474f),
  ];
}

export function bikeGeometry() {
  return mergeParts([
    wheelPart(0.34, 0.05, 0, 0.34, -0.55), wheelPart(0.34, 0.05, 0, 0.34, 0.55),
    boxPart(0.05, 0.05, 1.0, 0, 0.62, 0, 0x1565c0),
    boxPart(0.05, 0.5, 0.05, 0, 0.6, 0.2, 0x1565c0),
    boxPart(0.05, 0.55, 0.05, 0, 0.62, -0.5, 0x1565c0),
    boxPart(0.55, 0.04, 0.04, 0, 0.92, -0.52, 0x222222), // ghi đông
    boxPart(0.2, 0.06, 0.25, 0, 0.88, 0.22, 0x222222), // yên
    ...rider(0.95, 0x43a047),
  ]);
}

export function motoGeometry(body = 0xc62828, shirt = 0x1e88e5) {
  return mergeParts([
    wheelPart(0.28, 0.12, 0, 0.28, -0.68), wheelPart(0.28, 0.12, 0, 0.28, 0.65),
    boxPart(0.42, 0.42, 1.25, 0, 0.55, 0.05, body),
    boxPart(0.36, 0.5, 0.25, 0, 0.75, -0.55, body), // đầu xe
    boxPart(0.6, 0.05, 0.05, 0, 1.05, -0.58, 0x222222), // tay lái
    boxPart(0.32, 0.12, 0.62, 0, 0.82, 0.2, 0x212121), // yên
    ...rider(0.9, shirt),
  ]);
}

export function busGeometry() {
  const parts = [
    boxPart(2.5, 2.6, 11, 0, 1.75, 0, 0x1f9d55),
    boxPart(2.54, 0.95, 9.6, 0, 2.35, 0.3, 0x24323b), // dải cửa sổ
    boxPart(2.3, 1.0, 0.06, 0, 2.3, -5.52, 0x24323b), // kính trước
    boxPart(2.52, 0.3, 11.02, 0, 0.62, 0, 0xf2f2f2),
    boxPart(1.6, 0.35, 0.05, 0, 3.0, -5.53, 0x111111), // bảng tuyến
    boxPart(2.3, 0.15, 10.5, 0, 3.12, 0, 0xe8e8e8), // nóc
  ];
  for (const z of [-3.6, 3.4]) for (const x of [-1.15, 1.15]) parts.push(wheelPart(0.5, 0.35, x, 0.5, z));
  return mergeParts(parts);
}

export function makeVehicleMesh(kind, material) {
  const geo = kind === 'bike' ? bikeGeometry() : kind === 'bus' ? busGeometry() : motoGeometry();
  return new THREE.Mesh(geo, material);
}
