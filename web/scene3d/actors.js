

export async function motionKernel() {
  const response = await fetch(new URL('./motion.wasm',import.meta.url));
  if (!response.ok) throw Error('Motion asset unavailable');
  const {instance} = await WebAssembly.instantiate(
    await response.arrayBuffer(), {math:{sin:Math.sin}});
  const {sample, memory} = instance.exports;
  const pose = new Float32Array(memory.buffer,sample(0,0,0,-1,1),12);
  return (t,id,kind,contact,hp) => {
    sample(t,id,kind,contact,hp);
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
  const [rise,sway,hunch,twist,neck,lt,rt,lk,rk,la,ra,reach]=pose;
  const c=Math.cos(yaw), s=Math.sin(yaw);
  const part=(type,color,X,Y,Z,w,h,d,pitch=0,roll=0,turn=0)=>
    k.shape(type,color,x+(X*c+Z*s)*size,Y*size,z+(Z*c-X*s)*size,w*size,h*size,d*size,
      yaw+turn,pitch,roll);
  const hip=(crawling?.24:.5)+rise;
  const up=Math.cos(hunch), ahead=Math.sin(hunch);
  const neckY=hip+up*.32, neckZ=ahead*.32;
  const width=boss?.49:.32;
  part('drum',0x172127,0,.012,0,.64,.016,.39);
  part('box',ink,sway,hip,.01,width*.84,.15,.2);
  part('box',coat,sway,hip+up*.175,ahead*.175,width,.34,.21,hunch,0,twist);
  part('box',boss?0x9b5942:0x3b3731,sway,hip+.06,ahead*.08,width+.009,.055,.24,hunch);
  part('box',boss?bone:0xa79978,sway-.07,neckY-.104,neckZ+.068,.054,.14,.04,hunch,.22);
  if(boss) {
    for(let i=-1;i<=1;i++)
      part('box',i===0?0xffad52:0x978064,sway+.134*i,neckY-.085,neckZ-.18,.102,.29,.17,hunch);
  }
  const faceY=neckY+.136, faceZ=neckZ+.07;
  part('round',skin,sway,faceY,faceZ,.268,.306,.276,hunch*.5,neck);
  part('box',0x54463b,sway,faceY+.075,faceZ-.035,.213,.09,.204,.15,neck);
  part('box',0x532e28,sway,faceY-.065,faceZ+.115,.112,.048,.032,.13,neck);
  for(const side of [-1,1]){
    const sideX=side*width*.53;
    part('light',ember,sway+side*.055,faceY+.017,faceZ+.121,.044,.037,.032);
    part('round',boss?0x965743:coat,sway+sideX,neckY-.032,neckZ,
      boss?.21:.148,.168,.168);
    const arm=side<0?la:ra;
    const ez=neckZ+Math.sin(arm)*.237;
    const ey=neckY-Math.cos(arm)*.237;
    const ex=sway+sideX+side*.033;
    part('box',coat,ex,(neckY+ey)/2,(neckZ+ez)/2,.105,.264,.11,-arm);
    const angle=arm+(crawling?-.18:.43)+reach*.14;
    const wristY=ey-.22*Math.cos(angle), wristZ=ez+.22*Math.sin(angle);
    part('box',skin,ex,(ey+wristY)/2,(ez+wristZ)/2,.082,.238,.078,-angle);
    part('round',skin,ex,wristY,wristZ,.113,.11,.124);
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

const lamps={
  '경비 초소':0xffc352,'산탄 포대':0xff7856,'전자기 교란기':0x77ddff,
  '신호 감시탑':0xa5ff95,'선로 차단기':0xffbc67,'관통 포대':0x90bbfa,'조명탄 발사대':0xff7990,
};
export function tower(k, x,z,size, name,time,level,hp,pulse) {
  const light=hp<.28?ember:lamps[name];
  const p=(type,color,X,Y,Z,w,h,d,yaw=0,pitch=0,roll=0)=>
    k.shape(type,color,x+X*size,Y*size,z+Z*size,w*size,h*size,d*size,yaw,pitch,roll);
  const post=(X,Y,Z,w,h,d,color=steel)=>p('box',color,X,Y,Z,w,h,d);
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
  switch (name) {
    case '경비 초소':
      post(0,.46,0,.55,.31,.47,0x747d69);
      post(0,.73,0,.67,.24,.57,ink);
      for(let i=-1;i<=1;i++)p('light',light,.21*i,.76,.292,.164,.082,.016);
      for(const i of [-1,1])post(.296*i,.6,.15,.04,.42,.085,white);
      post(0,.886,0,.81,.087,.692,0x465750);
      post(-.215,1.043,-.1,.026,.35,.026);
      p('light',ember,-.215,1.228,-.1,.059,.06,.059);
      break;
    case '산탄 포대':
      p('drum',ink,0,.403,0,.74,.23,.74);
      for(const i of [-1,1]){
        p('box',0xa66046,.165*i,.60,0,.265,.258,.59,.4,-.24);
        p('light',light,.165*i+.11,.68,.26,.175,.13,.048,.4,-.24);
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
      p('drum',light,0,1.2,0,.56,.066,.56,time,1.05);
      p('box',ink,0,1.18,0,.69,.037,.05,time);
      break;
    case '선로 차단기':
      for(const side of [-1,1])post(.49*side,.417,0,.18,.67,.45);
      post(0,.498,0,1.1,.27,.21,0xc69234);
      for(let i=-2;i<=2;i++)p('box',ink,i*.173,.498,.114,.08,.273,.025,0,0,-.38);
      break;
    case '관통 포대':
      p('drum',steel,0,.5,0,.676,.32,.676);
      p('box',ink,0,.75,0,.42,.265,.98,.66,-.38);
      for(let i=-1;i<=1;i++)p('light',light,i*.095,.835,.01,.032,.081,.856,.66,-.38);
      break;
    case '조명탄 발사대':
      for (const i of [-1,1])for(const j of [-1,1]) {
        p('drum',0x905356,i*.146,.598,j*.146,.239,.557,.239,0,.16);
        p('drum',light,i*.146,.87,j*.146+.043,.182,.035,.182,0,.16);
      }
  }
  if (pulse>0)p('ring',light,0,.34,0,2-pulse,2-pulse,2-pulse,0,Math.PI/2);
  if (hp<.45)for(let i=0;i<3;i++){
    const t=(time*.62+i/3)%1;
    p('round',0x4c5254,-.23+t*.28,1+t*.7,0,.25*t,.35*t,.24*t);
  }
}
