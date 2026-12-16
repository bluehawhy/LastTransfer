import * as T from './vendor/three.module.min.js';
import {stationConcourse} from './urban-props.js';
import {Kit, clamp} from './shapes.js';
import {makeDistrict} from './districts.js';
import {motionKernel} from './actors.js';
import {actorKit, Combat, towerPixels} from './combat.js';
import {StationView} from './station-view.js';
import {Surfaces} from './surfaces.js';
import {towerArt} from './checkpoint-tower.js';

const swatches = [0x79aee4,0x8ad588,0xf19854,0x89cddd,0xbd97ea,0xc9c178,0xf39497];
const css = value => '#'+value.toString(16).padStart(6,'0');

function railway(kit, world, view, colors, physical) {
  kit.start();
  const {x,z,scale,width,height}=view;
  const halfW=width/2+60, halfH=height/2+60;
  const bed=clamp(scale/world.meters*15,1.75,42);
  for (const [line, track, points] of world.routes) {
    const tunnel=track==='underground', raised=track==='elevated';
    const color=colors.get(line);
    const top=raised?bed*.26:1;
    let ax=(points[0]-x)*scale, az=(points[1]-z)*scale;
    for(let i=2;i<points.length;i+=2) {
      const bx=(points[i]-x)*scale, bz=(points[i+1]-z)*scale;
      const dx=bx-ax, dz=bz-az, len=Math.hypot(dx,dz);
      if(len<3 && i<points.length-2)continue;
      if (Math.min(ax,bx)<halfW && Math.max(ax,bx)>-halfW &&
          Math.min(az,bz)<halfH && Math.max(az,bz)>-halfH && len>.0001){
        const yaw=Math.atan2(dx,dz), mx=(ax+bx)/2, mz=(az+bz)/2;
        // Line-color guidance remains gameplay data, not a claim that every
        // straight chord lies on a surveyed rail. Physical steel/ballast is
        // in the OSM scene beneath this separate interaction overlay.
        if(physical){
          if(tunnel)kit.shape('subway',0x182b35,mx,1,mz,Math.min(bed,4),.35,len+.28,yaw);
          kit.shape('light',color,mx,1.3,mz,tunnel?.92:1.24,.16,len+.32,yaw);
          ax=bx;az=bz;
          continue;
        }
        kit.shape(tunnel?'subway':'box',tunnel?0x132932:0x373d3e,mx,top, mz,bed,1.7,len+.6,yaw);
        if(bed>5&&!tunnel) {
          for (const side of [-1,1]) {
            kit.shape('box',0xa9b3ac,mx+side*.21*bed*dz/len,top+1.5,
              mz-side*.21*bed*dx/len,bed*.059,1,len+.5,yaw);
          }
          const count=Math.min(Math.ceil(len/(bed*.39)),72);
          for(let j=0;j<count;j++) {
            const u=(j+.5)/count;
            const rx=ax+u*dx, rz=az+u*dz;
            if(Math.abs(rx)>halfW||Math.abs(rz)>halfH)continue;
            kit.shape('box',0x786455,rx,top+.8,rz,.76*bed,.48,.085*bed,yaw);
            if(raised && j%5===0)
              kit.shape('box',0x7a7870,rx,top*.5,rz,.9*bed,top,.12*bed,yaw);
          }
        }
        if (bed<5)kit.shape('light',color,mx,top+1.2,mz,tunnel?1.05:1.3,.25,len+.33,yaw);
        else for(const side of [-1,1]) {
          kit.shape('light',color,mx+side*.444*bed*dz/len,top+.98,
            mz-side*.444*bed*dx/len,Math.max(.62,.045*bed),.4,len+.2,yaw);
        }
      }
      ax=bx;az=bz;
    }
  }
  kit.end();
}

