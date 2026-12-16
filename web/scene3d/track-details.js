import * as T from './vendor/three.module.min.js';

const c=n=>new T.Color(n);
const gravel=c(0x625e59), shoulder=c(0x393943), sleeper=c(0x6e736e);
const rust=c(0x6c5c52), steel=c(0xb8bcbb), concrete=c(0x888e87), dark=c(0x4d5554);
const paint=c(0xd0d1bb);
export const trackType=Object.freeze({surface:0,elevated:1,tunnel:2});
export const INFRA_MIN_DETAIL=.28;

// Clip only for rendering, retaining the same line and the chain distance
// so successive segments have the same sleeper spacing after a camera pan.
export function clipRailSegment(x,z,u,v,box){
  const dx=u-x,dz=v-z;
  let lo=0,hi=1;
  for(const [a,t,l,r] of [[x,dx,box[0],box[2]],[z,dz,box[1],box[3]]]){
    if(!t){if(a<l||a>r)return null;continue;}
    const p=(l-a)/t,q=(r-a)/t;
    lo=Math.max(lo,Math.min(p,q));hi=Math.min(hi,Math.max(p,q));
    if(hi<=lo)return null;
  }
  return [lo,hi];
}
export function railShape(mesh,row,box,isClose=false){
  const kind=row[0];
  // Underground rails are never drawn on the surface; the gameplay overlay
  // still depicts these paths with its original transparent line layer.
  if(kind!==0&&kind!==1)return;
  const y=kind?5.35:.18, bottom=kind?4.78:.06;
  let cursor=0;
  for(let i=3;i+1<row.length;i+=2){
    const x=row[i-2],z=row[i-1],u=row[i],v=row[i+1];
    const dx=u-x,dz=v-z,n=Math.hypot(dx,dz);
    if(!(n>.12))continue;
    const old=cursor;cursor+=n;
    const cut=clipRailSegment(x,z,u,v,box);
    if(!cut)continue;
    const [L,R]=cut.map(t=>t*n),ex=dz/n,ez=-dx/n,fx=dx/n,fz=dz/n;
    const p=(l,w,h)=>[x+l*fx+w*ex,h,z+l*fz+w*ez];
    const band=(a,b,l,r,h,color)=>{
      mesh.quad(p(l,a,h),p(r,a,h),p(r,b,h),p(l,b,h),color);
    };
    const edge=(w,l,r,h,color)=>{
      mesh.quad(p(l,w,bottom),p(r,w,bottom),p(r,w,h),p(l,w,h),color);
    };
    band(-1.68,1.68,L,R,bottom,shoulder);
    band(-1.30,1.30,L,R,y,kind?concrete:gravel);
    if(isClose){
      for(const s of [-1,1]){
        edge(s*1.29,L,R,y,kind?concrete:gravel);
        if(kind)band(s*1.49-.10,s*1.49+.10,L,R,y+.32,concrete);
        band(s*.718-.081,s*.718+.081,L,R,y+.173,rust);
        band(s*.718-.044,s*.718+.044,L,R,y+.239,steel);
        mesh.quad(p(L,s*.718+.044,y+.173),p(R,s*.718+.044,y+.173),
          p(R,s*.718+.044,y+.239),p(L,s*.718+.044,y+.239),dark);
      }
      const step=1.08; // A visual cadence, not recorded sleeper inventory.
      for(let a=Math.ceil((old+L)/step)*step-old;a+.14<=R;a+=step){
        band(-1.10,1.10,a-.075,a+.112,y+.115,sleeper);
        band(-.947,.947,a+.10,a+.167,y+.101,dark);
      }
    }else band(-.49,.49,L,R,y+.05,rust);
  }
}

export function crossingShape(mesh,row){
  const [x,z,angle,width]=row;
  if(!(width>2.8&&width<=30&&Number.isFinite(angle)))return;
  const u=Math.sin(angle),v=Math.cos(angle),half=width*.46;
  const p=(length,cross)=>[x+u*length+v*cross,.148,z+v*length-u*cross];
  // One unambiguous zebra across the mapped carriageway, not at every
  // intersection. The supplied geometry's width is an estimate.
  for(let w=-half+.22;w<half-.17;w+=.77){
    mesh.quad(p(-1.35,w),p(1.35,w),p(1.35,Math.min(w+.40,half)),p(-1.35,Math.min(w+.40,half)),paint);
  }
}

export function readInfrastructure(data,world){
  if(data?.version!==1||data.region!==world.region||!Number.isFinite(data.meters)||Math.abs(data.meters/world.meters-1)>1e-5
    ||!Array.isArray(data.rails)||!Array.isArray(data.crossings))throw Error('Rail infrastructure projection differs');
  const rows=data.rails.filter(row=>Array.isArray(row)&&row.length>=5&&row.length%2===1&&
    row.every(Number.isFinite)&&[0,1,2].includes(row[0]));
  const pts=data.crossings.filter(row=>Array.isArray(row)&&row.length===4&&row.every(Number.isFinite));
  return {rails:rows,crossings:pts};
}
