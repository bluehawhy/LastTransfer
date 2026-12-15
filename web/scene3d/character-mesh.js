import * as T from './vendor/three.module.min.js';

// Original metro characters, in normalized bind-pose coordinates.
// Y up, +Z forward. Large surfaces use closed contour lofts, then share a
// single vertex-colored skin mesh. Narrow details are also bound to the rig.
export const joints=[
  [-1,0,.583,0],  // 0 pelvis
  [0,0,.708,0],   // 1 spine
  [1,0,.846,0],   // 2 chest
  [2,0,.974,0],   // 3 neck/head
];
for(const side of [-1,1]) {
  const i=joints.length;
  joints.push([2,side*.164,.904,0],[i,side*.164,.714,0],[i+1,side*.164,.552,0],
    [0,side*.081,.567,0],[i+3,side*.081,.317,0],[i+4,side*.081,.071,0]);
}

const palettes=[
  {
    skin:0xbcae95, cheek:0x8b8571, hollow:0x64594c, hair:0x332e2b,
    upper:0x4c6466, fold:0x879090, inner:0xc0ae91, pants:0x41434a,
    trim:0xe1bf85, boot:0x3b4249, sole:0x555751, eye:0xc9d14c,
  },
  {
    skin:0xb0b6a1, cheek:0x6c8072, hollow:0x484641, hair:0x3d4747,
    upper:0x456779, fold:0x718895, inner:0x3e484e, pants:0x3c4b53,
    trim:0xd2a766, boot:0x232d36, sole:0x626260, eye:0x85e7df,
  },
  {
    skin:0xcfa28e, cheek:0x9a786a, hollow:0x514347, hair:0x433a39,
    upper:0x68545d, fold:0x867780, inner:0x515762, pants:0x484851,
    trim:0xe9a260, boot:0x34343c, sole:0x636068, eye:0xffb262,
  },
];

class Sculpt {
  constructor(detail){this.detail=detail;}
  p=[]; indices=[]; c=[]; ji=[]; jw=[]; tags=[];
  surface=0;
  color=new T.Color();

  vertex(x,y,z,color,b,other=b,blend=0,value=1) {
    const id=this.p.length/3;
    this.p.push(x,y,z);
    this.color.setHex(color);
    const fleck=Math.sin(x*278.3+y*519.7-z*97.11+id*.147)*.084;
    const weave=((id*7)%13-6)*.006;
    const skin=this.surface===1;
    const tone=skin ? 1+.038*Math.sin(37*x+19*y-31*z)+.018*Math.sin(143*z-69*y) : 1+fleck+weave;
    const tint=value*tone;
    this.tags.push(this.surface);
    this.c.push(this.color.r*tint,this.color.g*tint,this.color.b*tint);
    this.ji.push(b,other,0,0);
    this.jw.push(1-blend,blend,0,0);
    return id;
  }

  // Elliptical garment/body cross-sections, with knit/ripple modulation and
  // smooth interpolated normals around the circumference. Two bones at
  // elbows, waists, and knees let the cloth bend instead of gapping.
  loft(n,rows,defaultColor,bone,{fold=0, contour}={}) {
    if(!this.detail)n=Math.max(5,Math.round(.77*n));
    const start=this.p.length/3;
    rows.forEach(([cx,y,cz,rx,rz,b=bone,other=b,w=0,color=defaultColor],r)=>{
      for(let j=0;j<n;j++){
        const a=j/n*Math.PI*2, u=Math.sin(a),v=Math.cos(a);
        const f=1+fold*(.57*Math.sin(a*5+r*.98)+.43*Math.sin(a*9-r*.8));
        let x=cx+rx*u*f,z=cz+rz*v*f,yy=y;
        if(contour) [x,yy,z]=contour(x,y,z,u,v,r);
        this.vertex(x,yy,z,color,b,other,w,.96+.079*v+.045*u*Math.sin(r));
      }
    });
    for(let r=1;r<rows.length;r++)for(let j=0;j<n;j++){
      const a=start+(r-1)*n+j,b=start+(r-1)*n+(j+1)%n;
      this.indices.push(a,b,a+n,b,b+n,a+n);
    }
    for (const [r,flip] of [[0,false],[rows.length-1,true]]) {
      const [x,y,z,,,,b=bone,w=0,c=defaultColor]=rows[r];
      const a=start+r*n, mid=this.vertex(x,y,z,c,rows[r][5]??bone,b,w);
      for(let j=0;j<n;j++) {
        const next=a+(j+1)%n;
        if(flip)this.indices.push(mid,a+j,next);
        else this.indices.push(mid,next,a+j);
      }
    }
  }

