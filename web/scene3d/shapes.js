import * as T from './vendor/three.module.min.js';

export const clamp = (x, lo, hi) => Math.min(hi, Math.max(lo, x));
export const TAU = Math.PI * 2;
export function seedAt(x, z, key) {
  let h = Math.imul(x, 2654435761) ^ Math.imul(z, 1597334677) ^ Math.imul(key, 1013904223);
  return () => {
    h = Math.imul(h ^ h >>> 16, 0x7feb352d) + 0x9e3779b9 | 0;
    return (h >>> 0) / 4294967296;
  };
}

export function texture(n, paint) {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = n;
  paint(canvas.getContext('2d'), n);
  const map = new T.CanvasTexture(canvas);
  map.colorSpace = T.SRGBColorSpace;
  map.wrapS = map.wrapT = T.RepeatWrapping;
  return map;
}

// Batch by shared geometry/material. No Object3D, materials or buffers allocated
// per limb, window, or city block in the render loop.
export class Kit {
  constructor() {
    this.scene = new T.Scene();
    const sky = new T.HemisphereLight(0xdcecff, 0x8b776e, 1.7);
    const sun = new T.DirectionalLight(0xffe5bd, 2.13);
    sun.position.set(-5, 8, 3);
    this.scene.add(sky, sun);
    this.scratch = new T.Object3D();
    this.tint = new T.Color();
    this.batches = {};
  }
  add(name, count, geometry, material) {
    const batch = new T.InstancedMesh(geometry, material, count);
    batch.frustumCulled = false;
    batch.instanceMatrix.setUsage(T.DynamicDrawUsage);
    batch.count = 0;
    this.scene.add(batch);
    this.batches[name] = batch;
    return this;
  }
  init(count) {
    const lit = () => new T.MeshLambertMaterial();
    return this.add('box', count, new T.BoxGeometry(), lit())
      .add('light', count, new T.BoxGeometry(), new T.MeshBasicMaterial())
      .add('drum', count / 2, new T.CylinderGeometry(.5, .5, 1, 12), lit())
      .add('round', count / 2, new T.DodecahedronGeometry(.5), lit())
      .add('ring', count / 4, new T.TorusGeometry(.5, .018, 5, 24), new T.MeshBasicMaterial());
  }
  start() {
    for (const b of Object.values(this.batches)) b.count = 0;
  }
  end() {
    for (const b of Object.values(this.batches)) {
      b.instanceMatrix.needsUpdate = true;
      if (b.instanceColor) b.instanceColor.needsUpdate = true;
    }
  }
  shape(type, color, x, y, z, w, h, d, yaw=0, pitch=0, roll=0) {
    const b = this.batches[type], o = this.scratch;
    if (b.count >= b.instanceMatrix.count) return;
    o.position.set(x, y, z);
    o.scale.set(w, h, d);
    o.rotation.set(pitch, yaw, roll, 'YXZ');
    o.updateMatrix();
    b.setColorAt(b.count, this.tint.set(color));
    b.setMatrixAt(b.count++, o.matrix);
  }
  beam(type, color, x, y, z, a, b, c, width, depth=width) {
    const dx=a-x, dy=b-y, dz=c-z;
    const length=Math.hypot(dx, dy, dz);
    if (length < .001) return;
    this.shape(type, color, (x+a)/2, (y+b)/2, (z+c)/2,
      width, depth, length, Math.atan2(dx,dz), -Math.asin(dy/length));
  }
  dispose() {
    for (const b of Object.values(this.batches)) {
      b.material.map?.dispose();
      b.geometry.dispose();
      b.material.dispose();
      b.dispose();
    }
    this.scene.clear();
  }
}
