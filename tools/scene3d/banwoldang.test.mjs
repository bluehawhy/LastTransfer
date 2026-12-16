import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {gunzipSync} from 'node:zlib';
import {BANWOLDANG,pilotCenter,projection,readPilot,roadIndex} from '../../web/scene3d/pilot-data.js';
import {buildingIndex,insideRing,buildingStyle} from '../../web/scene3d/pilot-buildings.js';
import {districtPilot,pilotLens,makeMeasuredBlock} from '../../web/scene3d/city-pilot.js';

const data=JSON.parse(gunzipSync(readFileSync(new URL('../../web/scene3d/pilot/banwoldang.json.gz',import.meta.url))));
const world={region:'daegu',width:1672,meters:23.70631509492055,
  stations:[['반월당','반월당',704.6608063146617,528.5312121168583,0,4]]};

test('Banwoldang projection is independently registered and never applies to another region',()=>{
  for(const region of ['gwangju','daejeon','busan-city','incheon','seoul-city','busan','capital']){
    const w={...world,region};
    assert.equal(pilotCenter(w),null);
    assert.equal(readPilot(data,w),null);
    assert.equal(districtPilot(w,()=>assert.fail(),null,BANWOLDANG),null);
  }
  const p=projection(world,world.stations[0],BANWOLDANG);
  assert.ok(Math.abs(p.x-16704.911110)<.02);
  assert.ok(Math.abs(p.z-12529.527452)<.1);
  assert.ok(Math.abs(p.groundScale-1)<.01);
  const [e,n]=p.toLocal([13,15]);
  assert.ok(e>12.9&&e<13.1);assert.ok(n< -14.9&&n> -15.1);
});

test('bounded footprints, road dimensions, and a verified Exit 18 connection point',()=>{
  const result=readPilot(data,world);
  assert.ok(result?.buildings.length>1000);
  assert.ok(result.roads.length>140);
  assert.ok(result.crossings.length>=10);
  const correct=result.exits.find(e=>e.ref==='18'&&e.usesAsPassage&&e.source.includes('15162006'));
  assert.ok(correct,'facility data establishes coordinate, not architecture');
  assert.ok(Math.abs(Math.hypot(...correct.p)-236)<5);
  for(const r of result.roads)assert.ok(r.width>0&&r.width<=56);
  assert.equal(readPilot({...data,schema:'broken'},world),null);
  assert.equal(readPilot({...data,center:{...data.center,lat:35}},world),null);
  assert.equal(readPilot({...data,roads:[]},world),null);
  assert.equal(readPilot({...data,metersPerGameUnit:25},world),null);
  assert.equal(readPilot({...data,buildings:[]},world),null);
});

test('ownership and tight camera indexing respect spatial holes and road axes',()=>{
  const sample=[{rings:[[[0,0],[0,9],[9,9],[9,0]],[[1,1],[1,3],[3,3],[3,1]]]}];
  assert.ok(insideRing([4,4],sample[0].rings[0]));
  assert.equal(insideRing([18,3],sample[0].rings[0]),false);
  const index=buildingIndex(sample);
  assert.equal(index.owns(2,2),false);
  assert.equal(index.owns(4,4),true);
  assert.equal(index.owns(40,40),false);
  const road=roadIndex([{pts:[[0,0],[20,0],[31,7]],width:10}]);
  const nearest=road.nearest(4,5,()=>true,12);
  assert.equal(nearest.distance,5);
  for(const [use,style] of [['commercial','retail'],['apartments','housing'],
    ['school','civic'],['warehouse','industrial'],['','mixed']])assert.equal(buildingStyle({use}),style);
});

test('chunk-batched buildings and ground scene stay within a mobile render budget',()=>{
  const b=makeMeasuredBlock(readPilot(data,world));
  let objects=0,tris=0;
  b.root.traverse(o=>{
    if(!o.isMesh)return;
    objects++;
    const xyz=o.geometry.getAttribute('position');
    assert.ok(xyz.array.every(Number.isFinite),o.name);
    tris+=xyz.count/3;
  });
  assert.ok(objects<65,objects);
  assert.ok(tris<130000,tris);
  assert.ok(b.metrics.close<=54);
  const start=pilotLens(b,[0,0,1],412,630);
  const landmark=pilotLens(b,[0,0,1,1],412,630);
  assert.equal(start.atExit,false);assert.equal(landmark.atExit,true);
  assert.ok(Math.hypot(landmark.targetX,landmark.targetZ)>220);
  assert.ok(!b.ownsBuilding(b.data.anchor[0]+landmark.x,b.data.anchor[1]+landmark.z));
  assert.ok(pilotLens(b,[0,0,1.42,1],412,630).fov<landmark.fov);
  b.dispose();b.dispose();
});
