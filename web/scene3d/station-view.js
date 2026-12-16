import * as T from './vendor/three.module.min.js';
import {FIELD_UNITS} from './combat.js';
import {stationSet} from './station-set.js';
import {clamp} from './shapes.js';
import {weatherTowerSurface} from './checkpoint-tower.js';
import {pilotLens,pilotArtDescription} from './city-pilot.js';

export function fieldLens(station,[orbit,lift,zoom],width,height){
  const aspect=width/height,v=clamp(1/aspect,.68,1.68),yaw=orbit-station[4]-.32;
  const range=clamp((5.06+1.92*v)/Math.sqrt(zoom),3.5,8.16);
  return {aspect,fov:clamp((35+v*17.5)/Math.sqrt(zoom),31,73),focus:1.53,
    x:Math.sin(yaw)*range,y:1.92+lift,z:Math.cos(yaw)*range};
}
export const fieldFrame=(s,view,meters)=>({...view,x:s[2],z:s[3],scale:meters*FIELD_UNITS,field:true});
function light(c,i,x,y,z,dist){
  const l=new T.PointLight(c,i,dist,2);l.position.set(x,y,z);return l;
}

function mirror(mat){
  const target=new T.WebGLRenderTarget(192,192), pixels=new T.Vector2();
  mat.onBeforeCompile=shader=>{
    shader.uniforms.reflected={value:target.texture};shader.uniforms.screen={value:pixels};
    shader.fragmentShader='uniform sampler2D reflected; uniform vec2 screen;\n'+shader.fragmentShader.replace(
      '#include <opaque_fragment>',`#ifdef USE_NORMALMAP
        vec2 p=gl_FragCoord.xy/screen; p.y=1.-p.y;
        vec2 uv=vNormalMapUv;
        vec2 bump=texture2D(normalMap,uv).xy*2.-1.;
        float puddle=smoothstep(.18,.78,.5+.28*sin(5.3*uv.x+sin(6.*uv.y))+.15*cos(4.*uv.y));
        float fresnel=pow(1.-clamp(dot(normal,normalize(vViewPosition)),0.,1.),2.);
        p+=bump*vec2(.012,.028)*mix(1.,.18,puddle);
        vec3 color=texture2D(reflected,p).rgb*.50+.25*(texture2D(reflected,p-vec2(.002,.005)).rgb+
          texture2D(reflected,p+vec2(.002,.005)).rgb);
        outgoingLight=mix(outgoingLight,color,(.055+.35*fresnel)*(.23+.77*puddle));
      #endif
      #include <opaque_fragment>`);
  };
  return {target,pixels};
}

