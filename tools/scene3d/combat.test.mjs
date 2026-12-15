import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {Combat,actorBatchCapacity,FIELD_UNITS} from '../../web/scene3d/combat.js';
import {lamps, tower} from '../../web/scene3d/actors.js';

const wasm=readFileSync(new URL('../../web/scene3d/motion.wasm',import.meta.url));
const {instance}=await WebAssembly.instantiate(wasm,{math:{sin:Math.sin}});
const {sample,memory}=instance.exports;
const pose=(clock,id,kind,phase,hp,hit=0)=>
  new Float32Array(memory.buffer,sample(clock,id,kind,phase,hp,hit),15);
const view={x:0,z:0,width:412,height:700,scale:1.6};
const names=Object.keys(lamps);
const world={stations:[['a','Station',0,0,0]],meters:1,shotDuration:.32};
const walker=[1,0,71,0,-Math.PI/2,-1,.5,0,''];
const boss=[2,2,0,0,1,.7,.8,0,'a'];
const state=(overrides={})=>({
  units:[walker,boss],towers:[['a',names[0],1,2]],clock:1,shots:[],...overrides,
});

function recorder(){
  const parts=[];
  const write=(type,...args)=>{
    assert.ok(args.every(Number.isFinite),type);
    parts.push([type,...args]);
  };
  return {parts,shape:write,beam:write,start(){},end(){}};
}
function render(combat,frame,v=view,previous=new Map(),fraction=1){
  const k=recorder();
  const hud=combat.draw(k,frame,previous,fraction,v,frame.clock);
  const of=type=>k.parts.filter(p=>p[0]===type);
  return {parts:k.parts,hud,sparks:of('spark'),halos:of('halo')};
}

test('WASM plants, winds up, reaches through the clock wrap and staggers only on hit',()=>{
  for(const kind of [0,1,2]){
    const snap=(phase,hit=0)=>[...pose(3,1,kind,phase,.78,hit)];
    const wind=snap(.7),strike=snap(.99),after=snap(.01);
    assert.ok(wind[9]>strike[9]&&wind[12]<strike[12]);
    assert.ok(Math.abs(after[12]-strike[12])<.01);
    assert.ok(strike[13]>snap(.3)[13]);
    assert.equal(wind[14],0);
    assert.ok(snap(.7,.8)[14]>0);
    assert.deepEqual(wind,snap(.7));
  }
});

test('A paused snapshot is deterministic; contact alone never emits damage',()=>{
  const c=new Combat(world,pose), frame=state({paused:true});
  c.update(frame);
  const first=render(c,frame);
  assert.deepEqual(first,render(c,frame));
  assert.equal(first.sparks.length,0);
  const damaged=state({clock:1.1,towers:[['a',names[0],.75,2]]});
  c.update(damaged,frame);
  assert.ok(render(c,damaged).sparks.length>0);
  const later={...damaged,clock:1.6};
  c.update(later,damaged);
  assert.equal(render(c,later).sparks.length,0);
  const lost={...later,clock:2.1,towers:[],units:[]};
  c.update(lost,later);
  assert.ok(render(c,lost).sparks.length>0);
  c.update(frame,lost);
  assert.equal(render(c,frame).sparks.length,0);
});

test('All seven lit crowns turn, react and emit at their rendered origin',()=>{
  for(const name of names){
    const c=new Combat(world,pose);
    const frame=state({towers:[['a',name,.83,1]],shots:[['a',1,.2,name]]});
    c.update(frame);
    const {sparks,halos}=render(c,frame);
    const origin=tower(recorder(),0,0,59*view.scale,name,frame.clock,1,.83,.8,Math.PI/2);
    assert.ok(sparks.length>0&&halos.length>0);
    assert.deepEqual(sparks[0].slice(2,5),origin);
    assert.equal(sparks[0][1],lamps[name]);
    assert.notDeepEqual(origin,tower(recorder(),0,0,59*view.scale,name,1,1,.83,.8,0));
    assert.notDeepEqual(origin,tower(recorder(),0,0,59*view.scale,name,1,1,.83,.8,Math.PI/2,.7));
  }
});

test('Final hits can survive removal; an absent or hidden unit cannot be resurrected',()=>{
  const c=new Combat(world,pose);
  const frame=state({units:[],shots:[['a',1,.15,names[0]]]});
  c.update(frame);
  assert.equal(render(c,frame,view,new Map([[1,walker]])).sparks.length,0);
  const defeated=state({...frame,defeated:[[1,0,71,0,0,-1,0,0,'']]});
  const ending=render(c,defeated);
  assert.ok(ending.sparks.length>0);
  assert.deepEqual(ending.hud.badges,[]);
  assert.deepEqual(ending.hud.occupied,[]);
  const gone=state({units:[],clock:1.5});
  c.update(gone,defeated);
  assert.equal(render(c,gone).sparks.length,0);
});

test('Contact interpolates over the wrap and ignores hidden previous positions',()=>{
  let phase;
  const c=new Combat(world,(...args)=>{phase=args[3];return pose(...args)});
  const input=[...boss];
  input[5]=.02;
  const prev=[...input];
  prev[5]=.96;
  render(c,state({units:[input]}),view,new Map([[input[0],prev]]),.5);
  assert.ok(Math.abs(phase-.99)<1e-5);
});

test('Wide views use icons, not full rigs. Offscreen battles never streak across the map',()=>{
  let sampled=0;
  const c=new Combat(world,(...args)=>{sampled++;return pose(...args);});
  const frame=state({shots:[['a',1,.12,names[0]]]});
  c.update(frame);
  const small=render(c,frame,{...view,scale:.03});
  assert.equal(sampled,0);
  assert.equal(small.sparks.length,0);
  assert.ok(small.parts.length<render(c,frame).parts.length);
  const distant=state({...frame,units:[[1,0,2000,0,0,-1,1,0,'']]});
  assert.equal(render(c,distant,{...view,x:1000}).sparks.length,0);
});

test('Fifty simultaneous detailed rigs and twelve towers fit the instance budgets',()=>{
  const stations=Array.from({length:12},(_,i)=>[String(i),'Tower',i*6,0,0]);
  const c=new Combat({...world,stations},pose);
  const frame=state({
    towers:stations.map(([id])=>[id,names[1],.22,5]),
    units:Array.from({length:50},(_,i)=>[i+1,2,i*2,0,0,-1,.53,0,'']),
    shots:stations.flatMap(([id],i)=>[1,2,3].map(j=>[id,i*3+j,.12,names[1]])),
  });
  c.update(frame);
  for(const camera of [view,{...view,field:true,scale:FIELD_UNITS}]){
    const {parts}=render(c,frame,camera);
    const limits={...actorBatchCapacity};
    for(const [name] of parts)assert.ok(--limits[name]>=0,name);
  }
});
