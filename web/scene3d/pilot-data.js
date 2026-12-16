// Optional localized data, isolated from the campaign graph and the regional
// 640 m tile transport. Importing this module never fetches by itself.
export const BANWOLDANG = Object.freeze({
  id:'반월당',region:'daegu',slug:'banwoldang',lon:128.5934097,lat:35.8655108,
  projection:'EPSG:3857-center-scale',underground:true,observerRef:'18',
  credit:'대구교통공사',notice:'18번 출구 · 더현대 대구 1층 연결',
});
export const HWAJEONG = Object.freeze({
  id:'화정',region:'gwangju',slug:'gwangju-hwajeong',lon:126.8768469,lat:35.1519537,
  projection:'regional-linear',underground:true,observerRef:'2',keepStreetOnFallback:true,
  credit:'광주교통공사',notice:'광주 도시철도 1호선 · 지하역',
});
export const PROFILES=Object.freeze({daegu:BANWOLDANG,gwangju:HWAJEONG});
export const profileFor=world=>PROFILES[world.region]??null;
const A=6378137, R=Math.PI/180;
const webY=lat=>Math.asinh(Math.tan(lat*R));
const point = p=>Array.isArray(p)&&p.length===2&&p.every(v=>Number.isFinite(v)&&Math.abs(v)<=850);
const line = (p,min)=>Array.isArray(p)&&p.length>=min&&p.length<=384&&p.every(point);
const short = (p,limit=100)=>typeof p==='string'?p.trim().slice(0,limit):'';
const number = (p,min,max)=>Number.isFinite(p)&&p>=min&&p<=max;
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
const dist2=(x,z,a,b)=>(x-a)**2+(z-b)**2;

export function pilotCenter(world,profile=BANWOLDANG){
  if(!profile||world.region!==profile.region)return null;
  return world.stations.find(s=>s[0]===profile.id)??null;
}

// Daegu registers to the existing Web Mercator tile export (zoom 14, art
// units distinct from CSS px). Translate local true metres to this exact grid.
export function projection(world,station,center,profile=BANWOLDANG) {
  if(profile.projection==='regional-linear'){
    // The Gwangju exporter already uses the same exact fixed regional
    // longitude/latitude scales as Flutter and the existing 640m tiles.
    return {x:station[2]*world.meters,z:station[3]*world.meters,groundScale:1,
      toLocal:([e,n])=>[e,-n]};
  }
  const reference=(world.width??1672)*world.meters/40960*16384*2048/(2*Math.PI);
  const groundScale=reference/(A*Math.cos(center.lat*R));
  const x=station[2]*world.meters+(center.lon-profile.lon)*R*reference;
  const z=station[3]*world.meters-(webY(center.lat)-webY(profile.lat))*reference;
  return {x,z,groundScale,toLocal:([e,n])=>[e*groundScale,-n*groundScale]};
}
function site(entry){
  if(!entry||!point(entry.p))return null;
  return {...entry,id:short(String(entry.id??'')),ref:short(String(entry.ref??entry.no??''),12),
    p:entry.p,source:short(entry.source),kind:short(entry.kind??entry.form),
    heading:number(entry.heading,-2*Math.PI,2*Math.PI)?entry.heading:null};
}

