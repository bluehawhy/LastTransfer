import * as T from './vendor/three.module.min.js';

const steel=0x4b5351,zinc=0x8e9691,ink=0x283135,olive=0x777d66,ash=0x95978b;
export function bevel(){
  const s=new T.Shape();
  const nodes=[[-.42,-.5],[.42,-.5],[.5,-.42],[.5,.42],[.42,.5],[-.42,.5],[-.5,.42],[-.5,-.42]];
  s.moveTo(...nodes[0]);for(const p of nodes.slice(1))s.lineTo(...p);s.closePath();
  const g=new T.ExtrudeGeometry(s,{depth:.94,bevelEnabled:true,bevelThickness:.03,
    bevelSize:.024,bevelSegments:2,steps:1,curveSegments:1});
  g.translate(0,0,-.47);g.scale(.954,.954,1);return g;
}

// Field-only fictional metro equipment. Shapes attach to the real station
// and turn with combat; they do not encode a second targeting system.
export function fieldTower(p,turn,name,time,level,hp,light){
  const shell=(...a)=>p('chamfer',...a),m=(...a)=>p('box',...a);
  const d=(...a)=>p('drum',...a),emit=(...a)=>p('light',...a);
  const g=(...a)=>p('glass',...a);
  d(0x666961,0,.032,0,.914,.064,.914);d(steel,0,.068,0,.813,.026,.807);
  for(let i=0;i<16;i++){
    const a=i*Math.PI/8,S=Math.sin(a),C=Math.cos(a);
    d(zinc,.391*S,.083,.391*C,.024,.024,.024);
    if(i%4===0)m(0xb89d58,.445*S,.035,.445*C,.12,.018,.026,a);
  }
  shell(ink,0,.105,0,.696,.069,.614);
  shell(olive,0,.291,0,.629,.317,.536);
  shell(ash,0,.457,0,.649,.054,.57);
  for(const a of [-1,1]){
    m(ink,0,.279,a*.273,.575,.281,.021);
    shell(ash,-.125,.284,a*.287,.295,.258,.03);
    shell(olive,.162,.284,a*.287,.229,.257,.031);
    m(zinc,-.056,.33,a*.309,.015,.061,.016);
    m(ink,.07,.312,a*.311,.035,.119,.012);
    for(let i=0;i<7;i++)m(ink,.166,.185+i*.013,a*.313,.17,.007,.015);
    for(const x of [-.267,.257]){
      d(zinc,x,.391,a*.311,.016,.016,.019);m(steel,x,.173,a*.306,.024,.031,.016);
    }
    m(ink,a*.318,.279,0,.036,.252,.462);
    shell(olive,a*.341,.279,0,.019,.236,.43);
    for(let i=0;i<8;i++)m(ink,a*.358,.217+i*.014,.008,.017,.007,.311);
    m(zinc,a*.363,.356,0,.014,.014,.375);
    d(steel,a*.314,.18,.205,.062,.124,.061);d(zinc,a*.314,.249,.205,.071,.012,.071);
    for(let n=0;n<Math.min(level,5);n++)
      emit(hp<.28?0xbd5533:0xa0a565,a*.338,.394,n*.025-.05,.008,.007,.013);
  }
  d(ink,0,.499,0,.48,.077,.48);d(zinc,0,.545,0,.463,.024,.463);
  turn(true);
  if(name==='선로 차단기'){
    for(const a of [-1,1]){
      shell(steel,a*.372,.557,0,.14,.257,.24);d(zinc,a*.371,.695,0,.087,.025,.087);
    }
    shell(olive,0,.612,.012,.819,.098,.14);
    for(let n=-3;n<=3;n++)m(n%2?ink:0xab8e51,n*.109,.612,.085,.065,.093,.01,0,0,-.29);
  }else if(name==='전자기 교란기'||name==='신호 감시탑'){
    const y=name==='전자기 교란기'?.96:1.18;
    for(const a of [-1,1]){
      shell(olive,a*.156,.511+y*.207,0,.078,y-.49,.098,0,0,a*.19);
      m(zinc,a*.137,y-.106,0,.05,.116,.251);
    }
    d(ink,0,y-.084,0,.399,.104,.389);
    shell(ash,0,y,.03,.47,.119,.299,0,.28);
    g(0x58676b,0,y+.01,.184,.39,.084,.031);
    emit(light,0,y+.016,.202,.233,.015,.012);
    for(let i=0;i<6;i++)m(ink,(i-2.5)*.064,y-.033,-.113,.031,.05,.064);
  }else if(name==='조명탄 발사대'){
    for(const x of [-.127,.127])for(const z of [-.127,.127]){
      d(ink,x,.615,z,.212,.218,.214);d(ash,x,.736,z,.195,.07,.197);
      g(0x586160,x,.79,z,.169,.043,.166);emit(light,x,.814,z,.096,.009,.096);
    }
  }else{
    const guard=name==='경비 초소', twin=name==='산탄 포대';
    const y=guard?.713:.661,h=guard?.304:.225,w=guard?.598:twin?.591:.449,q=guard?.531:twin?.572:.696;
    shell(olive,0,y,0,w,h,q);
    shell(steel,0,y+h*.486,.014,w+.046,.036,q+.085);
    shell(zinc,0,y+h*.587,.014,w+.031,.022,q+.075);
    for(const a of [-1,1]){
      m(ink,0,y+.025,a*q*.496,w*.91,h*.637,.024);
      m(ink,a*w*.497,y+.025,0,.023,h*.622,q*.881);
      for(let j=-1;j<=1;j++){
        g(0x486067,j*w*.262,y+.029,a*q*.524,w*.234,h*.479,.022);
        g(0x43565c,a*w*.524,y+.029,j*q*.254,.021,h*.479,q*.233);
        m(zinc,j*w*.262-w*.12,y+.028,a*q*.543,.011,h*.56,.019);
        m(zinc,a*w*.543,y+.028,j*q*.254-q*.12,.023,h*.54,.011);
      }
      m(zinc,0,y-.052,a*q*.546,w*.811,.017,.021);
      m(steel,a*w*.542,y+.051,0,.022,.01,q*.792);
      m(zinc,a*w*.543,y-.052,0,.024,.017,q*.801);
    }
    d(ink,0,y+h*.699,-.109,.246,.032,.252);
    d(zinc,0,y+h*.772,-.109,.177,.036,.185);
    const peak=guard?1:twin?.68:.84,tip=guard?.23:twin?.27:.43;
    shell(ink,0,peak-.038,tip-.078,.171,.078,.198);
    d(steel,0,peak,tip-.04,.123,.157,.126,0,Math.PI/2);
    d(zinc,0,peak,tip+.04,.118,.023,.12,0,Math.PI/2);
    g(0x364853,0,peak,tip+.069,.079,.074,.019);
    emit(light,.025,peak,tip+.08,.018,.011,.005);
    d(steel,-.24,y+h*.837,-.158,.024,.228,.022);
    d(ink,-.24,y+h*1.22,-.158,.057,.041,.056);
    if(hp>.2||Math.sin(time*7)>0)emit(0xd68c41,-.24,y+h*1.28,-.158,.037,.023,.036);
  }
  turn(false);
}
