import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {gunzipSync} from 'node:zlib';
import {HWAJEONG,profileFor,pilotCenter,projection,readPilot} from '../../web/scene3d/pilot-data.js';
import {districtPilot,makeMeasuredBlock,pilotLens} from '../../web/scene3d/city-pilot.js';

const read=p=>readFileSync(new URL(p,import.meta.url));
const data=JSON.parse(gunzipSync(read('../../web/scene3d/pilot/gwangju-hwajeong.json.gz')));
const network=JSON.parse(read('../../design/gwangju-stations.json'));
const world={region:'gwangju',width:1672,meters:9.945958892145669,
  stations:[['화정','화정',1065.3330947991471,221.8298517553105,0,2]]};

test('Stage 01 Hwajeong is an underground Line 1 station, with exact regional registration',()=>{
  assert.equal(profileFor(world),HWAJEONG);
  assert.equal(network.target_candidate,'화정');
  assert.equal(pilotCenter(world,HWAJEONG)[0],'화정');
  assert.ok(HWAJEONG.underground);
  assert.ok(HWAJEONG.keepStreetOnFallback);
  const adjacent=network.connections.filter(e=>e.stations.includes('화정'));
  assert.equal(adjacent.length,2);
  assert.ok(adjacent.every(e=>e.track_profile['1호선'].type==='underground'));
  const result=projection(world,world.stations[0],data.center,HWAJEONG);
  const [x,y]=data.gameCenter.map(v=>v*world.meters);
  assert.ok(Math.abs(result.x-x)<1e-8);
  assert.ok(Math.abs(result.z-y)<1e-8);
  assert.deepEqual(result.toLocal([13,19]),[13,-19]);
});

test('the optional pilot owns only Hwajeong and rejects mismatched packages cleanly',()=>{
  const pilot=districtPilot(world,()=>assert.fail('no requests before a relevant view'));
  assert.equal(pilot.state.status,'idle');
  assert.equal(pilot.isTarget('화정'),true);
  assert.equal(pilot.isTarget('평동'),false);
  assert.equal(pilot.isField('화정'),false);
  assert.equal(pilot.prepare({station:'평동',x:2,z:20,width:412,height:594,scale:60,field:true}),null);
  pilot.dispose();
  assert.ok(readPilot(data,world,HWAJEONG));
  assert.equal(readPilot({...data,projection:'EPSG:3857-center-scale'},world,HWAJEONG),null);
  assert.equal(readPilot({...data,center:{lat:35,lon:127}},world,HWAJEONG),null);
  assert.equal(readPilot({...data,gameCenter:[100,100]},world,HWAJEONG),null);
  assert.equal(readPilot({...data,metersPerGameUnit:world.meters*.8},world,HWAJEONG),null);
  for(const region of ['daejeon','busan-city','incheon','seoul-city','busan','capital'])
    assert.equal(districtPilot({...world,region},()=>assert.fail()),null);
});

test('real exit/park/signal geometry without invented water or exit structures; bounded street camera and draw batches',()=>{
  const rows=readPilot(data,world,HWAJEONG);
  assert.equal(rows.buildings.length,1307);
  assert.equal(rows.roads.length,186);
  const exits=rows.exits.map(e=>e.ref).sort();
  assert.deepEqual(exits,['1','2','3','4']);
  assert.equal(rows.crossings.length,3);
  assert.ok(rows.crossings.every(c=>c.source==='osm'&&c.marking==='yes'));
  assert.deepEqual(data.water,[]);
  assert.ok(rows.signals.length>=2);
  assert.ok(rows.greens.some(g=>g.name.includes('화정근린공원')));
  const block=makeMeasuredBlock(rows);
  assert.equal(block.observed.ref,'2');
  assert.ok(block.metrics.parks>0);
  assert.ok(block.metrics.close<=54);
  let tris=0,meshes=0;
  block.root.traverse(o=>{
    if(!o.isMesh)return;
    meshes++;
    const p=o.geometry.getAttribute('position');
    assert.ok(p.array.every(Number.isFinite),o.name);
    tris+=p.count/3;
  });
  assert.ok(meshes<70,meshes);
  assert.ok(tris<145000,tris);
  const station=pilotLens(block,[0,0,1],412,594);
  const camera=pilotLens(block,[0,0,1,1],412,594);
  assert.equal(station.atExit,false);
  assert.equal(camera.atExit,true);
  assert.ok(Math.abs(camera.targetX-block.observed.p[0])<2);
  assert.ok(Math.abs(camera.targetZ-block.observed.p[1])<2);
  assert.equal(block.ownsBuilding(rows.anchor[0]+camera.x,rows.anchor[1]+camera.z),false);
  assert.ok(pilotLens(block,[0,0,1.35,1],1280,647).fov<camera.fov);
  block.dispose();
});
