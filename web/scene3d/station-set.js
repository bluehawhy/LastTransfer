import * as T from './vendor/three.module.min.js';
import {Kit,seedAt} from './shapes.js';

// An original gameplay apron aligned to the station tangent, not a measured
// replica. Exact station and surrounding city positions come from OSM.
export function stationSet(surfaces) {
  const root=new T.Group(),ground=new T.Group(),kit=new Kit().init(4608), signs=[];
  const b=(...a)=>kit.shape('box',...a), l=(...a)=>kit.shape('light',...a), d=(...a)=>kit.shape('drum',...a);
  const beam=(...a)=>kit.beam('box',...a);
  const steel=0x465258,zinc=0x8a9496,ink=0x243138,amber=0xb78c43,ceramic=0x7c827d;
  kit.scene.children.filter(o=>o.isLight).forEach(o=>o.removeFromParent());
  root.add(kit.scene,ground);kit.start();
  const materials=[],planes=[];
  function mat(kind,c,fallback,normal){
    const m=new T.MeshStandardMaterial({color:fallback,roughness:.69,metalness:.07});
    surfaces.apply(m,kind,c,normal);materials.push(m);return m;
  }
  const road=mat('asphalt',0xdbe2e9,0x46535a,.52);
  const paving=mat('pavers',0xc4cccd,0x536363,.43);
  const concrete=mat('concrete',0xa6aeb1,0x636263,.4);
  function floor(m,x,z,w,d,unit=4,ratio=1){
    const g=new T.PlaneGeometry(w,d),uv=g.getAttribute('uv');
    for(let n=0;n<4;n++)uv.setXY(n,uv.getX(n)*w/unit,uv.getY(n)*d*ratio/unit);
    const mesh=new T.Mesh(g,m);mesh.receiveShadow=true;
    mesh.rotation.x=-Math.PI/2;mesh.position.set(x,0,z);ground.add(mesh);planes.push(g);
  }
  floor(road,0,0,64,8.4);
  for(const side of [-1,1]){
    const z=side*11.8;
    floor(paving,0,side*6.86,64,5.32);floor(concrete,0,side*17.8,64,16.56,5,2);
    b(steel,0,4.78,z,43,.16,5.7);b(zinc,0,4.68,z-side*2.8,43,.21,.08);
    b(ink,0,4.53,z-side*2.76,43,.1,.19);
    for(let j=-8;j<=8;j++){
      const x=2.46*j;
      b(zinc,x,4.42,z,.07,.18,5.55);
      for(const a of [-1,1]){
        b(steel,x,4.28,z+a*1.6,2.45,.09,.18);
        l(0xdce6dc,x,4.22,z+a*1.6,1.89,.026,.057);
      }
      if(j%2===0){
        b(steel,x,2.15,z,.22,4.33,.32);b(zinc,x,.59,z,.31,1.18,.37);
        b(ink,x,.047,z,.67,.1,.63);b(amber,x,.81,z,.34,.16,.41);
        for(const a of [-1,1])beam(steel,x,3.05,z,x,4.35,z+a*2.44,.14);
        beam(zinc,x+.128,.06,z+.16,x+.128,4.23,z+.16,.048);
      }
    }
    for(let j=-126;j<=126;j++){
      const x=j*.172;
      b(j%7===0?zinc:steel,x,.56,z-side*2.77,j%7===0?.05:.014,1.1,.021);
      b(steel,x,.013,side*4.3,.069,.014,.214);
    }
    for(const h of [.12,.88,1.12])b(h>1?zinc:steel,0,h,z-side*2.77,43,.045,.055);
    for(const a of [-1,1]){
      b(zinc,0,.14,z+side*(4.2+a*.716),60,.08,.083);
      b(ink,0,.074,z+side*(4.2+a*.716),60,.123,.066);
    }
    for(let j=-45;j<=45;j++)b(0x605950,j*.65,.02,z+side*4.2,.215,.087,2.45);
    for(const y of [5.92,6.23])b(ink,0,y,z+side*4.2,61,.025,.026);
    for(let j=-2;j<=2;j++){
      const x=j*13.7;
      for(const a of [-1,1]){
        d(steel,x,3.66,z+side*(4.2+2.29*a),.155,7.29,.153);
        beam(steel,x,5.12,z+side*(4.2+2.29*a),x,7.14,z+side*(4.2+.96*a),.111);
      }
      b(steel,x,7.18,z+side*4.2,.165,.16,4.96);
      for(let i=0;i<5;i++)d(ink,x,6.72+i*.084,z+side*4.2,.125,.055,.12);
    }
    b(ink,0,.005,side*4.3,51,.009,.24);b(amber,0,.004,side*5.08,51,.008,.19);
    b(0xb2afa1,0,.003,side*4.91,51,.005,.05);
    for(let j=-8;j<=8;j++)b(0xa1a69c,j*3,.004,side*3.78,1.32,.005,.084);
    for(let j=-2;j<=2;j++){
      const x=j*8-2.7,q=z-side*1.69;
      b(ink,x,.74,q,1.4,1.49,.82);
      for(const a of [-1,1]){
        const u=x+a*.35;
        b(a<0?0x5e6c69:0x7d7468,u,.736,q-side*.418,.68,1.46,.048);
        for(let k=0;k<6;k++)b(ink,u,.266+k*.051,q-side*.445,.46,.017,.027);
        b(zinc,u+.213,.852,q-side*.451,.051,.19,.029);
        l(a<0?0xc0e5f2:0xf3ab72,u,1.321,q-side*.459,.1,.031,.02);
      }
      if(j){
        b(ceramic,x+3,.35,z-side*3.84,3.18,.7,.38);
        for(let i=-5;i<=5;i++)
          b(i%2===0?amber:ink,x+3+i*.267,.61,z-side*4.039,.259,.173,.014);
      }
    }
    const px=-side*2.58;
    const canvas=document.createElement('canvas');canvas.width=960;canvas.height=172;
    const map=new T.CanvasTexture(canvas);map.colorSpace=T.SRGBColorSpace;map.anisotropy=4;
    const g=new T.PlaneGeometry(5.8,1.04),material=new T.MeshBasicMaterial({map,toneMapped:false});
    const mesh=new T.Mesh(g,material);mesh.position.set(px,3.68,side*8.86);
    if(side>0)mesh.rotation.y=Math.PI;
    root.add(mesh);signs.push({canvas,map,g,material});
    b(ink,px,3.68,side*8.95,5.91,1.13,.15);
    for(const j of [-1,1])b(steel,px+j*1.87,4.31,side*8.97,.086,.38,.09);
  }
  // A parked evacuation train: windows, sliding doors and roof equipment
  // are geometry without an animation or any dependency on gameplay.
  for(let car=0;car<2;car++){
    const x=-7+car*18.5,z=-16;
    b(steel,x,.81,z,17.91,.68,2.48);
    b(0xaeb1a9,x,2.26,z,18,2.51,2.96);b(zinc,x,3.59,z,17.97,.204,2.65);
    b(0x2e4c53,x,1.63,z+1.492,18,.33,.026);
    for(const a of [-1,1]){
      b(ink,x+a*6.72,.52,z,2.34,.63,2.4);
      b(ceramic,x+a*4,3.8,z,3.72,.29,1.8);
    }
    for(let i=-5;i<=5;i++){
      const u=x+i*1.58;
      if(i%4===0){
        b(ink,u,2.19,z+1.49,1.43,2.26,.026);
        for(const a of [-1,1]){
          b(zinc,u+a*.353,2.19,z+1.515,.677,2.19,.025);
          b(0x31454a,u+a*.353,2.61,z+1.536,.516,.918,.024);
          b(0x648184,u+a*.353,1.63,z+1.549,.663,.32,.012);
        }
      }else{
        b(ink,u,2.62,z+1.495,1.409,1.13,.028);
        b(i%3?0x34484d:0x595942,u,2.62,z+1.523,1.29,1.025,.027);
        b(0x586f75,u,2.86,z+1.541,1.277,.278,.013);
        b(zinc,u+.24,2.59,z+1.548,.035,1.07,.029);
      }
    }
    for(let i=0;i<4;i++)b(0x777f7e,x,1.038+i*.095,z+1.506,17.95,.018,.018);
    for(let i=0;i<7;i++)b(ink,x+9.03+i*.067,2.28,z,.034,2.32,2.16);
  }
  const r=seedAt(16,9,92);
  for(let i=0;i<170;i++){
    const x=(r()-.5)*25,z=(r()-.5)*12;
    if(Math.hypot(x,z)<1.8)continue;
    const w=.018+r()**3*.115;
    b(i%4?0x4d4740:0x8e8d80,x,.007,z,w,.009,w*(.6+r()),r()*7);
  }
  d(0x686a63,0,.018,0,2.72,.035,2.72);d(ink,0,.042,0,2.43,.018,2.43);
  for(let i=0;i<40;i++){
    const a=i*Math.PI/20;
    b(i%4?0x939285:amber,1.89*Math.sin(a),.007,1.89*Math.cos(a),.18,.008,.051,a);
    if(i%5===0)d(zinc,1.23*Math.sin(a),.038,1.23*Math.cos(a),.035,.028,.035);
  }
  kit.end();
  for(const name of ['box','drum']){
    kit.batches[name].castShadow=true;kit.batches[name].receiveShadow=true;
  }
  return {root,ground,road,set(station,district){
    root.rotation.y=-station[4];
    for(const {canvas,map} of signs){
      const ctx=canvas.getContext('2d'),line='#'+district.accent.toString(16).padStart(6,'0');
      ctx.fillStyle='#132226';ctx.fillRect(0,0,960,172);
      ctx.fillStyle=line;ctx.fillRect(0,0,960,9);
      ctx.fillStyle='#668584';ctx.fillRect(12,19,128,141);
      ctx.fillStyle='#e3e3d3';ctx.textAlign='center';ctx.font='bold 87px sans-serif';
      ctx.fillText('↗',74,111);ctx.font='bold 65px sans-serif';
      ctx.fillText(station[1],448,86,560);ctx.font='bold 27px sans-serif';
      ctx.fillText('L A S T   T R A N S F E R',448,135);
      ctx.fillStyle=line;ctx.font='bold 37px sans-serif';ctx.fillText(district.title,819,73,212);
      ctx.fillStyle='#cad2c9';ctx.font='bold 26px sans-serif';ctx.fillText('대피 구역',819,123,212);
      map.needsUpdate=true;
    }
  },dispose(){
    for(const i of [...planes,...materials,kit])i.dispose();
    for(const s of signs){s.g.dispose();s.material.dispose();s.map.dispose();}
    root.clear();
  }};
}
