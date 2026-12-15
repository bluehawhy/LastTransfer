import * as T from './vendor/three.module.min.js';

const MIN_DETAIL = 0.115;
const MAX_CHUNKS = 36;
const MAX_CACHED = 48;
const MAX_PARALLEL = 3;
const asset = name => new URL('./osm/'+name, import.meta.url);
let indexRequest;

// Map data are optional and independent of the WebGL fallback. Failure here must
// not disable track controls or change the simulation. Each view owns its cache.
async function json(url,signal) {
  const res=await fetch(url,{signal});
  if (!res.ok) throw Error('Map data could not be loaded');
  return res;
}

function material(options) {
  return new T.MeshLambertMaterial({side:T.DoubleSide,vertexColors:true,...options});
}

class Faces {
  constructor() {this.p=[];this.c=[];this.uv=[];}
  triangle(a,b,c,color,ua=[0,0],ub=[0,0],uc=[0,0]){
    this.p.push(...a,...b,...c);
    for(let i=0;i<3;i++)this.c.push(color.r,color.g,color.b);
    this.uv.push(...ua,...ub,...uc);
  }
  quad(a,b,c,d,color,side){
    if(side){
      const [w,h]=side;
      this.triangle(a,b,c,color,[0,-.0001],[w,-.0001],[w,-h]);
      this.triangle(a,c,d,color,[0,-.0001],[w,-h],[0,-h]);
    }else {
      this.triangle(a,b,c,color);this.triangle(a,c,d,color);
    }
  }
  mesh(mat) {
    if(!this.p.length)return;
    const g=new T.BufferGeometry();
    g.setAttribute('position',new T.Float32BufferAttribute(this.p,3));
    g.setAttribute('color',new T.Float32BufferAttribute(this.c,3));
    g.setAttribute('uv',new T.Float32BufferAttribute(this.uv,2));
    g.computeVertexNormals();
    g.computeBoundingSphere();
    return new T.Mesh(g,mat);
  }
}

const c = n => new T.Color(n);
const curb = [0x636565,0x797778,0x96928b,0xa49d91].map(c);
const asphalt = [0x41474b,0x41454b,0x474c52,0x535a61].map(c);
const paint = c(0xa9a282), pole = c(0x565950), bulbColor = c(0xffd699);
const walls = [
  [0xa9a49b,0xa6afb0,0x999089,0xb3aa94],
  [0xcac4b6,0xb8bec2,0xaf9b93,0xb1b7ad],
  [0x9eafb5,0x7d929e,0xa5a3a6,0xa9b2a7],
].map(r=>r.map(c));
const roofs = [0x808681,0xa5a8a1,0x6a808b].map(c);
const shade = c(0x1c2730);
const light = c(0xd4b584);

function road(faces, glow, row, overview) {
  const [type,halfMeters,x,z,u,v]=row, width=halfMeters/2;
  if(overview && type<2)return;
  const dx=u-x,dz=v-z,n=Math.hypot(dx,dz);
  if(n<.9)return;
  const fx=dx/n, fz=dz/n, ex=fz, ez=-fx;
  // One extra metre at ends closes small cracks. Asphalt is a separate depth
  // layer above all sidewalks, so junctions don't contain intersecting curbs.
  const strip=(half,y,color)=>faces.quad(
    [x-ex*half-fx*.8,y,z-ez*half-fz*.8],[u-ex*half+fx*.8,y,v-ez*half+fz*.8],
    [u+ex*half+fx*.8,y,v+ez*half+fz*.8],[x+ex*half-fx*.8,y,z+ez*half-fz*.8],color);
  strip(width/2+(type===0?.3:1.3),.02,curb[type]);
  strip(width/2,.09+type*.011,asphalt[type]);
  if(!overview&&type>=2&&n>3) {
    for(let m=0;m<n-2;m+=14){
      const end=Math.min(m+5,n);
      faces.quad([x+fx*m-ex*.14,.19,z+fz*m-ez*.14],[x+fx*end-ex*.14,.19,z+fz*end-ez*.14],
        [x+fx*end+ex*.14,.19,z+fz*end+ez*.14],[x+fx*m+ex*.14,.19,z+fz*m+ez*.14],paint);
    }
    if(n>31&&((Math.abs(x+z+u+v)|0)%3===0)){
      const px=(x+u)*.5+ex*(width*.5+1), pz=(z+v)*.5+ez*(width*.5+1);
      const r=type===3?13:10;
      glow.triangle([px-r,.25,pz-r],[px-r,.25,pz+r],[px+r,.25,pz+r],bulbColor,
        [0,0],[0,1],[1,1]);
      glow.triangle([px-r,.25,pz-r],[px+r,.25,pz+r],[px+r,.25,pz-r],bulbColor,
        [0,0],[1,1],[1,0]);
      faces.quad([px-.28,.2,pz],[px+.28,.2,pz],[px+.28,6,pz],[px-.28,6,pz],pole);
      faces.quad([px-.70,5.74,pz],[px+.70,5.74,pz],[px+.70,6.24,pz],[px-.70,6.24,pz],bulbColor);
    }
  }
}

