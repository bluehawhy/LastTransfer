import {fieldTower} from './checkpoint-tower.js';

export async function motionKernel() {
  const response = await fetch(new URL('./motion.wasm',import.meta.url));
  if (!response.ok) throw Error('Motion asset unavailable');
  const {instance} = await WebAssembly.instantiate(
    await response.arrayBuffer(), {math:{sin:Math.sin}});
  const {sample, memory} = instance.exports;
  const pose = new Float32Array(memory.buffer,sample(0,0,0,-1,1,0),15);
  return (t,id,kind,contact,hp,hit=0) => {
    sample(t,id,kind,contact,hp,hit);
    return pose;
  };
}

const steel=0x465869, white=0xb7b9aa, ink=0x1c282f, sandal=0x3c352c;
const ash=0xc4d7a1, ember=0xff562c, bone=0xffc69b;

// Local rig coordinates: +Z points along travel, limbs rotate about their
// actual shoulder / hip / knee pivots, not a full-body bobbing billboard.
export function zombie(k, x,z, yaw, size, kind,id, pose) {
  const boss=kind===2, crawling=kind===1;
  const skin=boss?0xd4795c:crawling?0x8ebaaa:ash;
  const coat=boss?0x68352e:crawling?0x404e58:[0x676862,0x43596b,0x844836,0x53634c][id%4];
  const [rise,sway,hunch,twist,neck,lt,rt,lk,rk,la,ra,reach,lean=0,jaw=0,stagger=0]=pose;
  const detail=size>=30;
  const flash=stagger>.58, flesh=flash?0xffe8c8:skin;
  const c=Math.cos(yaw), s=Math.sin(yaw);
  const part=(type,color,X,Y,Z,w,h,d,pitch=0,roll=0,turn=0)=>
    k.shape(type,color,x+(X*c+(Z+lean)*s)*size,Y*size,z+((Z+lean)*c-X*s)*size,w*size,h*size,d*size,
      yaw+turn,pitch,roll);
  const hip=(crawling?.24:.5)+rise;
  const up=Math.cos(hunch), ahead=Math.sin(hunch);
  const neckY=hip+up*.32, neckZ=ahead*.32;
  const width=boss?.49:.32;
  part('shadow',0x040911,0,.012,-lean,1.18,.87,1,-Math.PI/2);
  if(detail){
    // Ragged hems, a slumped commuter satchel or a hunched crawler spine.
    for(let i=-1;i<=1;i++) {
      part('box',i===1?ink:coat,sway+.085*i,hip+.035,0,.091,.115+.029*i,.23,hunch,.18*i);
      if(crawling)part('box',0xb4d9b5,sway,hip+.12+.039*i,neckZ*.42+.093*i,
        .15,.12,.045,hunch-.7);
    }
    if(!boss&&!crawling) {
      part('box',0x2d3038,sway,hip+up*.17,ahead*.17-.122,.261,.25,.096,hunch,0,twist);
      part('box',0xd8ab62,sway,hip+up*.23,ahead*.17-.178,.174,.044,.028,hunch,0,twist);
    }
  }
  part('box',ink,sway,hip,.01,width*.84,.15,.2);
  part('box',flash?0xdc925c:coat,sway,hip+up*.175,ahead*.175,width,.34,.21,hunch,0,twist);
  part('box',boss?0x9b5942:0x3b3731,sway,hip+.06,ahead*.08,width+.009,.055,.24,hunch);
  part('box',boss?bone:0xa79978,sway-.07,neckY-.104,neckZ+.068,.054,.14,.04,hunch,.22);
  if(boss) {
    for(let i=-1;i<=1;i++){
      part('box',i===0?0x973d28:0x6e3931,sway+.134*i,neckY-.085,neckZ-.18,.112,.32,.17,hunch);
      part('light',0xff7235,sway+.134*i,neckY+.071,neckZ-.19,.078,.04,.116,hunch);
    }
    part('light',0xffb257,sway,neckY-.14,neckZ+.095,.096,.11,.066,hunch,.7);
    part('box',0x673327,sway,neckY+.1,neckZ-.09,.29,.19,.17,hunch);
  }
  const faceY=neckY+.136, faceZ=neckZ+.07;
  part('round',flesh,sway,faceY,faceZ,.293,.318,.297,hunch*.5,neck);
  part('box',boss?0x5b3027:0x40362f,sway,faceY+.096,faceZ-.035,.215,.108,.212,.18,neck);
  part('box',0x421a1f,sway,faceY-.069,faceZ+.118,.139,.045+jaw*.043,.04,.13,neck);
  if(detail) {
    part('box',flesh,sway,faceY-.099-jaw*.036,faceZ+.088,.171,.053,.086,.13,neck);
    part('box',0x42322b,sway,faceY+.015,faceZ+.125,.217,.066,.027,.13,neck);
    part('box',bone,sway+.017,faceY-.054,faceZ+.14,.071,.021,.016);
    part('box',0x762f26,sway-.062,faceY+.129,faceZ+.026,.052,.067,.09,.19,neck);
  }
  for(const side of [-1,1]){
    const sideX=side*width*.53;
    part('light',boss?0xffef79:ember,sway+side*.061,faceY+.017,faceZ+.144,.055,.033,.032,.1,-side*.21);
    if(detail&&boss){
      part('box',0x6a4335,sway+sideX,neckY+.008,neckZ,.216,.188,.25,hunch,side*.31);
      part('box',bone,sway+sideX*1.16,neckY+.12,neckZ-.018,.067,.2,.077,-.37,-side*.4);
    }
    part('round',boss?0x965743:coat,sway+sideX,neckY-.032,neckZ,
      boss?.21:.148,.168,.168);
    const arm=side<0?la:ra;
    const shoulder=neckZ-sideX*Math.sin(twist);
    const ez=shoulder+Math.sin(arm)*.237;
    const ey=neckY-Math.cos(arm)*.237;
    const ex=sway+sideX+side*.033;
    part('box',coat,ex,(neckY+ey)/2,(shoulder+ez)/2,boss?.158:.105,.264,boss?.15:.11,-arm);
    const angle=arm+(crawling?-.18:.43)+reach*.14;
    const wristY=ey-.22*Math.cos(angle), wristZ=ez+.22*Math.sin(angle);
    part('box',flesh,ex,(ey+wristY)/2,(ez+wristZ)/2,boss?.14:.088,.238,boss?.144:.092,-angle);
    part('round',flesh,ex,wristY,wristZ,boss?.2:.131,boss?.191:.125,boss?.195:.131);
    if(detail)for(const digit of [-1,1]) {
      part('box',boss?bone:flesh,ex+digit*.036,wristY-.047*Math.cos(angle),
        wristZ+.058*Math.sin(angle),.032,.113,.041,-angle+.28,side*digit*.21);
    }
    const thigh=side<0?lt:rt, shin=thigh-(side<0?lk:rk);
    const kneeY=hip-Math.cos(thigh)*.221, kneeZ=Math.sin(thigh)*.221;
    const ankleY=Math.max(.052,kneeY-Math.cos(shin)*.219);
    const ankleZ=kneeZ+Math.sin(shin)*.219-(crawling?.31:0);
    part('box',ink,side*.083+sway*.6,(hip+kneeY)/2,kneeZ/2,.124,.25,.138,-thigh);
    part('box',side>0?steel:ink,side*.088,(kneeY+ankleY)/2,(kneeZ+ankleZ)/2,
      .1,Math.hypot(kneeY-ankleY,kneeZ-ankleZ)+.022,.101,-Math.atan2(ankleZ-kneeZ,kneeY-ankleY));
    part('box',sandal,side*.088,ankleY,ankleZ+.042,.123,.082,.2);
  }
}

