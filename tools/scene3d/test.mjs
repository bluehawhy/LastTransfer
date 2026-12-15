import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {tower, zombie} from '../../web/scene3d/actors.js';
import {districts} from '../../web/scene3d/districts.js';

const bytes = readFileSync(new URL('../../web/scene3d/motion.wasm', import.meta.url));
const {instance} = await WebAssembly.instantiate(bytes, {math:{sin:Math.sin}});
const {sample, memory} = instance.exports;
const pose = (t, id=1, type=0, contact=-1, hp=1) =>
  [...new Float32Array(memory.buffer, sample(t, id, type, contact, hp), 12)];

test('All regions have distinct landmarks and ground schemes', () => {
  assert.deepEqual(Object.keys(districts),
    ['gwangju','daejeon','busan-city','daegu','incheon','seoul-city','busan','capital']);
  for (const field of [2,6,7]) {
    assert.equal(new Set(Object.values(districts).map(d=>d[field])).size, 8);
  }
});

test('A paused clock holds a pose. IDs, gait, health and contact change it', () => {
  const a=pose(3);
  assert.deepEqual(a,pose(3));
  for (const b of [pose(3.1),pose(3,2),pose(3,1,1),pose(3,1,2),
                    pose(3,1,0,.74),pose(3,1,0,-1,.4)]) {
    assert.notDeepEqual(a,b);
    assert.ok(b.every(Number.isFinite));
  }
  assert.ok(pose(3,1,1)[2]>a[2]);
  assert.ok(pose(3,1,0,.74)[11]>.9);
});

function rig(render) {
  const parts=[];
  render({shape:(name,...args)=>{
    assert.ok(args.every(Number.isFinite),name);
    parts.push([name,...args]);
  }});
  assert.ok(parts.length>=12);
  return JSON.stringify(parts);
}

test('Three mobile rigs turn with the route; all seven tower shapes differ', () => {
  for (const kind of [0,1,2]) {
    const turn=yaw=>rig(k=>zombie(k,0,0,yaw,40,kind,1,pose(2,1,kind)));
    assert.notEqual(turn(0),turn(Math.PI/2));
  }
  const names=['경비 초소','산탄 포대','전자기 교란기','신호 감시탑',
               '선로 차단기','관통 포대','조명탄 발사대'];
  const silhouettes=names.map(name=>rig(k=>tower(k,0,0,42,name,2,3,.21,.4)));
  assert.equal(new Set(silhouettes).size,7);
});
