// An art-only projection of a real live unit. Stage a long rail chord on
// the visible surface carriageway; this does not supply routes to Battle.
import {segmentNear} from './pilot-data.js';

export const approachReach=56, approachWindow=860;
const norm=(x,z)=>Math.hypot(x,z);
const dist=(a,b)=>norm(a[0]-b[0],a[1]-b[1]);
const near=(a,b)=>dist(a,b)<.65;
const mix=(a,b,p)=>a+(b-a)*p;
const bound=(x,lo,hi)=>Math.max(lo,Math.min(hi,x));
const dot=(ax,az,bx,bz)=>ax*bx+az*bz;
const named=(s,t)=>s.road===t.road||Boolean(s.road.name&&s.road.name===t.road.name);
const groundTag=value=>!value||value==='no';

function lengthTo(points) {
  const lengths=[0];
  for(let i=1;i<points.length;i++)lengths.push(lengths[i-1]+dist(points[i],points[i-1]));
  return lengths;
}

function stationPath(anchor,bearing,streets,free){
  const [ex,ez]=bearing, candidates=[];
  for(const segment of streets){
    const q=segmentNear(...anchor,segment.a,segment.b);
    if(!q||q.distance>21)continue;
    const align=dot(ex,ez,q.ux,q.uz);
    if(Math.abs(align)<.63)continue;
    const end=align>0?segment.b:segment.a;
    // Prefer an aligned street right at the station, not a distant crossing.
    candidates.push({segment,q,end,score:q.distance+(1-Math.abs(align))*42-
      Math.min(10,segment.road.width)*.14});
  }
  candidates.sort((a,b)=>a.score-b.score);
  for(const {segment,q,end} of candidates.slice(0,14)){
    const points=[anchor];
    if(dist(anchor,q.p)>.28)points.push(q.p);
    if(dist(points.at(-1),end)>.28)points.push(end);
    let tip=end, walk=dist(q.p,end);
    const used=new Set([segment]);
    for(let step=0;walk<approachReach+14&&step<24;step++){
      let next=null, best=-Infinity;
      for(const s of streets){
        if(used.has(s)||!named(s,segment))continue;
        const p=near(s.a,tip)?s.b:near(s.b,tip)?s.a:null;
        if(!p)continue;
        const dx=p[0]-tip[0], dz=p[1]-tip[1], n=norm(dx,dz);
        if(n<.30)continue;
        const align=dot(dx/n,dz/n,ex,ez);
        if(align<.47)continue;
        if(align>best){best=align;next={s,p,n};}
      }
      if(!next)break;
      used.add(next.s);tip=next.p;points.push(tip);walk+=next.n;
    }
    const lengths=lengthTo(points), max=Math.min(approachReach,lengths.at(-1));
    if(max<42||points.length<2)continue;
    const route={points,lengths,max,name:segment.road.name??''};
    // Check the complete lane envelope in the real building mask, including
    // the short connection into the original station coordinate. If scene
    // data does not support this street, retain the original rendering.
    const samples=Math.ceil(max/.85);
    let clear=true;
    for(let i=0;i<=samples&&clear;i++){
      const d=i*max/samples;
      for(const lane of [0,-.92,.92]){
        const p=onRoad(route,d,lane);
        if(!free(p.x,p.z,d)){clear=false;break;}
      }
    }
    if(clear){
      const a=onRoad(route,max*.5),b=onRoad(route,max);
      return {...route,heading:Math.atan2(b.x-a.x,b.z-a.z)};
    }
  }
  return null;
}

export function onRoad(route,d,lane=0){
  const {lengths,points,max}=route;
  const lerp=d=>{
    const p=bound(d,0,max);
    let i=1;
    while(i<lengths.length-1&&lengths[i]<p)i++;
    const t=(p-lengths[i-1])/(lengths[i]-lengths[i-1]);
    return [mix(points[i-1][0],points[i][0],t),mix(points[i-1][1],points[i][1],t)];
  };
  const lo=lerp(d-1), hi=lerp(d+1), mid=lerp(d);
  const dx=hi[0]-lo[0],dz=hi[1]-lo[1], n=norm(dx,dz)||1;
  // Radially merge into the real station. A narrow lane avoids rigs walking
  // in lockstep but cannot push them through buildings or into traffic props.
  const offset=lane*bound((d-2)/13,0,1);
  return {x:mid[0]+dz/n*offset,z:mid[1]-dx/n*offset,yaw:Math.atan2(dx,dz)};
}

const travel=p=>p*(.26+p*(.23+.51*p)); // Compress distance, not the game clock.

// Coordinates are station-local ground metres. The view can pass the same
// projector to any observer, so visiting a different exit never moves actors.
export function streetApproaches(data,binding,buildingMask,isCarriageway){
  const [ox,oz]=[data.anchor[0]-data.x,data.anchor[1]-data.z];
  const anchor=[ox,oz], station=data.station[0], routes=new Map();
  const streets=binding.all.filter(({road})=>isCarriageway(road)&&road.width>=6&&
    road.crossLevel===0&&groundTag(road.bridge)&&groundTag(road.tunnel));
  const free=(x,z,d)=>{
    if(buildingMask.owns(x,z))return false;
    if(d<13)return true; // the end at the station can be on its plaza
    const q=binding.nearest(x,z,r=>isCarriageway(r)&&r.crossLevel===0&&groundTag(r.bridge),10);
    return Boolean(q&&q.distance<q.road.width*.40);
  };
  function routeFor(other) {
    if(!other||other[0]===station)return null;
    if(!routes.has(other[0])){
      const x=other[2]*data.metersPerUnit-data.anchor[0];
      const z=other[3]*data.metersPerUnit-data.anchor[1];
      const n=norm(x,z);
      routes.set(other[0],n>25?stationPath(anchor,[x/n,z/n],streets,free):null);
    }
    return routes.get(other[0]);
  }
  function project(row,previous,fraction,byId,checkpoint){
    const edge=row[9];
    if(!edge||row[5]>=0)return null;
    const [from,to,remaining,length]=edge;
    const inbound=to===station, outbound=from===station;
    if((!inbound&&!outbound)||!Number.isFinite(length)||length<30||!Number.isFinite(remaining))return null;
    const route=routeFor(byId.get(inbound?from:to));
    if(!route)return null;
    const before=previous?.[9];
    const seamless=previous?.[5]<0 && before?.[0]===from && before?.[1]===to;
    const actual=seamless?mix(before[2],remaining,fraction):remaining;
    const window=Math.min(length,outbound?510:approachWindow);
    const distance=inbound?actual:length-actual;
    if(distance>window)return null;
    // A checkpoint is physically occupied by the real tower. The final
    // inbound pose stops just short of it; the existing fan owns contact.
    const stop=inbound&&checkpoint?2.25:0;
    const d=stop+(route.max-stop)*travel(bound(distance/window,0,1));
    const lane=(row[0]%5-2)*.44;
    const pose=onRoad(route,d,lane);
    return {x:pose.x-ox,z:pose.z-oz,yaw:pose.yaw+(inbound?Math.PI:0),inbound,distance:d};
  }
  return {routeFor,project};
}
