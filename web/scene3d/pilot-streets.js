import * as T from './vendor/three.module.min.js';
import {Batch,browning,color,colors,retained,solid} from './pilot-mesh.js';
import {segmentNear} from './pilot-data.js';
import {streetPaint} from './street-details.js';
import {foliage} from './urban-props.js';

const major=new Set(['motorway','trunk','primary','secondary','tertiary']);
const paths=new Set(['pedestrian','footway','path','steps','cycleway']);
const asphalt=colors([0x303a40,0x39404a,0x454d4e,0x49504d]);
const ceramic=color(0x7e827a),silver=color(0x95998d),edge=color(0x636965);
const white=color(0xc8cdba),warn=color(0xc7a85f),tactile=color(0xb19455);
const grate=color(0x2e3b3e),frame=color(0x5a6661);
const fadedAmber=color(0xb47d43), rust=color(0x5d5143), grit=color(0x65655a);
const red=color(0x833826), deadLamp=color(0x3b3c36);
export const isCarriageway=r=>r.crossLevel===0&&!paths.has(r.class)&&!r.tunnel;
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
const orient=(p,u,t,w,h)=>[p[0]+t*u[0]+w*u[1],h,p[1]+t*u[1]-w*u[0]];

function band(batch,p,u,l,r,a,b,h,tint){
  if(b-a<.04||r-l<.02)return;
  batch.quad(orient(p,u,a,l,h),orient(p,u,b,l,h),orient(p,u,b,r,h),orient(p,u,a,r,h),tint);
}

