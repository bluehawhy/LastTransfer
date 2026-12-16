import * as T from './vendor/three.module.min.js';
import {Batch,color,retained,solid} from './pilot-mesh.js';
import {BANWOLDANG,profileFor,pilotCenter,readPilot,roadIndex} from './pilot-data.js';
import {measuredBuildings,buildingIndex} from './pilot-buildings.js';
import {isCarriageway,measuredStreets} from './pilot-streets.js';
import {measuredGreens} from './pilot-greens.js';
import {streetApproaches} from './pilot-approach.js';

const clamp=(v,a,b)=>Math.min(b,Math.max(a,v));
const tall=(o)=>o.h>=18;
const steel=color(0x505c5b),concrete=color(0x76796b);
const caution=color(0xaf9056), recessed=color(0x1a2123), glass=color(0x506563);

export const pilotArtDescription='실제 평면 · 외관 일부 재구성';


/**
 * An accurate footprint isn't a survey of the facade. Mapped stair/elevator
 * point geometries get a small, plausible model; connections whose location
 * or surface form isn't established get a caption, not a fake staircase.
 */
function observerExit(data){
  const profile=data.profile??BANWOLDANG;
  if(profile===BANWOLDANG)return data.exits.find(o=>o.ref==='18'&&o.usesAsPassage&&o.source.includes('15162006'));
  return data.exits.find(o=>o.ref===profile.observerRef&&o.source) ??
    data.exits.filter(o=>/^\d{1,2}$/.test(o.ref)&&o.source)
      .sort((a,b)=>Math.hypot(...a.p)-Math.hypot(...b.p))[0];
}

