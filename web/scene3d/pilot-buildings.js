import * as T from './vendor/three.module.min.js';
import {Batch,color,colors,retained,solid} from './pilot-mesh.js';

const hues={
  housing:colors([0xc0b7a6,0xa5aca9,0x9e9b94,0xb9a697,0x8a938b]),
  retail:colors([0x8e918a,0xa2a4a1,0x878781,0xa69a86,0x8c989e]),
  industrial:colors([0x727d7a,0x7b8178,0x878f8b,0x8c948b,0x898379]),
  civic:colors([0xa4adac,0xb6ae9d,0x919d9e,0xaca197,0x9c9c91]),
  mixed:colors([0x998d85,0xaeb0a5,0x8e969c,0xa99e8e,0x9d9f90]),
  mall:colors([0xa8aaa4,0x9b9f9c,0xaba59b,0xaeab9a,0x939995]),
  market:colors([0x9d978c,0xa49883,0x848b83,0xb0a390,0x9a8c7c]),
};
const brick=colors([0x90736a,0xa08374,0x806c60,0xa09588,0x8c7470]);
const roof=colors([0x777a75,0x555d62,0x756f64,0x686b64,0x8c8271]);
const parapet=color(0xa3a69a), dark=color(0x464e4f), warm=color(0x746754);
const lintel=color(0x797d71), shutter=color(0x616967), sign=color(0x303c3b);
const storePane=color(0x344854), blind=color(0x79716a), recess=color(0x242e2e);
const fadedLit=color(0xa5764c), shutterRibs=color(0x777369);

export function buildingStyle(b,region){
  const use=b.use??'';
  if(b.publicFloors&&b.landmark==='더현대 대구')return 'mall';
  if(b.name?.includes('화정동서부시장'))return 'market';
  if(region==='gwangju'&&/학교|체육관/.test(b.name??''))return 'civic';
  if(/warehouse|industrial|shed|garage|manufactur/.test(use))return 'industrial';
  if(/apartment|dormitory|residential|house|terrace/.test(use))return 'housing';
  if(/retail|commercial|office|shop|mall|hotel|department/.test(use))return 'retail';
  if(/school|station|public|hospital|church|cathedral|civic|university/.test(use))return 'civic';
  return 'mixed';
}

export function insideRing(p,ring){
  const [x,z]=p;
  let crossed=false;
  for(let i=0,j=ring.length-1;i<ring.length;j=i++){
    const [u,v]=ring[j],[a,b]=ring[i];
    if((v>z)!==(b>z) && x<(a-u)*(z-v)/(b-v)+u)crossed=!crossed;
  }
  return crossed;
}

function bounds(ring){return ring.reduce((b,[x,z])=>[Math.min(b[0],x),Math.min(b[1],z),
  Math.max(b[2],x),Math.max(b[3],z)],[Infinity,Infinity,-Infinity,-Infinity]);}
function sourceKey(b){
  let h=0;for(const c of b.id)h=(31*h+c.charCodeAt(0))|0;
  return h>>>0;
}
export function buildingIndex(buildings,cell=34) {
  const index=new Map();
  for(const item of buildings){
    const b=bounds(item.rings[0]);
    for(let i=Math.floor(b[0]/cell);i<=Math.floor(b[2]/cell);i++)
      for(let j=Math.floor(b[1]/cell);j<=Math.floor(b[3]/cell);j++){
        const key=i+','+j,bucket=index.get(key)??[];
        bucket.push(item);index.set(key,bucket);
      }
  }
  return {owns(x,z){
    const p=[x,z],c=index.get(Math.floor(x/cell)+','+Math.floor(z/cell))??[];
    return c.some(b=>insideRing(p,b.rings[0])&&!b.rings.slice(1).some(r=>insideRing(p,r)));
  }};
}

