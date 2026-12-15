import assert from 'node:assert/strict';
import test from 'node:test';
import {readFileSync} from 'node:fs';
import * as T from '../../web/scene3d/vendor/three.module.min.js';
import {fieldFrame,fieldLens,StationView} from '../../web/scene3d/station-view.js';
import {bevel,drawTowerModel,towerArt} from '../../web/scene3d/checkpoint-tower.js';
import {tower,lamps} from '../../web/scene3d/actors.js';
import {Combat,FIELD_UNITS} from '../../web/scene3d/combat.js';
import {facadeTrim} from '../../web/scene3d/facades.js';
import {Kit} from '../../web/scene3d/shapes.js';

const s=['a','환승역',1532,899,.96,3];
const tactical={x:71,z:116,scale:1.1,width:412,height:594};
const world={stations:[s],meters:17.6};
test('field projection retains tactical coordinates and real metre scale across widths',()=>{
  const view=structuredClone(tactical), field=fieldFrame(s,view,world.meters);
  assert.deepEqual(view,tactical);
  assert.equal(field.scale/world.meters,FIELD_UNITS);
  assert.equal(field.x,s[2]);assert.equal(field.z,s[3]);
  for(const [w,h] of [[320,640],[412,594],[1340,603]]){
    const l=fieldLens(s,[0,0,1],w,h),eye=new T.PerspectiveCamera(l.fov,l.aspect,.065,55);
    eye.position.set(l.x,l.y,l.z);eye.lookAt(0,l.focus,0);eye.updateMatrixWorld();
    for(const y of [0,3.24])assert.ok(Math.abs(new T.Vector3(0,y,0).project(eye).y)<.9);
  }
});

test('Field appearances reuse real battle snapshots and never show hidden enemies',()=>{
  const c=new Combat(world,()=>new Float32Array(15));
  const boss=[3,2,s[2],s[3],0,.61,.82,0,'a'];
  const frame={paused:true,clock:2,units:[boss],towers:[['a','경비 초소',.55,1]],shots:[['a',3,.1,'경비 초소']]};
  const original=structuredClone(frame);
  const calls=[], draw=(type,...numbers)=>{assert.ok(numbers.every(Number.isFinite));calls.push(type);};
  const k={eyeYaw:.1,shape:draw,beam:draw,start(){},end(){}};
  const v=fieldFrame(s,tactical,world.meters);
  c.update(frame);
  const {badges}=c.draw(k,frame,new Map(),1,v,frame.clock);
  assert.equal(badges.length,2);assert.equal(badges[0][2],.55);assert.equal(badges[1][2],.82);
  assert.ok(calls.includes('spark'));assert.deepEqual(frame,original);
  calls.length=0;
  const hidden={...frame,units:[]};
  c.draw(k,hidden,new Map([[3,boss]]),1,v,hidden.clock);
  assert.ok(!calls.includes('spark'));
});

test('All seven sprite-derived models keep identical geometry at tactical and field scales',()=>{
  const g=bevel(); assert.ok(g.getAttribute('position').count<720);
  const render=(name,size)=>{
    const parts=[];
    tower({shape:(...p)=>parts.push(p)},0,0,size,name,1,3,.8,.1,0);return parts;
  };
  const types=Object.keys(lamps),parts=types.map(name=>render(name,2.63*FIELD_UNITS));
  assert.equal(new Set(parts.map(x=>JSON.stringify(x))).size,7);
  const named=(name,size)=>render(name,size).map(([t,color,x,y,z,w,h,d,yaw,pitch,roll])=>
    [t,color,...[x,y,z,w,h,d].map(v=>+(v/size).toFixed(6)),yaw,pitch,roll]);
  for(const name of types)assert.deepEqual(named(name,65),named(name,2.63*FIELD_UNITS));
  g.dispose();
});