export class StationView{
  constructor(world,district,surfaces,actors,combat){
    Object.assign(this,{world,district,actors,combat});
    this.eye=new T.PerspectiveCamera();
    this.scene=new T.Scene();this.scene.fog=new T.FogExp2(0x7b929c,.028);
    this.haze=new T.FogExp2(0x90a4ab,.009);
    this.pilotHaze=new T.FogExp2(0x6c818b,.0048);this.shadowTick=0;
    this.pilotSun=new T.DirectionalLight(0xedf1f1,1.25);
    this.pilotSun.position.set(-60,88,-56);
    this.pilotSun.castShadow=true;this.pilotSun.visible=false;
    Object.assign(this.pilotSun.shadow.camera,{left:-48,right:48,top:53,bottom:-53,near:4,far:209});
    this.pilotSun.shadow.camera.updateProjectionMatrix();
    this.pilotSun.shadow.mapSize.set(1024,1024);
    this.pilotSun.shadow.normalBias=.195;this.pilotSun.shadow.bias=-.0003;
    this.scene.add(this.pilotSun,this.pilotSun.target);
    this.sky=new T.Color(0x92a0ab);surfaces.fetch('sky',map=>{this.sky=map;});
    this.set=stationSet(surfaces);this.scene.add(this.set.root);
    this.wet=mirror(this.set.road);this.backdrop=new T.WebGLRenderTarget(1,1);
    this.sun=new T.DirectionalLight(0xffd5ae,3.12);
    this.sun.position.set(-8,9,-5);this.sun.castShadow=true;
    const {shadow}=this.sun;
    shadow.mapSize.set(1024,1024);
    Object.assign(shadow.camera,{left:-11,right:11,top:11,bottom:-11,near:.1,far:36});
    shadow.camera.updateProjectionMatrix();shadow.normalBias=.033;shadow.bias=-.00029;
    this.flash=light(0xff9d60,0,.45,2.47,1.4,8);
    this.set.root.add(this.sun,this.flash,light(0xff9257,27,-4.2,1.58,-2.73,9),
      light(0x8dcfff,35,4.6,2.73,1.59,11));
    this.scene.add(new T.HemisphereLight(0xcbe2ff,0x8b8981,1.67));
    this.steel=new T.MeshStandardMaterial({roughness:.83,metalness:.13});
    surfaces.apply(this.steel,'painted-metal',0xffffff,.085);
    surfaces.apply(actors.batches.stone.material,'concrete',0xffffff,.145);
    this.steel.onBeforeCompile=shader=>{
      shader.fragmentShader=shader.fragmentShader
        .replace('#include <map_fragment>',`#include <map_fragment>
        #ifdef USE_MAP
        vec3 wear=texture2D(map,vMapUv).rgb;
        diffuseColor.rgb=diffuseColor.rgb*(.30/max(wear,vec3(.075)))+diffuseColor.rgb*.49;
        #endif`)
        .replace('#include <roughnessmap_fragment>','#include <roughnessmap_fragment>\nroughnessFactor=.69+.17*roughnessFactor;');
    };
    weatherTowerSurface(this.steel,'field-metal');
    if(actors.batches.glass)surfaces.fetch('sky',map=>{
      const m=actors.batches.glass.material;
      m.envMap=map;m.envMapIntensity=.36;m.needsUpdate=true;
    });
  }
  enter(r){
    this.saved={tm:r.toneMapping,exposure:r.toneMappingExposure,shadow:r.shadowMap.enabled,
      type:r.shadowMap.type,lights:[],batches:[]};
    for(const [name,b] of Object.entries(this.actors.batches)){
      const metal=b.material.isMeshLambertMaterial;
      if(!metal&&name!=='stone'&&name!=='sandbag')continue;
      this.saved.batches.push([b,b.material,b.castShadow,b.receiveShadow]);
      if(metal)b.material=this.steel;
      b.castShadow=true;b.receiveShadow=false;
    }
    for(const l of this.actors.scene.children.filter(o=>o.isLight)){
      this.saved.lights.push([l,l.visible]);l.visible=false;
    }
    this.actors.scene.scale.setScalar(1/FIELD_UNITS);this.scene.add(this.actors.scene);
    r.toneMapping=T.ACESFilmicToneMapping;r.toneMappingExposure=1.13;
    r.shadowMap.enabled=true;r.shadowMap.type=T.PCFSoftShadowMap;
  }
  leave(r){
    if(!this.saved)return;
    const s=this.saved;
    this.leaveMeasured();
    for(const [l,old] of s.lights)l.visible=old;
    for(const [b,m,c,rec] of s.batches){b.material=m;b.castShadow=c;b.receiveShadow=rec;}
    this.actors.scene.removeFromParent();this.actors.scene.scale.setScalar(1);
    this.actors.eyeYaw=null;this.saved=null;this.station=null;
    r.toneMapping=s.tm;r.toneMappingExposure=s.exposure;r.shadowMap.enabled=s.shadow;r.shadowMap.type=s.type;
  }
  draw(r,ctx,current,previous,fraction,view,time,dirty){
    if(!this.saved)this.enter(r);
    const s=this.combat.byId.get(current.selected), {width,height}=view, moved=this.station!==s;
    if(moved){
      this.station=s;this.offset=0;this.lastTime=time;this.set.set(s,this.district);
    }
    const pilot=this.district.pilot, targeted=pilot?.isTarget(s[0]);
    if(moved||dirty){
      const span=targeted&&pilot.state.status==='ready'?980:720;
      this.district.update({x:s[2],z:s[3],width:span,height:span,
        scale:this.world.meters,field:true,station:s[0]});
    }
    const measured=pilot?.isField(s[0]);
    if(measured||(targeted&&pilot.profile.keepStreetOnFallback)){
      this.drawMeasured(r,ctx,current,previous,fraction,view,time,s,moved||dirty,measured?pilot.state.block:null);
      return;
    }
    this.leaveMeasured();
    const lens=fieldLens(s,current.field,width,height),eye=this.eye;
    const contacts=current.units.filter(u=>u[8]===s[0]), actor=contacts.find(u=>u[1]===2)??contacts[0];
    const offset=actor?-Math.sin(actor[4]+s[4])*(actor[1]===2?1.06:.81):0;
    this.offset+=(offset-this.offset)*(1-Math.exp(-8*clamp(time-this.lastTime,0,.25)));
    this.lastTime=time;
    const x=Math.cos(s[4])*this.offset,z=Math.sin(s[4])*this.offset;
    eye.aspect=lens.aspect;eye.fov=lens.fov;
    eye.position.set(lens.x+x,lens.y,lens.z+z);eye.lookAt(x,lens.focus,z);
    this.actors.eyeYaw=Math.atan2(lens.x,lens.z);
    const {badges}=this.combat.draw(this.actors,current,previous,fraction,fieldFrame(s,view,this.world.meters),time);
    const shot=current.shots.find(([id])=>id===s[0]);
    this.flash.intensity=shot?17*(1-shot[2])**2:0;
    const shift=Math.round(this.offset*12);
    if(moved||dirty||this.bgOffset!==shift){
      this.bgOffset=shift;const res=Math.min(.78,788/Math.max(width,height));
      this.backdrop.setSize(Math.ceil(width*res),Math.ceil(height*res));
      const bg=this.district.scene;
      bg.background=this.sky;bg.fog=this.haze;
      eye.near=16;eye.far=420;eye.updateProjectionMatrix();
      r.setRenderTarget(this.backdrop);r.clear();r.render(bg,eye);
      bg.fog=bg.background=null;
    }
    eye.near=.065;eye.far=55;eye.updateProjectionMatrix();
    const {target,pixels}=this.wet, edge=width<700?256:400;
    r.getDrawingBufferSize(pixels);
    target.setSize(Math.round(edge*Math.min(lens.aspect,1)),Math.round(edge/Math.max(lens.aspect,1)));
    eye.position.y=-lens.y;eye.lookAt(x,-lens.focus,z);
    this.set.ground.visible=false;this.scene.background=null;
    r.setRenderTarget(target);r.setClearColor(0x8395a2);r.clear();r.render(this.scene,eye);
    r.setRenderTarget(null);r.setClearColor(0x213035);
    this.set.ground.visible=true;this.scene.background=this.backdrop.texture;
    eye.position.y=lens.y;eye.lookAt(x,lens.focus,z);
    r.clear();r.shadowMap.autoUpdate=false;r.render(this.scene,eye);r.shadowMap.autoUpdate=true;
    overlay(ctx,view,eye,badges,s,this.district,
      targeted&&pilot.state.status==='unavailable'?'상세 데이터 없음 · 기본 현장':'',
      current.field[3]===1?'18번 출구 보기 불가':'');
  }
  leaveMeasured(){
    if(!this.measured)return;
    this.measured=false;
    this.district.scene.removeFromParent();
    this.district.measuredLight?.(false);
    this.actors.scene.position.y=0;
    this.set.root.visible=true;
    this.pilotSun.visible=false;
    this.scene.fog=new T.FogExp2(0x7b929c,.028);
    this.scene.background=null;
  }
  drawMeasured(r,ctx,current,previous,fraction,view,time,s,dirty,block){
    const pilot=this.district.pilot,profile=pilot.profile;
    const legacy=block?null:fieldLens(s,current.field,view.width,view.height);
    // The initial street lens looks down the real first ingress instead of
    // behind it. Manual orbit and the separately documented exit still work.
    const first=s[0]===this.world.target&&this.combat.byId.get(this.world.primaryApproach);
    const approach=first&&block?.approach.routeFor(first);
    const lens=block?pilotLens(block,current.field,view.width,view.height,approach):{
      ratio:legacy.aspect,atExit:false,fov:legacy.fov,x:legacy.x*1.9,z:legacy.z*1.9,y:legacy.y+.32,
      targetX:0,targetZ:0,targetY:legacy.focus};
    const eye=this.eye;
    if(!this.measured){
      this.measured=true;this.scene.add(this.district.scene);
      this.set.root.visible=false;this.pilotSun.visible=true;
      this.district.measuredLight?.(true);
      this.scene.fog=this.pilotHaze;
    }
    this.scene.background=this.sky;
    // Align only the artwork's feet/platform to the applied street surface;
    // simulation, targeting and hit coordinates stay untouched.
    const actorLift=block&&profile.region==='gwangju'?.28:0;
    this.actors.scene.position.y=actorLift;
    this.actors.eyeYaw=Math.atan2(lens.x-lens.targetX,lens.z-lens.targetZ);
    const {badges}=this.combat.draw(this.actors,current,previous,fraction,
      fieldFrame(s,view,this.world.meters),time,block?.approach);
    eye.aspect=lens.ratio;eye.fov=lens.fov;eye.near=.13;eye.far=540;
    eye.position.set(lens.x,lens.y,lens.z);eye.lookAt(lens.targetX,lens.targetY,lens.targetZ);
    eye.updateProjectionMatrix();
    // Move the one shadow frustum to the selected point; recompute only
    // on lens changes or every third drawn combat image, never per prop.
    const {x,z}=this.pilotSun.target.position;
    if(x!==lens.targetX||z!==lens.targetZ){
      this.pilotSun.target.position.set(lens.targetX,0,lens.targetZ);
      this.pilotSun.position.set(lens.targetX-60,88,lens.targetZ-56);
    }
    r.shadowMap.autoUpdate=dirty||(++this.shadowTick%3===0);
    r.toneMappingExposure=.98;
    r.clear();r.render(this.scene,eye);
    r.shadowMap.autoUpdate=true;r.toneMappingExposure=1.13;
    const fallbackLabel=pilot.state.status==='unavailable'?'상세 데이터 없음 · 기존 지도':'상세 도시 불러오는 중';
    const mode=!block?fallbackLabel:lens.atExit?'출구 위치 주변':pilotArtDescription;
    const note=lens.atExit?(profile.region==='daegu'?profile.notice:block.observed.ref+'번 출구 · '+(block.observed.landmark??'광주 1호선'))
      :profile.region==='gwangju'?(current.field[3]===1?'출입구 좌표 사용 불가':profile.notice):'';
    overlay(ctx,view,eye,badges,s,this.district,mode,note,actorLift);
    if(block){
      const ax=block.data.x-block.data.anchor[0],az=block.data.z-block.data.anchor[1];
      exitOverlay(ctx,view,eye,block.data.exits,ax,az,lens.atExit?block.observed:null,profile.region==='gwangju'?1.00:0);
    }
  }
  dispose(r){
    this.leave(r);this.pilotSun.shadow.dispose();this.sun.shadow.dispose();this.wet.target.dispose();this.backdrop.dispose();
    this.steel.dispose();this.set.dispose();this.scene.clear();
  }
}
function overlay(ctx,{width:w,height:h},eye,badges,station,district,mode='',note='',lift=0){
  ctx.clearRect(0,0,w,h);ctx.save();
  const fade=ctx.createRadialGradient(.5*w,.47*h,Math.min(w,h)*.28,.5*w,.49*h,Math.hypot(w,h)*.58);
  fade.addColorStop(0,'#08152500');fade.addColorStop(1,'#07152180');
  ctx.fillStyle=fade;ctx.fillRect(0,0,w,h);
  for(const [x,z,hp,len,color,y] of badges){
    const p=new T.Vector3(x,y,z).multiplyScalar(1/FIELD_UNITS);p.y+=lift;p.project(eye);
    if(Math.max(Math.abs(p.x),Math.abs(p.y),Math.abs(p.z))>1)continue;
    const a=(p.x+1)*w*.5-len*.5,b=(1-p.y)*h*.5;
    ctx.fillStyle='#071018df';ctx.fillRect(a-1,b-1,len+2,5);
    ctx.fillStyle='#'+color.toString(16).padStart(6,'0');ctx.fillRect(a,b,hp*len,3);
  }
  ctx.textAlign='right';ctx.font='bold 14px sans-serif';ctx.fillStyle='#f2f8fa';
  if(w>312)ctx.fillText(station[1],w-13,25,Math.min(220,w-180));
  ctx.fillStyle='#'+district.accent.toString(16).padStart(6,'0');ctx.font='bold 11px sans-serif';
  if(w>306)ctx.fillText(mode||district.title+' / 현장',w-13,42,Math.max(130,w-125));
  if(note&&w>306)ctx.fillText(note,w-13,57,Math.max(130,w-125));
  ctx.textAlign='center';ctx.font='10px sans-serif';ctx.fillStyle='#f1f8f8';
  const attribution=district.credits();
  ctx.fillText(attribution,w/2,h-7,w-18);ctx.restore();
}