function building(faces, shadows, row, overview) {
  const [type,height,source,...path]=row;
  const h=height<270?height*.5:135+Math.sqrt(height*.5-135);
  if(overview && type===0 && h<9)return;
  const ring=[];
  for(let i=0;i<path.length;i+=2){
    const x=path[i],z=path[i+1];
    if(ring.length&&ring.at(-1).x===x&&ring.at(-1).y===z)continue;
    ring.push(new T.Vector2(x,z));
  }
  if(ring.length<3)return;
  const tint=walls[type][Math.abs(path[0]+17*path[1])%4];
  // Retain exact ground footprint (including concavities); roofs triangulate
  // with Earcut rather than spanning L-shaped blocks with a rectangle.
  const tris=T.ShapeUtils.triangulateShape(ring,[]);
  if(!tris.length)return;
  const [sx,sz]=[h*.37,-h*.44];
  const p=(v,y)=>[v.x,y,v.y];
  const shadow=v=>[v.x+sx,.21,v.y+sz];
  for(const [i,j,k] of tris){
    const [a,b,c]=[ring[i],ring[j],ring[k]];
    faces.triangle(p(c,h),p(b,h),p(a,h),roofs[type]);
    shadows.triangle(shadow(c),shadow(b),shadow(a),shade);
  }
  for(let i=0;i<ring.length;i++){
    const a=ring[i],b=ring[(i+1)%ring.length];
    const w=a.distanceTo(b);
    if(w<.5)continue;
    faces.quad(p(a,0),p(b,0),p(b,h),p(a,h),tint,overview?null:[w,h]);
    if((b.x-a.x)*sz-(b.y-a.y)*sx>0)
      shadows.quad(p(a,.21),p(b,.21),shadow(b),shadow(a),shade);
  }
}

function tileMesh(rows,materials,overview) {
  const [roads, buildings]=rows;
  const asphalt=new Faces(),blocks=new Faces(),shadows=new Faces(),glow=new Faces();
  for(const row of roads)road(asphalt,glow,row,overview);
  for(const row of buildings)building(blocks,shadows,row,overview);
  const group=new T.Group();
  for(const mesh of [asphalt.mesh(materials.street),shadows.mesh(materials.shadow),glow.mesh(materials.glow),blocks.mesh(materials.blocks)]) {
    if(!mesh)continue;
    group.add(mesh);
  }
  return group;
}

function lights(mesh) {
  mesh.onBeforeCompile = shader => {
    shader.vertexShader='varying vec2 facade;\n'+shader.vertexShader
      .replace('#include <uv_vertex>','#include <uv_vertex>\nfacade = uv;');
    shader.fragmentShader='varying vec2 facade;\n'+shader.fragmentShader.replace(
      '#include <color_fragment>',`#include <color_fragment>
      if (facade.y < -0.03) {
        vec2 xy = vec2(facade.x / 3.1, -facade.y / 2.95);
        vec2 cell = floor(xy);
        vec2 pane = fract(xy);
        float interior = smoothstep(0.12,0.17,pane.x)*(1.0-smoothstep(0.77,0.82,pane.x))*
                         smoothstep(0.31,0.40,pane.y)*(1.0-smoothstep(0.78,0.82,pane.y));
        float bulb=step(0.81,fract(sin(dot(cell,vec2(12.9898,78.233)))*43758.5453));
        float detail = 1.0-smoothstep(0.12,0.58,max(fwidth(xy.x),fwidth(xy.y)));
        diffuseColor.rgb=mix(diffuseColor.rgb,mix(vec3(0.022,0.039,0.055),vec3(0.67,0.40,0.16),bulb),interior*0.84*detail);
        diffuseColor.rgb*=0.9+0.1*smoothstep(0.03,0.16,pane.y);
      }`);
  };
}