function entrances(data,binding,buildingMask,observed) {
  const profile=data.profile??BANWOLDANG;
  const root=new T.Group(),batch=new Batch(),signs=[],maps=[];
  let signAnchor=null;
  for(const exit of data.exits){
    if(!/^\d{1,2}$/.test(exit.ref) || !/stairs|staircase|elevator|lift/.test(exit.kind))continue;
    if(profile===BANWOLDANG&&exit.ref==='18' && !/verified.*surface/.test(exit.kind))continue;
    const [x,z]=exit.p,source=exit.heading;
    const candidate=binding.nearest(x,z,isCarriageway,28);
    if(!candidate && source===null)continue;
    const yaw=source??Math.atan2(candidate.ux,candidate.uz);
    const elevator=/elevator|lift/.test(exit.kind);
    const c=Math.cos(yaw),s=Math.sin(yaw),at=(u,v)=>[x+u*c+v*s,z-u*s+v*c];
    if(!elevator) {
      const [a,b]=at(0,.48);
      solid(batch,x,z,.18,3.18,5.15,.12,concrete,concrete,yaw);
      solid(batch,a,b,.30,2.82,3.94,.028,recessed,recessed,yaw);
      for(let i=0;i<6;i++){
        const [u,v]=at(0,1.98-i*.36),rise=.047*(6-i);
        solid(batch,u,v,.313,2.7,.34,rise,caution,concrete,yaw);
      }
      for(const side of [-1,1]){
        const [u,v]=at(side*1.47,.08);
        solid(batch,u,v,.23,.22,4.96,1.02,concrete,steel,yaw);
        solid(batch,u,v,1.22,.104,4.92,.065,steel,steel,yaw);
      }
      const [px,pz]=at(1.40,-1.73);solid(batch,px,pz,.21,.12,.112,2.52,steel,steel,yaw);
    }else {
      const [u,v]=at(0,0);
      solid(batch,u,v,.22,2.26,2.39,2.74,glass,concrete,yaw);
      solid(batch,u,v,2.94,2.46,2.54,.141,steel,steel,yaw);
      const [a,b]=at(0,1.20);solid(batch,a,b,.26,1.28,.081,2.16,recessed,steel,yaw);
    }
    if(typeof document==='undefined'||signs.length>=12)continue;
    const can=document.createElement('canvas');can.width=128;can.height=80;
    const ctx=can.getContext('2d');ctx.fillStyle='#293331';ctx.fillRect(0,0,128,80);
    ctx.fillStyle='#caa663';ctx.fillRect(4,4,52,72);
    ctx.textAlign='center';ctx.textBaseline='middle';ctx.fillStyle='#1c2621';ctx.font='bold 40px sans-serif';
    ctx.fillText(exit.ref,30,42);
    ctx.font='bold 18px sans-serif';ctx.fillStyle='#eee8d0';
    ctx.fillText(profile.id,91,41,65);
    const map=new T.CanvasTexture(can);map.colorSpace=T.SRGBColorSpace;
    const mat=new T.MeshBasicMaterial({map,side:T.DoubleSide,toneMapped:false});
    const mesh=new T.Mesh(new T.PlaneGeometry(.72,.44),mat);
    const [px,pz]=at(1.52,-1.72);mesh.position.set(px,2.51,pz);
    mesh.rotation.y=yaw+Math.PI;root.add(mesh);
    signs.push(mat);maps.push(map);
  }
  // Additional Hwajeong boards are game wayfinding at mapped points,
  // not claims about the provider's real pavement sign inventory.
  const props=profile===BANWOLDANG?(observed?[observed]:[]):data.exits
    .filter(e=>/^\d{1,2}$/.test(e.ref)&&e.source).slice(0,4);
  if(typeof document!=='undefined')for(const waypoint of props){
    let [x,z]=waypoint.p;
    const road=binding.nearest(x,z,isCarriageway,52);
    if(road){
      const [px,pz]=road.p,dx=px-x,dz=pz-z;
      const length=Math.hypot(dx,dz),u=length>1?dx/length:-road.uz,v=length>1?dz/length:road.ux;
      // The board is a reconstruction at the mapped access area, not a
      // cadastral point for a real sign. Never place it inside a footprint.
      const half=road.road.width/2;
      let step=Math.max(-2.8,length-half-.74);
      for(let tries=0;tries<5 && buildingMask.owns(x+u*step,z+v*step);tries++)step+=.77;
      x+=u*step;z+=v*step;
      if(waypoint===observed)signAnchor=[x,z];
      const yaw=Math.atan2(u,v);
      const secondary=waypoint!==observed;
      const h=secondary?.87:1.03,w=secondary?1.48:1.71,top=secondary?2.27:2.61;
      solid(batch,x,z,.22,.57,.35,.11,concrete,concrete,yaw);
      solid(batch,x,z,.30,.14,.15,top-.13,steel,steel,yaw);
      solid(batch,x,z,top-h*.5,w+.055,.11,h,steel,steel,yaw);
      const can=document.createElement('canvas');can.width=432;can.height=266;
      const ctx=can.getContext('2d');
      ctx.fillStyle='#263d3f';ctx.fillRect(0,0,432,266);
      ctx.fillStyle='#efc781';ctx.fillRect(0,0,432,14);ctx.fillRect(23,53,121,160);
      ctx.font='bold 102px sans-serif';ctx.textAlign='center';ctx.textBaseline='middle';
      ctx.fillStyle='#293332';ctx.fillText(waypoint.ref,83,143);
      const daegu=profile===BANWOLDANG;
      ctx.fillStyle='#eee9d0';ctx.font='bold 44px sans-serif';ctx.fillText(daegu?'더현대 대구':profile.id+'역',288,106,247);
      ctx.font='bold 34px sans-serif';ctx.fillText(daegu?'1층 연결':'1호선 출입구',287,164,223);
      ctx.fillStyle='#e5bd79';ctx.fillRect(177,199,177,2);
      ctx.fillStyle='#c0c9be';ctx.font='18px sans-serif';ctx.fillText(profile.id+'역 안내  ·  재구성',289,226);
      const map=new T.CanvasTexture(can);map.colorSpace=T.SRGBColorSpace;
      map.anisotropy=4;
      const mat=new T.MeshBasicMaterial({map,side:T.FrontSide,toneMapped:false});
      const geometry=new T.PlaneGeometry(w,h);
      for(const side of [-1,1]){
        const mesh=new T.Mesh(geometry,mat);
        mesh.position.set(x+u*.059*side,top,z+v*.059*side);
        mesh.rotation.y=yaw+(side<0?Math.PI:0);root.add(mesh);
      }
      signs.push(mat);maps.push(map);
    }
  }
  const mat=new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,roughness:.81});
  retained(root,batch.mesh(mat,'pilot:mapped entrance objects',true));
  return {root,materials:[mat,...signs],maps,meshCount:batch.triangles,signAnchor};
}