  blob(x,y,z,rx,ry,rz,color,b,n=7,rings=4,w=0) {
    const rows=[];
    for(let i=0;i<=rings;i++){
      const a=Math.PI*(i/rings-.5), h=Math.max(.008,Math.cos(a));
      rows.push([x+w*Math.sin(a),y+Math.sin(a)*ry,z,rx*h,rz*h]);
    }
    this.loft(n,rows,color,b);
  }

  // Beveled straps, buckles and armored plates: no block character limbs.
  plate(x,y,z,rx,ry,rz,color,b,slope=0) {
    const previous=this.surface;
    this.surface=2;
    this.loft(8,[[x-slope*.88,y-ry,z,rx*.63,rz*.76],
      [x-slope,y-ry*.77,z,rx,rz],[x+slope,y+ry*.77,z,rx,rz],
      [x+slope*.88,y+ry,z,rx*.63,rz*.76]],color,b);
    this.surface=previous;
  }

  strip(color,b,points,r=.005) {
    for(let i=1;i<points.length;i++){
      const [au,av,aw]=points[i-1],[bu,bv,bw]=points[i];
      const a=new T.Vector3(au,av,aw), v=new T.Vector3(bu,bv,bw).sub(a);
      if(v.lengthSq()<1e-10)continue;
      const q=new T.Quaternion().setFromUnitVectors(new T.Vector3(0,1,0),v.clone().normalize());
      const start=this.p.length/3;
      for(const at of [0,1])for(let j=0;j<4;j++){
        const t=2*Math.PI*j/4;
        const p=new T.Vector3(r*Math.sin(t),0,r*Math.cos(t)).applyQuaternion(q).addScaledVector(v,at).add(a);
        this.vertex(p.x,p.y,p.z,color,b);
      }
      for(let j=0;j<4;j++){
        const k=(j+1)%4;
        this.indices.push(start+j,start+k,start+j+4,start+k,start+k+4,start+j+4);
      }
    }
  }

  mesh() {
    const geometry=new T.BufferGeometry();
    for (const [name,data,size] of [['position',this.p,3],['color',this.c,3],['skinWeight',this.jw,4],['surfaceTag',this.tags,1]])
      geometry.setAttribute(name,new T.Float32BufferAttribute(data,size));
    geometry.setAttribute('skinIndex',new T.Uint16BufferAttribute(this.ji,4));
    geometry.setIndex(this.indices);
    geometry.computeVertexNormals();
    return geometry;
  }
}