function stations(kit, world, live, view, district) {
  const {width,height,x,z,scale}=view;
  const labels=[];
  const ppm=scale/world.meters, size=clamp(46*ppm,8,102);
  const towerIds=new Map(live.towers.map(([id,name])=>[id,name]));
  kit.start();
  for(const [id,name,sx,sz,yaw,degree] of world.stations) {
    const px=(sx-x)*scale, pz=(sz-z)*scale;
    if(Math.abs(px)>width/2+90||Math.abs(pz)>height/2+110)continue;
    const target=id===world.target, selected=id===live.selected, built=towerIds.has(id);
    const origin=world.origins.includes(id);
    const hot=selected||target||origin||built;
    const glow=target?0xffc66a:origin?0xff7759:built?0x9bffb6:0xc7e5de;
    const h=size*(hot?1.15:1);
    const w=hot?Math.max(15,h):h;
    if (hot || size>10) {
      kit.shape('ring',selected?0xffefb5:glow,px,1,pz,w*1.26,w*1.26,w*1.26,0,Math.PI/2);
    }
    if (size<11&&!built) {
      kit.shape('light',glow,px,2,pz,hot?7:3,1,hot?7:3,Math.PI/4);
    } else if(!built) {
      if(id==='반월당'&&district.pilot?.state.active)kit.shape('light',glow,px,2,pz,8,1.2,8,Math.PI/4);
      else stationConcourse(kit,px,pz,-yaw,w,glow,hot);
    }
    labels.push({id,name,px,pz,origin,target,selected,built,glow,degree,
      rank:selected?6:target?5:built?4:origin?3:degree>2?2:1,
      lift:built?Math.max(towerPixels(ppm)*(towerArt[towerIds.get(id)]?.height??1.23),32):w*.57});
  }
  kit.end();
  return labels.sort((a,b)=>b.rank-a.rank);
}

function overlay(ctx, labels, view, district, {badges,occupied}) {
  const {width,height}=view;
  ctx.clearRect(0,0,width,height);
  const air=ctx.createLinearGradient(width*.21,0,width*.54,height);
  air.addColorStop(0,'#ffd29724');air.addColorStop(.5,'#c7dfef04');
  air.addColorStop(1,'#14294029');
  ctx.fillStyle=air;ctx.fillRect(0,0,width,height);
  const fade=ctx.createRadialGradient(width*.49,height*.47,width*.11,width*.51,height*.46,
    Math.hypot(width,height)*.63);
  fade.addColorStop(0,'#08121b00');fade.addColorStop(1,'#0412198a');
  ctx.fillStyle=fade;ctx.fillRect(0,0,width,height);
  const forbidden=[[0,0,266,57],[0,height-55,65,height],[width-51,height-149,width,height],[width-116,height-48,width,height]];
  ctx.textBaseline='middle';ctx.textAlign='center';
  const ppm=view.scale/district.meters;
  for(const [l,t,r,b] of occupied)
    forbidden.push([l+width/2,t+height/2,r+width/2,b+height/2]);
  for(const [x,y,,w] of badges)
    forbidden.push([x+width/2-w/2,y+height/2-2,x+width/2+w/2,y+height/2+5]);
  const taken=[];
  function pill(x,y,label,fg,bg,bold=false) {
    ctx.font=(bold?'bold 12px':'11px')+' sans-serif';
    const w=ctx.measureText(label).width+14;
    const left=clamp(x-w/2,1,width-w-1);
    const box=[left,y-11,left+w,y+11];
    for(const [l,t,r,b] of [...forbidden,...taken])
      if(left+w>l&&left<r&&y-11<b&&y+11>t)return false;
    ctx.fillStyle=bg;ctx.beginPath();ctx.roundRect(left,y-10,w,20,5);ctx.fill();
    ctx.fillStyle=fg;ctx.fillText(label,left+w/2,y+.2);
    taken.push(box);
    return true;
  }
  for(const {px,pz,name,rank,origin,target,built,lift,glow} of labels){
    const x=px+width/2,y=pz+height/2;
    if(x<0||x>width||y<0||y>height)continue;
    if(rank<3&&ppm<.034&&taken.length>12)continue;
    const label=(target?'◆ ':origin?'▼ ':'')+name;
    const bg=target?'#ffe1a6':built?'#123d35f5':'#0b171eea';
    const color=target?'#1b2528':css(glow);
    const ly=y-lift-12;
    if(ly<15||!pill(x,ly,label,color,bg,rank>=3)){
      const below=y+(built?lift*.68+14:24);
      if(rank>=3 && below+13<height)pill(x,below,label,color,bg,true);
    }
  }
  for (const [x,y,f,w,color] of badges) {
    ctx.fillStyle='#10191a';ctx.fillRect(x+width/2-w/2-1,y+height/2-1,w+2,5);
    ctx.fillStyle=css(color);ctx.fillRect(x+width/2-w/2,y+height/2,f*w,3);
  }
  ctx.font='bold 11px sans-serif';ctx.textAlign='right';ctx.fillStyle=css(district.accent);
  ctx.shadowColor='#051116';ctx.shadowBlur=4;
  if(width>303)ctx.fillText(district.title,width-12,29);
  const status={loading:'도시 상세 불러오는 중',zoom:'확대하면 OSM 도시 상세 표시',
    unavailable:'도시 상세 사용 불가',outside:'도시 데이터 범위 밖'}[district.status];
  if(status){ctx.font='10px sans-serif';ctx.fillText(status,width-12,45);}

  ctx.font='10px sans-serif';ctx.fillStyle='#f2f7f8';ctx.textAlign='center';
  const credits=district.pilot?.state.active
    ?'© OpenStreetMap contributors · Overture Maps · 대구교통공사'
    :'© OpenStreetMap contributors';
  if(district.pilot?.state.active){
    ctx.textAlign='left';
    ctx.fillText(credits,47,height-9,Math.max(115,width-181));
  }else ctx.fillText(credits,width/2,height-10,Math.max(80,width-32));
  ctx.shadowBlur=0;
}