function roadPolys(roads,roadIndex,signals,crossings,terrain,paving,paint,fixtures) {
  const marks=[...signals,...crossings],junctions=new Map();
  const addAnchor=p=>{
    const key=p.map(v=>Math.round(v/1)).join(',');
    junctions.set(key,(junctions.get(key)??0)+1);
  };
  for(const r of roads.filter(isCarriageway)){
    addAnchor(r.pts[0]);addAnchor(r.pts.at(-1));
  }
  function cut(p){return junctions.get(p.map(v=>Math.round(v)).join(','))>2;}
  const stats={carriageways:0,walks:0,markFaces:0};
  for(const [rowId,road] of roads.entries()){
    const {pts}=road;
    const walk=paths.has(road.class);
    if(!walk&&!isCarriageway(road))continue;
    const surfaceWidth=road.width, half=surfaceWidth*.5;
    const principal=major.has(road.class)&&!walk;
    const paved=walk||road.class==='living_street';
    const gutter=principal?1.46:half>3?.92:.42;
    if(walk)stats.walks++;else stats.carriageways++;
    let offset=0;
    const pairs=[];
    for(let i=1;i<pts.length;i++){
      const a=pts[i-1],b=pts[i],s=segmentNear(...a,a,b);
      if(!s)continue;
      const {ux,uz,length}=s,u=[ux,uz];
      const seam=(rowId*53%127)*.00029;
      const base=(walk?.135:principal?.279:.199)+seam;
      const materialTint=paved?ceramic:asphalt[(paved?3:principal?0:1)];
      const width=c=>{
        // Roads are kept straight between recorded vertices. At real bends
        // use bounded bisectors; bits of smaller alleys join without holes.
        const d=segmentNear(...c,c,c===a?pts[i-2]??a:pts[i+1]??b);
        let n=[uz,-ux];if(!d)return n;
        const sign=c===a?-1:1;
        const m=[d.uz*sign,d.ux*-sign];
        const x=n[0]+m[0],z=n[1]+m[1],l=Math.hypot(x,z);
        if(l<.6)return n;
        const q=[x/l,z/l],f=clamp(1/Math.max(.38,q[0]*n[0]+q[1]*n[1]),1,1.56);
        return [q[0]*f,q[1]*f];
      };
      const na=width(a),nb=width(b);
      const v=(p,n,w,y)=>[p[0]+n[0]*w,y,p[1]+n[1]*w];
      const margin=walk?0:gutter;
      paving.quad(v(a,na,-half-margin,base-.031),v(b,nb,-half-margin,base-.031),
        v(b,nb,half+margin,base-.031),v(a,na,half+margin,base-.031),ceramic);
      terrain.quad(v(a,na,-half,base),v(b,nb,-half,base),v(b,nb,half,base),v(a,na,half,base),materialTint);
      pairs.push({a,b,u,length,offset,base});
      offset+=length;
    }
    if(paved)continue;
    const lanes=road.lanes||(half>7?4:half>=4.5?2:1);
    const streetLength=offset;
    for(const {a,b,u,length,offset,base} of pairs){
      if(length<.8)continue;
      const start=offset<1&&cut(pts[0])?Math.min(4.5,length*.42):0;
      const end=streetLength-offset-length<1&&cut(pts.at(-1))?Math.max(start,length-4.5):length;
      const blocks=marks.map(o=>{
        const line=segmentNear(...o.p,a,b);
        return line&&line.distance<half+3?[line.t-3.8,line.t+3.8]:null;
      }).filter(Boolean);
      const open=(from,to)=>!blocks.some(([l,r])=>to>l&&from<r);
      function junction(t,w){
        const [x,,z]=orient(a,u,t,w,0);
        const neighbor=roadIndex.nearest(x,z,r=>r!==road&&isCarriageway(r),22);
        if(neighbor && Math.abs(neighbor.ux*u[0]+neighbor.uz*u[1])<.86 &&
           neighbor.distance<neighbor.road.width*.5+.17)return true;
        return false;
      }
      for(const side of [-1,1]){
        const low=half+.018, high=half+Math.min(.184,gutter*.6), curbs=base+.075;
        if(end-start>3.2){
          for(let t=start;t<end-.1;t+=1.9){
            const r=Math.min(t+1.9,end);
            if(!open(t,r)||junction((t+r)/2,side*(low+.05)))continue;
            band(paving,a,u,Math.min(low*side,high*side),Math.max(low*side,high*side),t,r,curbs,silver);
            paving.quad(orient(a,u,t,low*side,base-.028),orient(a,u,r,low*side,base-.028),
              orient(a,u,r,low*side,curbs),orient(a,u,t,low*side,curbs),ceramic);
          }
        }
        if(principal&&half>=4.8){
          for(let t=start+.10;t<end-.45;t+=2.9)if(open(t,t+2.9)&&!junction(t+1.45,side*(half-.25)))
            band(paint,a,u,side*(half-.25)-.055,side*(half-.25)+.055,t,Math.min(end,t+2.91),base+.013,white);
        }
        if(principal&&half>3.6){
          for(let t=Math.ceil((offset+start+1.2)/23)*23-offset;t<end-.55;t+=23){
            if(!open(t,t+.48))continue;
            const pad=(half-.27)*side;
            band(paint,a,u,pad-.19,pad+.19,t,t+.44,base+.015,grate);
            for(let i=0;i<5;i++)band(paint,a,u,pad-.14,pad+.14,t+.04+i*.072,t+.071+i*.072,base+.017,frame);
          }
        }
      }
      if(!principal||lanes<2)continue;
      for(let i=1;i<lanes;i++){
        const w=-half+i*half*2/lanes;
        const median=!road.oneway&&Math.abs(w)<.7;
        if(median){
          const sides=lanes>=4?[-.131,.131]:[0];
          for(const d of sides)
            for(let q=start+.12;q<end-.3;q+=2.4)if(open(q,q+2.4))
              band(paint,a,u,w+d-.065,w+d+.065,q,Math.min(end,q+2.42),base+.013,warn);
        } else {
          // Join the same dash cadence through OSM way vertices.
          for(let t=Math.floor((offset+start)/10)*10-offset;t<end-.8;t+=10) {
            const l=Math.max(start,t),r=Math.min(end,t+3.1);
            if(open(l,r))band(paint,a,u,w-.066,w+.066,l,r,base+.014,white);
          }
        }
      }
    }
  }
  for(const cross of crossings){
    const crossingKind=(cross.kind??'')+' '+(cross.marking??'');
    // OSM gives real marking locations for the documented subset.
    if(!/zebra|marked|traffic_signals|signals|continental|ladder/.test(crossingKind)||
       /unmarked|no_marking|uncontrolled/.test(crossingKind)&&!/zebra|marked\b.+yes/.test(crossingKind))continue;
    const road=roadIndex.nearest(...cross.p,isCarriageway,13);
    if(!road)continue;
    const p=cross.p,u=[road.ux,road.uz],half=clamp(road.road.width*.5,1.6,14);
    const base=(major.has(road.road.class)?.279:.199)+.067;
    for(let w=-half+.25;w<half-.34;w+=.78)
      band(paint,p,u,w,Math.min(half-.13,w+.44),-1.48,1.48,base,white);
    // Decorative kerb pads, not official tactile paving survey coordinates.
    for(const side of [-1,1]){
      const h=half+.38;
      band(paving,p,u,h*side-.365,h*side+.36,-1.02,1.02,base+.022,tactile);
      for(let j=-3;j<=3;j++)for(let i=-1;i<=1;i++)
        band(fixtures,p,u,h*side+i*.183-.043,h*side+i*.183+.043,
          j*.266-.055,j*.266+.055,base+.035,warn);
    }
  }
  stats.markFaces=paint.triangles;
  return stats;
}