export function makeMeasuredBlock(data,surfaces){
  const root=new T.Group(), profile=data.profile??BANWOLDANG, observed=observerExit(data);
  const index=buildingIndex(data.buildings), binding=roadIndex(data.roads);
  const buildings=measuredBuildings(data,observed), streets=measuredStreets(data,binding,surfaces,index,observed);
  const exit=entrances(data,binding,index,observed);
  const greens=measuredGreens(data,binding,index);
  root.add(buildings.root,streets.root,exit.root,greens.root);root.name=profile.slug+':source-matched';
  const anchor=[data.anchor[0]-data.x,data.anchor[1]-data.z];
  const hyundai=data.buildings.filter(b=>b.name.includes('더현대 대구') || /hyundai.*daegu/i.test(b.name))
    .sort((a,b)=>Number(tall(b))-Number(tall(a)))[0];
  const point=profile===BANWOLDANG?hyundai?.rings[0]:(observed&&[observed.p]);
  const landmark=point?.reduce((p,q)=>[p[0]+q[0]/point.length,p[1]+q[1]/point.length],[0,0]);
  const heading=(()=>{
    const main=binding.nearest(...anchor,r=>isCarriageway(r)&&r.width>=8,44);
    const vector=landmark&&Math.hypot(landmark[0]-anchor[0],landmark[1]-anchor[1])>=8
      ?[landmark[0]-anchor[0],landmark[1]-anchor[1]]:null;
    if(main){
      const flip=vector&&vector[0]*main.ux+vector[1]*main.uz<0?-1:1;
      return Math.atan2(main.ux*flip,main.uz*flip);
    }
    return vector?Math.atan2(...vector):Math.PI*.5;
  })();
  function local(x,z){return [x-data.x,z-data.z];}
  function ownsBuilding(x,z) {const p=local(x,z);return index.owns(...p);}
  function ownsRoad(x,z) {
    const r=binding.nearest(...local(x,z),isCarriageway,22);
    return r&&r.distance<Math.min(7,Math.max(.85,r.road.width*.47));
  }
  function roadSegment(x,z,u,v){return ownsRoad(x,z)&&ownsRoad(u,v)&&ownsRoad((x+u)/2,(z+v)/2);}
  const exitRoad=observed&&binding.nearest(...observed.p,isCarriageway,48);
  const exitHeading=exitRoad&&Math.hypot(observed.p[0]-exitRoad.p[0],observed.p[1]-exitRoad.p[1])>2
    ?Math.atan2(observed.p[0]-exitRoad.p[0],observed.p[1]-exitRoad.p[1]):heading;
  const metrics={...buildings.metrics,...streets.metrics,parks:greens.parkCount,parkTrees:greens.treeCount,
    exits:data.exits.length,modelTriangles:exit.meshCount};
  let closed=false;
  const approach=streetApproaches(data,binding,index,isCarriageway);
  return {root,metrics,data,profile,heading,landmark,observed,exitHeading,signAnchor:exit.signAnchor,
    ownsBuilding,ownsRoad,roadSegment,approach,details:buildings.details,
    dispose(){
      if(closed)return;closed=true;
      const geometries=new Set();root.traverse(o=>{if(o.geometry)geometries.add(o.geometry);});
      for(const item of [...buildings.materials,...streets.materials,...exit.materials,...greens.materials,...geometries,...exit.maps,...greens.maps,...streets.maps])
        item.dispose();
      root.clear();
    }};
}

async function fetchPilot(url,signal) {
  const response=await fetch(url,{signal});
  if(!response.ok)throw Error('Local street block unavailable');
  const raw=new Uint8Array(await response.arrayBuffer());
  if(raw.length<8||raw.length>3*1024*1024)throw Error('Invalid pilot payload');
  if(raw[0]!==31||raw[1]!==139)return JSON.parse(new TextDecoder().decode(raw));
  const stream=new Blob([raw]).stream().pipeThrough(new DecompressionStream('gzip'));
  return new Response(stream).json();
}

