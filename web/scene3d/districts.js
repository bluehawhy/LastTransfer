import * as T from './vendor/three.module.min.js';
import {Kit, clamp, seedAt, texture, TAU} from './shapes.js';

// The skyline models are scenography, not geocoded POIs. The transport
// network and interaction plane come exclusively from the Flutter projection.
// Theme, street orientation, high-rise density, waterfront and skyline differ.
export const districts = {
  gwangju:     ['광주 · 무등 산록',  0xfecf77, 0x899381, 0x778575,   .17, .66, 'stadium', 'woodland'],
  daejeon:     ['대전 · 엑스포',   0x8cfcf2, 0x76959d, 0x8ba0a7,  -.32, .88, 'expo',    'river'],
  'busan-city':['부산 · 광안 해안', 0xffb782, 0x7191a4, 0x9196a0,   .45, .95, 'span',    'coast'],
  daegu:       ['대구 · 달구벌',    0xffad6b, 0xa99a88, 0xad8f77,  -.24, .80, 'needle',  'valley'],
  incheon:     ['인천 · 송도 수로', 0x8ce8ff, 0x839ca9, 0x8da8c6,   .64, 1.1, 'sail',    'canal'],
  'seoul-city':['서울 · 남산',     0xfcacaa, 0x9394a6, 0x929eb6,  -.41, 1.2, 'namsan',  'hangang'],
  busan:       ['부산권 · 부두',    0xffcf70, 0x78979f, 0x819590,  -.18, .67, 'cranes',  'port'],
  capital:     ['수도권 · 스카이',  0xbec0ff, 0x8592a2, 0x92a5ac,   .32, 1.3, 'spire',   'metro'],
};

function streets(ctx, n) {
  const rand=seedAt(10, 7, 2);
  ctx.fillStyle='#5c6264';
  ctx.fillRect(0,0,n,n);
  ctx.fillStyle='#262b30';
  ctx.fillRect(0,0,n,78);
  ctx.fillRect(0,0,78,n);
  ctx.fillStyle='#948e7a';
  ctx.fillRect(79,79,n-82,3);
  ctx.fillRect(79,79,3,n-82);
  ctx.fillStyle='#b88a57';
  for (let i=120;i<n;i+=30) {
    ctx.fillRect(i,38,18,2);ctx.fillRect(38,i,2,18);
  }
  ctx.fillStyle='#b0b5a8';
  for(let i=5;i<78;i+=9) {
    ctx.fillRect(i,83,5,21);ctx.fillRect(83,i,21,5);
  }
  for(let i=0;i<8000;i++) {
    ctx.fillStyle=rand()<.5?'#efdea217':'#09090732';
    ctx.fillRect(rand()*n,rand()*n,1+rand()*4,1+rand()*3);
  }
}
function facade(ctx,n) {
  ctx.fillStyle='#83898a';ctx.fillRect(0,0,n,n);
  const rand=seedAt(14,6,3);
  for(let y=0;y<n;y+=16) {
    ctx.fillStyle='#bdc7c7';ctx.fillRect(0,y,n,2);
    for(let x=0;x<n;x+=16) {
      ctx.fillStyle=rand()<.13?'#ffd08a':rand()<.45?'#405465':'#293640';
      ctx.fillRect(x+3,y+3,10,9);
    }
  }
}

