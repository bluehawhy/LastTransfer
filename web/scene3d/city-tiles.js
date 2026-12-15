import * as T from './vendor/three.module.min.js';
import {facadeTrim,facadeSurface} from './facades.js';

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

function building(faces, shadows, row, overview, trim) {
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
  const orientation=T.ShapeUtils.isClockWise(ring)?-1:1;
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
    if(trim){
      const v=type===0?.007:1024.007;
      const wall=(a,b,c,ua,ub,uc)=>{
        if(orientation===1)faces.triangle(c,b,a,tint,uc,ub,ua);
        else faces.triangle(a,b,c,tint,ua,ub,uc);
      };
      // The field apron can intersect a real footprint. Do not show the
      // inside of clipped, unmodeled buildings when the lens is within it.
      wall(p(a,0),p(b,0),p(b,h),[0,-v],[w,-v],[w,-h-v]);
      wall(p(a,0),p(b,h),p(a,h),[0,-v],[w,-h-v],[0,-h-v]);
      facadeTrim(trim,a,b,h,orientation,Math.abs(Math.round(path[0]*31+path[1]*11+i*7)),type);
    }else faces.quad(p(a,0),p(b,0),p(b,h),p(a,h),tint,overview?null:[w,h]);
    if((b.x-a.x)*sz-(b.y-a.y)*sx>0)
      shadows.quad(p(a,.21),p(b,.21),shadow(b),shadow(a),shade);
  }
}

