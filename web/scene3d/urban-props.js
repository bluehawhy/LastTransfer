import * as T from './vendor/three.module.min.js';
import {seedAt,texture} from './shapes.js';

// A shared cutout is instanced over actual road verges. Its baked fine
// branch/leaf contrast is legible even when the crown is only 6 px across.
export function foliage(){
  const map=texture(128,(ctx,n)=>{
    const random=seedAt(7,89,36);
    function blot(x,y,r,color){
      ctx.fillStyle=color;ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);ctx.fill();
    }
    blot(64,64,38,'#233830');
    const leaves=['#364732','#637342','#7c8a48','#b8ad5b','#455c3a','#808849'];
    for(let i=0;i<96;i++){
      const a=random()*6.28,d=49*Math.sqrt(random()),x=64+d*Math.cos(a),z=64+d*Math.sin(a);
      const r=8+random()*7;
      blot(x+3,z+4,r,'#1d3029');
      for(let b=0;b<32;b++){
        const dx=(random()-.5)*r*1.55,dz=(random()-.5)*r*1.55;
        const level=(x+z+dx*4+dz*4<128)?2:0;
        blot(x+dx-2,z+dz-2,random()*3+1,leaves[level+Math.floor(random()*4)]);
      }
    }
  });
  map.wrapS=map.wrapT=T.ClampToEdgeWrapping;
  return new T.MeshBasicMaterial({vertexColors:true,side:T.DoubleSide,map,alphaTest:.38});
}

const c=n=>new T.Color(n);
const bark=c(0x4c473b),dark=c(0x263842),lamp=c(0xefbd7b),iron=c(0x536267);
const foliageTint=[0xe1e5e5,0xbbbcc4,0xe4d2bd,0xdae3dd,0x9ac8bb].map(c);
const body=[0xcdd0c7,0x697680,0x3a4953,0xbdb6a9,0x734542,0x546167].map(c);

export function streetscape(out,info){
  const {x,z,ux,uz,length:n,type,half}=info;
  if(!out.trees||type<1||n<18||out.count>=340)return;
  const random=seedAt(x,z,Math.round(n+17*ux));
  const pt=(t,d,y)=>[x+ux*t+uz*d,y,z+uz*t-ux*d];
  const block=(l,r,a,b,y,tint)=>out.props.quad(pt(l,a,y),pt(r,a,y),pt(r,b,y),pt(l,b,y),tint);
  const crown=(x,z,y,r,color)=>{
    const a=[x-r,y,z-r],b=[x-r,y,z+r],p=[x+r,y,z+r],d=[x+r,y,z-r];
    out.trees.triangle(a,b,p,color,[0,1],[0,0],[1,0]);
    out.trees.triangle(a,p,d,color,[0,1],[1,0],[1,1]);
  };
  const shadow=(x,z,r)=>{
    out.shade.quad([x-r,.192,z-r*.4],[x+r*.3,.192,z+r*.87],
      [x+r*1.66,.192,z+r*.39],[x+r*.4,.192,z-r*.78],dark);
  };
  for(const side of [-1,1]){
    if(type===1&&random()<.48)continue;
    for(let t=7+random()*6;t<n-6&&out.count<340;t+=12+random()*6){
      if(random()<.19)continue;
      const d=side*(half+1.55+random()*1.35),p=pt(t,d,0);
      const radius=2.1+random()*1.53,h=radius*1.35;
      shadow(p[0]+radius*.73,p[2]+radius*.42,radius);
      out.props.quad([p[0]-.18,.08,p[2]],[p[0]+.18,.08,p[2]],
        [p[0]+.18,h,p[2]],[p[0]-.18,h,p[2]],bark);
      crown(p[0],p[2],h,radius,foliageTint[Math.floor(random()*5)]);
      out.count++;
    }
    if(half<3.7||n<26||random()<.29)continue;
    // Stopped vehicles are scenery, not traffic simulation or map features.
    const at=side*(half-1.55);
    for(let k=7+random()*7;k<n-7&&out.count<340;k+=13+random()*15){
      const tint=body[Math.floor(random()*body.length)];
      block(k-2.45,k+2.45,at-1.11,at+1.11,.21,dark);
      block(k-2.25,k+2.25,at-1.01,at+1.01,.91,tint);
      block(k-1.61,k+1.37,at-.89,at+.89,1.14,dark);
      block(k-1.01,k+.77,at-.79,at+.79,1.41,tint);
      for(const d of [-.72,.72])block(k+1.96,k+2.24,at+d-.22,at+d+.22,1.02,lamp);
      out.count++;
    }
  }
}

// All parts share the existing station batches and station hit location.
// A canopy, clerestory, platforms, light panels and utility rooms replace
// the single grey marker up close. No template becomes surveyed geometry.
export function stationConcourse(kit,px,pz,yaw,w,glow,focus){
  const cs=Math.cos(yaw),sn=Math.sin(yaw);
  const box=(color,x,y,z,a,b,d,lit=false)=>kit.shape(lit?'light':'box',color,
    px+w*(cs*x+sn*z),w*y,pz+w*(cs*z-sn*x),w*a,w*b,w*d,yaw);
  const edge=0xb7b7ad,steel=0x59676a,glass=0x2d464e,slab=0x899088,night=0x192f39;
  box(0x2e393b,.04,.008,.045,1.16,.017,.63);
  box(0x646c69,0,.027,0,1.12,.046,.62);
  box(slab,0,.061,0,1.04,.03,.59);
  box(glass,0,.151,0,.905,.16,.43);
  for(const sign of [-1,1]){
    box(edge,sign*.395,.186,0,.149,.23,.42);
    box(steel,sign*.395,.307,0,.136,.019,.405);
    box(night,sign*.399,.179,.214,.1,.151,.022);
    box(0xffd487,sign*.399,.215,.228,.071,.028,.009,true);
    box(0xeac680,0,.082,sign*.279,1.03,.012,.014,true);
    box(steel,0,.228,sign*.177,.84,.038,.16);
    box(edge,0,.252,sign*.176,.87,.022,.16);
    box(glow,0,.224,sign*.26,.83,.02,.011,true);
    for(let i=-3;i<=3;i++){
      box(steel,.096*i,.149,sign*.221,.016,.155,.019);
      if(sign===1&&i%2)box(0xffd28d,.096*i+.043,.166,.22,.063,.065,.012,true);
    }
    box(0x617477,sign*.39,.328,0,.097,.019,.14);
  }
  box(0x44545b,0,.249,0,.69,.069,.202);
  box(0x91b2bb,0,.288,0,.687,.015,.131,true);
  for(let j=-4;j<=4;j++)box(steel,j*.074,.305,0,.015,.02,.185);
  box(steel,0,.14,.248,.21,.128,.059);
  box(night,0,.137,.282,.164,.113,.012);
  box(glow,0,.202,.281,.19,.033,.015,true);
  if(w<40)return;
  for(let j=0;j<4;j++)box(j%2?edge:slab,0,.069-j*.015,.303+j*.027,.229,.022,.029);
  for(const sign of [-1,1]){
    for(let j=-3;j<=3;j++)box(steel,j*.09,.267,sign*.176,.008,.007,.147);
    for(let j=0;j<3;j++)box(night,sign*.39,.34,.042*(j-1),.068,.009,.012);
  }
  if(focus){
    box(steel,-.42,.435,-.137,.014,.268,.014);
    box(0xff865f,-.42,.574,-.137,.025,.025,.025,true);
  }
}
