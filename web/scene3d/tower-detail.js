import * as T from './vendor/three.module.min.js';
import {towerArt} from './checkpoint-tower.js';
import {sculptTower} from './tower-detail-models.js';

// Pixel coordinates on the original transparent Dart assets. Only individual
// faces are unwrapped: none of these meshes, including the rear, faces the eye.
const sizes={
  guard_outpost:[444,444],shotgun_turret:[443,444],em_disruptor:[443,444],
  signal_watchtower:[444,444],track_barricade:[444,443],
  piercing_cannon:[443,443],flare_launcher:[443,443],
};
const templates=new Map();
function template(id,build){
  if(!templates.has(id))templates.set(id,build());
  return templates.get(id);
}

// 26 faces. The corners are cut in world units, not stretched by the aspect
// ratio of a long panel. Each facet has its own normal and worn paint value.
function chamfer(){
  const vertices=[],ord=[],normal=[],cuts=[];
  const face=(a,b,c,d)=>{
    const ring=d?[a,b,c,d]:[a,b,c];
    const p=([x,y,z])=>new T.Vector3(x*.5,y*.5,z*.5);
    const v=ring.map(x=>p(x.slice(0,3)).addScaledVector(p(x.slice(3)),-.15));
    const n=new T.Triangle(v[0],v[1],v[2]).getNormal(new T.Vector3());
    const flip=n.dot(v[0])<0;if(flip)n.negate();
    const i=vertices.length/3;
    for(const pt of ring){vertices.push(...pt.slice(0,3).map(s=>s*.5));cuts.push(...pt.slice(3));normal.push(n.x,n.y,n.z);}
    ord.push(i,i+(flip?2:1),i+(flip?1:2));
    if(d)ord.push(i,i+(flip?3:2),i+(flip?2:3));
  };
  const pt=(a,b,c,k)=>[a,b,c,k===0?0:a,k===1?0:b,k===2?0:c];
  for(const x of [-1,1])for(const y of [-1,1])for(const z of [-1,1]){
    const a=k=>pt(x,y,z,k);
    face(a(0),a(1),a(2));
    if(x<0)face(a(1),a(2),pt(1,y,z,2),pt(1,y,z,1));
    if(y<0)face(a(0),a(2),pt(x,1,z,2),pt(x,1,z,0));
    if(z<0)face(a(0),a(1),pt(x,y,1,1),pt(x,y,1,0));
  }
  for(const s of [-1,1]){
    face(pt(s,-1,-1,0),pt(s,1,-1,0),pt(s,1,1,0),pt(s,-1,1,0));
    face(pt(-1,s,-1,1),pt(1,s,-1,1),pt(1,s,1,1),pt(-1,s,1,1));
    face(pt(-1,-1,s,2),pt(1,-1,s,2),pt(1,1,s,2),pt(-1,1,s,2));
  }
  const g=new T.BufferGeometry();
  for(const [name,a] of [['position',vertices],['normal',normal],['cut',cuts]])
    g.setAttribute(name,new T.Float32BufferAttribute(a,3));
  g.setIndex(ord);return g;
}

function cloth(){
  const g=new T.SphereGeometry(.5,14,9),p=g.attributes.position;
  const bend=x=>Math.sign(x)*Math.pow(Math.abs(x*2),.58)*.5;
  for(let i=0;i<p.count;i++){
    const x=bend(p.getX(i)),y=bend(p.getY(i)),z=bend(p.getZ(i));
    // Filled sack: pinched ends, compressed underside, sag, tied corners.
    const fold=1+.05*Math.sin(37*z+4*x)-.10*Math.cos(23*z-7*y)*x*x;
    p.setXYZ(i,x*fold,y*(1-1.92*z*z)*fold+.15*z*z+.032*Math.sin(z*21+x*4),z);
  }
  g.computeVertexNormals();
  // The duplicated UV poles at the seam have no indexed neighbours.
  const n=g.attributes.normal;
  for(let i=0;i<n.count;i++)if(n.getX(i)===0&&n.getY(i)===0&&n.getZ(i)===0)
    n.setXYZ(i,0,Math.sign(p.getY(i)),0);
  return g;
}