function tileMesh(rows,materials,overview,near) {
  const [roads, buildings]=rows;
  const asphalt=new Faces(),blocks=new Faces(),shadows=new Faces(),glow=new Faces();
  const close=new Faces(),trim=new Faces();
  for(const row of roads)road(asphalt,glow,row,overview);
  const detailed=near?new Set(buildings.map(row=>[(row[3]-near[0])**2+(row[4]-near[1])**2,row])
    .filter(([d])=>d<154**2).sort((a,b)=>a[0]-b[0]).slice(0,17).map(pair=>pair[1])):null;
  for(const row of buildings){
    // The stage's fictional train/apron can overlap the real-world atlas
    // close to its starting point. Omit only those foreground conflicts
    // from this cinematic pass (never from the tactical map).
    if(near){
      const [l,u,r,b]=extent(row,3);
      const d=Math.hypot(Math.max(l-near[2],near[2]-r,0),Math.max(u-near[3],near[3]-b,0));
      if(d<23)continue;
    }
    if(detailed?.has(row))building(close,shadows,row,false,trim);
    else building(blocks,shadows,row,overview);
  }
  const group=new T.Group();
  for(const mesh of [asphalt.mesh(materials.street),shadows.mesh(materials.shadow),glow.mesh(materials.glow),
    blocks.mesh(materials.blocks),close.mesh(materials.facade),trim.mesh(materials.trim)]) {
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

// Shared raw geography: the public Flutter asset is also bundled in native
// builds. document.baseURI retains the app's configured web subpath.
const overviewAsset = region => new URL('assets/assets/maps/surface/'+region+'.json.gz', document.baseURI);

async function readPack(res) {
  // Some hosts decode these assets in transit, so accept both representations.
  const raw=new Uint8Array(await res.arrayBuffer());
  if(raw[0]!==31||raw[1]!==139)return JSON.parse(new TextDecoder().decode(raw));
  return new Response(new Blob([raw]).stream().pipeThrough(new DecompressionStream('gzip'))).json();
}

function areaPath(points) {
  const ring=[];
  for(let i=0;i<points.length;i+=2){
    if(!ring.length||ring.at(-1).x!==points[i]||ring.at(-1).y!==points[i+1])
      ring.push(new T.Vector2(points[i],points[i+1]));
  }
  return ring;
}

function extent(path, offset) {
  let left=Infinity, top=Infinity, right=-Infinity, bottom=-Infinity;
  for(let i=offset;i+1<path.length;i+=2){
    left=Math.min(left,path[i]);right=Math.max(right,path[i]);
    top=Math.min(top,path[i+1]);bottom=Math.max(bottom,path[i+1]);
  }
  return [left,top,right,bottom];
}

function surfaceExtents(data){
  return {
    water:data.water.map(row=>[extent(row[0],0),row]),
    streams:data.streams.map(row=>[extent(row,1),row]),
    roads:data.roads.map(row=>[extent(row,2),row]),
  };
}

function vectorSurface(data, materials, distant, frame) {
  const water=new Faces(), streets=new Faces(), lighting=new Faces();
  const river=c(0x497b87), stream=c(0x64939d);
  const visible=([l,t,r,b])=>l<frame[2]&&r>frame[0]&&t<frame[3]&&b>frame[1];
  for(const [bounds,loops] of data.water){
    if(!visible(bounds))continue;
    const rings=loops.map(areaPath).filter(r=>r.length>=3);
    if(!rings.length)continue;
    const [outline,...holes]=rings;
    const triangles=T.ShapeUtils.triangulateShape(outline,holes);
    const points=[outline,...holes].flat();
    for(const [a,b,d] of triangles){
      const pos=i=>[points[i].x,-.25,points[i].y];
      water.triangle(pos(d),pos(b),pos(a),river);
    }
  }
  for(const [bounds,row] of data.streams){
    if(!visible(bounds))continue;
    const [width,...path]=row;
    for(let i=2;i<path.length;i+=2){
      const a=path[i-2],b=path[i-1],x=path[i],z=path[i+1];
      const n=Math.hypot(x-a,z-b);
      if(n<.01)continue;
      const w=Math.max(width*.25,distant?(width>=18?21:10):2);
      const dx=(z-b)*w/n,dz=(a-x)*w/n;
      water.quad([a-dx,-.24,b-dz],[x-dx,-.24,z-dz],[x+dx,-.24,z+dz],[a+dx,-.24,b+dz],stream);
    }
  }
  for(const [bounds,row] of data.roads){
    if(!visible(bounds))continue;
    const [type,width,...path]=row;
    for(let i=2;i<path.length;i+=2)
      road(streets,lighting,[type,distant?Math.max(width,type===3?78:54):width,
        path[i-2],path[i-1],path[i],path[i+1]],true);
  }
  const result=new T.Group();
  const waterMesh=water.mesh(materials.water), streetMesh=streets.mesh(materials.street);
  if(waterMesh)result.add(waterMesh);
  if(streetMesh){
    // Detailed streets have their own lane marks and lighting; keep this
    // context surface just below them rather than rendering coplanar geometry.
    streetMesh.position.y=-.13;
    result.add(streetMesh);
  }
  return result;
}

export function mapTiles(world,invalidate,surfaces) {
  const root=new T.Group(), controller=new AbortController();
  const materials={
    street:material(), blocks:material(),trim:material(),
    facade:new T.MeshStandardMaterial({vertexColors:true,roughness:.87}),
    water:new T.MeshBasicMaterial({side:T.DoubleSide,vertexColors:true}),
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
  facadeSurface(materials.facade,surfaces);
  const all=new Map(), cached=new Map(), active=new Map(), requested=new Set(), unavailable=new Set();
  let manifest,spec,working=0,wanted=[],closed=false,state='loading';
  const surfaceMeshes=new Map();
  let surface, embedded=false;
  let detailMinimum=MIN_DETAIL;
  function loadNext(){
    if(!spec||closed||embedded)return;
    for(const id of wanted) {
      if(working>=MAX_PARALLEL)break;
      if(requested.has(id))continue;
      requested.add(id);working++;
      json(asset(spec.files[id]),controller.signal).then(readPack).then(pack=>{
        if(closed)return;
        for(const [key,rows] of Object.entries(pack))all.set(key,rows);
        invalidate();
      }).catch(()=>{if(!closed){unavailable.add(id);invalidate();}})
        .finally(()=>{working--;loadNext();});
    }
  }
  function basicAtlas(){
    if(closed)return;
    indexRequest ??= json(asset('index.json')).then(r=>r.json()).catch(e=>{indexRequest=null;throw e;});
    return indexRequest.then(data=>{
      if(closed)return;
      manifest=data;spec=manifest.regions[world.region];
      if(!spec || Math.abs(spec.meters/world.meters-1)>.00001){
        spec=null;throw Error('Atlas projection differs');
      }
      invalidate();
    }).catch(()=>{if(!closed){state='unavailable';invalidate();}});
  }
  if(world.region!=='gwangju')basicAtlas();
  json(overviewAsset(world.region),controller.signal).then(readPack).then(data=>{
    if(closed)return;
    if(data.version!==1||!Array.isArray(data.water)||!Array.isArray(data.roads)
      ||!Array.isArray(data.streams)||!data.tiles||!Number.isFinite(data.tile)||data.tile<1
      ||!Number.isFinite(data.meters)||Math.abs(data.meters/world.meters-1)>.00001){
      throw Error('Regional surface does not match game coordinates');
    }
    surface=surfaceExtents(data);
    detailMinimum=.075;
    if(world.region==='gwangju'){
      embedded=true;
      const chunks={};
      for(const [key,rows] of Object.entries(data.tiles)){all.set(key,rows);chunks[key]=0;}
      manifest={tile:data.tile};
      spec={chunks,files:[]};
    }
    invalidate();
  }).catch(()=>{if(world.region==='gwangju')basicAtlas();});
  function drop(group) {
    for(const mesh of group.children)mesh.geometry.dispose();
  }
  function update({x,z,width,height,scale,field}){
    const ppm=scale/world.meters;
    root.position.set(-x*scale,0,-z*scale);root.scale.setScalar(ppm);
    root.clear();active.clear();
    if(surface){
      const distant=ppm<detailMinimum;
      const size=distant?3840:1280, mx=x*world.meters, mz=z*world.meters;
      const frame=[
        Math.floor((mx-width/2/ppm-150)/size)*size,
        Math.floor((mz-height/2/ppm-150)/size)*size,
        Math.ceil((mx+width/2/ppm+150)/size)*size,
        Math.ceil((mz+height/2/ppm+150)/size)*size,
      ];
      const key=frame.join(',')+'@'+distant;
      let mesh=surfaceMeshes.get(key);
      if(mesh)surfaceMeshes.delete(key);
      else mesh=vectorSurface(surface,materials,distant,frame);
      surfaceMeshes.set(key,mesh);
      root.add(mesh);
      if(surfaceMeshes.size>3){
        const oldest=surfaceMeshes.keys().next().value;
        drop(surfaceMeshes.get(oldest));surfaceMeshes.delete(oldest);
      }
    }
    if(!spec)return surface?'mapped':state;
    if(ppm<detailMinimum){wanted=[];return 'zoom';}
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
    // Details become legible earlier on Gwangju now that the overview has its
    // own continuous reference context. Do not drop the surrounding minor roads.
    const overview=embedded?false:ppm<.13;
    for(const [i,j,key] of candidates){
      if(!all.has(key))continue;
      const near=field&&Math.hypot((i+.5)*t-mx,(j+.5)*t-mz)<t*.72+154;
      const sx=Math.round(mx/64)*64,sz=Math.round(mz/64)*64;
      const k=key+'@'+overview+(near?'|'+Math.round(mx)+','+Math.round(mz):'');
      let entry=cached.get(k);
      if(!entry){
        entry=tileMesh(all.get(key),materials,overview,near?[sx-i*t,sz-j*t,mx-i*t,mz-j*t]:null);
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
    if(active.size||surface)return 'mapped';
    if(wanted.length)return wanted.every(id=>unavailable.has(id))?'unavailable':'loading';
    return 'outside';
  }
  return {root,update,dispose(){
    closed=true;controller.abort();root.clear();
    for(const group of cached.values())drop(group);
    for(const mesh of surfaceMeshes.values())drop(mesh);
    surfaceMeshes.clear();
    for(const material of Object.values(materials))material.dispose();
    active.clear();cached.clear();all.clear();
  }};
}