function head(s,c,kind) {
  const b=3, y=.976, wide=kind===2?1.09:1;
  const g=(v,center,spread)=>Math.exp(-(((v-center)/spread)**2));
  const rows=[
    [0,.001,.029,.025,.031],[0,.013,.026,.036,.044],[0,.026,.021,.051,.056],
    [0,.039,.017,.058,.060],[0,.051,.012,.063,.065],[0,.064,.009,.064,.067],
    [0,.076,.006,.062,.070],[0,.085,.005,.062,.071],[0,.095,.004,.063,.070],
    [0,.107,.000,.064,.067],[0,.124,-.005,.061,.061],[0,.141,-.011,.041,.045],
    [0,.151,-.015,.013,.024],
  ].map(([x,h,z,rx,rz],i)=>[x,y+h,z,rx*wide,rz,b,b,0,i<2?c.cheek:c.skin]);
  s.surface=1;
  s.loft(28,rows,c.skin,b,{contour(x,h,z,u,v){
    const face=Math.max(0,v)**5, rel=h-y, xAbs=Math.abs(x)/wide;
    const nose=(.014*g(rel,.071,.023)+.015*g(rel,.057,.009))*g(xAbs,0,.014);
    const philtrum=.004*g(rel,.041,.009)*g(xAbs,0,.017);
    const socket=.009*g(rel,.083,.010)*g(xAbs,.027,.011);
    const cheek=.006*g(rel,.066,.015)*g(xAbs,.039,.015);
    const brow=.006*g(rel,.096,.008)*g(xAbs,.023,.024);
    return [x,h,z+face*(nose+philtrum+cheek+brow-socket)];
  }});
  // Sculptural eye socket and lids share the face silhouette. Eye parts
  // sit behind the outer profile, instead of reading as protruding bulbs.
  const iris=kind===0?0x717455:kind===1?0x64746a:0x897454;
  for(const side of [-1,1]){
    const x=side*.026*wide, eyeY=y+.083+(side===1?.001:0);
    s.blob(side*.063*wide,y+.064,-.003,.010,.022,.012,c.skin,b,10,6);
    s.blob(side*.069*wide,y+.065,.004,.005,.012,.004,c.cheek,b,8,5);
    s.blob(x,eyeY,.065,.013,.005,.0048,c.hollow,b,12,5);
    s.blob(x+side*.001,eyeY,.0694,.009,.00325,.0013,0x8e8c79,b,12,5);
    s.blob(x-side*.0005,eyeY,.0707,.0032,.0033,.0008,iris,b,10,4);
    s.blob(x-side*.0005,eyeY,.0713,.00165,.0020,.0005,0x272824,b,8);
    s.strip(c.cheek,b,[[x-side*.011,eyeY+.001,.070],[x,eyeY+.0046,.0712],
      [x+side*.011,eyeY+.0011,.067]],.0014);
    s.strip(c.hair,b,[[side*.012,y+.098,.082],[side*.029,y+.100,.074],
      [side*.046,y+.094,.052]],.0019);
    s.blob(side*.008,y+.054,.095,.0038,.0021,.0017,c.hollow,b,9);
  }
  s.blob(.001,y+.035,.077,.014,.0027,.0024,0x5d4b48,b,12,5);
  s.blob(.002,y+.030,.077,.012,.0024,.0023,c.cheek,b,10,5);
  s.surface=0;
  // Cropped hair wraps crown and nape; tops stay visible at the isometric
  // angle, so each role uses a distinct hairline and shoulder silhouette.
  if(kind!==2){
    s.loft(20,[[0,y+.057,-.035,.06,.038],[0,y+.083,-.015,.067,.063],
      [0,y+.119,-.008,.067,.074],[0,y+.144,-.014,.058,.058],
      [0,y+.157,-.016,.026,.039],[0,y+.165,-.019,.003,.006]],c.hair,b,
      {fold:.081,contour(x,h,z,u,v,r){
        return [x,h+(r<=2?Math.max(v,0)*(.037-r*.009):0)+x*.11,z];
      }});
    for(let i=-2;i<=2;i++)
      s.strip(kind===0?0x71635a:0x6c7977,b,
        [[i*.015,y+.142,.021],[i*.014-.006,y+.157,-.002],[i*.012-.016,y+.15,-.038]],.0023);
  } else {
    // A broken work visor is raised above the forehead; eyebrows and the
    // face stay exposed. No insignia or third-party art.
    s.loft(16,[[0,y+.103,-.023,.068,.052],[0,y+.124,-.018,.071,.057],
      [0,y+.143,-.025,.064,.056],[0,y+.153,-.027,.034,.042]],0x504949,b,{fold:.07});
    s.plate(-.024,y+.121,.046,.049,.011,.043,0x74635b,b,-.004);
    s.plate(.031,y+.118,.048,.017,.01,.028,c.trim,b,-.003);
  }
}

