import * as T from './vendor/three.module.min.js';

const c=n=>new T.Color(n),stone=[0x767873,0x8c8d84,0xa4a298,0xb2ab9c].map(c);
const asphalt=[0x4b5154,0x454c50,0x41484c,0x42494b].map(c);
const white=c(0xcdd0c3), yellow=c(0xc3a35d), rim=c(0x8b938b), drain=c(0x373f42);
const iron=c(0x5a5d56),bright=c(0xb8bbb0),dark=c(0x535958);

// Measurements live in the common projected metre grid. Source widths are
// encoded at half-metre precision; no extra graph nodes or roads are added.
export function streetSection(row,overview=false){
  const [type,width,x,z,u,v]=row;
  if(overview&&type<2||!Number.isInteger(type)||type<0||type>3)return null;
  const length=Math.hypot(u-x,v-z);
  if(length<.89||!Number.isFinite(length)||!Number.isFinite(width))return null;
  const ux=(u-x)/length,uz=(v-z)/length;
  return {type,half:Math.max(1,width*.25),x,z,ux,uz,length};
}
export function streetMeshes(out,row,overview=false,close=false){
  const a=streetSection(row,overview);
  if(!a)return;
  const {x,z,ux,uz,length:n,type,half}=a;
  const y=.082+type*.015,walk=type===3?1.32:type===2?.94:type===1?.51:.26;
  const at=(t,w,h)=>[x+ux*t+uz*w,h,z+uz*t-ux*w];
  const band=(faces,l,r,start,end,height,tint)=>{
    if(end<=start)return;
    faces.quad(at(start,l,height),at(end,l,height),at(end,r,height),at(start,r,height),tint);
  };
  // Shoulders overlap slightly as in the old atlas, but stay BELOW every
  // asphalt section at a crossing. Raised curb lips stop before endpoints.
  band(out.walk,-half-walk,half+walk,-.34,n+.34,.041+type*.005,stone[type]);
  band(out.asphalt,-half,half,-.47,n+.47,y,asphalt[type]);
  if(overview)return;
  if(type>=2&&n>=6){
    const start=Math.min(n*.22,2),end=Math.max(start,n-Math.min(n*.21,2));
    // Markings are plausible, not a surveyed count of lanes. Strong paint
    // never crosses a segment endpoint or creates a pedestrian crossing.
    for(let m=start;m<end-.7;m+=10.2){
      const f=Math.min(end,m+3.85);
      band(out.paint,-.058,.058,m,f,y+.013,type===2?yellow:white);
    }
    if(half>=3.7){
      for(const d of [-1,1]){
        const offset=d*(half-.30);
        band(out.paint,offset-.061,offset+.061,start,end,y+.014,white);
      }
    }
  }
  if(close&&n>=7){
    const start=Math.min(3.3,n*.28),end=n-start;
    for(const d of [-1,1]){
      const inner=half+.052,outer=half+Math.min(.24,walk*.66);
      const low=Math.min(inner*d,outer*d),high=Math.max(inner*d,outer*d);
      band(out.walk,low,high,start,end,y+.085,rim);
      out.walk.quad(at(start,inner*d,y-.015),at(end,inner*d,y-.015),
        at(end,inner*d,y+.085),at(start,inner*d,y+.085),stone[Math.max(0,type-1)]);
      // Expansion joints and water inlets are subordinate close details.
      for(let j=start+4.9;j<end-.7;j+=13){
        const side=d*(half-.305);
        band(out.paint,side-.127,side+.127,j,j+.39,y+.009,drain);
        for(let i=0;i<5;i++)band(out.paint,side-.105,side+.105,j+.03+i*.068,j+.047+i*.068,y+.011,iron);
      }
    }
  }
}

