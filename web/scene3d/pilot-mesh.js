import * as T from './vendor/three.module.min.js';

export const colors = values=>values.map(n=>new T.Color(n));
export const color = n=>new T.Color(n);

export class Batch {
  constructor(tileMetres=5){this.points=[];this.colors=[];this.uvs=[];this.tileMetres=tileMetres;}
  tri(a,b,c,tint,uv){
    this.points.push(...a,...b,...c);
    for(let i=0;i<3;i++)this.colors.push(tint.r,tint.g,tint.b);
    this.uvs.push(...(uv?.flat()??[a,b,c].flatMap(p=>[p[0]/this.tileMetres,-p[2]/this.tileMetres])));
  }
  quad(a,b,c,d,tint,uv){
    this.tri(a,b,c,tint,uv&&[uv[0],uv[1],uv[2]]);
    this.tri(a,c,d,tint,uv&&[uv[0],uv[2],uv[3]]);
  }
  mesh(material,name,shadow=false){
    if(!this.points.length)return null;
    const geo=new T.BufferGeometry();
    geo.setAttribute('position',new T.Float32BufferAttribute(this.points,3));
    geo.setAttribute('color',new T.Float32BufferAttribute(this.colors,3));
    geo.setAttribute('uv',new T.Float32BufferAttribute(this.uvs,2));
    geo.computeVertexNormals();geo.computeBoundingSphere();
    const mesh=new T.Mesh(geo,material);
    mesh.name=name;mesh.castShadow=mesh.receiveShadow=shadow;
    return mesh;
  }
  get triangles(){return this.points.length/9;}
}

export function retained(group,...nodes){
  for(const node of nodes)if(node)group.add(node);
  return group;
}

export function solid(batch,x,z,base,w,d,h,tint,roof=tint,yaw=0){
  const sine=Math.sin(yaw),cosine=Math.cos(yaw);
  const p=(u,v,y)=>[x+u*cosine+v*sine,y,z-u*sine+v*cosine];
  const [[a,b,c,e],[topA,topB,topC,topD]]=[base,base+h].map(y=>[
    p(-w/2,-d/2,y),p(-w/2,d/2,y),p(w/2,d/2,y),p(w/2,-d/2,y)]);
  batch.quad(topA,topB,topC,topD,roof);
  batch.quad(a,b,topB,topA,tint);batch.quad(b,c,topC,topB,tint);
  batch.quad(c,e,topD,topC,tint);batch.quad(e,a,topA,topD,tint);
}

export function browning(mat,tag){
  mat.customProgramCacheKey=()=>tag;
  mat.onBeforeCompile=shader=>{
    shader.vertexShader='varying vec3 vWeather;\n'+shader.vertexShader.replace(
      '#include <begin_vertex>','#include <begin_vertex>\nvWeather=position;');
    shader.fragmentShader='varying vec3 vWeather;\n'+shader.fragmentShader.replace(
      '#include <color_fragment>',`#include <color_fragment>
      vec3 p=vWeather;
      float soft=.5+.5*sin(p.x*.196+sin(p.z*.269)+p.y*.18)*sin(p.z*.310-p.y*.821);
      float drip=pow(max(0.,sin(1.84*p.x+1.73*p.z+sin(.91*p.z))),7.)*(1.-smoothstep(.2,8.5,p.y));
      float grain=fract(sin(dot(floor(p.xz*24.+p.y),vec2(31.812,77.95)))*8772.31);
      float fade=1.-smoothstep(1.,9.,max(length(dFdx(p.xz*24.)),length(dFdy(p.xz*24.))));
      diffuseColor.rgb*=.83+.27*soft-.181*drip+(grain-.5)*.076*fade;
      diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.034,.056,.039),.21*drip);
      ${tag==='pilot-pavers'?`
        vec2 tile=fract(vec2((p.x+floor(p.z/.64)*.24)/.66,p.z/.64));
        float joint=min(min(tile.x,1.-tile.x),min(tile.y,1.-tile.y));
        diffuseColor.rgb*=.73+.27*smoothstep(.004,.026,joint);
      `:''}
    `).replace('#include <roughnessmap_fragment>',`#include <roughnessmap_fragment>
      ${tag.startsWith('pilot-asphalt')?`
        float wet=.5+.32*sin(vWeather.x*.92+sin(vWeather.z*.44))+
            .18*sin(vWeather.z*1.6-vWeather.x*.57);
        roughnessFactor*=mix(1.07,${tag==='pilot-asphalt-gwangju'?'.83':'.64'},smoothstep(.56,.82,wet));
      `:''}
    `);
  };
}