class Parts {
  constructor(size){
    this.size=size;this.p=[];this.n=[];this.uv=[];this.finish=[];this.c=[];this.idx=[];
    this.v=new T.Vector3();this.t=new T.Vector3();this.q=new T.Quaternion();
    this.rgb=new T.Color();this.rot=new T.Euler();
  }
  // Face patches use tl, tr, br, bl pairs from one specific sprite.
  add(g,color,x,y,z,w,h,d,o={}){
    const {pitch=0,yaw=0,roll=0,r=.71,cut=0,glow=0}=o;
    const {position:P,normal:N,cut:K,uv:U}=g.attributes;
    const base=this.p.length/3,Tint=this.rgb.setHex(color);
    const {v,t,q}=this;q.setFromEuler(this.rot.set(pitch,yaw,roll,'YXZ'));
    for(let i=0;i<P.count;i++){
      v.fromBufferAttribute(P,i);
      t.fromBufferAttribute(N,i);
      const X=Math.abs(t.x),Y=Math.abs(t.y),Z=Math.abs(t.z);
      const facet=K&&Math.max(X,Y,Z)<.99;
      let u,vv,patch;
      if(K||!U||o.planar){
        if(Y>.9){patch=o.top;u=.5+v.x;vv=.5+v.z;}
        else if(X>.9){patch=o.side;u=.5-v.z*Math.sign(t.x);vv=.5-v.y;}
        else {patch=o.front;u=.5+v.x*Math.sign(t.z);vv=.5-v.y;}
      }else {patch=o.wrap;u=U.getX(i);vv=1-U.getY(i);}
      if(patch&&!facet){
        const a=(1-u)*(1-vv),b=u*(1-vv),c=u*vv,e=(1-u)*vv;
        this.uv.push((a*patch[0]+b*patch[2]+c*patch[4]+e*patch[6])/this.size[0],
          1-(a*patch[1]+b*patch[3]+c*patch[5]+e*patch[7])/this.size[1]);
      }else this.uv.push(.5,.5);
      let val=facet?(t.y>-.4?1.45:.75):1;
      val*=.92+.16*v.y+.05*Math.sin(v.z*78+v.x*114+base*.251);
      this.finish.push(patch&&!facet?o.mix??.90:0,r,glow,facet?1:0);
      this.c.push(Tint.r*val,Tint.g*val,Tint.b*val);
      v.set(v.x*w+(o.skew??0)*v.y*h-(K?cut*K.getX(i):0),v.y*h-(K?cut*K.getY(i):0),v.z*d-(K?cut*K.getZ(i):0)).applyQuaternion(q);
      if(!K)t.set(t.x/w,t.y/h-(o.skew??0)*t.x/w,t.z/d).normalize();
      t.applyQuaternion(q);
      this.p.push(x+v.x,y+v.y,z+v.z);this.n.push(t.x,t.y,t.z);
    }
    for(const j of g.index.array)this.idx.push(base+j);
  }
  box(c,x,y,z,w,h,d,o={}){
    const cut=Math.min(o.cut??.013,.26*Math.min(w,h,d));
    const type=cut<.004?'box':'plate';
    this.add(template(type,type==='box'?()=>new T.BoxGeometry():chamfer),c,x,y,z,w,h,d,
      {...o,planar:true,cut});
  }
  drum(c,x,y,z,diam,h,o={}){
    const steps=o.steps??(diam<.05?7:diam<.11?12:20);
    this.add(template('d'+steps,()=>new T.CylinderGeometry(.5,.5,1,steps)),
      c,x,y,z,diam,h,o.depth??diam,o);
  }
  ring(c,x,y,z,diam,tube,o={}){
    const k=Math.round(tube/diam*120);
    this.add(template('r'+k,()=>new T.TorusGeometry(.5,k/120,5,20)),
      c,x,y,z,diam,diam,diam,o);
  }
  bag(c,x,y,z,w,h,d,o){this.add(template('bag',cloth),c,x,y,z,w,h,d,o);}
  link(c,a,b,w,h=w,o={}){
    const [x,y,z]=a,[X,Y,Z]=b,dx=X-x,dy=Y-y,dz=Z-z,len=Math.hypot(dx,dy,dz);
    this.box(c,(x+X)/2,(y+Y)/2,(z+Z)/2,w,h,len,
      {...o,yaw:Math.atan2(dx,dz),pitch:-Math.asin(dy/len)});
  }
  wire(c,w,...points){
    for(let i=1;i<points.length;i++)this.link(c,points[i-1],points[i],w,w,{cut:0});
  }
  finishGeometry(){
    if(!this.idx.length)return null;
    const g=new T.BufferGeometry();
    for(const [tag,field,d] of [['position','p',3],['normal','n',3],['uv','uv',2],['color','c',3],['patina','finish',4]])
      g.setAttribute(tag,new T.Float32BufferAttribute(this[field],d));
    g.setIndex(this.idx);g.computeBoundingSphere();g.computeBoundingBox();return g;
  }
}

