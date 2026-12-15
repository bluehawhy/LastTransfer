import * as T from './vendor/three.module.min.js';

// Source: the PNGs bound by towerAssetPath in lib/ui/game_style.dart.
// Only the art/socket dimensions live here; combat stats are owned by Dart.
export const towerArt=Object.freeze({
  '경비 초소':       {sprite:'guard_outpost.png',      tint:0xc9cd83, height:1.32, socket:[1.05,.27,.16]},
  '산탄 포대':       {sprite:'shotgun_turret.png',     tint:0xc8c977, height:1.00, socket:[.78,.72]},
  '전자기 교란기':   {sprite:'em_disruptor.png',       tint:0xd0edaf, height:1.10, socket:[.86,.10]},
  '신호 감시탑':     {sprite:'signal_watchtower.png', tint:0xc4cd83, height:1.49, socket:[1.35,.23]},
  '선로 차단기':     {sprite:'track_barricade.png',   tint:0xcbcb7e, height:.85,   socket:[.52,.33]},
  '관통 포대':       {sprite:'piercing_cannon.png',   tint:0xd0df81, height:1.02, socket:[.79,.99]},
  '조명탄 발사대':   {sprite:'flare_launcher.png',    tint:0xffbd78, height:1.30, socket:[1.10,.37]},
});
export function bevel(){
  const s=new T.Shape();
  const nodes=[[-.42,-.5],[.42,-.5],[.5,-.42],[.5,.42],[.42,.5],[-.42,.5],[-.5,.42],[-.5,-.42]];
  s.moveTo(...nodes[0]);for(const p of nodes.slice(1))s.lineTo(...p);s.closePath();
  const g=new T.ExtrudeGeometry(s,{depth:.94,bevelEnabled:true,
    bevelThickness:.03,bevelSize:.024,bevelSegments:2,steps:1,curveSegments:1});
  g.translate(0,0,-.47);g.scale(.954,.954,1);return g;
}

// Age the opaque surfaces without changing the source palette. The detail
// is attached to the mesh and fades before it becomes subpixel noise.
export function weatherTowerSurface(mat,kind) {
  const before=mat.onBeforeCompile;
  const strength=kind==='concrete'?.42:kind==='cloth'?.23:.34;
  mat.onBeforeCompile=shader=>{
    before.call(mat,shader);
    shader.vertexShader='varying vec3 towerPoint; varying vec2 towerUV;\n'+shader.vertexShader.replace(
      '#include <begin_vertex>','#include <begin_vertex>\ntowerPoint=position; towerUV=uv;');
    shader.fragmentShader='varying vec3 towerPoint; varying vec2 towerUV;\n'+shader.fragmentShader.replace(
      '#include <color_fragment>',`#include <color_fragment>
      vec3 p=towerPoint;
      float grain=fract(sin(dot(floor(p*152.),vec3(51.,10.4,12.9)))*314.4);
      float e=length(fwidth(p))*127.;
      float n=sin(p.x*30.+p.z*11.)*sin(p.y*14.+p.x*9.);
      float stain=sin(27.*p.y+4.*sin(p.x*19.+p.z*12.))*sin(20.*p.x-16.*p.z);
      float streak=sin(72.*p.x+52.*p.z+3.*sin(p.z*9.))*sin(15.*p.y+p.x*2.);
      float rough=(.30*n+.20*stain+.18*streak+.27*(grain-.48)*(1.-smoothstep(.6,3.5,e)));
      float edge=1.-smoothstep(.009,.032,min(min(towerUV.x,1.-towerUV.x),min(towerUV.y,1.-towerUV.y)));
      diffuseColor.rgb*=1.+${strength.toFixed(2)}*(rough+.27*edge+.42*smoothstep(.46,.5,p.y));
      diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.17,.14,.106),smoothstep(.47,.94,streak*n)*.19);`);
  };
  mat.customProgramCacheKey=()=>('metro-tower-'+kind);
  return mat;
}
const stone=0xa9aaa0, seam=0x676b63, steel=0x676c69, rim=0x92938c, dark=0x363837;
const red=0x8c5f54, rust=0x79564f, brass=0x9b7950, khaki=0x9f916e, yellow=0xbf9952;