function heads(sig,bind,b,ink) {
  const item=bind.nearest(...sig.p,isCarriageway,26);
  if(!item)return false;
  const {road,p,ux,uz}=item;
  const displayedType=shortKind(sig.kind);
  const isWalk=displayedType==='pedestrian';
  const half=Math.min(23,road.width*.5), side=(sig.p[0]-p[0])*uz-(sig.p[1]-p[1])*ux<0?-1:1;
  const shift=side*(half+.74);
  const x=p[0]+uz*shift,z=p[1]-ux*shift;
  const h=isWalk?2.75:5.52;
  const yaw=Math.atan2(ux,uz);
  solid(b,x,z,.17,.39,.39,.14,edge,silver,yaw);
  solid(b,x,z,.27,.125,.125,h-.16,frame,silver,yaw);
  if(!isWalk){
    solid(b,x-uz*side*1.27,z+ux*side*1.27,h,2.75,.116,.14,frame,silver,yaw);
  }
  const f=isWalk?.18:2.44;
  const xx=x-uz*side*f,zz=z+ux*side*f;
  const width=isWalk?.36:1.21;
  solid(b,xx,zz,h-.4,width,.255,.42,deadLamp,frame,yaw);
  for(let c=0;c<(isWalk?1:3);c++){
    const q=isWalk?0:(c-1)*.3;
    // Static idle amber is scenery, not live light phase.
    const active=isWalk?red:c===1?fadedAmber:deadLamp;
    solid(ink,xx+uz*q-ux*.134,zz-ux*q-uz*.134,h-.29,.16,.032,.16,active,active,yaw);
  }
  return true;
}
const shortKind=s=>s?.includes('pedestrian')?'pedestrian':'traffic';