function useMaterial(type){
  const mat=new T.MeshStandardMaterial({side:T.DoubleSide,vertexColors:true,
    roughness:type==='retail'?.68:.88,metalness:type==='industrial'?.05:.025});
  const n=Object.keys(hues).indexOf(type);
  mat.customProgramCacheKey=()=>`pilot-facade-${type}`;
  mat.onBeforeCompile=shader=>{
    shader.vertexShader='varying vec2 vWall; varying vec3 vBuilding;\n'+shader.vertexShader
      .replace('#include <uv_vertex>','#include <uv_vertex>\nvWall=uv;vBuilding=position;');
    shader.fragmentShader='varying vec2 vWall; varying vec3 vBuilding;\n'+
      shader.fragmentShader.replace('#include <color_fragment>',`#include <color_fragment>
        float isWall=step(vWall.y,-.0002);
        float kind=${n}.0;
        float fl=kind==5.?4.20:kind==6.?3.26:mix(3.01,3.63,step(.5,kind));
        float wide=kind==5.?4.90:kind==1.?3.20:kind==2.?4.92:kind==3.?3.54:2.67;
        vec2 p=vec2(vWall.x,-vWall.y);
        vec2 uv=vec2(p.x/wide,p.y/fl), cell=fract(uv), index=floor(uv);
        vec2 deriv=fwidth(uv);
        float lod=1.-smoothstep(.18,.63,max(deriv.x,deriv.y));
        float rand=fract(sin(dot(index+floor(vBuilding.xz*.029),vec2(16.91,41.34)))*7817.17);
        vec3 gray=vec3(.042,.065,.078);
        vec3 blue=vec3(.103,.17,.192);
        vec3 glass=mix(gray,blue,.18+rand*.66);
        float glassFlag=(kind==1.||kind==5.)?1.:.0;
        vec3 grime=vec3(.72,.77,.67);
        float streak=pow(max(0.,.5+.5*sin(p.x*4.29+sin(p.x*.13))),8.);
        float plinth=(1.-smoothstep(.10,2.3,p.y))*.33;
        float dust=.92+.084*sin(vBuilding.z*2.96-vBuilding.x*2.1+p.y*.5);
        float damage=streak*(1.-smoothstep(.9,17.,p.y));
        vec2 size=kind==1.?vec2(.91,.83):kind==2.?vec2(.62,.30):kind==3.?vec2(.62,.56):vec2(.72,.60);
        vec2 pane=abs(cell-vec2(.49,.49));
        vec2 d=size*.5-pane;
        float mask=smoothstep(-.006,.034,d.x)*smoothstep(-.005,.026,d.y);
        if(kind==5.)mask *= p.y<7.8?.93:(step(.54,rand)*.61);
        if(kind==4.)mask *= .74+.18*rand;
        if(kind==6.)mask *= p.y>3.36?.28:.46;
        float recess=(1.-smoothstep(.0,.025,min(d.x,d.y)));
        float crossbar=1.-smoothstep(.009,.04,abs(cell.x-.49));
        float transom=1.-smoothstep(.008,.028,abs(cell.y-.63));
        float ledge=(1.-smoothstep(.015,.065,cell.y));
        float interior=step(.94,rand)*step(.34,cell.y)*.56;
        glass=mix(glass,vec3(.39,.235,.09),interior);
        glass*=.64+.33*cell.y-.52*crossbar-.20*transom;
        float skyGlow=.028*max(0.,sin(11.*cell.y-5.2*cell.x+7.*rand));
        glass+=vec3(.74,.83,.90)*skyGlow;
        float roofWear=(.73+.135*sin(vBuilding.x*.9)*sin(vBuilding.z*1.8)+dust*.13);
        vec3 base=diffuseColor.rgb*mix(roofWear,dust*(1.-.28*damage-plinth-.18*ledge*lod),isWall);
        base=mix(base,vec3(.046,.058,.053),min(.18,damage*.34)*isWall);
        base*=mix(1.,1.-.23*recess*mask,lod*isWall);
        diffuseColor.rgb=mix(base,glass,mask*lod*isWall*(.86+.14*glassFlag));`);
  };
  return mat;
}