export function readPilot(data,world,profile=BANWOLDANG) {
  const station=pilotCenter(world,profile);
  if(!station||data?.schema!==1||data.region!==profile.region||data.projection!==profile.projection||
     !data.center||!number(data.center.lon,profile.lon-.000009,profile.lon+.000009)||
     !number(data.center.lat,profile.lat-.000009,profile.lat+.000009)||
     !number(data.radiusMeters,450,550)||
     !number(data.metersPerGameUnit,world.meters*.999,world.meters*1.001)||
     !Array.isArray(data.gameCenter)||!data.gameCenter.every(Number.isFinite)||data.gameCenter.length!==2||
     !Array.isArray(data.buildings)||data.buildings.length>2400||
     !Array.isArray(data.roads)||data.roads.length>2400) return null;
  const transform=projection(world,station,data.center,profile);
  const pos=transform.toLocal;
  const {x,z}=transform;
  // Runtime game metres and the pack's locally grounded metres differ by
  // 0.019%; logical map positions are identical. Use the runtime scale
  // everywhere, reject a different projection or a shifted logical anchor.
  if(dist2(x,z,data.gameCenter[0]*world.meters,data.gameCenter[1]*world.meters)>8**2||
     dist2(x,z,station[2]*world.meters,station[3]*world.meters)>90**2)return null;
  const buildings=data.buildings.filter(b=>b&&Array.isArray(b.rings)&&b.rings.length>=1&&b.rings.length<=10&&
      b.rings.every(path=>line(path,3))&&number(b.h,1.8,360))
    .map(b=>({...b,id:short(String(b.id??'')),name:short(b.name),use:short(b.use).toLowerCase(),
      material:short(b.material).toLowerCase(),rings:b.rings.map(r=>r.map(pos)),
      h:b.h,start:number(b.startM,0,b.h-1.5)?b.startM:0,
      heightSource:short(b.heightSource)}));
  const roads=data.roads.filter(r=>r&&line(r.pts,2)&&number(r.width,1,56))
    .map(r=>({...r,id:short(String(r.id??'')),pts:r.pts.map(pos),class:short(r.class).toLowerCase(),
      lanes:number(r.lanes,1,14)?Math.round(r.lanes):0,
      oneway:[1,-1].includes(r.oneway)?r.oneway:0,crossLevel:Number(r.layer??0)||0}));
  if(buildings.length<12||roads.length<8)return null;
  const features=name=>(Array.isArray(data[name])?data[name]:[]).slice(0,240)
    .map(site).filter(Boolean).map(o=>({...o,p:pos(o.p)}));
  const greens=(Array.isArray(data.greens)?data.greens:[]).slice(0,30)
    .filter(g=>g&&Array.isArray(g.rings)&&g.rings.length>0&&g.rings.length<=10&&g.rings.every(r=>line(r,3)))
    .map(g=>({id:short(String(g.id??'')),name:short(g.name),kind:short(g.kind),source:short(g.source),
      rings:g.rings.map(r=>r.map(pos))}));
  return {...transform,metersPerUnit:world.meters,anchor:[station[2]*world.meters,station[3]*world.meters],
    radius:data.radiusMeters*transform.groundScale, buildings,roads,
    signals:features('signals'),crossings:features('crossings'),exits:features('exits'),greens,
    provenance:data.provenance??{},station,profile,connections:data.connections??[]};
}

export function segmentNear(x,z,a,b){
  const dx=b[0]-a[0],dz=b[1]-a[1],length=Math.hypot(dx,dz);
  if(length<.065)return null;
  const ux=dx/length,uz=dz/length;
  const t=clamp((x-a[0])*ux+(z-a[1])*uz,0,length);
  const q=[a[0]+ux*t,a[1]+uz*t];
  return {distance:Math.hypot(x-q[0],z-q[1]),p:q,t,ux,uz,length};
}

export function roadIndex(roads,cell=64){
  const buckets=new Map(), all=[];
  for(const road of roads)for(let i=1;i<road.pts.length;i++){
    const a=road.pts[i-1],b=road.pts[i];
    if(Math.hypot(a[0]-b[0],a[1]-b[1])<.065)continue;
    const seg={road,a,b};all.push(seg);
    const pad=36+road.width*.5;
    for(let x=Math.floor((Math.min(a[0],b[0])-pad)/cell);x<=Math.floor((Math.max(a[0],b[0])+pad)/cell);x++)
      for(let z=Math.floor((Math.min(a[1],b[1])-pad)/cell);z<=Math.floor((Math.max(a[1],b[1])+pad)/cell);z++){
        const key=x+','+z,list=buckets.get(key)??[];
        list.push(seg);buckets.set(key,list);
      }
  }
  function around(x,z){return buckets.get(Math.floor(x/cell)+','+Math.floor(z/cell))??[];}
  function nearest(x,z,predicate=()=>true,max=102){
    let best,dist=max;
    for(const {road,a,b} of max<39?around(x,z):all){
      if(!predicate(road))continue;
      const q=segmentNear(x,z,a,b);
      if(q&&q.distance<dist){best={...q,road};dist=q.distance;}
    }
    return best;
  }
  return {nearest,all};
}