export function mapTiles(world,invalidate) {
  const root=new T.Group(), controller=new AbortController();
  const materials={
    street:material(), blocks:material(),
    shadow:new T.MeshBasicMaterial({side:T.DoubleSide,vertexColors:true,depthWrite:false,
      transparent:true,opacity:.18}),
    glow:new T.ShaderMaterial({side:T.DoubleSide,depthWrite:false,transparent:true,
      blending:T.AdditiveBlending,
      vertexShader:`varying vec2 vUV;
        void main(){vUV=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.0);}`,
      fragmentShader:`varying vec2 vUV;
        void main(){float r=max(0.0,1.0-2.0*length(vUV-0.5));
          gl_FragColor=vec4(1.0,0.69,0.34,0.54*r*r);}`,
    }),
  };
  lights(materials.blocks);
  const all=new Map(), cached=new Map(), active=new Map(), requested=new Set(), unavailable=new Set();
  let manifest,spec,working=0,wanted=[],closed=false,state='loading';
  function loadNext(){
    if(!spec||closed)return;
    for(const id of wanted) {
      if(working>=MAX_PARALLEL)break;
      if(requested.has(id))continue;
      requested.add(id);working++;
      json(asset(spec.files[id]),controller.signal).then(async res=>{
        // Some proxies automatically decode a .gz file; support both byte forms.
        const raw=new Uint8Array(await res.arrayBuffer());
        if(raw[0]!==31||raw[1]!==139)return JSON.parse(new TextDecoder().decode(raw));
        const stream=new Blob([raw]).stream().pipeThrough(new DecompressionStream('gzip'));
        return new Response(stream).json();
      }).then(pack=>{
        if(closed)return;
        for(const [key,rows] of Object.entries(pack))all.set(key,rows);
        invalidate();
      }).catch(()=>{if(!closed){unavailable.add(id);invalidate();}})
        .finally(()=>{working--;loadNext();});
    }
  }
  indexRequest ??= json(asset('index.json')).then(r=>r.json()).catch(e=>{indexRequest=null;throw e;});
  indexRequest.then(data=>{
    if(closed)return;
    manifest=data;spec=manifest.regions[world.region];
    if(!spec || Math.abs(spec.meters/world.meters-1)>.00001){
      spec=null;throw Error('Atlas projection differs');
    }
    invalidate();
  }).catch(()=>{if(!closed){state='unavailable';invalidate();}});
  function drop(group) {
    for(const mesh of group.children)mesh.geometry.dispose();
  }
  function update({x,z,width,height,scale}){
    const ppm=scale/world.meters;
    root.position.set(-x*scale,0,-z*scale);root.scale.setScalar(ppm);
    root.clear();active.clear();
    if(!spec)return state;
    if(ppm<MIN_DETAIL){wanted=[];return 'zoom';}
    const t=manifest.tile,mx=x*world.meters,mz=z*world.meters;
    const left=mx-width/2/ppm-220,right=mx+width/2/ppm+220;
    const top=mz-height/2/ppm-290,bottom=mz+height/2/ppm+280;
    const candidates=[];
    for(let i=Math.floor(left/t);i<=Math.floor(right/t);i++){
      for(let j=Math.floor(top/t);j<=Math.floor(bottom/t);j++){
        const key=i+','+j, id=spec.chunks[key];
        if(id!==undefined)candidates.push([i,j,key,id,(i+.5-mx/t)**2+(j+.5-mz/t)**2]);
      }
    }
    candidates.sort((a,b)=>a[4]-b[4]);
    candidates.length=Math.min(MAX_CHUNKS,candidates.length);
    wanted=[...new Set(candidates.map(r=>r[3]))];
    loadNext();
    const overview=ppm<.215;
    for(const [i,j,key] of candidates){
      if(!all.has(key))continue;
      const k=key+'@'+overview;
      let entry=cached.get(k);
      if(!entry){
        entry=tileMesh(all.get(key),materials,overview);
        entry.position.set(i*t,0,j*t);
      }else cached.delete(k);
      cached.set(k,entry);
      active.set(k,entry);
      root.add(entry);
    }
    for(const [k,group] of cached) {
      if(cached.size<=MAX_CACHED)break;
      if(active.has(k))continue;
      drop(group);cached.delete(k);
    }
    if(active.size)return 'mapped';
    if(wanted.length)return wanted.every(id=>unavailable.has(id))?'unavailable':'loading';
    return 'outside';
  }
  return {root,update,dispose(){
    closed=true;controller.abort();root.clear();
    for(const group of cached.values())drop(group);
    for(const material of Object.values(materials))material.dispose();
    active.clear();cached.clear();all.clear();
  }};
}
