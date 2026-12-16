import * as T from './vendor/three.module.min.js';
import {foliage,streetscape} from './urban-props.js';
import {skyline,waterways} from './aerial.js';
import {facadeTrim,facadeSurface} from './facades.js';
import {streetMeshes,streetSection,streetPaint,apartmentRoof} from './street-details.js';
import {railShape,crossingShape,readInfrastructure,INFRA_MIN_DETAIL} from './track-details.js';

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
  constructor(uvMetres=0) {this.p=[];this.c=[];this.uv=[];this.unit=uvMetres;}
  triangle(a,b,c,color,ua,ub,uc){
    this.p.push(...a,...b,...c);
    for(let i=0;i<3;i++)this.c.push(color.r,color.g,color.b);
    for(const [p,v] of [[a,ua],[b,ub],[c,uc]])this.uv.push(...(v??
      (this.unit?[p[0]/this.unit,-p[2]/this.unit]:[0,0])));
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
const bulbColor=c(0xffd699);
const walls = [
  [0xa9a49b,0xa6afb0,0x999089,0xb3aa94],
  [0xcac4b6,0xb8bec2,0xaf9b93,0xb1b7ad],
  [0x9eafb5,0x7d929e,0xa5a3a6,0xa9b2a7],
].map(r=>r.map(c));
const roofs = [
  [0x83837b,0x638283,0x86817c,0x8c7d72,0x62747f,0x618075,0x93938c],
  [0x949995,0xa3a59e,0x809590,0xbab9af,0x9b9b8e,0x91a39b,0x828b86],
  [0x829297,0x617884,0x768e8b,0x9c938a,0x979c99,0x7c8694,0x6b8276],
].map(r=>r.map(c));
const shade = c(0x0f2032);

function road(out,glow,row,overview,close=false){
  streetMeshes(out,row,overview,close);
  const info=streetSection(row,overview);
  if(overview||!info)return;
  if(close){
    // The regional major-road pass is larger than the 640m street tiles.
    // Budget each cell independently so the start of a pack cannot consume
    // the budget of a distant station in the same frustum.
    if(out.cells){
      const key=Math.floor(info.x/640)+','+Math.floor(info.z/640);
      out.count=out.cells.get(key)??0;
      streetscape(out,info);
      out.cells.set(key,out.count);
    }else streetscape(out,info);
  }
  const {type,half,x,z,ux,uz,length:n}=info;
  if(type>=2&&n>31&&((Math.abs(x+z+(x+ux*n)+(z+uz*n))|0)%3===0)){
    const px=x+ux*n*.5+uz*(half+1),pz=z+uz*n*.5-ux*(half+1);
    const r=type===3?13:10;
    glow.triangle([px-r,.25,pz-r],[px-r,.25,pz+r],[px+r,.25,pz+r],bulbColor,[0,0],[0,1],[1,1]);
    glow.triangle([px-r,.25,pz-r],[px+r,.25,pz+r],[px+r,.25,pz-r],bulbColor,[0,0],[1,1],[1,0]);
    const pole=c(0x565950);
    out.walk.quad([px-.18,.2,pz],[px+.18,.2,pz],[px+.18,6,pz],[px-.18,6,pz],pole);
    out.walk.quad([px-.59,5.84,pz],[px+.59,5.84,pz],[px+.59,6.18,pz],[px-.59,6.18,pz],bulbColor);
  }
}
function streetGroup(decorate=false){
  return {asphalt:new Faces(8),walk:new Faces(4),paint:new Faces(),
    ...(decorate?{props:new Faces(),shade:new Faces(),trees:new Faces(),count:0}:{})};
}
function districtPaving(mat,surfaces,name){
  if(!surfaces)return;
  surfaces.apply(mat,name,0xffffff,name==='asphalt'?.29:.23);
  mat.onBeforeCompile=shader=>{
    shader.fragmentShader=shader.fragmentShader.replace('#include <map_fragment>',`#ifdef USE_MAP
      vec3 actual=texture2D(map,vMapUv).rgb;
      float luminance=dot(actual,vec3(.24,.67,.09));
      float puddle=smoothstep(.49,.73,.5+.16*sin(vMapUv.x*2.+vMapUv.y*.5)
        +.13*sin(vMapUv.y*2.9+1.6*sin(vMapUv.x*.84)));
      diffuseColor.rgb *= clamp(.61 + 2.3*luminance,.68,1.54);
      diffuseColor.rgb += vec3(.004,.013,.027)*puddle;
      #endif`);
  };
  mat.customProgramCacheKey=()=>name+'-metres';
}

function building(faces, shadows, row, overview, trim, roofDetail) {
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
  const [sx,sz]=[h*1.08,h*.52];
  const roof=roofs[type][Math.abs(path[0]*5+path[1]*17)%7];
  const p=(v,y)=>[v.x,y,v.y];
  const shadow=v=>[v.x+sx,.21,v.y+sz];
  for(const [i,j,k] of tris){
    const [a,b,c]=[ring[i],ring[j],ring[k]];
    faces.triangle(p(c,h),p(b,h),p(a,h),roof);
    shadows.triangle(shadow(c),shadow(b),shadow(a),shade);
  }
  if(roofDetail){
    if(type===1||h>8)apartmentRoof(roofDetail,ring,h,Boolean(trim));
    // Light-catching parapets use the actual polygon, including recesses.
    for(let i=0;i<ring.length;i++){
      const a=ring[i],b=ring[(i+1)%ring.length],w=a.distanceTo(b);
      if(w<1.9)continue;
      const nx=(b.y-a.y)*.42/w*orientation,nz=(a.x-b.x)*.42/w*orientation;
      const lip=v=>[v.x-nx,h+.35,v.y-nz];
      roofDetail.quad(p(a,h+.35),p(b,h+.35),lip(b),lip(a),roofs[1][3]);
      roofDetail.quad(p(a,h),p(b,h),p(b,h+.35),p(a,h+.35),shade);
    }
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
    if(orientation*((b.x-a.x)*sz-(b.y-a.y)*sx)<0)
      shadows.quad(p(a,.21),p(b,.21),shadow(b),shadow(a),shade);
  }
}

function tileMesh(rows,materials,overview,near,closeRoad,decorate,pilot,gx,gz) {
  const [roads, buildings]=rows;
  const streets=streetGroup(decorate),blocks=new Faces(),shadows=new Faces(),glow=new Faces();
  const close=new Faces(),trim=new Faces();
  for(const row of roads){
    if(pilot?.roadSegment(gx+row[2],gz+row[3],gx+row[4],gz+row[5]))continue;
    road(streets,glow,row,overview,closeRoad);
  }
  const detailed=near?new Set(buildings.map(row=>[(row[3]-near[0])**2+(row[4]-near[1])**2,row])
    .filter(([d])=>d<154**2).sort((a,b)=>a[0]-b[0]).slice(0,17).map(pair=>pair[1])):null;
  for(const row of buildings){
    if(pilot){
      const [l,t,r,b]=extent(row,3);
      let x=0,z=0;
      const a=(row.length-3)/2;
      for(let i=3;i+1<row.length;i+=2){x+=row[i]/a;z+=row[i+1]/a;}
      if(pilot.ownsBuilding(gx+x,gz+z)||pilot.ownsBuilding(gx+(l+r)/2,gz+(t+b)/2))continue;
    }
    // The stage's fictional train/apron can overlap the real-world atlas
    // close to its starting point. Omit only those foreground conflicts
    // from this cinematic pass (never from the tactical map).
    if(near){
      const [l,u,r,b]=extent(row,3);
      const d=Math.hypot(Math.max(l-near[2],near[2]-r,0),Math.max(u-near[3],near[3]-b,0));
      // The lens orbits by at most 8.2m and the city pass keeps a 16m
      // near plane. A margin also excludes protruding sills on that plane.
      if(d<28)continue;
    }
    if(detailed?.has(row))building(close,shadows,row,false,trim,trim);
    else building(blocks,shadows,row,overview,null,closeRoad?trim:null);
  }
  const group=new T.Group();
  for(const mesh of [streets.asphalt.mesh(materials.street),streets.walk.mesh(materials.walk),
    streets.paint.mesh(materials.paint),shadows.mesh(materials.shadow),glow.mesh(materials.glow),
    streets.shade?.mesh(materials.shadow),streets.props?.mesh(materials.trim),
    streets.trees?.mesh(materials.trees),blocks.mesh(materials.blocks),close.mesh(materials.facade),trim.mesh(materials.trim)]) {
    if(!mesh)continue;
    group.add(mesh);
  }
  return group;
}

// Shared raw geography: the public Flutter asset is also bundled in native
// builds. document.baseURI retains the app's configured web subpath.
const overviewAsset = region => new URL('assets/assets/maps/surface/'+region+'.json.gz', document.baseURI);
const railAsset = region => new URL('./infrastructure/'+region+'.json.gz',import.meta.url);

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

function onScreen(bounds,frame){
  const [l,t,r,b]=bounds;
  return l<=frame[2]&&r>=frame[0]&&t<=frame[3]&&b>=frame[1];
}

function infrastructureMesh(data,materials,box,close,pilot){
  const physical=new Faces(),markings=new Faces();
  const x=(box[0]+box[2])*.5,z=(box[1]+box[3])*.5;
  const distance=([l,t,r,b])=>Math.hypot(Math.max(l-x,x-r,0),Math.max(t-z,z-b,0));
  const visible=data.rails.filter(([bounds,row])=>row[0]!==2&&onScreen(bounds,box))
    .sort((a,b)=>distance(a[0])-distance(b[0])).slice(0,close?112:220);
  for(const [,row] of visible)railShape(physical,row,box,close);
  if(close)for(const row of data.crossings.filter(([u,v])=>onScreen([u,v,u,v],box))
    .sort((a,b)=>(a[0]-x)**2+(a[1]-z)**2-(b[0]-x)**2-(b[1]-z)**2).slice(0,96)){
    if(!pilot?.ownsRoad(row[0],row[1]))crossingShape(markings,row);
  }
  const result=new T.Group();
  const rails=physical.mesh(materials.rail),crossings=markings.mesh(materials.paint);
  if(rails)result.add(rails);
  if(crossings)result.add(crossings);
  return result;
}

function vectorSurface(data, materials, distant, frame, majorDetail) {
  const water=new Faces(), streets=streetGroup(majorDetail), lighting=new Faces();
  if(majorDetail)streets.cells=new Map();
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
    for(let i=2;i<path.length;i+=2){
      const x=path[i-2],z=path[i-1],u=path[i],v=path[i+1];
      if(!onScreen([Math.min(x,u),Math.min(z,v),Math.max(x,u),Math.max(z,v)],frame))continue;
      road(streets,lighting,[type,distant?Math.max(width,type===3?78:54):width,
        x,z,u,v],!majorDetail,majorDetail);
    }
  }
  const result=new T.Group();
  const waterMesh=water.mesh(materials.water), streetMesh=streets.asphalt.mesh(materials.street);
  if(waterMesh)result.add(waterMesh);
  if(streetMesh){
    // Detailed streets have their own lane marks and lighting; keep this
    // context surface just below them rather than rendering coplanar geometry.
    if(!majorDetail)streetMesh.position.y=-.13;
    result.add(streetMesh);
    if(majorDetail)for(const mesh of [streets.walk.mesh(materials.walk),
        streets.paint.mesh(materials.paint),lighting.mesh(materials.glow),
        streets.shade.mesh(materials.shadow),streets.props.mesh(materials.trim),streets.trees.mesh(materials.trees)]){
      if(mesh)result.add(mesh);
    }
  }
  return result;
}