// Stable atlas UV tile and restrained wear. The imagery only supplies
// albedo/normal/roughness; actual positions come from the road vectors.
export function streetPaint(material){
  material.onBeforeCompile=shader=>{
    shader.vertexShader='varying vec2 pMark;\n'+shader.vertexShader.replace(
      '#include <begin_vertex>','#include <begin_vertex>\npMark=position.xz;');
    shader.fragmentShader='varying vec2 pMark;\n'+shader.fragmentShader.replace(
      '#include <color_fragment>',`#include <color_fragment>
       vec2 xy=pMark*22.0;
       float crumb=fract(sin(dot(floor(xy),vec2(33.2,11.87)))*1847.13);
       float nearFade=1.-smoothstep(.67,5.6,length(fwidth(xy)));
       float worn=.5+.5*sin(.87*pMark.x)*sin(2.1*pMark.y+pMark.x);
       diffuseColor.rgb*=.83+.16*worn-nearFade*(.22*step(.81,crumb));`);
  };
}

/** A rectangle must lie inside a possibly concave OSM footprint. */
export function roofFits(ring,x,z,wx,wz){
  function inside(u,v){
    let flag=false;
    for(let i=0,j=ring.length-1;i<ring.length;j=i++){
      const a=ring[j],b=ring[i];
      if((a.y>v)!==(b.y>v)&&u<(b.x-a.x)*(v-a.y)/(b.y-a.y)+a.x)flag=!flag;
    }
    return flag;
  }
  for(const i of [-1,0,1])for(const j of [-1,0,1])
    if(!inside(x+i*wx,z+j*wz))return false;
  // Corner tests alone miss a thin cutout that crosses an interior edge.
  for(let i=0,j=ring.length-1;i<ring.length;j=i++){
    const a=ring[j],b=ring[i];
    let low=0,high=1;
    for(const [p1,p2,lo,hi] of [[a.x,b.x,x-wx,x+wx],[a.y,b.y,z-wz,z+wz]]){
      const d=p2-p1;
      if(!d){if(p1<lo||p1>hi){low=1;high=0;break;}continue;}
      const A=(lo-p1)/d,B=(hi-p1)/d;
      low=Math.max(low,Math.min(A,B));high=Math.min(high,Math.max(A,B));
      if(high<low)break;
    }
    if(high>=low)return false;
  }
  return true;
}

export function apartmentRoof(out,ring,h,slot){
  if(h<7.8||ring.length<3)return;
  let l=Infinity,r=-Infinity,t=Infinity,b=-Infinity;
  for(const {x,y} of ring){l=Math.min(l,x);r=Math.max(r,x);t=Math.min(t,y);b=Math.max(b,y);}
  if(r-l<7||b-t<7)return;
  const box=(x,z,w,d,base,height,wall,roof)=>{
    const X=x+w,Z=z+d,L=x-w,M=z-d,y=base+height;
    out.quad([L,y,M],[L,y,Z],[X,y,Z],[X,y,M],roof);
    out.quad([L,base,M],[X,base,M],[X,y,M],[L,y,M],wall);
    out.quad([L,base,Z],[L,y,Z],[X,y,Z],[X,base,Z],wall);
    out.quad([L,base,M],[L,y,M],[L,y,Z],[L,base,Z],wall);
    out.quad([X,base,Z],[X,y,Z],[X,y,M],[X,base,M],wall);
  };
  const fx=(l+r)*.5,fz=(b+t)*.5, atx=r-l>=b-t;
  const w=atx?2.17:1.48,d=atx?1.42:2.24;
  for(const a of [0,-1,1]){
    const X=fx+a*(atx?(r-l)*.245:0),Z=fz+a*(atx?0:(b-t)*.253);
    const W=a===0?w:w*.57,D=a===0?d:d*.57;
    if(!roofFits(ring,X,Z,W+.2,D+.2))continue;
    const elevation=slot&&a===0?1.63:a===0?1.18:.54;
    box(X,Z,W,D,h,elevation,dark,iron);
    box(X,Z,W+.10,D+.09,h+elevation,.115,rim,bright);
    if(a!==0||!slot)continue;
    const zVent=Z-D*.32;
    for(let i=0;i<4;i++){
      box(X,zVent+i*.14,W*.62,.030,h+elevation+.116,.055,iron,rim);
    }
  }
}