// Static footings and moving crowns are separate indexed meshes. They keep
// their own UVs when turning and share the original battle transform/socket.
export function towerGeometry(name){
  const sprite=towerArt[name].sprite;
  const size=sizes[sprite.slice(0,-4)],base=new Parts(size),crown=new Parts(size);
  sculptTower(name,base,crown,towerArt[name].tint);
  return [base.finishGeometry(),crown.finishGeometry()];
}

function surface(){
  const mat=new T.MeshStandardMaterial({vertexColors:true,roughness:.8,metalness:.11});
  mat.onBeforeCompile=s=>{
    const vary='varying vec4 stamp; varying vec3 localPart;\n';
    s.vertexShader=vary+'attribute vec4 patina;\n'+s.vertexShader
      .replace('#include <begin_vertex>','#include <begin_vertex>\nstamp=patina;localPart=position;')
      .replace('#include <color_vertex>',`
        #include <color_vertex>
        #ifdef USE_INSTANCING_COLOR
          vColor.xyz=mix(color,instanceColor,patina.z>0. && instanceColor.b<.1 ? 1. : 0.);
        #endif`);
    s.fragmentShader=vary+s.fragmentShader
      .replace('#include <map_fragment>','')
      .replace('#include <color_fragment>',`
        #include <color_fragment>
        #ifdef USE_MAP
          vec4 texel=texture2D(map,vMapUv);
          diffuseColor.rgb=mix(diffuseColor.rgb,1.14*texel.rgb,stamp.x*smoothstep(.74,.98,texel.a));
        #endif
        vec3 q=localPart;
        float px=length(fwidth(q));
        float cell=fract(sin(dot(floor(q*233.),vec3(3.12,63.11,14.62)))*1921.7);
        float age=sin(q.y*81.+2.*sin(q.z*31.+q.x*44.))*sin(q.z*60.-q.x*63.);
        float drip=sin(q.z*114.+q.x*183.+1.4*sin(q.y*6.))*cos(q.z*31.+q.y*13.);
        float close=1.-smoothstep(.005,.025,px);
        float chip=smoothstep(.48,.95,age*drip+.32*cell)*close;
        vec3 oxide=mix(vec3(.17,.081,.044),vec3(.49,.44,.39),stamp.w);
        diffuseColor.rgb*=1.+close*(.15*age+.09*drip+.28*(cell-.5));
        diffuseColor.rgb=mix(diffuseColor.rgb,oxide,chip*.46*(1.-step(.01,stamp.z)));
      `)
      .replace('#include <roughnessmap_fragment>','#include <roughnessmap_fragment>\nroughnessFactor=stamp.y;')
      .replace('#include <emissivemap_fragment>',`
        #include <emissivemap_fragment>
        totalEmissiveRadiance+=diffuseColor.rgb*(stamp.z+.112);
      `);
  };
  return mat;
}

// One texture request per *built* type, not per station or per frame. On a
// missing/cold PNG the vertex-painted model remains fully playable in 3D.
export function towerBatches(kit,invalidate=()=>{}){
  const loaded=new Map();
  function prepare(name){
    const art=towerArt[name],mat=surface(),keys=[];
    const geometry=towerGeometry(name);
    geometry.forEach((g,i)=>{
      if(!g)return;
      const key='sculpt:'+art.sprite+':'+i;keys.push(key);
      kit.add(key,12,g,mat);
      const b=kit.batches[key];b.castShadow=b.receiveShadow=true;
    });
    loaded.set(name,keys);
    if(typeof document!=='undefined'){
      let live=true;mat.addEventListener('dispose',()=>{live=false;});
      const src=new URL('../assets/assets/towers/'+art.sprite,import.meta.url);
      new T.TextureLoader().load(src.href,map=>{
        if(!live){map.dispose();return;}
        map.colorSpace=T.SRGBColorSpace;map.anisotropy=4;
        mat.map=map;mat.needsUpdate=true;invalidate();
      },undefined,()=>{ /* The painted geometry is the asset fallback. */ });
    }
    return keys;
  }
  return (p,turn,name,light)=>{
    const keys=loaded.get(name)??prepare(name);
    for(let i=0;i<keys.length;i++){
      turn(i===1);p(keys[i],light,0,0,0,1,1,1);
    }
    turn(false);
  };
}