function buildLandmark(k, style, x, z, r, c) {
  const part=(type,color,X,Y,Z,w,h,d,yaw=0,pitch=0,roll=0)=>
    k.shape(type,color,x+X*r,Y*r,z+Z*r,w*r,h*r,d*r,yaw,pitch,roll);
  const cable=(a,b,w=.012,color=0xeee0c2)=>k.beam('box',color,
    x+a[0]*r,a[1]*r,z+a[2]*r,x+b[0]*r,b[1]*r,z+b[2]*r,w*r);
  const steel=0x738494, bone=0xdecab0;
  if (style==='span'||style==='sail') {
    part('box',steel,0,.22,0,2.8,.08,.22);
    part('light',c,0,.25,.11,2.78,.014,.014);
    for(const side of [-1,1]) {
      for(const y of [-1,1]) {
        part('box',bone,side*.56,.44,y*.12,.055,.88,.055,0,0,style==='sail'?side*.12:0);
      }
      part('box',steel,side*.56,.78,0,.06,.08,.28);
      for(let i=0;i<=6;i++){
        const t=i/6;
        if(style==='sail') {
          for(const j of [-1,1])cable([side*.61,.84,.1],[side*.56+j*t*.57,.25,.1]);
        } else {
          const h=.34+.5*t*t;
          cable([side*t*.56,.25,.1],[side*t*.56,h,.1],.009);
          if(i)cable([side*t*.56,h,.1],[side*(i-1)/6*.56,.34+.5*((i-1)/6)**2,.1]);
        }
      }
      cable([side*.56,.84,.1],[side*1.34,.25,.1]);
    }
  } else if(style==='stadium') {
    part('drum',steel,0,.08,0,1.55,.16,.99);
    part('drum',0x396856,0,.18,0,1.32,.04,.77);
    for(let i=0;i<26;i++){
      const t=TAU*i/26;
      part('box',i%4===0?c:bone,Math.sin(t)*.7,.2+.03*Math.cos(2*t),Math.cos(t)*.44,
        .18,.065,.15,t,.28);
    }
    for(const sx of [-1,1])for(const sz of [-1,1]) {
      part('box',steel,sx*.61,.32,sz*.39,.023,.64,.023);
      part('light',c,sx*.61,.66,sz*.39,.17,.07,.025);
    }
  } else if(style==='cranes') {
    for(const side of [-1,1]) {
      for(const dx of [-.18,.18])
        part('box',0xe99548,side*.6+dx,.33,0,.055,.68,.09,0,0,dx*.48);
      part('box',0xe99548,side*.6,.8,0,.04,.46,.07);
      part('box',c,side*.6+.14,.66,0,1,.075,.09);
      cable([side*.6,1,0],[side*.6+.62,.66,0]);
      cable([side*.6,1,0],[side*.6-.34,.66,0]);
      cable([side*.6+.4,.66,0],[side*.6+.4,.23,0]);
      part('box',0xc55546,side*.6+.4,.19,0,.25,.11,.12);
    }
  } else if(style==='spire') {
    for(let i=0;i<15;i++) {
      const w=.39*(1-.7*i/15);
      part('box',i%3===0?bone:0x7299b5,.045*i/15,.06+i*.11,0,w,.12,w,.034*i);
      part('light',c,w*.37,.1+i*.11,w*.32,.018,.095,.012);
    }
  } else {
    const expo=style==='expo', h=expo?.66:1.05;
    part('drum',steel,0,.06,0,.47,.12,.47);
    part('drum',bone,0,h/2,0,.095,h,.095);
    for(let i=0;i<(expo?5:3);i++){
      const w=expo?.42:style==='needle'?.36-i*.048:.32;
      part('drum',i%2?steel:bone,0,h+i*.055,0,w,.055,w);
      part('light',c,0,h+i*.055+.03,w*.43,w*.5,.016,.024);
    }
    if (expo)for(let i=0;i<3;i++)part('ring',i===0?c:0xff695a,0,.7,0,.9,.9,.9,0,.6+i*.54,.6);
    if(style==='needle')for(const sign of [-1,1])cable([sign*.23,0,0],[0,.88,0],.032,steel);
    part('drum',0xe2e4d7,0,h+.3,0,.025,.55,.025);
    part('light',0xff6642,0,h+.58,0,.045,.036,.045);
  }
}