function facade(batch,b,detail,style){
  const rings=b.rings.map(r=>r.map(p=>new T.Vector2(...p)));
  const [exterior,...holes]=rings;
  const tris=T.ShapeUtils.triangulateShape(exterior,holes);
  if(!tris.length)return;
  const vertices=rings.flat();
  const key=sourceKey(b);
  const tint=/brick/.test(b.material)?brick[key%brick.length]:hues[style][key%5];
  const upper=roof[key%roof.length];
  const v=(o,y)=>[o.x,y,o.y];
  for(const [a,c,d] of tris)batch.tri(v(vertices[d],b.h),v(vertices[c],b.h),v(vertices[a],b.h),upper,
    [[.01,.01],[.95,.01],[.01,.95]]);
  for(const [j,ring] of rings.entries()){
    const out=(T.ShapeUtils.isClockWise(ring)?-1:1)*(j?-1:1);
    for(let i=0;i<ring.length;i++){
      const a=ring[i],c=ring[(i+1)%ring.length],w=a.distanceTo(c);
      if(w<.12)continue;
      const uv=[[0,-.001],[w,-.001],[w,-(b.h-b.start)],[0,-(b.h-b.start)]];
      batch.quad(v(a,b.start),v(c,b.start),v(c,b.h),v(a,b.h),tint,uv);
      if(!detail||j!==0||w<2.4)continue;
      const ux=(c.x-a.x)/w,uz=(c.y-a.y)/w,nx=out*uz,nz=-out*ux;
      const at=(along,y,deep)=>[a.x+along*ux+deep*nx,y,a.y+along*uz+deep*nz];
      const face=(l,r,floor,high,depth,col)=>detail.quad(at(l,floor,depth),at(r,floor,depth),
        at(r,high,depth),at(l,high,depth),col);
      const ledge=(l,r,y,d,col)=>detail.quad(at(l,y,.012),at(l,y,d),at(r,y,d),at(r,y,.012),col);
      const separ = b.h>15?6.6:3.8;
      face(0,w,b.start,b.start+.53,.018,dark);
      face(0,w,b.h-.22,b.h+.16,.09,parapet);ledge(0,w,b.h+.16,.09,parapet);
      if(b.h<4.2||b.start>.9)continue;
      if(style==='retail'||style==='mall'||style==='market'||style==='mixed'&&(key+i)%3===0){
        // Generic use-dependent shopfront modules, never a claimed facade survey.
        const columns=Math.min(13,Math.max(1,Math.round(w/3.6)));
        const bay=w/columns;
        face(.06,w-.07,.51,3.31,.035,recess);
        const tall=b.h>14?3.73:2.99;
        for(let m=0;m<columns;m++){
          const l=m*bay,r=l+bay;
          face(l+.03,l+.22,.06,tall,.14,lintel);
          const closed=style==='market'?(m+key+i)%3!==1:(m+key+i)%5===0;
          face(l+.28,r-.20,.33,2.65,.053,closed?shutter:storePane);
          if(closed){
            for(let y=.4;y<2.59;y+=.177)
              face(l+.28,r-.20,y,y+.026,.062,shutterRibs);
          }else if((m+key+i)%9===2){
            face(l+.30,r-.23,2.48,2.60,.08,fadedLit);
            face(l+.38,l+.51,.58,.91,.065,fadedLit);
          }
          face(l+.26,r-.21,2.64,2.68,.15,lintel);
          face((l+r)/2-.02,(l+r)/2+.02,.45,2.64,.14,lintel);
          face(l+.29,r-.21,2.78,tall-.13,.13,(m+key)%7===2?warm:sign);
          if((i+key+m)%6===0) {
            ledge(l+.16,r-.09,2.89,.76,blind);
            face(l+.16,r-.09,2.76,2.89,.76,shutter);
          }
        }
        if(b.h>6.3)ledge(0,w,4.04,.31,lintel);
        if(style==='mall'){
          for(const y of [5.6,8.4,12.6])if(y<b.h-.45){
            ledge(0,w,y,.56,parapet);face(0,w,y-.13,y+.21,.53,parapet);
          }
        }
      }else{
        face(.04,w-.04,2.85,3.02,.08,lintel);
        for(let y=separ;y<b.h-1;y+=separ)ledge(.05,w-.05,y,.14,parapet);
      }
    }
  }
  if(detail&&b.h>13&&b.start<.05){
    const [l,t,r,d]=bounds(b.rings[0]),x=(l+r)/2,z=(t+d)/2;
    const w=Math.min(3.4,(r-l)*.38),length=Math.min(6.2,(d-t)*.36);
    const fits=w>1.3&&length>1.4&&[-1,0,1].every(i=>[-1,0,1].every(j=>{
      const q=[x+w*.61*i,z+length*.61*j];
      return insideRing(q,b.rings[0])&&!b.rings.slice(1).some(r=>insideRing(q,r));
    }));
    if(fits)solid(detail,x,z,b.h,w,length,.93,lintel,dark);
  }
}

export function measuredBuildings(data,observed) {
  const root=new T.Group(),types=Object.keys(hues);
  const materials=Object.fromEntries(types.map(type=>[type,useMaterial(type)]));
  const fittings=new T.MeshStandardMaterial({side:T.DoubleSide,vertexColors:true,roughness:.8});
  const cells=new Map(), anchor=[data.anchor[0]-data.x,data.anchor[1]-data.z];
  function cell(key){let c=cells.get(key);if(!c){c={types:{},detail:new Batch(),close:0};cells.set(key,c);}return c;}
  const secondary=observed?.p;
  const list=data.buildings.map(b=>{
    const [l,t,r,d]=bounds(b.rings[0]);
    const distance=([ax,az])=>Math.hypot(Math.max(l-ax,ax-r,0),Math.max(t-az,az-d,0));
    return {b,key:Math.floor(((l+r)*.5+data.x)/640)+','+Math.floor(((t+d)*.5+data.z)/640),
      distance:Math.min(distance(anchor),secondary?distance(secondary)*1.12:Infinity)};
  }).sort((a,b)=>a.distance-b.distance);
  for(const [i,{b,key,distance}] of list.entries()){
    const style=buildingStyle(b,data.profile?.region),c=cell(key), batch=c.types[style]??=new Batch();
    const detailed=i<54&&distance<165;
    if(detailed)c.close++;
    facade(batch,b,detailed?c.detail:null,style);
  }
  const details=[],metrics={buildings:data.buildings.length,close:0,triangles:0};
  for(const [key,c] of cells){
    const group=new T.Group();group.name='pilot:640m:'+key;
    for(const [style,batch] of Object.entries(c.types)){
      retained(group,batch.mesh(materials[style],'pilot:buildings:'+style,true));
      metrics.triangles+=batch.triangles;
    }
    const trim=c.detail.mesh(fittings,'pilot:facade-fittings',true);
    if(trim){group.add(trim);details.push(trim);}
    metrics.close+=c.close;metrics.triangles+=c.detail.triangles;
    root.add(group);
  }
  return {root,materials:[...Object.values(materials),fittings],details,metrics};
}