function beam(p, color,a,b,w,t=w,type='chamfer'){
  const [x,y,z]=a,[X,Y,Z]=b,dx=X-x,dy=Y-y,dz=Z-z,len=Math.hypot(dx,dy,dz);
  if(len>1e-5)p(type,color,(x+X)/2,(y+Y)/2,(z+Z)/2,w,t,len,Math.atan2(dx,dz),-Math.asin(dy/len));
}
function tuple(i,j,h,x=.39,z=.34){return [i*x,h,j*z];}

export function drawTowerModel(p,turn,name,light,detail=true) {
  const model=Object.hasOwn(towerArt,name)?name:'조명탄 발사대';
  const body=(...a)=>p('chamfer',...a),cub=(...a)=>p('box',...a),slab=(...a)=>p('stone',...a);
  const shaft=(...a)=>p('drum',...a), emit=(...a)=>p('light',...a),glass=(...a)=>p('glass',...a);
  const ends=[-1,1];
  const lamp=(x,y,z,r=.052)=>{
    shaft(dark,x,y-.023,z,r*1.43,.059,r*1.43);
    shaft(brass,x,y+.008,z,r*1.09,.022,r*1.09);
    emit(light,x,y+.036,z,r,.044,r);
  };
  const lens=(color,x,y,z,r)=>{
    shaft(rim,x,y,z,r*1.17,.046,r*1.17,0,Math.PI/2);
    shaft(dark,x,y,z+.026,r*.96,.013,r*.96,0,Math.PI/2);
      shaft(color,x,y,z+.036,r*.78,.011,r*.78,0,Math.PI/2);
      if(detail)shaft(0x688877,x,y,z+.044,r*.47,.008,r*.47,0,Math.PI/2);
  };
  function footing(w,d,h=.1){
    slab(stone,0,h*.33,0,w,h*.66,d);
    slab(seam,0,h*.82,0,w*.975,h*.36,d*.985);
    if(detail)for(const i of ends)for(const j of ends){
      const x=i*.385*w,z=j*.383*d;
      slab(0x918878,x,h*.43,z,w*.155,h*.8,w*.14);
      for(let a=0;a<3;a++)cub(0x777b4e,x+.033*a,h*.50,z-(a%2)*.032,.02,.019+a*.006,.058,.5*a);
    }
  }
  // This square concrete base and these four feet are shared by the two
  // source gun towers, just as in the original sprites.
  function mount(){
    footing(1.09,.99,.099);
    body(seam,0,.181,0,.52,.269,.50);
    shaft(dark,0,.343,0,.481,.145,.478);
    shaft(rim,0,.418,0,.499,.052,.492);
    for(const i of ends)for(const j of ends){
      const foot=tuple(i,j,.092,.45,.405), hub=tuple(i,j,.348,.237,.22);
      slab(stone,...foot,.206,.123,.192);
      beam(p,red,foot,hub,.154,.082);
      if(detail){
        beam(p,rim,[foot[0]+i*.061,.105,foot[2]],[hub[0]+i*.061,.351,hub[2]],.019,.026);
        shaft(dark,foot[0],.16,foot[2],.036,.021,.036);
      }
    }
    for(const side of ends){
      body(dark,0,.212,side*.256,.248,.124,.024);
      emit(light,0,.213,side*.273,.121,.021,.014);
    }
  }

  if(model==='경비 초소'){
    footing(1.30,1.10,.116);
    slab(stone,0,.198,.025,1.17,.183,1.00);
    body(dark,0,.539,.019,.706,.541,.637);
    for(const j of ends){
      body(steel,j*.312,.532,.021,.114,.518,.621);
      body(dark,j*.363,.62,.035,.045,.211,.437);
      for(let n=0;n<5;n++)cub(rim,j*.393,.552+n*.025,.05,.018,.011,.352);
      for(let n=0;n<4;n++)cub(rim,j*.353,.67+n*.043,.35,.062,.023,.026);
    }
    body(rim,0,.576,.347,.601,.314,.057);
    glass(0x839178,0,.596,.38,.516,.226,.015);
    cub(rim,0,.596,.397,.024,.233,.023);
    cub(rim,0,.48,.397,.537,.026,.023);
    body(red,0,.842,.015,.907,.122,.812);
    body(steel,0,.905,.005,.827,.032,.732);
    // Front concrete barriers, brown steel gate, and layered tan sandbags.
    for(const j of ends){
      slab(stone,j*.445,.206,.492,.284,.247,.222,0,-.21);
      for(let n=0;n<2;n++)cub(yellow,j*.415+n*.064,.218,.609,.039,.121,.012,0,0,-.34);
      for(let n=0;n<3;n++)for(let i=0;i<2;i++){
        if(!detail&&i===1)continue;
        p('sandbag',i===0?khaki:0xa3987a,j*(.48-.016*i),.315+i*.067,-.274+.257*n+.037*i,
          .222,.092,.278,0,0,(j+i)*.085);
        if(detail){
          p('sandbag',0x8c7e5e,j*(.48-.016*i),.342+i*.067,-.247+.257*n+.037*i,
            .179,.013,.199,0,0,(j+i)*.085);
        }
      }
    }
    body(red,0,.259,.54,.51,.253,.117,0,-.19);
    cub(dark,-.052,.275,.605,.28,.028,.013,0,-.19);
    for(let i=-1;i<=1;i++)cub(steel,i*.251,.936,-.316,.025,.091,.023);
    cub(steel,0,.985,-.315,.563,.025,.025);
    lamp(-.267,.917,-.25);
    shaft(dark,-.212,1.083,-.183,.019,.331,.019);
    shaft(dark,-.141,1.055,-.241,.015,.269,.015);
    turn(true);
    body(steel,.16,.978,.082,.163,.135,.168);
    shaft(steel,.16,1.05,.174,.246,.211,.247,0,Math.PI/2);
    lens(0xd0d1af,.16,1.05,.278,.231);
  }else if(model==='산탄 포대'||model==='관통 포대'){
    const twin=model==='산탄 포대';
    mount();turn(true);
    body(steel,0,.725,-.113,twin?.578:.487,.403,.547);
    body(red,0,.738,-.316,twin?.585:.497,.364,.156);
    body(rim,0,.921,-.069,.251,.064,.253);
    body(dark,0,.962,-.112,.212,.037,.152);
    for(const d of ends)for(let n=0;n<3;n++)cub(rim,d*(twin?.292:.247),.622+n*.094,-.134,.015,.016,.335);
    if(twin){
      for(const d of ends){
        const x=d*.147;
        shaft(dark,x,.78,.449,.134,.541,.134,0,Math.PI/2);
        shaft(steel,x,.78,.285,.165,.269,.165,0,Math.PI/2);
        shaft(rim,x,.78,.688,.148,.051,.148,0,Math.PI/2);
        shaft(0x171b1a,x,.78,.717,.087,.011,.087,0,Math.PI/2);
      }
    }else{
      body(steel,0,.79,.553,.314,.171,.869);
      body(rim,0,.864,.56,.277,.044,.83);
      body(dark,0,.788,.961,.345,.183,.054);
      shaft(0x1b1c1b,0,.79,.991,.104,.012,.104,0,Math.PI/2);
      for(const d of ends)emit(light,d*.16,.792,.559,.009,.039,.539);
    }
  }else if(model==='전자기 교란기'){
    footing(1.05,1.0,.105);
    body(red,0,.237,0,.57,.259,.507);
    shaft(steel,0,.383,0,.571,.085,.568);
    const coils=[[-.281,.16],[.26,.184],[.131,-.307]];
    for(const [x,z] of coils){
      body(steel,x,.225,z,.284,.318,.227);
      body(rim,x,.399,z,.232,.054,.205);
      shaft(dark,x,.63,z,.161,.448,.16);
      for(let n=0;n<(detail?9:5);n++){
        const y=.448+n*(detail?.04:.078);
        shaft(n%2?brass:0x846d50,x,y,z,.183,.024,.183);
      }
      shaft(rim,x,.816,z,.167,.072,.165);
      shaft(steel,x,.887,z,.096,.104,.095);
      emit(light,x,.933,z,.07,.035,.07);
    }
    for(let i=0;i<3;i++){
      const [x,z]=coils[i],[X,Z]=coils[(i+1)%3];
      let last=[x,.937,z];
      for(let j=1;j<=5;j++){
        const t=j/5,next=[x+(X-x)*t,.934+(j%2?1:-1)*.023*Math.sin(Math.PI*t),z+(Z-z)*t];
        beam(p,j%2?0xcce6b0:0xa7b8a2,last,next,.016,.016,'light');last=next;
      }
    }
    lamp(.131,1.015,-.307,.045);
  }else if(model==='신호 감시탑'){
    footing(.88,.81,.105);body(dark,0,.177,0,.61,.167,.568);
    emit(light,0,.184,.293,.185,.026,.02);
    for(const i of ends)for(const j of ends){
      slab(stone,...tuple(i,j,.063,.49,.438),.183,.125,.186);
      beam(p,steel,tuple(i,j,.116,.245,.206),tuple(i,j,1.028,.183,.16),.047);
      beam(p,rim,tuple(i,j,.133,.49,.438),tuple(i,j,.974,.181,.155),.015,.015,'box');
      for(let a=0;a<3;a++){
        const A=.231-a*.019,B=.211-a*.019,L=.213-a*.018,M=.192-a*.018;
        const y=.243+a*.224;
        beam(p,steel,[i*A,y,j*L],[-i*B,y+.211,j*M],.028,.028,'box');
        beam(p,steel,[i*A,y,j*L],[i*B,y+.211,-j*M],.028,.028,'box');
      }
    }
    body(red,0,1.064,0,.619,.093,.559);
    for(const j of ends)for(const y of [1.113,1.228]){
      cub(rim,0,y,j*.264,.60,.019,.021);cub(rim,j*.291,y,0,.018,.019,.543);
    }
    for(const j of ends)for(let i=-2;i<=2;i++){
      cub(rim,i*.13,1.166,j*.263,.017,.137,.017);
      cub(rim,j*.292,1.166,i*.112,.016,.138,.019);
    }
    turn(true);
    shaft(dark,0,1.165,-.037,.305,.155,.306);
    shaft(rim,0,1.258,-.037,.219,.055,.221);
    body(steel,0,1.383,.072,.617,.204,.104,0,-.12);
    body(rim,0,1.383,.122,.569,.171,.051,0,-.12);
    if(detail)for(let n=-3;n<=3;n++)cub(steel,n*.077,1.388,.154,.013,.157,.014,0,-.12);
  }else if(model==='선로 차단기'){
    footing(1.31,.748,.107);
    for(const d of ends){
      slab(stone,d*.51,.319,0,.247,.518,.388);
      body(steel,d*.514,.438,.038,.222,.271,.315);
      body(red,d*.466,.141,.225,.118,.173,.137);
      for(let i=0;i<2;i++)cub(i%2?dark:yellow,d*.508,.261+i*.061,.207,.124,.038,.015,0,0,-.38);
      body(rim,d*.492,.58,-.006,.211,.087,.305);
      lamp(d*.51,.634,.023);
      cub(steel,d*.175,.027,.55,.026,.052,.714);
      cub(rim,d*.175,.061,.553,.035,.016,.707);
    }
    for(let i=0;i<5;i++)cub(0x6b6154,0,.021,.269+i*.145,.601,.042,.051);
    slab(stone,0,.211,.272,.814,.312,.149,0,-.16);
    for(let j=-3;j<=3;j++)cub(j%2?0x776e59:dark,j*.107,.181,.353,.052,.213,.022,0,-.16,-.19);
    for(const y of [.424,.58]){
      body(rim,0,y,-.012,.891,.083,.052);
      for(let j=-3;j<=3;j++)cub(j%2?0x9c9985:red,j*.109,y,.021,.101,.062,.018,0,0,-.23);
    }
  }else{
    footing(1.15,.906,.112);
    body(red,0,.215,0,.811,.273,.665);
    body(steel,0,.378,-.028,.562,.101,.499);
    for(const x of [-.386,-.251])for(const z of [.174,.342]){
      shaft(rust,x,.256,z,.122,.291,.122);
      for(const y of [.14,.33,.407])shaft(rim,x,y,z,.131,.023,.13);
    }
    for(const d of ends)for(let j=-1;j<=1;j++){
      cub(rim,d*.488,.28,j*.274,.023,.232,.028);
      cub(rim,d*.489,.388,0,.022,.023,.579);
    }
    lamp(.375,.446,-.269);
    turn(true);
    for(const x of ends)beam(p,steel,[x*.166,.383,.181],[x*.154,.699,-.049],.098,.099);
    body(rim,0,.605,.019,.357,.298,.312,0,-.39);
    // One tilted flare housing, never four upright tubes.
    shaft(steel,0,.838,.168,.233,.574,.231,.0,.59);
    shaft(rim,0,1.045,.305,.252,.094,.253,.0,.59);
    shaft(rust,0,.913,.218,.247,.063,.248,0,.59);
    shaft(brass,0,1.076,.335,.218,.054,.218,0,.59);
    p('round',0xdd9a61,0,1.113,.349,.191,.094,.182);
    emit(light,0,1.151,.383,.09,.039,.081);
  }
  turn(false);
}