export function mapTiles(world,invalidate,surfaces,noise) {
  const root=new T.Group(), controller=new AbortController();
  const materials={
    street:new T.MeshStandardMaterial({side:T.DoubleSide,vertexColors:true,roughness:.82}),
    walk:new T.MeshStandardMaterial({side:T.DoubleSide,vertexColors:true,roughness:.91}),
    trees:foliage(),paint:material(),rail:material(),blocks:material(),trim:material(),
    facade:new T.MeshStandardMaterial({vertexColors:true,roughness:.87}),
    water:new T.MeshBasicMaterial({side:T.DoubleSide,vertexColors:true}),
    shadow:new T.MeshBasicMaterial({side:T.DoubleSide,vertexColors:true,depthWrite:false,
      transparent:true,opacity:.46}),
    glow:new T.ShaderMaterial({side:T.DoubleSide,depthWrite:false,transparent:true,
      blending:T.AdditiveBlending,
      vertexShader:`varying vec2 vUV;
        void main(){vUV=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.0);}`,
      fragmentShader:`varying vec2 vUV;
        void main(){float r=max(0.0,1.0-2.0*length(vUV-0.5));
          gl_FragColor=vec4(1.0,0.69,0.34,0.54*r*r);}`,
    }),
  };
  skyline(materials.blocks,noise);
  waterways(materials.water,noise);
  districtPaving(materials.street,surfaces,'asphalt');
  districtPaving(materials.walk,surfaces,'pavers');
  streetPaint(materials.paint);
  facadeSurface(materials.facade,surfaces);
  const all=new Map(), cached=new Map(), active=new Map(), requested=new Set(), unavailable=new Set();
  let manifest,spec,working=0,wanted=[],closed=false,state='loading';
  const surfaceMeshes=new Map(), infrastructureMeshes=new Map();
  let surface, infrastructure, embedded=false;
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
  json(railAsset(world.region),controller.signal).then(readPack).then(data=>{
    if(closed)return;
    const {rails,crossings}=readInfrastructure(data,world);
    infrastructure={rails:rails.map(row=>[extent(row,1),row]),crossings};
    invalidate();
  }).catch(()=>{}); // The tactical trace remains if the optional pack fails.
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
  function update({x,z,width,height,scale,field,pilot}){
    const ppm=scale/world.meters;
    root.position.set(-x*scale,0,-z*scale);root.scale.setScalar(ppm);
    root.clear();active.clear();
    if(infrastructure&&ppm>=detailMinimum){
      const mx=x*world.meters,mz=z*world.meters, bucket=320;
      const radiusX=field?460:Math.min(1750,width/2/ppm+70);
      const radiusZ=field?460:Math.min(1750,height/2/ppm+70);
      const box=[Math.floor((mx-radiusX)/bucket)*bucket,Math.floor((mz-radiusZ)/bucket)*bucket,
        Math.ceil((mx+radiusX)/bucket)*bucket,Math.ceil((mz+radiusZ)/bucket)*bucket];
      const close=field||ppm>=INFRA_MIN_DETAIL;
      const key=box.join(',')+'@'+close+Boolean(pilot);
      let mesh=infrastructureMeshes.get(key);
      if(mesh)infrastructureMeshes.delete(key);
      else mesh=infrastructureMesh(infrastructure,materials,box,close,pilot);
      infrastructureMeshes.set(key,mesh);root.add(mesh);
      if(infrastructureMeshes.size>3){
        const prune=infrastructureMeshes.keys().next().value;
        drop(infrastructureMeshes.get(prune));infrastructureMeshes.delete(prune);
      }
    }
    if(surface){
      const distant=ppm<detailMinimum;
      const size=distant?3840:1280, mx=x*world.meters, mz=z*world.meters;
      const frame=[
        Math.floor((mx-width/2/ppm-150)/size)*size,
        Math.floor((mz-height/2/ppm-150)/size)*size,
        Math.ceil((mx+width/2/ppm+150)/size)*size,
        Math.ceil((mz+height/2/ppm+150)/size)*size,
      ];
      // Gwangju's embedded tiles omit major roads; their only source is
      // this regional layer. Do not leave it at overview quality up close.
      const detailed=embedded&&!field&&ppm>=.45;
      const key=frame.join(',')+'@'+distant+'@'+detailed;
      let mesh=surfaceMeshes.get(key);
      if(mesh)surfaceMeshes.delete(key);
      else mesh=vectorSurface(surface,materials,distant,frame,detailed);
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
      const closeRoad=field||ppm>=.45;
      const pilotTile=pilot&&pilot.data.x>i*t-680&&pilot.data.x<(i+1)*t+680&&
        pilot.data.z>j*t-680&&pilot.data.z<(j+1)*t+680?pilot:null;
      const k=key+'@'+overview+(pilotTile?'-pilot':'')+(closeRoad?(field?'-field':'-near'):'')+(near?'|'+Math.round(mx)+','+Math.round(mz):'');
      let entry=cached.get(k);
      if(!entry){
        entry=tileMesh(all.get(key),materials,overview,near?[sx-i*t,sz-j*t,mx-i*t,mz-j*t]:null,closeRoad,closeRoad&&!field,pilotTile,i*t,j*t);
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
  return {root,update,hasInfrastructure:()=>Boolean(infrastructure),dispose(){
    closed=true;controller.abort();root.clear();
    for(const group of cached.values())drop(group);
    for(const mesh of surfaceMeshes.values())drop(mesh);
    for(const mesh of infrastructureMeshes.values())drop(mesh);
    surfaceMeshes.clear();
    infrastructureMeshes.clear();
    materials.trees.map.dispose();
    for(const material of Object.values(materials))material.dispose();
    active.clear();cached.clear();all.clear();
  }};
}