// GIS waypoint only. Not an assertion that this label/hardware exists on
// the sidewalk or that the underground access is a freestanding staircase.
function exitOverlay(ctx,{width,height},eye,exits,ax,az,observed,primaryLift){
  const labels=[];
  for(const e of exits){
    if(!/^\d{1,2}$/.test(e.ref))continue;
    const x=ax+e.p[0],z=az+e.p[1];
    const primary=e===observed;
    const distance=Math.hypot(x-eye.position.x,z-eye.position.z);
    if(distance>82||(observed&&!primary&&distance>35))continue;
    const p=new T.Vector3(x,primary?2.1+primaryLift:1.36,z).project(eye);
    if(Math.max(Math.abs(p.x),Math.abs(p.y),Math.abs(p.z))>=1)continue;
    labels.push({e,x:(p.x+1)*width*.5,z:(1-p.y)*height*.5,distance,primary});
  }
  labels.sort((a,b)=>Number(b.primary)-Number(a.primary)||a.distance-b.distance);
  ctx.save();
  const taken=[];
  for(const {e,x,z,primary} of labels.slice(0,4)){
    if(x<34||x>width-34||z<65||z>height-152||
      taken.some(([a,b])=>Math.abs(x-a)<72&&Math.abs(z-b)<25))continue;
    const label=e.ref+'번 출구',w=68;
    ctx.fillStyle=primary?'#efbd74':'#101d21e8';
    ctx.beginPath();ctx.roundRect(x-w/2,z-11,w,22,4);ctx.fill();
    ctx.fillStyle=primary?'#202826':'#e9e4ce';
    ctx.textAlign='center';ctx.textBaseline='middle';ctx.font='bold 11px sans-serif';ctx.fillText(label,x,z+.6);
    taken.push([x,z]);
  }
  ctx.restore();
}
