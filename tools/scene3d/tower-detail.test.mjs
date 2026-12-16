import test from 'node:test';
import assert from 'node:assert/strict';
import * as T from '../../web/scene3d/vendor/three.module.min.js';
import {Kit} from '../../web/scene3d/shapes.js';
import {towerArt} from '../../web/scene3d/checkpoint-tower.js';
import {towerBatches,towerGeometry} from '../../web/scene3d/tower-detail.js';
import {tower} from '../../web/scene3d/actors.js';

const names=Object.keys(towerArt);
const fixed=new Set(['전자기 교란기','선로 차단기']);
test('Seven sculpted models have depth, indexed faces and individually unwrapped sprite patches',()=>{
  assert.equal(names.length,7);
  for(const name of names){
    const [base,crown]=towerGeometry(name);
    assert.equal(!!crown,!fixed.has(name));
    let total=0,lit=0,patches=0;
    for(const g of [base,crown].filter(Boolean)){
      const {position,normal,uv,patina}=g.attributes;
      const extent=g.boundingBox.getSize(new T.Vector3());
      assert.ok(Math.min(...extent.toArray())>.17,name);
      for(const ix of g.index.array)assert.ok(ix<position.count);
      total+=g.index.count/3;
      for(let i=0;i<position.count;i++){
        const n=Math.hypot(normal.getX(i),normal.getY(i),normal.getZ(i));
        assert.ok(Math.abs(n-1)<1e-5,name);
        if(patina.getZ(i)>0)lit++;
        if(patina.getX(i)>0){
          patches++;
          assert.ok(uv.getX(i)>0&&uv.getX(i)<1&&uv.getY(i)>0&&uv.getY(i)<1);
        }
      }
      for(const a of Object.values(g.attributes))assert.ok(a.array.every(Number.isFinite),name);
      g.dispose();
    }
    assert.ok(total>3500&&total<=12000,name);
    assert.ok(lit>0&&patches>300,name);
  }
});

test('Twelve stations share one body and at most one rotating batch per type, even without PNGs',()=>{
  const k=new Kit();k.detailTower=towerBatches(k);
  for(const name of names){
    k.start();
    for(let i=0;i<12;i++)tower(k,i*137,0,70,name,2,1,1,0,i*.28);
    k.end();
    const active=Object.values(k.batches).filter(b=>b.count);
    assert.equal(active.length,fixed.has(name)?1:2);
    for(const b of active){
      assert.equal(b.count,12);
      assert.ok(b.isInstancedMesh&&b.castShadow&&b.receiveShadow);
      assert.equal(b.material.map,null);
      assert.ok(b.instanceMatrix.array.every(Number.isFinite));
    }
    const [base,head]=active;
    const a=new T.Matrix4(),b=new T.Matrix4();
    base.getMatrixAt(0,a);base.getMatrixAt(1,b);
    assert.ok(a.equals(b.setPosition(0,0,0)));
    if(head){
      head.getMatrixAt(0,a);head.getMatrixAt(1,b);
      assert.ok(!a.equals(b.setPosition(0,0,0)));
    }
    k.start();
    const args=[71,17,147,name,3,1,.21,.42,-.7,.22,.12];
    const expected=tower({shape(){}},...args);
    assert.deepEqual(tower({...k,shape:(...p)=>{if(k.batches[p[0]])k.shape(...p);}},...args),expected);
    assert.equal(Object.values(k.batches).filter(x=>x.count).length,active.length);
    for(const b of active)assert.equal(b.count,1);
  }
  assert.equal(Object.keys(k.batches).length,12);
  k.dispose();
});

test('Small-map LOD does not allocate a sculpture or request any texture',()=>{
  const k=new Kit(),detailTower=towerBatches(k);
  for(const name of names){
    let count=0;
    tower({detailTower,shape:()=>count++},0,0,23,name,0,1,1,0);
    assert.ok(count>0);
  }
  assert.equal(Object.keys(k.batches).length,0);
  k.dispose();
});
