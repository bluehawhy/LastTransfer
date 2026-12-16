import {towerBatches} from './tower-detail.js';
import * as T from './vendor/three.module.min.js';
import {clamp, Kit, TAU, texture} from './shapes.js';
import {crowns, lamps, tower, zombie} from './actors.js';
import {CharacterPool} from './character-rig.js';
import {bevel,towerArt,weatherTowerSurface} from './checkpoint-tower.js';
export const FIELD_UNITS=56;
const FIELD_TOWER=2.63*FIELD_UNITS;
export const actorBatchCapacity=Object.freeze({
  box:3200,light:3200,round:1600,drum:1600,ring:800,chamfer:1800,stone:720,
  sandbag:230,glass:160,smoke:36,shadow:128,spark:1024,halo:256,
});

const ember=0xff572f, hot=0xffedb2;
const zoom=(ppm,base,min,max)=>clamp(ppm*base,min,max);
export const towerPixels=ppm=>zoom(ppm,59,18,102);

// All flashes share two unlit batches. No light sources or texture uploads
// per actor, and no full-screen bloom pass on mobile.
export function actorKit(invalidate) {
  const halo=texture(64,(ctx,n)=>{
    const r=n/2, g=ctx.createRadialGradient(r,r,0,r,r,r);
    for(const [p,a] of [[0,1],[.17,.65],[.43,.24],[.76,.06],[1,0]])
      g.addColorStop(p,'rgba(255,255,255,'+a+')');
    ctx.fillStyle=g;
    ctx.fillRect(0,0,n,n);
  });
  const overlay={transparent:true,depthWrite:false,depthTest:false};
  const n=actorBatchCapacity;
  const kit=new Kit().init(n.box)
    .add('chamfer',n.chamfer,bevel(),weatherTowerSurface(new T.MeshLambertMaterial(),'paint'))
    .add('stone',n.stone,bevel(),weatherTowerSurface(new T.MeshStandardMaterial({roughness:.91,metalness:.03}),'concrete'))
    .add('sandbag',n.sandbag,new T.SphereGeometry(.5,10,6),weatherTowerSurface(new T.MeshStandardMaterial({roughness:.96,metalness:.01}),'cloth'))
    .add('glass',n.glass,new T.BoxGeometry(),new T.MeshStandardMaterial({
      roughness:.32,metalness:.15,emissive:0x1b2931,emissiveIntensity:.22}))
    .add('smoke',n.smoke,new T.PlaneGeometry(),new T.MeshBasicMaterial({
      transparent:true,depthWrite:false,side:T.DoubleSide,map:halo.clone(),opacity:.26}))
    .add('shadow',n.shadow,new T.PlaneGeometry(),new T.MeshBasicMaterial({
      transparent:true,depthWrite:false,map:halo.clone(),opacity:.94}))
    .add('spark',n.spark,new T.BoxGeometry(),new T.MeshBasicMaterial(overlay))
    .add('halo',n.halo,new T.PlaneGeometry(),new T.MeshBasicMaterial({
      ...overlay, map:halo, blending:T.AdditiveBlending, opacity:.85}));
  kit.detailTower=towerBatches(kit,invalidate);
  kit.characters=new CharacterPool(kit.scene);
  return kit;
}

function glow(k,color,x,y,z,r) {
  if(r>1)k.shape('halo',color,x,y,z,r,r,1,0,-Math.PI/2);
}

function burst(k,x,y,z,r,t,color,heavy=false) {
  const f=1-t;
  if(r<15||f<=0)return;
  glow(k,color,x,y,z,r*f*1.26);
  const n=k.eyeYaw==null?(heavy?11:6):(heavy?22:14);
  for(let i=0;i<n;i++){
    const a=(i+.22)*TAU/n, d=r*(.09+.6*t)*(i%2?.79:1);
    const h=k.eyeYaw==null?Math.max(.6,r*.03*f):(.3+.4*f);
    const len=r*(k.eyeYaw==null?.23:.09+.07*Math.sin(i))*f;
    const u=Math.sin(a), v=Math.cos(a);
    const height=y+(i%3)*r*.13*Math.sin(t*Math.PI);
    k.beam('spark',i%3?color:hot,x+u*d,height,z+v*d,
      x+u*(d+len),height,z+v*(d+len),h,h);
  }
  if(heavy&&k.eyeYaw==null)k.shape('ring',color,x,1,z,r*(.65+t),r*(.65+t),r,0,Math.PI/2);
}