const tyre=color(0x24292b), tread=color(0x424744), body=colors([0x858780,0x798588,0x9a9690,0x596970,0x866f61]);
const windshield=color(0x304451), hood=color(0x414c51), light=color(0xb2a168), taillight=color(0x75403b);
const leaf=colors([0x52644d,0x667353,0x566654,0x768060]), trunk=color(0x5f5749);
function parkedCar(mesh,x,z,yaw,variant) {
  const cs=Math.cos(yaw),sn=Math.sin(yaw);
  const p=(u,y,v)=>[x+u*cs+v*sn,y,z-u*sn+v*cs];
  const paint=body[variant%body.length],base=.29;
  const w=1.75+(variant%3)*.13,h=variant%4===0?1.62:1.30,l=4.22+(variant%3)*.22;
  const bottom=l*.48;
  // Taper the hood, trunk and glass cabin instead of a flat rectangular box.
  const front=[p(-w*.5,base+.38,bottom-.14),p(w*.5,base+.38,bottom-.14),
    p(w*.44,base+.83,bottom-.22),p(-w*.44,base+.83,bottom-.22)];
  const rear=[p(w*.5,base+.46,-bottom+.11),p(-w*.5,base+.46,-bottom+.11),
    p(-w*.45,base+.85,-bottom+.29),p(w*.45,base+.85,-bottom+.29)];
  mesh.quad(...front,paint);mesh.quad(...rear,paint);
  mesh.quad(front[2],front[3],rear[2],rear[3],paint);
  for(const side of [-1,1]){
    mesh.quad(p(side*w*.5,base+.35,-bottom+.13),p(side*w*.5,base+.35,bottom-.13),
      p(side*w*.44,base+.82,bottom-.20),p(side*w*.45,base+.86,-bottom+.26),paint);
    mesh.quad(p(side*w*.45,base+.83,1.18),p(side*w*.40,base+h,.73),
      p(side*w*.40,base+h,-.83),p(side*w*.45,base+.86,-1.52),windshield);
    mesh.quad(p(side*w*.43,base+.83,.16),p(side*w*.43,base+.83,.21),
      p(side*w*.41,base+h,.21),p(side*w*.41,base+h,.16),hood);
    for(const sub of [false,true]){
      const sign=sub?-1:1,q=sign*(bottom-.126),t=sub?taillight:light;
      mesh.quad(p(side*w*.31,base+.63,q),p(side*w*.44,base+.63,q),
        p(side*w*.43,base+.74,q),p(side*w*.31,base+.74,q),t);
    }
    for(const axial of [-1.32,1.25]){
      const at=side*w*.47,v=base+.32,inner=at-.13*side,outer=at+.063*side;
      const R=.31;
      for(let k=0;k<16;k++){
        const a=k*Math.PI/8,b=(k+1)*Math.PI/8;
        const q=(w,ang,r)=>p(w,v+Math.cos(ang)*r,axial+Math.sin(ang)*r);
        mesh.quad(q(inner,a,R),q(inner,b,R),q(outer,b,R),q(outer,a,R),tyre);
        mesh.tri(p(outer,v,axial),q(outer,b,R),q(outer,a,R),tyre);
        mesh.tri(p(outer+.003*side,v,axial),q(outer+.003*side,b,R*.58),q(outer+.003*side,a,R*.58),tread);
      }
    }
  }
  mesh.quad(p(-w*.41,base+h,-.83),p(w*.41,base+h,-.83),p(w*.41,base+h,.73),p(-w*.41,base+h,.73),paint);
  mesh.quad(p(-w*.42,base+.84,1.18),p(w*.42,base+.84,1.18),p(w*.40,base+h,.73),p(-w*.40,base+h,.73),windshield);
  mesh.quad(p(w*.43,base+.85,-1.52),p(-w*.43,base+.85,-1.52),p(-w*.40,base+h,-.83),p(w*.40,base+h,-.83),windshield);
}
function planted(mesh,x,z,key,organic) {
  const h=3.4+(key%5)*.23;
  const R=1.05+(key%3)*.30;
  solid(mesh,x,z,.2,.16,.16,h,trunk,trunk);
  if(organic){
    // Painted alpha canopies give the nearest Hwajeong silhouette leaf
    // breakup. The old Banwoldang mesh/appearance remains unchanged.
    for(let k=0;k<3;k++){
      const angle=.31+key*.19+k*Math.PI/3,dx=Math.cos(angle)*R*1.17,dz=Math.sin(angle)*R*1.17;
      organic.quad([x-dx,h-R*.80,z-dz],[x+dx,h-R*.80,z+dz],
        [x+dx,h+R*1.16,z+dz],[x-dx,h+R*1.16,z-dz],leaf[(key+k)%leaf.length],
        [[0,0],[1,0],[1,1],[0,1]]);
    }
    return;
  }
  // Three decentered low-poly crown clusters, not geometric cubes.
  for(let m=0;m<3;m++){
    const ox=x+Math.sin(m*2.1)*R*.62,oz=z+Math.cos(m*2.1)*R*.50,cy=h+.30+m*.48,pr=R*(1.07-m*.14);
    const p=(k,y,r)=>[ox+Math.cos(k*Math.PI/4)*r,y,oz+Math.sin(k*Math.PI/4)*r];
    for(let k=0;k<8;k++){
      const a=p(k,cy-.40,pr*.74),b=p(k+1,cy-.40,pr*.74),c=p(k+1,cy+.48,pr),d=p(k,cy+.48,pr);
      mesh.quad(a,b,c,d,leaf[(k+key)%leaf.length]);
      mesh.tri(d,c,[ox,cy+1.07,oz],leaf[(k+1+key)%leaf.length]);
      mesh.tri(b,a,[ox,cy-.80,oz],leaf[(k+2+key)%leaf.length]);
    }
  }
}
export function measuredStreets(data,bind,surfaces,buildingMask,observed) {
  const terrain=new Batch(5.5), paving=new Batch(2.4),paint=new Batch(),fixtures=new Batch(3.6),neon=new Batch();
  const hwajeong=data.profile?.region==='gwangju';
  const treeLeaves=hwajeong&&typeof document!=='undefined'?new Batch():null;
  const stats=roadPolys(data.roads,bind,data.signals,data.crossings,terrain,paving,paint,fixtures);
  stats.signals=0;
  const poles=new Set();
  const signalized=data.crossings.filter(o=>/traffic_signals|signalized/.test(o.kind))
    .map(o=>({...o,kind:'pedestrian_signalized'}));
  // Device coordinates are used when available. Otherwise a documented
  // signalized crossing gets an illustrative pole at its inferred curb.
  for(const signal of [...data.signals,...signalized]){
    const key=signal.p.map(v=>Math.round(v/3)).join(',');
    if(poles.has(key)||stats.signals>=98)continue;
    poles.add(key);
    if(heads(signal,bind,fixtures,neon))stats.signals++;
  }
  const anchor=[data.anchor[0]-data.x,data.anchor[1]-data.z];
  const secondary=observed?.p;
  const placed=[];
  let details=0,cars=0,trees=0;
  for(const [i,{road,a,b}] of bind.all.entries()){
    if(details>=47||paths.has(road.class))continue;
    const seg=segmentNear(...a,a,b);
    if(!seg||seg.length<12.5)continue;
    const t=.37+(i*7%10)*.024, side=i%2?1:-1;
    const px=a[0]+t*(b[0]-a[0]),pz=a[1]+t*(b[1]-a[1]);
    const d=Math.min(Math.hypot(px-anchor[0],pz-anchor[1]),
      secondary?Math.hypot(px-secondary[0],pz-secondary[1]):Infinity);
    if(d>119)continue;
    const shift=(road.width*.5+.77)*side;
    const x=px+seg.uz*shift,z=pz-seg.ux*shift,yaw=Math.atan2(seg.ux,seg.uz);
    if(buildingMask?.owns(x,z) || placed.some(([a,b])=>Math.hypot(x-a,z-b)<11))continue;
    const crossing=bind.nearest(x,z,r=>r!==road&&isCarriageway(r),14);
    if(crossing && Math.abs(crossing.ux*seg.ux+crossing.uz*seg.uz)<.80 &&
       crossing.distance<crossing.road.width*.5+1.8)continue;
    placed.push([x,z]);
    // Visual props placed on derived roadside zones, not an inventory.
    for(let j=0;j<5;j++)solid(fixtures,x+.12*j,z-.21*j,.253,.085+.055*j,.22,.028+(j%3)*.028,
      j%2?grit:rust,silver,yaw+j*.82);
    if(major.has(road.class)){
      const h=6.21+(i%3)*.37;solid(fixtures,x,z,.23,.111,.111,h,frame,frame,yaw);
      solid(fixtures,x-seg.uz*side*.64,z+seg.ux*side*.64,h,1.44,.13,.11,frame,silver,yaw);
      solid(neon,x-seg.uz*side*1.26,z+seg.ux*side*1.26,h-.12,.27,.30,.115,fadedAmber,fadedAmber,yaw);
      const tx=x+seg.ux*2.6,tz=z+seg.uz*2.6;
      // Keep the mapped exit and its guidance readable. This affects only
      // procedural roadside trees, never the documented park geometry.
      const blocksExit=hwajeong&&secondary&&Math.hypot(tx-secondary[0],tz-secondary[1])<29;
      if(trees<19&&i%3!==0&&!blocksExit){planted(fixtures,tx,tz,i,treeLeaves);trees++;}
    }else if(i%7===3)solid(fixtures,x,z,.22,.095,.095,.69,frame,rust,yaw);
    const clearOfCamera=Math.hypot(px-anchor[0],pz-anchor[1])>24&&
      (!secondary||Math.hypot(px-secondary[0],pz-secondary[1])>31);
    if(clearOfCamera&&cars<15&&road.width>6.1&&seg.length>19&&i%4!==0&&
        !data.crossings.some(e=>Math.hypot(e.p[0]-x,e.p[1]-z)<10)){
      const carShift=side*(road.width*.5-1.34);
      parkedCar(fixtures,px+seg.uz*carShift,pz-seg.ux*carShift,yaw+(i%8?0:.29),i);
      cars++;
    }
    details++;
  }
  Object.assign(stats,{proceduralClusters:details,proposedCars:cars,streetTrees:trees});
  const base={side:T.DoubleSide,vertexColors:true,roughness:.89};
  const a=new T.MeshStandardMaterial({...base,roughness:.77});
  const p=new T.MeshStandardMaterial(base), f=new T.MeshStandardMaterial(base);
  const m=new T.MeshLambertMaterial({side:T.DoubleSide,vertexColors:true});
  const n=new T.MeshBasicMaterial({side:T.DoubleSide,vertexColors:true});
  surfaces?.apply(a,'asphalt',hwajeong?0xc3c7ca:0xbcbcbc,hwajeong?.18:.28);surfaces?.apply(p,'pavers',0xa4abb0,.16);
  browning(a,hwajeong?'pilot-asphalt-gwangju':'pilot-asphalt');browning(p,'pilot-pavers');streetPaint(m);
  const root=retained(new T.Group(),terrain.mesh(a,'pilot:road',true),paving.mesh(p,'pilot:curb and walk',true),
    fixtures.mesh(f,'pilot:furniture',true),paint.mesh(m,'pilot:road paint'),neon.mesh(n,'pilot:signal heads'));
  // Pavement receives existing dynamic actor shadows, but must not cast a
  // whole flat plane into the shadow map.
  for(const mesh of root.children)if(mesh.name==='pilot:road'||mesh.name==='pilot:curb and walk')mesh.castShadow=false;
  const materials=[a,p,f,m,n],maps=[];
  if(treeLeaves?.triangles){
    const canopy=foliage();materials.push(canopy);maps.push(canopy.map);
    retained(root,treeLeaves.mesh(canopy,'pilot:textured roadside foliage'));
  }
  return {root,materials,maps,metrics:stats};
}