export function districtPilot(world,invalidate,surfaces,profile=profileFor(world)) {
  const station=pilotCenter(world,profile);
  if(!station)return null;
  const placementURL=new URL('./pilot/'+profile.slug+'.json.gz',import.meta.url);
  const group=new T.Group(), controller=new AbortController();
  const state={request:null,block:null,status:'idle',active:false};
  const closeTo=(v,range)=>(v.x-station[2])**2+(v.z-station[3])**2<(range/world.meters)**2;
  function load(){
    if(state.request)return;
    state.status='loading';
    state.request=fetchPilot(placementURL,controller.signal).then(body=>{
      if(controller.signal.aborted)return;
      const result=readPilot(body,world,profile);
      if(!result)throw Error('Pilot content does not apply to this map');
      state.block=makeMeasuredBlock(result,surfaces);group.add(state.block.root);
      state.status='ready';
    }).catch(()=>{if(!controller.signal.aborted)state.status='unavailable';})
      .finally(()=>{if(!controller.signal.aborted)invalidate();});
  }
  return {group,state,profile,prepare(view){
    const ppm=view.scale/world.meters;
    const isField=Boolean(view.field), relevant=isField?view.station===profile.id:closeTo(view,780);
    if(relevant&&(isField||ppm>=.19))load();
    state.active=Boolean(state.block&&relevant&&(isField||ppm>=.47));
    group.visible=state.active;
    if(!state.active)return null;
    const b=state.block;
    group.scale.setScalar(ppm);
    group.position.set((b.data.x-view.x*world.meters)*ppm,0,(b.data.z-view.z*world.meters)*ppm);
    for(const mesh of b.details)mesh.visible=isField||ppm>=.72;
    return b;
  },isTarget(stationId){return stationId===profile.id;},
  isField(stationId){return stationId===profile.id&&state.status==='ready'&&state.active;},
  dispose(){controller.abort();state.block?.dispose();group.clear();}};
}

export function pilotLens(block,[orbit,lift,zoom,observer],width,height,approach){
  const ratio=width/height, atExit=observer===1&&Boolean(block.observed);
  const daegu=block.profile===BANWOLDANG;
  const range=clamp((atExit?23.1:daegu?15.8:16.9)/Math.sqrt(zoom),9.6,26);
  const facing=atExit?block.exitHeading:approach?.heading??block.heading;
  // View from the side of the ingress so the foreground checkpoint
  // does not hide a distant silhouette directly behind its own roof.
  const sight=approach&&!atExit;
  const yaw=facing+Math.PI+(atExit?-.61:sight?.31:daegu?-.51:-.63)+orbit;
  const [ax,az]=block.data.anchor;
  const [ox,oz]=atExit?[block.data.x+block.observed.p[0]-ax,block.data.z+block.observed.p[1]-az]:[0,0];
  let x,z;
  for(const [turn,factor] of [[0,1],[0,.74],[-.66,1],[.87,1],[1.65,1],[-1.80,1],[3.14,1.05],[0,.32]]){
    x=ox+Math.sin(yaw+turn)*range*factor;z=oz+Math.cos(yaw+turn)*range*factor;
    if(!block.ownsBuilding(ax+x,az+z))break;
  }
  // Real station and actor coordinates remain fixed. The secondary camera
  // merely visits a documented entrance area on the street.
  // On phones fit both the coordinate waypoint and the nearby reconstructed
  // sign in the initial shot. Steering the view never moves either point.
  const k=atExit&&block.signAnchor?(ratio<1?(daegu?.47:.61):.22):0;
  const shiftX=k?(block.signAnchor[0]-block.observed.p[0])*k:0;
  const shiftZ=k?(block.signAnchor[1]-block.observed.p[1])*k:0;
  const aimX=sight?6.4*Math.sin(facing):.7*Math.sin(yaw+Math.PI);
  const aimZ=sight?6.4*Math.cos(facing):.7*Math.cos(yaw+Math.PI);
  return {ratio,atExit,fov:clamp((ratio>1.2?56:atExit?70:67)/Math.sqrt(zoom),46,76),
    x,z,y:(daegu?2.35:2.54)+lift*.65,targetX:ox+aimX+shiftX,targetZ:oz+aimZ+shiftZ,
    targetY:(atExit?(daegu?2.7:2.47):daegu?1.58:1.25)+lift*.54};
}