// A short stylized streak on the existing hit, never an independent
// projectile or targeting simulation. Distant attacks stay at the edges
// of the visible encounter instead of crossing the whole map.
function streak(k,source,u,t,name,color) {
  const [ax,ay,az]=source, {x,z,size,kind}=u;
  const y=size*(kind===1?.39:.68);
  const span=Math.hypot(x-ax,z-az);
  const r=clamp(size*.085,1.2,size>85?1.35:5.5)*(1-t);
  const arc=name==='전자기 교란기', signal=name==='신호 감시탑';
  const flare=name==='조명탄 발사대';
  const parts=arc?7:flare?6:signal?4:1;
  const segment=(from,to)=>{
    let px,py,pz;
    for(let i=0;i<=parts;i++){
      const a=from+(to-from)*i/parts;
      const bend=i&&i<parts&&arc?(i%2?1:-1)*r*1.34:0;
      const b=flare?Math.sin(Math.PI*a)*size*.54:0;
      const qx=ax+(x-ax)*a+bend,qy=ay+(y-ay)*a+b,qz=az+(z-az)*a-bend;
      if(i>0){
        k.beam('spark',color,px,py,pz,qx,qy,qz,r,r);
        if(t<.43&&!signal)k.beam('spark',0xfffae0,px,py+.5,pz,qx,qy+.5,qz,r*.41,r*.41);
      }
      if(signal)glow(k,color,qx,qy,qz,r*6);
      px=qx;py=qy;pz=qz;
    }
  };
  if(t<.75){
    const length=clamp(size*2.5,50,180);
    if(span<length*2)segment(0,1);
    else {
      segment(0,length/span);
      segment(1-length/span,1);
    }
  }
  glow(k,color,ax,ay,az,(1-t)*Math.min(size*.82,65));
  burst(k,x,y,z,size*.78,t,color);
}

export function layout(row,previous,fraction,view,ppm,dead=false,stage=null) {
  const [id,kind,ux,uz,heading,phase,hp,lane,station]=row;
  const size=(view.field?1.68*FIELD_UNITS:zoom(ppm,48,11,85))*(kind===2?1.48:1);
  const move=previous&&phase<0&&previous[5]<0?1-fraction:0;
  let x=(ux+((previous?.[2]??ux)-ux)*move-view.x)*view.scale;
  let z=(uz+((previous?.[3]??uz)-uz)*move-view.z)*view.scale;
  let yaw=heading, contact=phase;
  if(phase>=0){
    if(previous?.[5]>=0&&!dead){
      const start=previous[5];
      contact=(start+((phase-start+1)%1)*fraction)%1;
    }
    // A shallow fan keeps a rear attacker out from behind the crown.
    // Only the visual rig moves. Route positions and station taps stay put.
    const fan=[0,-.79,.79,-1.58,1.58,-2.36,2.36,Math.PI][lane%8];
    yaw+=fan;
    if(!view.field&&ppm>=.47&&Math.abs(Math.sin(yaw))<.52)
      yaw+=(Math.sin(yaw*2)<0?-1:1)*.6;
    const d=.48*(view.field?FIELD_TOWER:towerPixels(ppm))+(.62+.48*Math.floor(lane/8))*size;
    x-=Math.sin(yaw)*d;
    z-=Math.cos(yaw)*d;
  }
  const walking=stage?.(row,previous,fraction);
  if(walking){
    x=walking.x*FIELD_UNITS;z=walking.z*FIELD_UNITS;yaw=walking.yaw;
  }else if(stage&&phase>=0&&previous?.[5]<0&&fraction<1&&!dead){
    // Cross-fade positions, not visibility or time: the same rig takes
    // the familiar attack fan without a visible jump when contact begins.
    const lead=stage(previous,null,1);
    if(lead?.inbound&&lead.distance<8){
      const w=fraction*fraction*(3-2*fraction);
      x=lead.x*FIELD_UNITS+(x-lead.x*FIELD_UNITS)*w;
      z=lead.z*FIELD_UNITS+(z-lead.z*FIELD_UNITS)*w;
      const turn=Math.atan2(Math.sin(yaw-lead.yaw),Math.cos(yaw-lead.yaw));
      yaw=lead.yaw+turn*w;
    }
  }
  return {id,kind,station,x,z,yaw,contact,size,hp,dead,staged:Boolean(walking),hit:0};
}