test('Artwork IDs match the exact Dart sprite paths and roster in play',()=>{
  const lib=new URL('../../lib/',import.meta.url);
  const style=readFileSync(new URL('ui/game_style.dart',lib),'utf8');
  const roster=readFileSync(new URL('progression.dart',lib),'utf8');
  const decl=roster.match(/towerNames\s*=\s*\[([^\]]+)\]/);
  assert.ok(decl);
  const names=[...decl[1].matchAll(/'([^']+)'/g)].map(m=>m[1]);
  assert.deepEqual(Object.keys(towerArt),names);
  const paths=[...style.matchAll(/(?:'([^']+)'|_)\s*=>\s*'assets\/towers\/([^']+)'/g)];
  assert.deepEqual(paths.map(m=>[m[1]??names.at(-1),m[2]]),
    names.map(name=>[name,towerArt[name].sprite]));
});

test('Recognizable sprite landmarks survive the small-map visual level of detail',()=>{
  for(const detail of [true,false]){
    const model=name=>{
      const records=[];
      drawTowerModel((...args)=>records.push(args),()=>{},name,towerArt[name].tint,detail);
      return records;
    };
    assert.ok(model('경비 초소').filter(row=>row[0]==='sandbag').length>=6);
    assert.equal(model('산탄 포대').filter(row=>row[0]==='drum'&&row[4]>.65&&row[3]>.7).length,4);
    assert.equal(model('전자기 교란기').filter(row=>row[0]==='light'&&row[3]===.933).length,3);
    assert.ok(model('신호 감시탑').some(row=>row[3]>1.37&&row[5]>.5&&row[6]>.14));
    assert.equal(model('선로 차단기').filter(row=>row[0]==='chamfer'&&row[2]===0&&row[5]>.8).length,2);
    assert.ok(model('관통 포대').some(row=>row[4]>.98&&row[3]>.7));
    assert.equal(model('조명탄 발사대').filter(row=>row[0]==='drum'&&row[6]>.5).length,1);
  }
});

test('Facade detailing follows the exact wall, on either footprint winding',()=>{
  for(const d of [-1,1]){
    const quads=[];
    facadeTrim({quad:(...a)=>quads.push(a.slice(0,4))},new T.Vector2(-10,4),new T.Vector2(10,4),13,d,21,1);
    assert.ok(quads.length>90&&quads.length<900);
    for(const [x,y,z] of quads.flat()){
      assert.ok(x>=-10&&x<=10&&y>=0&&y<=13.12);
      assert.ok(Math.abs(z-4)<=.63&&(z-4)*d<=1e-6);
    }
  }
});

test('Leaving the field restores renderer state and all original tactical materials',()=>{
  const kit=new Kit().init(24), lamps=kit.scene.children.filter(x=>x.isLight);
  lamps[1].visible=false;
  const mat=kit.batches.box.material;
  const v=Object.assign(Object.create(StationView.prototype),{actors:kit,
    scene:new T.Scene(),steel:new T.MeshStandardMaterial()});
  const r={toneMapping:T.NoToneMapping,toneMappingExposure:1,shadowMap:{enabled:false,type:T.PCFShadowMap}},old=structuredClone(r);
  for(let i=0;i<3;i++){
    v.enter(r);assert.equal(kit.scene.parent,v.scene);assert.equal(kit.batches.box.material,v.steel);
    assert.equal(kit.scene.scale.x,1/FIELD_UNITS);
    v.leave(r);v.leave(r);assert.equal(kit.scene.parent,null);assert.equal(kit.batches.box.material,mat);
    assert.deepEqual(lamps.map(l=>l.visible),[true,false]);assert.deepEqual(r,old);
  }
  kit.dispose();v.steel.dispose();
});

test('All local color, normal and roughness assets are valid web containers',()=>{
  let bytes=0;
  for(const n of ['sky',...['concrete','asphalt','pavers','facade-concrete','facade-tile','painted-metal'].flatMap(
    material=>['color','normal','roughness'].map(type=>material+'-'+type))]){
    const data=readFileSync(new URL('../../web/scene3d/materials/'+n+'.webp',import.meta.url));
    assert.equal(data.subarray(8,12).toString(),'WEBP');bytes+=data.length;
  }
  assert.ok(bytes<680*1024);
});