export function makeDistrict(world) {
  const [title,accent,ground,wall,angle,density,landmark,kind] = districts[world.region];
  const kit = new Kit().init(4800);
  const districtTexture=texture(512,streets);
  kit.add('floor',1,new T.BoxGeometry(),new T.MeshLambertMaterial({map:districtTexture}));
  kit.add('block',1800,new T.BoxGeometry(),new T.MeshLambertMaterial({map:texture(128,facade)}));
  const target = world.stations.find(s=>s[0]===world.target);
  const signature = Object.keys(districts).indexOf(world.region)+1;
  const cos=Math.cos(angle), sin=Math.sin(angle);
  const wallColor = new T.Color(wall);
  function update({x,z,scale,width,height}) {
    kit.start();
    const ppm=scale/world.meters;
    // Stable metre grids at each zoom tier; batches only cover visible blocks.
    const cell = 104 * ppm * Math.max(1, 2**Math.ceil(Math.log2(54/(104*ppm))));
    const span = Math.ceil(Math.hypot(width,height)*.5/cell)+2;
    const cx=x*scale, cz=z*scale;
    const gx=(cx*cos-cz*sin)/cell, gz=(cx*sin+cz*cos)/cell;
    const mx=Math.floor(gx), mz=Math.floor(gz);
    const screen=(i,j)=>[(i*cos+j*sin)*cell-cx,(-i*sin+j*cos)*cell-cz];
    const [bx,bz]=screen(mx,mz);
    const n=2*span;
    districtTexture.repeat.set(n,n);
    kit.shape('floor',ground,bx,-1,bz,cell*n,2,cell*n,angle);
    const size=Math.min(cell,144);
    const lx=(target[2]-x)*scale+clamp(290*ppm,48,280);
    const lz=(target[3]-z)*scale-clamp(200*ppm,56,205);
    const lr=clamp(194*ppm,22,134);
    for(let i=mx-span;i<mx+span;i++)for(let j=mz-span;j<mz+span;j++){
      const [px,pz]=screen(i+.57,j+.57);
      if(Math.abs(px)>width/2+cell||Math.abs(pz)>height/2+cell*2)continue;
      const rand=seedAt(i,j,signature);
      const smooth=Math.sin(i*.21+signature)+Math.cos(j*.19);
      const id=kind==='river'||kind==='hangang'||kind==='metro'?j:i;
      const offset=kind==='river'||kind==='hangang'||kind==='metro'?i:j;
      const shore=id-2*Math.sin(offset*.24+signature);
      const delta=shore-17*Math.round(shore/17);
      const water=kind==='valley'?Math.abs(delta)<.64:
        kind==='woodland'?false:kind==='coast'||kind==='port'?Math.abs(delta)<2.7:
        kind==='canal'?i%9===0:Math.abs(delta)<(kind==='hangang'?2.2:1.2);
      if(water){
        kit.shape('box',0x28546a,px,.4,pz,cell*1.005,1.2,cell*1.005,angle);
        for(let r=0;r<4;r++)
          kit.shape('light',0x6295a2,px+(rand()-.5)*cell,1.2,pz+(rand()-.5)*cell,.10*cell,.5,.55,angle);
        continue;
      }
      const hill=kind==='woodland'?smooth<-.23:kind==='valley'?smooth<-.9:smooth<-1.58;
      if ((hill && rand()<.47) || rand()<.11) {
        kit.shape('box',0x263e34,px,1,pz,cell*.81,2,cell*.81,angle);
        for(let r=0;r<6;r++){
          const dy=rand()*.12+.07;
          kit.shape('round',rand()>.5?0x415643:0x5c684b,px+(rand()-.5)*cell*.68,dy*size*.4,
            pz+(rand()-.5)*cell*.68,size*dy,size*dy*1.45,size*dy);
        }
        continue;
      }
      if(Math.abs(px-lx)<lr*.77 && Math.abs(pz-lz)<lr*.65)continue;
      const plots=cell>80?4:2;
      for(let a=0;a<plots;a++) {
        const sx=(a%2?1:-1)*.191;
        const sz=plots===4?(a>1?1:-1)*.19:0;
        const [ax,az]=screen(i+.575+sx,j+.57+sz);
        const w=(.23+rand()*.116)*cell, d=(.23+rand()*.11)*cell*(plots===2?1.86:1);
        const high=rand()**2, h=size*(.072+.32*high)*density;
        if (kind==='port'&&rand()<.48) {
          for(let q=0;q<3;q++)kit.shape('box',[0xa65938,0x285c69,0x8d7750][q],
            ax,cell*.05,az+(q-1)*cell*.086,w,cell*.10,cell*.074,angle);
          continue;
        }
        kit.shape('box',0x23292a,ax+h*.21,.35,az-h*.15,w+h*.22,.5,d+h*.2,angle);
        kit.shape('block',wallColor.clone().multiplyScalar(.88+rand()*.78),ax,h*.5,az,w,h,d,angle);
        kit.shape('box',wall,ax,h+.3,az,w*1.025,1,d*1.025,angle);
        if(cell>47) {
          kit.shape('box',0x576368,ax+w*.15,h+size*.03,az,w*.39,size*.06,d*.42,angle);
          kit.shape('box',0x657076,ax-w*.23,h+size*.015,az,w*.17,size*.03,d*.22,angle);
          if(high>.83)kit.shape('light',accent,ax,h+size*.063,az,1.5,1.5,1.5);
        }
      }
      if(cell>100){
        const [carX,carZ]=screen(i+.04,j+rand()*.6+.27);
        kit.shape('box',rand()<.6?0x9b6a41:0x89969c,carX,1.5,carZ,cell*.036,cell*.027,cell*.08,angle);
        kit.shape('box',0x293342,carX,3,carZ,cell*.03,cell*.022,cell*.04,angle);
      }
    }
    buildLandmark(kit,landmark,lx,lz,lr,accent);
    kit.end();
  }
  return {kit, update, title, accent};
}