function icon(k,x,z,size,kind,yaw) {
  k.shape('drum',0x172026,x,.1,z,size*.92,.2,size*.68);
  k.shape('box',kind===2?0xa84332:0x795553,x,size*.42,z,size*.57,size*.62,size*.46,yaw);
  k.shape('light',[0xe5d5a2,0x87d5ce,ember][kind],x,size*.81,z,size*.39,size*.39,size*.4,yaw);
}

// Mutable state is renderer-local and bounded by active stations. A timer
// wrap on a newly arrived zombie must not synthesize a tower damage effect.
export class Combat {
  constructor(world,sample) {
    this.byId=new Map(world.stations.map(s=>[s[0],s]));
    this.duration=world.shotDuration??.32;
    this.meters=world.meters;
    this.sample=sample;
    this.lastShot=new Map();
    this.damage=new Map();
  }
  update(next,prev) {
    if(!prev||next.clock<prev.clock) {
      this.lastShot.clear();
      this.damage.clear();
    }else {
      const health=new Map(next.towers.map(([key,,hp])=>[key,hp]));
      for(const [key,,hp] of prev.towers){
        const after=health.get(key);
        if((after??0)<hp) this.damage.set(key,{time:next.clock,destroyed:after==null});
        if(after==null)this.lastShot.delete(key);
      }
      for(const [key,event] of this.damage)
        if(next.clock-event.time>.4||event.destroyed&&health.has(key))this.damage.delete(key);
    }
    const seen=new Set();
    for(const [station,id] of next.shots) {
      // When a station sends a multi-hit, point the crown at the first
      // target, not three different directions in a single frame.
      if(seen.has(station)||!next.towers.some(row=>row[0]===station))continue;
      seen.add(station);
      this.lastShot.set(station,{id,yaw:this.lastShot.get(station)?.yaw??0});
    }
  }