function torso(s,c,kind) {
  const boss=kind===2, run=kind===0,w=boss?1.19:1;
  const rows=[
    [0,.501,-.015,.096,.073,0],[0,.555,-.01,.123,.087,0],
    [0,.621,-.014,.127,.084,0,1,.28],[0,.676,-.003,.12,.082,0,1,.67],
    [0,.731,.009,.127,.077,1,2,.2],[0,.786,.013,.137,.084,1,2,.5],
    [0,.842,.014,.152,.095,2],[0,.891,.01,.163,.095,2],
    [0,.923,.002,.137,.082,2],[0,.943,0,.09,.06,2],
    [0,.957,0,.052,.047,2,3,.44],
  ].map(([x,y,z,rx,rz,...bind])=>[x,y,z,rx*w,rz*w,...bind]);
  s.loft(20,rows,c.upper,2,{fold:.1,contour(x,y,z,u,v,r){
    const hem=r<2?.016*Math.sin(3*u+2*v):.004*Math.sin(u*12+r*.7);
    const sag=r===8||r===9?-Math.abs(u)*.018:0;
    return [x,y+hem+sag,z];
  }});
  s.surface=1;
  s.loft(12,[[0,.939,0,.052,.043,2,3,.36],[0,.971,.004,.041,.039,3],[0,1,.004,.034,.032,3]],c.skin,3);
  s.surface=0;
  for(const side of [-1,1]){
    s.strip(c.fold,2,[[side*.108*w,.913,.061],[side*.054*w,.896,.098],
      [side*.034*w,.934,.057],[side*.039*w,.951,.034]],.008);
    s.strip(c.fold,2,[[side*.142*w,.903,-.035],[side*.141*w,.874,-.06],
      [side*.105*w,.852,-.078]],.004);
  }
  s.strip(c.inner,2,[[0,.932,.069],[.018,.888,.106],[.006,.854,.113],
    [-.004,.797,.104]],run?.009:.0055);
  s.strip(c.fold,1,[[.006,.765,.105],[.014,.729,.096],[-.002,.69,.086]],.002);
  for(const side of [-1,1]){
    s.strip(c.fold,1,[[side*.098*w,.776,.07],[side*.104*w,.749,.065],
      [side*.105*w,.727,.058]],.0018);
    for(let z=0;z<3;z++){
      const yy=.806-z*.008;
      s.strip(c.inner,2,[[side*.091*w,yy,.085],[side*.103*w,yy-.004,.081]],.0014);
    }
  }
  if(run){
    s.blob(-.056,.779,-.099,.096,.138,.052,0x343d47,2,13,8,.02);
    s.strip(0x303942,2,[[.085,.909,.055],[.06,.87,.11],[-.056,.803,.117],[-.118,.771,.1]],.013);
    s.plate(.039,.853,.125,.019,.011,.009,c.trim,2,-.004);
    s.strip(0xa28964,2,[[.012,.833,-.133],[.008,.804,-.15],[-.011,.783,-.154]],.003);
    s.plate(-.08,.868,.099,.023,.018,.009,0xbdb3a1,2,.002);
  } else if(boss) {
    s.plate(0,.856,.076,.12,.078,.047,0x2c333e,2);
    for(const side of [-1,1]){
      s.plate(side*.08,.83,.115,.069,.043,.021,0x815f53,2,side*-.014);
      s.plate(side*.083,.847,.132,.047,.007,.01,c.trim,2,side*.006);
      s.plate(side*.076,.857,-.115,.049,.101,.057,0x5b5c63,2,side*.014);
      s.strip(0x564f4f,2,[[side*.121,.925,-.081],[side*.158,.914,.002],
        [side*.125,.889,.089],[side*.09,.871,.119]],.02);
      s.strip(c.trim,2,[[side*.063,.91,-.166],[side*.077,.864,-.175],
        [side*.069,.805,-.167]],.007);
    }
    s.blob(0,.845,.145,.024,.023,.013,0xf29b62,2);
    for(let i=0;i<3;i++)s.plate(0,.697+i*.044,.093,.071,.02,.025,c.inner,i===0?1:2);
    s.loft(18,[[0,.579,-.007,.156,.096],[0,.591,-.007,.165,.102],
      [0,.615,-.004,.159,.1],[0,.62,-.004,.145,.098]],0x3c444e,0);
    s.plate(0,.598,.103,.038,.02,.015,0x877c71,0);
    for(const side of [-1,1]){
      s.plate(side*.13,.605,.058,.039,.055,.031,0x565d66,0,side*.006);
      s.plate(side*.1,.622,.088,.023,.006,.012,c.trim,0);
    }
  } else {
    for(const side of [-1,1]){
      s.strip(c.trim,2,[[side*.078,.909,-.048],[side*.105,.916,.021],
        [side*.10,.88,.089],[side*.094,.82,.099]],.008);
      s.plate(side*.077,.813,-.091,.041,.071,.024,0x344a53,2);
    }
    s.plate(0,.894,.094,.028,.043,.027,0x37464e,2,-.009);
  }
}

