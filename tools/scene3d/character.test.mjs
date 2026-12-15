import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import * as T from '../../web/scene3d/vendor/three.module.min.js';
import {characterMesh,joints} from '../../web/scene3d/character-mesh.js';
import {CharacterPool,closeRigLimit,closeRigThreshold,flex} from '../../web/scene3d/character-rig.js';

const bytes=readFileSync(new URL('../../web/scene3d/motion.wasm',import.meta.url));
const {instance}=await WebAssembly.instantiate(bytes,{math:{sin:Math.sin}});
const {sample,memory}=instance.exports;
const motion=(t,id,kind,phase=-1,hp=1,hit=0)=>
  new Float32Array(memory.buffer,sample(t,id,kind,phase,hp,hit),15);
const candidates=(n,size=closeRigThreshold+1)=>Array.from({length:n},(_,i)=>({
  id:i+1,x:i*1.1,z:i*2.4,size,yaw:0,kind:i===18?2:i%2,contact:-1,dead:false,
}));

test('All outfits are finite weighted meshes on the same 16-bone rig',()=>{
  const counts=[];
  for(const kind of [0,1,2]){
    const mesh=characterMesh(kind);
    const {skinIndex,skinWeight,position,normal,color}=mesh.attributes;
    assert.equal(joints.length,16);
    assert.ok(mesh.index.count/3<8000);
    assert.ok(mesh.index.count/3>3800);
    counts.push(mesh.index.count/3);
    assert.equal(position.count,skinIndex.count);
    assert.ok(position.array.every(Number.isFinite));
    assert.ok(color.array.every(Number.isFinite));
    assert.ok(normal.array.every(Number.isFinite));
    for(let i=0;i<skinIndex.count;i++){
      assert.ok(skinIndex.getX(i)<16&&skinIndex.getY(i)<16);
      assert.ok(Math.abs(skinWeight.getX(i)+skinWeight.getY(i)-1)<1e-6);
    }
    mesh.computeBoundingBox();
    assert.ok(mesh.boundingBox.max.y>1.1);
    assert.ok(mesh.boundingBox.min.y>=0);
    mesh.dispose();
  }
  assert.equal(new Set(counts).size,3);
  console.log('triangles per commuter / crawler / boss:',counts);
});

test('Close rigs increase anatomical detail without affecting the tactical geometry cap',()=>{
  for(const kind of [0,1,2]){
    const map=characterMesh(kind),field=characterMesh(kind,0,true);
    assert.ok(map.index.count<field.index.count);
    assert.ok(field.index.count/3<9600&&map.index.count/3<8000);
    const tags=field.getAttribute('surfaceTag');
    assert.equal(tags.count,field.attributes.position.count);
    assert.deepEqual([...new Set(tags.array)].sort(),[0,1,2]);
    field.dispose();map.dispose();
  }
});

test('Leg IK places the ankle at the requested ground clearance',()=>{
  for(const [down,forward] of [[.43,0],[.4,.08],[.29,-.24],[.18,.25]]){
    const [angle,knee]=flex(down,forward,.25,.246);
    assert.ok(Math.abs(.25*Math.cos(angle)+.246*Math.cos(angle-knee)-down)<1e-6);
    assert.ok(Math.abs(.25*Math.sin(angle)+.246*Math.sin(angle-knee)-forward)<1e-6);
  }
});

test('LOD caps detailed rigs, prioritizes visible bosses, and never renders defeated units',()=>{
  const pool=new CharacterPool(new T.Scene());
  const all=candidates(36);
  all[0].dead=true;
  all[1].size=22;
  for(const width of [412,1200]){
    const active=pool.select(all,width);
    assert.equal(active.size,width===412?7:10);
    assert.equal(active.size,closeRigLimit(width));
    assert.ok(active.has(19));
    assert.ok(!active.has(1)&&!active.has(2));
    for(const u of all)if(active.has(u.id))pool.place(u,motion(1,u.id,u.kind));
    pool.end();
    assert.equal(pool.slots.size,active.size);
  }
  pool.select([],412);
  assert.equal(pool.slots.size,0);
  assert.ok(pool.free.every(list=>list.length<=3));
  const spare=pool.free[0].at(-1);
  const walker={...all[2],kind:0,id:102};
  pool.select([walker],412);
  pool.place(walker,motion(2,walker.id,walker.kind));
  assert.equal(pool.slots.get(102),spare);
  pool.dispose();
  assert.ok(!pool.scene.children.some(o=>o.isSkinnedMesh));
});

test('Skin uses deterministic WASM poses, low quadruped posture and isolated hit tint',()=>{
  const pool=new CharacterPool(new T.Scene());
  const [commuter,crawler]=candidates(2,75);
  const boss={...crawler,id:3,kind:2,contact:.7};
  pool.select([commuter,crawler,boss],412);
  pool.place(commuter,motion(1,1,0,-1,1,1));
  pool.place(crawler,motion(1,2,1,-1,1,0));
  pool.place(boss,motion(1,3,2,.7,1,0));
  const [a,b,c]=[1,2,3].map(id=>pool.slots.get(id));
  const head=slot=>slot.bones[3].getWorldPosition(new T.Vector3()).y;
  const hand=slot=>slot.bones[6].getWorldPosition(new T.Vector3());
  assert.ok(head(b)<head(a)*.75);
  assert.notEqual(a.mesh.material,b.mesh.material);
  assert.equal(b.mesh.material,c.mesh.material);
  assert.ok(a.mesh.material.emissiveIntensity>0);
  assert.equal(b.mesh.material.emissiveIntensity,0);
  const ready=hand(c).clone();
  pool.place(boss,motion(1,3,2,.7,1,0));
  assert.ok(Math.abs(hand(c).distanceTo(ready))<1e-7);
  pool.place({...boss,contact:.99},motion(1,3,2,.99,1,0));
  assert.ok(hand(c).distanceTo(ready)>12);
  pool.dispose();
});