  draw(k,current,previous,fraction,view,time,street=null) {
    const ppm=view.scale/this.meters, size=view.field?FIELD_TOWER:towerPixels(ppm);
    const detail=ppm>=.47, badges=[], occupied=[];
    const visible=view.field?(x,z)=>Math.abs(x)<22*FIELD_UNITS&&Math.abs(z)<22*FIELD_UNITS:
      (x,z)=>Math.abs(x)<view.width/2+145&&Math.abs(z)<view.height/2+195;
    const visibleUnit=u=>u.staged||visible(u.x,u.z);
    const station=current.selected;
    const placed=Boolean(street&&current.towers.some(t=>t[0]===station));
    const project=street ? (row,before,weight)=>street.project(row,before,weight,this.byId,placed) : null;
    const units=new Map();
    const add=(row,dead)=>units.set(row[0],layout(row,previous.get(row[0]),fraction,view,ppm,dead,project));
    for(const row of current.units)add(row,false);
    for(const row of current.defeated??[])add(row,true);
    const active=[], pulses=new Map();
    for(const [station,id,progress,style] of current.shots){
      const u=units.get(id);
      if(!u)continue; // Never expose a hidden crawler from a prior frame.
      const t=clamp(progress-(current.clock-time)/this.duration,0,1);
      u.hit=Math.max(u.hit,1-t);
      pulses.set(station,1-t);
      active.push({station,u,t,style});
    }
    const center=s=>[(s[2]-view.x)*view.scale,(s[3]-view.z)*view.scale];
    const towers=new Map();
    k.start();
    for(const [station,name,hp,level] of current.towers){
      const s=this.byId.get(station);
      const [x,z]=center(s);
      const last=this.lastShot.get(station), u=units.get(last?.id);
      if(u)last.yaw=Math.atan2(u.x-x,u.z-z);
      const yaw=last?.yaw??s[4], pulse=pulses.get(station)??0;
      const base={yaw,name};
      towers.set(station,base);
      if(!visible(x,z))continue;
      const event=this.damage.get(station);
      const hurt=event?clamp(1-(time-event.time)/.3,0,1):0;
      if(detail)k.shape('shadow',0x040a0f,x+size*.11,.01,z,size*2.34,size*1.94,1,0,-Math.PI/2);
      base.origin=tower(k,x,z,size,name,time,level,hp,pulse,yaw,hurt,Math.PI/2-s[4]);
      if(hp<1)badges.push(view.field?[x,z,hp,39,hp<.3?0xef6139:0x9ae998,size*((towerArt[name]?.height??1.18)+.16)]:
        [x,z+size*.68,hp,33,hp<.3?0xef6139:0x9ae998]);
    }
    const priority=k.characters?.select([...units.values()].filter(visibleUnit),view.width,!!view.field);
    for(const u of units.values()){
      const {x,z,yaw,size,kind,id,hp,contact,hit,dead}=u;
      if(!visibleUnit(u))continue;
      if(dead){
        if(detail&&hit>0)burst(k,x,size*.45,z,size,1-hit,kind===2?0xffaa46:ember,true);
        continue;
      }
      if(!detail)icon(k,x,z,size,kind,yaw);
      else {
        const pose=this.sample(time,id,kind,contact,hp,hit);
        if(priority?.has(id)){
          k.shape('shadow',0x040911,x,.02,z,size*1.2,size*.84,1,yaw,-Math.PI/2);
          k.characters.place(u,pose);
        } else zombie(k,x,z,yaw,size,kind,id,pose);
        const reach=contact>=0?.74:.41;
        occupied.push([x-reach*size,z-1.18*size,x+reach*size,z+.26*size]);
      }
      if(hp<1||kind===2)badges.push(view.field?[x,z,hp,kind===2?44:21,0xff8156,size*(kind===1?.73:1.28)]:
        [x,z+size*.31,hp,kind===2?44:21,0xff8156]);
    }
    if(detail){
      for(const {station,u,t,style} of active){
        const base=towers.get(station), s=this.byId.get(station);
        if(!s)continue;
        const [x,z]=center(s);
        if(!visible(x,z)&&!visibleUnit(u))continue;
        const yaw=base?.yaw??Math.atan2(u.x-x,u.z-z);
        const name=style??base?.name;
        const [height,radius,left=0]=crowns[name]??[.73,.24];
        const d=size*(radius-.054*(1-t)**2), l=left*size,S=Math.sin(yaw),C=Math.cos(yaw);
        const origin=base?.origin??[x+d*S+l*C,size*height,z+d*C-l*S];
        streak(k,origin,u,t,name,lamps[name]??hot);
      }
      for(const [key,event] of this.damage){
        const [x,z]=center(this.byId.get(key));
        if(!visible(x,z))continue;
        const t=clamp((time-event.time)/.38,0,1);
        const source=Array.from(units.values()).find(u=>u.station===key&&!u.dead);
        const a=source?.yaw??0;
        const d=event.destroyed?0:size*.39;
        burst(k,x-d*Math.sin(a),size*.4,z-d*Math.cos(a),
          size*(event.destroyed?1.35:.83),t,ember,event.destroyed||source?.kind===2);
      }
    }
    k.characters?.end();
    k.end();
    return {badges,occupied};
  }
}
