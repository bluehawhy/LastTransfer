import * as T from './vendor/three.module.min.js';
const c=n=>new T.Color(n);
const plaster=c(0x9da19a),ledge=c(0x777f78),recess=c(0x373d3e),alu=c(0x8a918d);
const glass=[0x3c5056,0x455b60,0x556970,0x55625d,0x66635a,0x353f45,0x597075].map(c);
const skyGlass=c(0x647884);

// Bounded visual extrusions along actual OSM footprint edges.
export function facadeTrim(out,a,b,h,orientation,seed,type){
  const w=a.distanceTo(b);
  if(w<3.05||h<2.65)return;
  const ux=(b.x-a.x)/w,uz=(b.y-a.y)/w, nx=orientation*uz,nz=-orientation*ux;
  const p=(x,y,d)=>[a.x+ux*x+nx*d,y,a.y+uz*x+nz*d];
  const face=(l,r,b,t,d,mat)=>out.quad(p(l,b,d),p(r,b,d),p(r,t,d),p(l,t,d),mat);
  const end=(u,b,t,d,mat)=>out.quad(p(u,b,0),p(u,b,d),p(u,t,d),p(u,t,0),mat);
  const cap=(l,r,y,d,mat)=>out.quad(p(l,y,0),p(r,y,0),p(r,y,d),p(l,y,d),mat);
  const solid=(l,r,b,t,d,mat)=>{
    face(l,r,b,t,d,mat);cap(l,r,t,d,plaster);cap(l,r,b,d,recess);end(l,b,t,d,mat);end(r,b,t,d,mat);
  };
  solid(0,w,0,.43,.096,ledge);
  solid(0,w,h-.28,h+.11,.141,plaster);
  const floorCount=Math.max(1,Math.round(h/3.05)),storey=h/floorCount;
  const columns=Math.min(18,Math.max(1,Math.round(w/(type===1?3.63:3.06)))),step=w/columns;
  for(let y=0;y<Math.min(12,floorCount);y++){
    const Y=y*storey;
    if(y)solid(.065,w-.065,Y-.036,Y+.074,.091,ledge);
    for(let j=0;j<columns;j++){
      const x=(j+.5)*step,d=Math.min(type===1?1.32:1.08,.416*step);
      const l=x-d,r=x+d,b=Y+(y?.76:.91),t=Math.min(h-.31,b+(type===1?1.5:1.28));
      const tag=(seed+13*j+17*y)%31;
      if(t-b<.49)continue;
      face(l-.041,r+.041,b-.025,t+.044,.017,recess);
      face(l,r,b,t,.025,glass[tag%glass.length]);
      face(l+.041,r-.041,b+(t-b)*.61,t-.041,.028,skyGlass);
      face(l,r,b+(t-b)*.61,b+(t-b)*.61+.035,.037,alu);
      for(const u of [l,x,r])face(u-.018,u+.018,b,t,.043,alu);
      solid(l-.066,r+.066,b-.082,b-.038,.163,plaster);
      solid(l-.047,r+.047,t-.013,t+.034,.098,ledge);
      if(type===1&&y>0&&tag%3===0){
        solid(l-.08,r+.08,b-.382,b-.241,.61,ledge);
        for(const k of [b-.044,b+.512])face(l-.06,r+.06,k,k+.033,.602,alu);
        for(let m=0;m<7;m++){
          const u=l+(r-l)*m/6;
          face(u-.014,u+.014,b-.22,b+.52,.605,alu);
        }
      }else if(type!==2&&y>0&&tag%4===1){
        const u=x+d*.31;
        solid(u-.26,u+.26,b-.35,b-.045,.267,plaster);
        for(let k=0;k<5;k++)face(u-.21,u+.205,b-.295+k*.044,b-.282+k*.044,.271,recess);
      }
    }
  }
  solid(w-.232,w-.142,.39,h-.36,.124,alu);
  for(let t=1;t<h-1;t+=2.7)face(w-.241,w-.135,t,t+.048,.148,ledge);
}
export function facadeSurface(material,surfaces){
  if(!surfaces)return;
  const maps={};
  for(const [group,prefix] of [['concrete','stone'],['tile','tile']])
    for(const [kind,suffix] of [['color',''],['normal','N'],['roughness','R']]){
      const u=maps[prefix+suffix]={value:null};
      surfaces.fetch('facade-'+group+'-'+kind,map=>{u.value=map;material.needsUpdate=true;});
    }
  const ready=()=>Object.values(maps).every(v=>v.value);
  material.customProgramCacheKey=()=>ready()?'facade-cc0':'facade-flat';
  material.onBeforeCompile=shader=>{
    if(!ready())return;
    Object.assign(shader.uniforms,maps);
    shader.vertexShader='varying vec2 wall;\n'+shader.vertexShader.replace('#include <uv_vertex>',
      '#include <uv_vertex>\nwall=uv;');
    shader.fragmentShader='uniform sampler2D stone,tile,stoneN,tileN,stoneR,tileR; varying vec2 wall;\n'+
      shader.fragmentShader.replace('#include <color_fragment>',`#include <color_fragment>
        vec2 p=vec2(wall.x,mod(-wall.y,1024.));
        float brick=step(1024.,-wall.y);
        if(wall.y<-.002){
          float v=mix(texture2D(stone,p/3.1).r,texture2D(tile,p/1.8).r,brick);
          float wet=.1*sin(p.x*4.+sin(p.x*.77))*sin(p.y*.45+p.x*.064);
          diffuseColor.rgb*=.78+clamp(v*1.23,.06,.63)+wet-(1.-smoothstep(.2,2.3,p.y))*.09;
        }`).replace('#include <roughnessmap_fragment>',`#include <roughnessmap_fragment>
        if(wall.y<-.002)roughnessFactor *= .79+.21*mix(texture2D(stoneR,p/3.1).r,texture2D(tileR,p/1.8).r,brick);`)
       .replace('#include <normal_fragment_maps>',`#include <normal_fragment_maps>
        vec3 a=cross(dFdy(-vViewPosition),normal), b=cross(normal,dFdx(-vViewPosition));
        vec2 dx=dFdx(wall),dy=dFdy(wall);
        vec3 T0=a*dx.x+b*dy.x,B0=a*dx.y+b*dy.y;
        float span=max(dot(T0,T0),dot(B0,B0));
        if(wall.y<-.002&&span>.000001){
          vec2 n=2.*mix(texture2D(stoneN,p/3.1).xy,texture2D(tileN,p/1.8).xy,brick)-1.;
          normal=normalize(normal+.33*inversesqrt(span)*(n.x*T0-n.y*B0));
        }`);
  };
}