function limbs(s,c,kind) {
  const boss=kind===2, crawler=kind===1;
  for(const side of [-1,1]){
    const [arm,fore,palm,thigh,shin,foot]=side<0?[4,5,6,7,8,9]:[10,11,12,13,14,15];
    const x=side*.164, leg=side*.081, w=boss?1.31:1;
    s.loft(12,[
      [x,.543,.005,.04*w,.027*w,palm],[x,.582,.001,.041*w,.033*w,fore,palm,.15],
      [x+side*.004,.63,-.003,.047*w,.044*w,fore],[x,.683,0,.046*w,.045*w,fore,arm,.20],
      [x-side*.002,.714,0,.043*w,.042*w,fore,arm,.5],
      [x,.752,0,.052*w,.052*w,arm,fore,.18],[x,.784,0,.061*w,.054*w,arm],
      [x-side*.005,.838,0,.064*w,.063*w,arm],[x-side*.008,.888,0,.068*w,.071*w,arm],
      [x-side*.018,.919,0,.043*w,.051*w,arm,2,.16],[x-side*.022,.934,-.002,.017*w,.031*w,arm,2,.34],
    ],c.upper,arm,{fold:.13});
    s.loft(12,[[x,.521,.004,.041*w,.03*w,palm],
      [x,.547,.002,.042*w,.035*w,palm],[x,.568,.001,.046*w,.034*w,fore,palm,.35],
      [x,.591,.002,.041*w,.029*w,fore]],kind===0?c.skin:c.inner,fore,{fold:.06});
    s.surface=1;
    s.blob(x,.512,.008,.037*w,.041,.022*w,boss?c.cheek:c.skin,palm,12,6);
    for(let i=0;i<4;i++){
      const offset=(i-1.5)*.020*w, end=.434+(i===0?.012:i===3?.017:0);
      s.loft(6,[[x+offset,end,.048,.0058*w,.007*w],
        [x+offset,end+.013,.043,.010*w,.01*w],
        [x+offset,.48,.023,.011*w,.011*w],[x+offset,.498,.006,.010*w,.011*w]],
        kind===0?c.skin:c.cheek,palm,{fold:.05});
      s.blob(x+offset,end+.006,.053,.004*w,.006,.0017,0x978e7e,palm,8,4);
    }
    s.blob(x-side*.042*w,.494,.029,.012*w,.028,.012,c.skin,palm,10,5,side*.006);
    s.surface=0;
    if(kind!==0){
      s.plate(x+side*.017,.659,.034,.039*w,.067,.022,c.fold,fore,side*.008);
      s.plate(x+side*.013,.645,.054,.02,.007,.006,c.trim,fore,side*.004);
    }
    if(boss){
      s.plate(x+side*.021,.886,.013,.072,.071,.063,0x645b69,arm,-side*.012);
      s.plate(x+side*.055,.899,.038,.044,.038,.059,0x99817a,arm);
      s.plate(x+side*.049,.878,.084,.053,.019,.017,0x8d6143,arm);
      s.strip(0xd4a552,arm,[[x-side*.008,.9,.082],[x+side*.014,.893,.1],
        [x+side*.046,.886,.098]],.005);
      s.plate(x+side*.044,.81,.041,.033,.045,.024,0x495d67,arm);
      s.plate(x+side*.059,.903,.051,.029,.011,.052,c.trim,arm);
      s.plate(x+side*.006,.509,-.003,.042,.014,.027,c.fold,palm);
    }else if(crawler){
      s.strip(c.trim,arm,[[x-side*.04,.822,.046],[x,.824,.06],[x+side*.046,.827,.037]],.008);
    }
    s.loft(12,[
      [leg,.065,-.001,.038*w,.035*w,foot,shin,.34],
      [leg,.103,-.004,.051*w,.043*w,shin],
      [leg,.176,-.006,.05*w,.056*w,shin],
      [leg,.231,-.015,.059*w,.052*w,shin],
      [leg,.28,0,.055*w,.049*w,shin,thigh,.16],
      [leg,.316,.017,.062*w,.052*w,shin,thigh,.52],
      [leg,.369,-.003,.062*w,.056*w,thigh,shin,.14],
      [leg,.428,-.01,.064*w,.065*w,thigh],
      [leg-side*.009,.502,-.001,.065*w,.067*w,thigh,0,.14],
      [leg-side*.014,.556,-.001,.059*w,.067*w,thigh,0,.32],
      [leg-side*.02,.585,-.013,.045*w,.052*w,0],
    ],c.pants,thigh,{fold:.115});
    s.loft(12,[[leg,.003,.04,.043*w,.082*w],[leg,.014,.039,.048*w,.085*w],
      [leg,.026,.037,.048*w,.082*w],[leg,.055,.024,.045*w,.078*w],
      [leg,.079,.004,.036*w,.045*w],[leg,.12,0,.038*w,.037*w]],
      c.boot,foot,{contour(a,b,z,u,v,r){return [a,b+(r===3?v*-.009:0),z]}});
    s.loft(12,[[leg,.001,.042,.046*w,.085*w],[leg,.012,.039,.050*w,.088*w],
      [leg,.019,.037,.049*w,.084*w]],c.sole,foot);
    for(let i=0;i<3;i++)
      s.strip(c.fold,foot,[[leg-.022,.074-i*.006,.036+i*.015],
        [leg+.021,.072-i*.006,.044+i*.017]],.0029);
    if(kind!==0){
      s.plate(leg,.323,.061,.052*w,.051,.018,c.fold,shin);
      s.strip(c.trim,thigh,[[leg-side*.022,.412,.046],[leg,.421,.055],
        [leg+side*.025,.424,.052]],.005);
    }
  }
}

export function characterMesh(kind,variant=0,detail=false) {
  const s=new Sculpt(detail);
  const c=kind===0&&variant===1?{
    ...palettes[0],skin:0xb59f85,upper:0x7e665c,fold:0x9b8272,
    inner:0xacb7b8,pants:0x414851,hair:0x362e34,trim:0xacbec3,
  }:palettes[kind];
  torso(s,c,kind);
  limbs(s,c,kind);
  head(s,c,kind);
  return s.mesh();
}
