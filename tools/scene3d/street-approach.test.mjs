import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {gunzipSync} from 'node:zlib';
import * as T from '../../web/scene3d/vendor/three.module.min.js';
import {HWAJEONG,BANWOLDANG,readPilot} from '../../web/scene3d/pilot-data.js';
import {makeMeasuredBlock,pilotLens} from '../../web/scene3d/city-pilot.js';
import {approachReach,onRoad} from '../../web/scene3d/pilot-approach.js';
import {FIELD_UNITS,layout} from '../../web/scene3d/combat.js';

const read=p=>readFileSync(new URL(p,import.meta.url));
function fixture(profile){
  const pack=JSON.parse(gunzipSync(read('../../web/scene3d/pilot/'+profile.slug+'.json.gz')));
  const map=JSON.parse(read('../../design/'+profile.region+'-stations.json'));
  const s=[profile.id,profile.id,...pack.gameCenter,0,2];
  const world={region:profile.region,width:1672,meters:pack.metersPerGameUnit,stations:[s]};
  const center=map.stations[profile.id];
  const data=readPilot(pack,world,profile), block=makeMeasuredBlock(data);
  const incoming=map.connections.filter(e=>e.stations.includes(s[0])).map(e=>{
    const id=e.stations.find(v=>v!==s[0]),o=map.stations[id];
    const x=(o.lon-center.lon)*111320*Math.cos(center.lat*Math.PI/180),z=(center.lat-o.lat)*111320;
    return [id,id,s[2]+x/world.meters,s[3]+z/world.meters,0,2];
  });
  const byId=new Map([s,...incoming].map(row=>[row[0],row]));
  return {s,world,incoming,data,block,byId};
}
const hw=fixture(HWAJEONG), daegu=fixture(BANWOLDANG);
test.after(()=>{hw.block.dispose();daegu.block.dispose();});
const row=(from,to,n,len=665,id=4)=>[id,0,0,0,-1,-1,1,0,'',[from,to,n,len]];
const walk=(f,from,m,previous=null,weight=1,id=4,length=665)=>
  f.block.approach.project(row(from,f.s[0],m,length,id),previous,weight,f.byId,true);

test('both Stage 01 ingresses stay on real Sangmu-daero lanes, not through footprint volumes',()=>{
  assert.deepEqual(hw.incoming.map(s=>s[0]).sort(),['농성','쌍촌']);
  for(const other of hw.incoming){
    const route=hw.block.approach.routeFor(other);
    assert.equal(route.name,'상무대로');
    assert.equal(route.max,approachReach);
    for(let d=0;d<=route.max;d+=.31)for(const lane of [-.88,0,.88]){
      const p=onRoad(route,d,lane);
      const x=p.x+hw.data.x,z=p.z+hw.data.z;
      assert.equal(hw.block.ownsBuilding(x,z),false,[d,x,z].join(','));
    }
    // Heading branches agree with the direction of the actual adjacent station.
    assert.equal(Math.sign(onRoad(route,47).x),Math.sign(other[2]-hw.s[2]));
  }
});

test('same-state time controls gradual arrival, reduced walking speed nearby, and safe handoff',()=>{
  const {world,s,byId,block}=hw;
  const f='농성', t=s[0], range=665;
  const project=(r,p,w)=>block.approach.project(r,p,w,byId,true);
  const actual=row(f,t,range,range,15);
  const view={x:s[2],z:s[3],scale:world.meters*FIELD_UNITS,field:true};
  const positions=Array.from({length:39},(_,i)=>{
    const m=range*(1-i/38),p=walk(hw,f,m,null,1,actual[0]);
    assert.ok(p&&p.inbound);
    return p;
  });
  assert.equal(positions[0].distance,56);
  assert.equal(positions.at(-1).distance,2.25);
  assert.ok(positions.slice(1).every((p,i)=>positions[i].distance>p.distance));
  assert.ok(positions[0].distance-positions[1].distance>5*(positions[37].distance-positions[38].distance));
  const p=walk(hw,f,350,row(f,t,370),.5);
  assert.ok(Math.abs(p.distance-walk(hw,f,360).distance)<1e-8);
  // Incoming art never changes combat data, even on death or a landing hit.
  const u=layout(actual,null,1,view,56,false,project);
  assert.equal(u.id,15);assert.equal(u.hp,1);assert.ok(u.staged);
  const dead=layout(actual,null,1,view,56,true,project);
  assert.equal(dead.dead,true);assert.equal(dead.x,u.x);
  const prev=row(f,t,5,range,15);
  const attack=[15,0,s[2],s[3],Math.atan2(-1,.08),.05,.52,0,t];
  const samples=Array.from({length:5},(_,i)=>layout(attack,prev,i/4,view,56,false,project));
  assert.ok(samples.every(a=>a.id===15&&a.hp===.52&&a.contact===.05&&!a.dead));
  assert.equal(samples.at(-1).x,layout(attack,prev,1,view,56).x);
  assert.ok(Math.abs(samples[0].x-layout(prev,null,1,view,56,false,project).x)<1e-8);
  assert.ok(samples.slice(1).every((u,i)=>Math.hypot(u.x-samples[i].x,u.z-samples[i].z)/FIELD_UNITS<2));
});

test('first ingress is framed on phones, exit observer is unchanged; no unsafe or unrelated substitution',()=>{
  const other=hw.byId.get('농성'),route=hw.block.approach.routeFor(other);
  const lens=pilotLens(hw.block,[0,0,1,0],412,610,route);
  const eye=new T.PerspectiveCamera(lens.fov,lens.ratio,.13,540);
  eye.position.set(lens.x,lens.y,lens.z);eye.lookAt(lens.targetX,lens.targetY,lens.targetZ);
  eye.updateMatrixWorld();
  const crown=new T.Vector3(0,1.5,0).project(eye);
  for(const m of [550,460,290,123]){
    const p=walk(hw,'농성',m);
    const q=new T.Vector3(p.x,.95,p.z).project(eye);
    assert.ok(Math.max(Math.abs(q.x),Math.abs(q.y),Math.abs(q.z))<1,q.toArray().join());
    if(m>=460)assert.ok(Math.abs(q.x-crown.x)>.3,'distant unit is clear of the centered tower');
  }
  assert.deepEqual(pilotLens(hw.block,[0,0,1,1],412,610,route),pilotLens(hw.block,[0,0,1,1],412,610));
  assert.equal(walk(hw,'없는역',300),null);
  assert.equal(hw.block.approach.project(row('농성','쌍촌',5),null,1,hw.byId,true),null);
  assert.equal(hw.block.approach.project(row('농성','화정',900,1000),null,1,hw.byId,true),null);
  const broken={...hw.data,roads:hw.data.roads.filter(r=>r.name!=='상무대로')};
  const otherBlock=makeMeasuredBlock(broken);
  assert.equal(otherBlock.approach.routeFor(other),null);
  otherBlock.dispose();
});

test('Banwoldang reuses mapped corridors without staging transfers lacking a safe street',()=>{
  assert.equal(daegu.block.approach.routeFor(daegu.byId.get('청라언덕'))?.name,'달구벌대로');
  assert.equal(daegu.block.approach.routeFor(daegu.byId.get('경대병원'))?.name,'달구벌대로');
  assert.equal(daegu.block.approach.routeFor(daegu.byId.get('명덕'))?.name,'중앙대로');
  assert.equal(daegu.block.approach.routeFor(daegu.byId.get('중앙로')),null);
});