export const lamps={
  '경비 초소':0xffc352,'산탄 포대':0xff7856,'전자기 교란기':0x77ddff,
  '신호 감시탑':0xa5ff95,'선로 차단기':0xffbc67,'관통 포대':0x90bbfa,'조명탄 발사대':0xff7990,
};
// In local +Z: the illuminated crown faces the last actual BattleShot.
export const crowns={
  '경비 초소':[1,.23], '산탄 포대':[.68,.27], '전자기 교란기':[.96,.04],
  '신호 감시탑':[1.19,.1], '선로 차단기':[.51,.13],
  '관통 포대':[.89,.44], '조명탄 발사대':[.87,.12],
};
export function tower(k, x,z,size, name,time,level,hp,pulse,heading=0,hurt=0) {
  const light=hp<.28?ember:lamps[name];
  const c=Math.cos(heading), s=Math.sin(heading);
  let crown=false;
  const kick=.084*pulse*pulse, shake=.068*hurt*Math.sin(hurt*11);
  const p=(type,color,X,Y,Z,w,h,d,yaw=0,pitch=0,roll=0)=>{
    if(crown) {
      Z-=kick;
      X+=shake*Y;
      Y-=.077*hurt;
      k.shape(type,color,x+(X*c+Z*s)*size,Y*size,z+(Z*c-X*s)*size,
        w*size,h*size,d*size,yaw+heading,pitch,roll-shake);
    } else k.shape(type,color,x+X*size,Y*size,z+Z*size,w*size,h*size,d*size,yaw,pitch,roll);
  };
  const post=(X,Y,Z,w,h,d,color=steel)=>p('box',color,X,Y,Z,w,h,d);
  if(size>115){
    fieldTower(p,on=>{crown=on;},name,time,level,hp,light);
  }else{
  p('drum',ink,0,.04,0,1.14,.08,1.14);
  p('drum',white,0,.09,0,1.02,.11,1.02);
  p('ring',light,0,.15,0,1.01,1.01,1.01,0,Math.PI/2);
  post(0,.23,0,.76,.2,.68);
  for(const side of [-1,1])for(const back of [-1,1]) {
    post(side*.33,.26,back*.29,.113,.36,.105,ink);
    p('light',light,side*.33,.449,back*.29,.08,.035,.069);
  }
  for(let i=0;i<Math.min(level,5);i++)
    p('light',light,(i-2)*.09,.24,.345,.055,.065,.018);
  if(size>=31) {
    for(const i of [-1,1]) {
      post(i*.43,.192,0,.079,.124,.43,ink);
      for(let j=-1;j<=1;j++)p('light',hurt>.5?ember:light,i*.43,.261,j*.122,.052,.02,.07);
    }
    p('drum',ink,0,.35,0,.617,.082,.617);
  }
  crown=true;
  switch (name) {
    case '경비 초소':
      post(0,.46,0,.55,.31,.47,0x747d69);
      post(0,.73,0,.67,.24,.57,ink);
      for(let i=-1;i<=1;i++)p('light',light,.21*i,.76,.292,.164,.082,.016);
      for(const i of [-1,1])post(.296*i,.6,.15,.04,.42,.085,white);
      post(0,.886,0,.81,.087,.692,0x465750);
      if(size>=31) {
        post(0,.94,0,.712,.032,.587,0x354540);
        for(const side of [-1,1]){
          post(side*.35,.967,0,.038,.034,.58,white);
          p('light',light,side*.27,.963,.16,.033,.026,.147);
        }
        for(let j=-1;j<=1;j++)post(.113,.973,-.155+.051*j,.237,.03,.025,ink);
        p('drum',ink,0,.976,.213,.233,.085,.233);
        p('drum',light,0,1.025,.213,.148,.032,.148);
        p('light',0xffebc1,0,1.04,.213,.068,.029,.068);
      }
      post(-.215,1.043,-.1,.026,.35,.026);
      p('light',ember,-.215,1.228,-.1,.059,.06,.059);
      break;
    case '산탄 포대':
      p('drum',ink,0,.403,0,.74,.23,.74);
      for(const i of [-1,1]){
        p('box',0xa66046,.165*i,.60,0,.265,.258,.59,0,-.24);
        p('light',light,.165*i,.68,.27,.175,.13,.048,0,-.24);
      }
      post(0,.735,-.123,.49,.09,.24);
      break;
    case '전자기 교란기':
      p('drum',ink,0,.592,0,.355,.614,.355);
      for(let i=0;i<4;i++)p('ring',light,0,.45+.127*i,0,.63,.63,.63,0,Math.PI/2);
      p('round',0xc4f6ff,0,.959,0,.305,.305,.305);
      p('ring',light,0,.95,0,.65,.65,.65,time,1.2);
      break;
    case '신호 감시탑':
      for(const i of [-1,1])p('box',white,i*.158,.73,0,.064,.856,.079,0,0,i*.223);
      p('drum',steel,0,1.1,0,.55,.088,.55);
      p('drum',light,0,1.2,0,.56,.066,.56,0,1.05);
      p('box',ink,0,1.18,0,.69,.037,.05);
      break;
    case '선로 차단기':
      for(const side of [-1,1])post(.49*side,.417,0,.18,.67,.45);
      post(0,.498,0,1.1,.27,.21,0xc69234);
      for(let i=-2;i<=2;i++)p('box',ink,i*.173,.498,.114,.08,.273,.025,0,0,-.38);
      break;
    case '관통 포대':
      p('drum',steel,0,.5,0,.676,.32,.676);
      p('box',ink,0,.75,0,.42,.265,.98,0,-.38);
      for(let i=-1;i<=1;i++)p('light',light,i*.095,.835,.01,.032,.081,.856,0,-.38);
      break;
    case '조명탄 발사대':
      for (const i of [-1,1])for(const j of [-1,1]) {
        p('drum',0x905356,i*.146,.598,j*.146,.239,.557,.239,0,.16);
        p('drum',light,i*.146,.87,j*.146+.043,.182,.035,.182,0,.16);
      }
  }
  crown=false;
  }
  if(hurt>.1&&size<=115)p('ring',ember,0,.18,0,1.26-hurt*.2,1.26-hurt*.2,1,0,Math.PI/2);
  if(hp<.45&&size>115){
    for(let i=0;i<8;i++){
      const t=(time*.54+i/8)%1, r=(.15+.43*t)*Math.sin(Math.PI*t)**.37;
      p('smoke',0x57524b,-.23+.49*t,1.018+t*.8,.055+t*.10,r,r,1,k.eyeYaw??0,0,t+i);
    }
  }else if (hp<.45)for(let i=0;i<3;i++){
    const t=(time*.62+i/3)%1;
    p('round',0x4c5254,-.23+t*.28,1+t*.7,0,.25*t,.35*t,.24*t);
  }
  if(pulse>0) {
    const [height,radius]=crowns[name]??[.73,.24];
    const offset=radius-kick;
    return [x+(offset*s+shake*height*c)*size,(height-.077*hurt)*size,
      z+(offset*c-shake*height*s)*size];
  }
}