export async function createCity(host,world,fail) {
  const sample=await motionKernel();
  const renderer=new T.WebGLRenderer({antialias:true,alpha:false,powerPreference:'low-power'});
  renderer.autoClear=false;
  renderer.setClearColor(0x213035);
  const canvas=renderer.domElement, hud=document.createElement('canvas');
  const ctx=hud.getContext('2d');
  for(const layer of [canvas,hud]) {
    layer.style.cssText='position:absolute;inset:0;width:100%;height:100%;pointer-events:none';
    host.append(layer);
  }
  const lost=()=>fail(Error('WebGL context lost'));
  canvas.addEventListener('webglcontextlost',lost);
  const invalidate=()=>{dirty=true;};
  const surfaces=new Surfaces(invalidate);
  const district=makeDistrict(world,invalidate,surfaces);
  district.status='loading';
  district.meters=world.meters;
  const rails=new Kit().init(16000)
    .add('subway',4600,new T.BoxGeometry(),new T.MeshLambertMaterial({
      transparent:true, opacity:.38,depthWrite:false}));
  const stops=new Kit().init(3000), actors=actorKit(invalidate);
  const colors = new Map();
  for(const [name] of world.routes)if(!colors.has(name))colors.set(name,swatches[colors.size%swatches.length]);
  const combat=new Combat(world,sample);
  const eye=new T.OrthographicCamera(-1,1,1,-1,.1,20000);
  // Shear only height in screen space: ground points remain pixel-identical
  // to Flutter hit testing even while zooming, panning or following a unit.
  const tilt=.80;
  eye.position.set(0,8000*Math.cos(tilt),8000*Math.sin(tilt));
  eye.lookAt(0,0,0);
  // Cache static urban lighting and geometry. Zombies, tower animations,
  // targeting and the HUD remain live. Do not allocate a max-DPR target
  // on large monitors; the size cap also bounds GPU memory.
  const plate=new T.WebGLRenderTarget(1,1,{samples:2,colorSpace:T.SRGBColorSpace});
  const background=new T.Scene();
  background.background=plate.texture;
  const view={x:0,z:0,scale:0,width:0,height:0};
  let prev, current, previousPositions=new Map(), received=0;
  let dirty=true, stationKey='', labels=[], raf, ready, disposed=false, lastDraw=-Infinity;
  let lastPaint=-Infinity;
  let stationView, fieldKey='',inField=false;

  function draw(now) {
    if(disposed)return;
    raf=requestAnimationFrame(loop);
    if(!current||view.scale<=0||document.hidden)return;
    if(now-lastDraw<30)return;
    const width=host.clientWidth,height=host.clientHeight;
    if(!width||!height)return;
    if(view.width!==width||view.height!==height){
      const ratio=Math.min(window.devicePixelRatio||1,1.5);
      renderer.setPixelRatio(ratio);renderer.setSize(width,height,false);
      hud.width=Math.round(width*ratio);hud.height=Math.round(height*ratio);
      ctx.setTransform(ratio,0,0,ratio,0,0);
      Object.assign(view,{width,height});dirty=true;
      eye.left=-width*.5;eye.right=width*.5;
      eye.top=height*.5*Math.cos(tilt);eye.bottom=-eye.top;
      eye.updateProjectionMatrix();
    }
    const fraction=current.paused||!prev?1:clamp((now-received)/100,0,1);
    const time=prev?prev.clock+(current.clock-prev.clock)*fraction:current.clock;
    const key=current.selected+JSON.stringify(current.towers);
    const lens=JSON.stringify(current.field??null);
    if(lens!==fieldKey){dirty=true;fieldKey=lens;}
    if(!dirty&&key===stationKey&&lastPaint===time)return;
    lastDraw=now;lastPaint=time;
    if(current.field&&combat.byId.has(current.selected)){
      stationView??=new StationView(world,district,surfaces,actors,combat);
      stationView.draw(renderer,ctx,current,previousPositions,fraction,view,time,dirty);
      dirty=false;inField=true;stationKey=key;
      if(ready){const done=ready;ready=null;done();}
      return;
    }
    if(inField){stationView.leave(renderer);dirty=true;inField=false;}
    if(dirty) {
      district.status=district.update(view);
      const ratio=Math.min(renderer.getPixelRatio(),1720/Math.max(width,height),Math.sqrt(1474560/(width*height)));
      plate.setSize(Math.ceil(width*ratio),Math.ceil(height*ratio));
      renderer.setRenderTarget(plate);
      renderer.clear();
      renderer.render(district.scene,eye);
      renderer.setRenderTarget(null);
      railway(rails,world,view,colors,district.hasInfrastructure());
    }
    if(dirty||stationKey!==key){
      labels=stations(stops,world,current,view,district);
      stationKey=key;
    }
    dirty=false;
    const encounter=combat.draw(actors,current,previousPositions,fraction,view,time);
    renderer.clear();
    renderer.render(background,eye);
    // Gameplay objects remain readable, even where a game rail chord runs
    // through a real OSM building and when a tower is behind an apartment.
    for(const k of [rails,stops,actors]){
      renderer.clearDepth();renderer.render(k.scene,eye);
    }
    overlay(ctx,labels,view,district,encounter);
    if(ready){const done=ready;ready=null;done();}
  }
  function loop(now){try{draw(now);}catch(e){fail(e);}}
  return {
    start(onReady){ready=onReady;raf=requestAnimationFrame(loop);},
    frame(next){
      if(!current||current.clock!==next.clock||current.paused!==next.paused){
        prev=current;
        previousPositions=new Map((prev?.units||[]).map(u=>[u[0],u]));
        received=performance.now();
      }
      combat.update(next,current);
      current=next;
    },
    camera(x,z,scale){Object.assign(view,{x,z,scale});dirty=true;},
    dispose(){
      disposed=true;cancelAnimationFrame(raf);
      canvas.removeEventListener('webglcontextlost',lost);
      stationView?.dispose(renderer);surfaces.dispose();
      plate.dispose();background.background=null;
      district.dispose();actors.characters.dispose();
      for(const k of [rails,stops,actors])k.dispose();
      renderer.dispose();
      renderer.forceContextLoss();
      canvas.remove();hud.remove();
    },
  };
}
