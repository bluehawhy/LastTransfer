// Hand-modelled from the 7 sprites used by towerAssetPath. All patch
// coordinates are original pixels. +Z is the front wall, X the facade width.
// These are ornamental meshes, never collision or game simulation data.
const steel=0x615d59, grey=0x85817c, trim=0xaaa69d, iron=0x413e3b, black=0x252321;
const red=0x91584c,redDark=0x6c4037,soil=0x504b41,stone=0x79756e,brass=0xb9934d;
const ends=[-1,1],quarter=Math.PI/2;
const patch=(x,y,X,Y,h)=>[x,y,X,Y,X,Y+h,x,y+h];

function lamp(m,x,y,z,tint){
  m.drum(iron,x,y+.028,z,.079,.052);
  m.drum(grey,x,y+.053,z,.094,.016);
  m.drum(tint,x,y+.097,z,.067,.087,{glow:1.19,r:.24});
  m.drum(iron,x,y+.135,z,.067,.013);
  m.drum(trim,x,y+.145,z,.046,.011);
  for(const i of ends)for(const j of ends)m.box(iron,x+.023*i,y+.097,z+.023*j,.005,.08,.005);
  m.drum(steel,x,y+.095,z,.073,.008);
}

function plate(m,c,x,y,z,w,h,d,o={}){
  m.box(c,x,y,z,w,h,d,o);
  for(const i of ends)for(const j of ends){
    const X=x+i*w*.38,Y=y+j*h*.345,Z=z+d/2;
    m.drum(iron,X,Y,Z+.002,.023,.009,{pitch:quarter,steps:6});
    m.drum(grey,X,Y,Z+.008,.014,.01,{pitch:quarter,steps:6});
  }
}

function pod(m,x,y,z,w,h,d,tint,skin){
  m.box(iron,x,y,z,w+.015,h+.011,d+.013);
  m.box(grey,x,y+.006,z+.011,w,h,d,{front:skin,side:skin,cut:.015});
  const Z=z+d*.5+.017;
  m.box(iron,x,y+h*.21,Z,w*.81,h*.26,.021);
  m.box(tint,x,y+h*.22,Z+.012,w*.58,h*.081,.011,{glow:.96});
  for(let i=0;i<4;i++)m.box(iron,x,y-h*.34+h*.094*i,Z,w*.57,.012,.011);
}
function pad(m,w,d,h,skin){
  // Individually edged blocks with the same irregular perimeter and weeds
  // as the concept art. No permanent backing plane outside the foundation.
  m.box(iron,0,h*.415,0,w*.98,h*.79,d*.98);
  const nx=w>1.05?5:4,nz=d>.92?5:4;
  m.box(stone,0,h*.53,0,w-.092,h*.94,d-.103,{top:skin});
  for(const i of ends){
    for(let a=0;a<nx;a++){
      const x=w*((a+.5)/nx-.5);
      m.box(a%2?stone:grey,x,h*.5,i*d*.439,w/nx-.004,h,d*.127,
        {front:skin,top:skin,mix:.76,cut:.006});
    }
    for(let a=0;a<nz;a++){
      const z=d*.75*((a+.5)/nz-.5);
      m.box(a%2?grey:stone,i*w*.451,h*.5,z,w*.098,h,d*.75/nz-.004,
        {side:skin,top:skin,mix:.76,cut:.006});
    }
    for(const j of ends){
      const x=i*(w*.49-.012),z=j*d*.475;
      for(let a=0;a<3;a++)
        m.box(a===0?soil:iron,x+(a-1)*.042,.017,z+(a%2)*.049,.065,.024+a*.011,.065,{yaw:a*.48});
      for(let a=0;a<11;a++){
        const angle=a*2.3,r=.049+(a%4)*.021;
        m.link([0x8a8544,0x827a3b,0x54532e][a%3],[x,.016,z],
          [x+Math.sin(angle)*r,.074+(a%3)*.044,z+Math.cos(angle)*r],.022,.009);
      }
    }
  }
}

function outpost(m,c,tint){
  const wall=patch(324,338,392,309,43),door=patch(194,294,249,305,12);
  const pack=patch(320,297,340,292,8);
  pad(m,1.32,1.14,.091,wall);
  m.box(iron,0,.161,.006,1.19,.167,.967);
  for(const j of ends){
    m.box(stone,j*.511,.187,.014,.247,.241,.975,{side:wall,front:wall,top:wall,cut:.012});
    for(const z of [-.32,.012,.298])m.box(soil,j*.637,.193,z,.009,.205,.008);
    m.box(iron,j*.52,.304,-.416,.206,.055,.167);
    m.box(grey,j*.52,.341,-.416,.162,.043,.137,{top:wall});
    for(let k=0;k<3;k++)for(let a=0;a<2;a++){
      const X=j*(.511-a*.023),Y=.339+.083*a+.008*Math.sin(k+j*.2),Z=-.246+.235*k+.044*a;
      const yaw=.07*Math.sin(k*1.8+j)+.015*a;
      m.bag(a?0x948069:0x756651,X,Y,Z,.218,.111,.249,{yaw,roll:j*.06,
        wrap:pack,mix:.35,r:.96});
      for(const sign of ends)m.wire(0x5e503f,.007,
        [X+sign*.083,Y-.01,Z-.089],[X+sign*.112,Y-.008,Z-.037],
        [X+sign*.112,Y-.004,Z+.036],[X+sign*.085,Y-.01,Z+.087]);
    }
  }
  // Actual recessed panes, seals, jambs and roof drip edge. The smaller
  // service box and caged grille are visible from either side in field view.
  m.box(iron,0,.545,-.034,.748,.591,.705,{side:door,front:door});
  m.box(steel,0,.563,-.034,.771,.544,.724,{side:door,front:door});
  for(const j of ends){
    const X=j*.393;
    m.box(iron,X,.59,.051,.032,.283,.394);
    m.box(grey,X+j*.014,.59,.051,.023,.266,.372,{side:patch(298,224,340,211,45)});
    m.box(black,X+j*.029,.59,.051,.018,.218,.333);
    for(let i=-3;i<=3;i++)m.box(grey,X+j*.038,.59+i*.028,.05,.023,.009,.329,{pitch:.061});
    for(let i=-4;i<=4;i++)m.box(steel,X+j*.045,.59,.052+i*.035,.011,.216,.009);
    m.box(iron,X,.553,-.295,.047,.521,.045);
    m.box(grey,j*.446,.617,-.246,.123,.186,.157,{side:patch(365,211,388,204,31)});
    m.drum(iron,j*.508,.618,-.245,.118,.029,{roll:quarter});
    m.drum(steel,j*.521,.618,-.245,.088,.021,{roll:quarter});
    m.drum(black,j*.534,.618,-.245,.064,.008,{roll:quarter});
    m.wire(iron,.017,[j*.477,.538,-.251],[j*.477,.416,-.251],[j*.422,.369,-.203],[j*.396,.37,-.121]);
    for(const z of [-.349,.298])m.box(steel,j*.366,.542,z,.058,.579,.045,{front:door,side:door});
    const z=j>0?.328:-.397;
    m.box(black,0,.598,z,.612,.289,.039);
    for(const side of ends){
      const pane=side===1?patch(234,232,267,239,39):patch(189,222,220,228,42);
      m.box(0x9d916c,side*.139,.598,z+j*.022,.257,.227,.015,
        {front:pane,glow:.38,r:.24,mix:.97});
    }
    for(const x of [-.299,0,.299])m.box(grey,x,.6,z+j*.039,.019,.272,.029);
    for(const h of [.463,.732])m.box(steel,0,h,z+j*.038,.634,.028,.042);
    for(const h of [.426,.762])for(const x of [-.327,0,.327])
      m.drum(trim,x,h,z+j*.018,.014,.009,{pitch:quarter});
  }
  const roof=patch(272,156,315,161,14);
  m.box(iron,0,.819,-.032,.911,.061,.862);
  m.box(red,0,.864,-.032,.967,.09,.899,
    {front:patch(151,177,271,200,11),side:patch(292,201,376,174,9),top:roof});
  m.box(steel,0,.917,-.032,.844,.028,.787,{top:roof});
  for(const j of ends){
    for(let k=-2;k<=2;k++){
      m.box(redDark,k*.169,.875,j*.447-.032,.009,.067,.009);
      m.box(redDark,j*.484,.875,k*.161-.032,.009,.067,.009);
      m.drum(iron,k*.169+.036,.911,j*.423-.032,.016,.009);
    }
    const x=j*.325;
    m.wire(iron,.021,[x,.935,.287],[x,1.006,.287],[x,1.006,-.264],[x,.935,-.264]);
    m.box(steel,x,.965,.013,.021,.076,.021);
    m.box(iron,j*.476,.207,.52,.277,.323,.229,{pitch:-.21});
    m.box(stone,j*.476,.213,.537,.274,.318,.216,{front:patch(243,337,278,344,51),side:wall,pitch:-.21});
    for(const dx of [-.056,.056]){
      m.box(0x9a804a,j*.476+dx,.21,.65,.044,.222,.013,{pitch:-.21,roll:-.44});
      m.box(0x755f37,j*.476+dx,.210,.655,.047,.024,.011,{pitch:-.21,roll:-.44});
    }
  }
  // Three plank sections, with a physically open horizontal slot.
  m.box(black,0,.207,.489,.626,.349,.088);
  const gate=patch(134,298,226,315,18);
  plate(m,red,0,.318,.542,.605,.126,.117,{front:gate,top:gate});
  m.box(redDark,0,.127,.556,.606,.144,.145,{pitch:-.276,front:patch(131,346,210,362,15)});
  m.box(black,0,.228,.586,.496,.055,.017);
  for(const j of ends)m.box(redDark,j*.262,.217,.543,.081,.13,.117);
  for(const x of [-.277,0,.277])m.box(steel,x,.036,.658,.086,.055,.118);
  lamp(m,.294,.922,-.302,tint);
  for(const [x,h] of [[.154,.403],[.241,.259]]){
    m.drum(iron,x,.957,-.299,.064,.062);
    m.drum(grey,x,.939+h*.5,-.299,.017,h);
    for(const y of [.983,1.005,.914+h])m.drum(iron,x,y,-.299,.026,.021);
  }
  // Hooded moving spotlight on a fork. Its pivot remains the attack socket.
  c.drum(iron,.16,.945,.173,.178,.039);
  c.drum(grey,.16,.969,.173,.121,.027);
  for(const s of ends){
    c.link(steel,[.16+s*.049,.962,.171],[.16+s*.129,1.056,.174],.023,.049);
    c.drum(grey,.16+s*.127,1.056,.184,.062,.041,{roll:quarter});
    c.drum(iron,.16+s*.152,1.056,.184,.034,.015,{roll:quarter,steps:6});
  }
  const lampFace=patch(199,98,211,102,17);
  for(const [z,d,h,col] of [[.105,.183,.036,iron],[.178,.222,.162,steel],[.245,.235,.035,iron],
                           [.264,.214,.016,brass],[.274,.196,.021,black]])
    c.drum(col,.16,1.061,z,d,h,{pitch:quarter,wrap:patch(224,93,238,89,9),mix:.44});
  c.ring(0x9e8661,.16,1.061,.286,.167,.013);
  c.drum(0xffe7ad,.16,1.061,.287,.148,.019,{pitch:quarter,r:.17,glow:1.31,front:lampFace,planar:true});
  c.drum(0xfff1cf,.16,1.061,.301,.106,.013,{pitch:quarter,glow:1.77});
}

function gunTower(m,c,tint,twin){
  const foot=twin?patch(248,386,276,393,13):patch(293,361,315,367,11);
  const casing=twin?patch(267,165,301,154,38):patch(303,135,329,127,31);
  const paint=twin?patch(309,154,333,148,33):patch(347,113,379,104,24);
  const face=twin?patch(291,295,320,286,36):patch(326,273,353,266,26);
  const base=twin?patch(182,274,208,279,52):patch(213,294,250,302,24);
  pad(m,.789,.668,.107,foot);
  m.box(iron,0,.197,0,.553,.254,.498);
  m.box(steel,0,.206,0,.524,.229,.541,{front:base,side:face});
  pod(m,0,.21,.289,.238,.198,.138,tint,base);
  for(const i of ends){
    m.box(iron,i*.318,.202,-.036,.173,.209,.274);
    m.box(grey,i*.357,.207,-.031,.151,.196,.23,{side:face,front:casing,top:foot});
    m.box(steel,i*.432,.209,-.031,.012,.135,.158,{side:face});
    for(const j of ends){
      const x=i*.497,z=j*.428;
      m.box(stone,x,.063,z,.242,.124,.237,{front:foot,side:foot,top:foot});
      m.box(iron,x,.139,z,.171,.049,.147);
      m.drum(steel,x,.161,z,.126,.049,{yaw:.832*i*j,roll:quarter});
      const a=[x,.164,z],b=[i*.295,.362,j*.255],e=[i*.215,.355,j*.157];
      m.link(iron,a,b,.146,.108);m.link(steel,b,e,.157,.082);
      m.link(grey,[x,.207,z],[i*.289,.401,j*.245],.126,.072,{top:casing,side:foot});
      m.link(iron,[x,.235,z],[i*.299,.429,j*.25],.042,.012);
      m.link(red,[i*.37,.361,j*.321],[i*.306,.419,j*.256],.084,.026,{top:paint});
      for(const t of [-1,1])m.drum(grey,x+t*.049,.181,z,.025,.045,{steps:6});
    }
  }
  for(const [y,d,h,col] of [[.335,.588,.053,iron],[.377,.629,.066,grey],[.427,.508,.046,iron],
                            [.465,.461,.05,steel],[.495,.376,.055,black]]){
    m.drum(col,0,y,0,d,h,{wrap:casing,mix:.52});
  }
  for(let i=0;i<16;i++){const a=i*Math.PI/8;
    m.drum(i%2?iron:trim,.276*Math.sin(a),.414,.276*Math.cos(a),.027,.022,{steps:6});
    m.box(iron,.316*Math.sin(a),.377,.316*Math.cos(a),.009,.045,.009,{yaw:a});
  }

  const w=twin?.565:.468;
  c.box(iron,0,.699,-.088,w,.368,.674,{cut:.051,side:casing,front:base});
  c.box(grey,0,.732,.021,w+.028,.351,.357,{cut:.055,side:casing,top:casing,front:base});
  c.box(red,0,.738,-.215,w+.038,.346,.151,{cut:.043,side:paint,top:paint});
  c.box(steel,0,.729,-.348,w+.007,.348,.109,{cut:.034,side:casing,front:casing});
  for(const i of ends){
    const X=i*(w*.5+.023);
    c.box(iron,X,.734,-.225,.011,.186,.099);
    c.box(steel,X+i*.009,.734,-.225,.016,.139,.069,{side:face});
    c.box(steel,X,.725,.149,.033,.297,.039);
    if(!twin)c.link(grey,[X,.558,.178],[X,.876,-.04],.041,.09,{side:casing});
    for(const y of [.615,.853])for(const z of [-.29,-.089,.128])
      c.drum(iron,X,y,z,.021,.024,{roll:quarter,steps:6});
    c.wire(iron,.021,[i*.152,.581,-.313],[i*.169,.443,-.262],
      [i*.153,.416,-.176],[i*.145,.47,-.067],[i*.148,.541,-.079]);
  }
  c.box(black,0,.908,.085,.195,.057,.247);
  c.box(steel,0,.946,.081,.177,.074,.234,{front:face,side:face});
  c.box(iron,0,.941,.198,.127,.046,.022);
  c.box(tint,0,.946,.212,.087,.014,.008,{glow:.98});
  c.box(trim,0,.986,.082,.148,.014,.191,{top:casing});
  c.drum(iron,.086,.916,-.314,.055,.056);
  c.drum(grey,.086,1.025,-.314,.012,.194);
  c.drum(steel,.086,1.026,-.314,.022,.036);
  if(twin){
    for(const i of ends){
      const X=i*.131;
      plate(c,steel,X,.763,.209,.235,.238,.055,{front:base,cut:.019});
      for(const [z,d,h,col] of [[.251,.212,.056,iron],[.278,.191,.034,grey],[.478,.127,.412,steel],
                                 [.603,.132,.019,iron],[.65,.14,.078,grey],[.689,.143,.039,steel]]){
        c.drum(col,X,.768,z,d,h,{pitch:quarter,wrap:patch(137,174,177,163,9),mix:.49,r:.57});
      }
      c.ring(trim,X,.768,.711,.123,.008);
      c.drum(black,X,.768,.714,.103,.009,{pitch:quarter});
      c.drum(0x151311,X,.768,.719,.079,.009,{pitch:quarter});
      for(const j of ends)for(let a=0;a<3;a++)
        c.drum(black,X+j*.062,.793,.621+a*.029,.018,.012,{roll:quarter,steps:7});
    }
  }else{
    const side=patch(67,196,246,153,7);
    c.box(iron,0,.785,.568,.251,.174,.857,{cut:.027,side,mix:.34});
    c.box(grey,0,.864,.574,.243,.054,.862,{top:patch(56,194,199,157,4),side});
    c.box(steel,0,.699,.571,.237,.032,.856,{side});
    c.box(iron,0,.895,.569,.074,.008,.791);
    for(const i of ends){
      c.box(black,i*.128,.797,.591,.014,.055,.681);
      c.box(tint,i*.137,.795,.641,.009,.021,.31,{glow:1.03});
      c.box(0x867a4f,i*.137,.795,.346,.009,.022,.174);
    }
    c.box(steel,0,.788,.983,.263,.201,.058,{cut:.021,front:casing});
    c.drum(black,0,.791,1.014,.158,.014,{pitch:quarter,steps:9});
    c.ring(grey,0,.791,1.023,.146,.009);
  }
}

function disruptor(m,tint){
  const concrete=patch(246,390,273,380,10),caseFace=patch(142,321,163,328,26);
  const copper=patch(228,209,246,211,37),rust=patch(246,342,286,325,29);
  pad(m,1.102,.993,.119,concrete);
  m.box(steel,0,.211,0,.671,.241,.649,{front:rust,side:caseFace});
  for(const [y,d,h,col] of [[.317,.688,.077,iron],[.354,.624,.052,grey],[.386,.549,.036,iron],
                            [.418,.399,.058,grey],[.446,.338,.045,steel]])m.drum(col,0,y,0,d,h);
  const coils=[[-.337,.128],[.242,.31],[.191,-.322]];
  const center=[0,.995,-.048];
  for(const [x,z] of coils){
    const a=Math.atan2(x,z),X=Math.sin(a),Z=Math.cos(a);
    m.box(iron,x,.224,z,.279,.226,.251);
    m.box(red,x,.231,z,.263,.204,.247,{front:rust,side:rust,top:concrete});
    m.drum(steel,x,.339,z,.183,.184,{wrap:caseFace});
    for(const [y,w,h,col] of [[.442,.217,.056,grey],[.47,.19,.035,iron],[.649,.153,.366,iron],
                               [.829,.186,.027,iron],[.857,.22,.045,grey],[.914,.073,.096,steel]])
      m.drum(col,x,y,z,w,h);
    for(let k=0;k<10;k++){
      const y=.494+.033*k;
      m.drum(k%2?0xa4774a:0x987453,x,y,z,.178,.022,{wrap:copper,mix:.67,r:.49});
      m.drum(0xc59b67,x,y+.011,z,.174,.006,{r:.43});
    }
    m.wire(iron,.026,[x,.43,z],[x+.153*X,.402,z+.153*Z],[x+.198*X,.362,z+.198*Z],
      [x+.207*X,.15,z+.207*Z]);
    for(const y of [.147,.328])m.drum(steel,x+.205*X,y,z+.205*Z,.056,.026);
    m.drum(iron,x,.966,z,.065,.045);
    m.wire(steel,.023,[x,.965,z],[x*.56,.996,z*.56-.026],center);
    for(let j=0;j<3;j++){
      const h=.94-j*.039;let prev=[x,h,z];
      for(let n=1;n<=7;n++){
        const t=n/7,next=[x*(1-t)+.028*Math.sin(n*3+j),h+.026*Math.sin(n*2+j*1.7),z*(1-t)-.046*t];
        m.link(j?0xcdea8c:0xeeffde,prev,next,j?.012:.018,.015,{glow:2.24});prev=next;
      }
    }
  }
  for(const i of ends){
    pod(m,-.048,.23,.381*i,.211,.224,.225,tint,caseFace);
    m.box(grey,i*.389,.241,-.057,.199,.242,.237,{side:caseFace,top:concrete});
    m.box(iron,i*.495,.245,-.057,.02,.173,.167);
    m.box(tint,i*.506,.297,-.057,.014,.023,.154,{glow:.97});
    for(let k=0;k<5;k++)m.box(steel,i*.506,.183+k*.018,-.057,.014,.009,.119);
  }
  m.drum(iron,0,.681,-.048,.067,.582);
  for(const y of [.563,.791,.902,.997])m.drum(grey,0,y,-.048,.108,.062);
  lamp(m,0,.99,-.048,tint);
}

function watch(m,c,tint){
  const face=patch(256,269,271,265,27),foot=patch(247,398,269,393,28);
  pad(m,.734,.666,.107,foot);
  pod(m,0,.178,.173,.333,.147,.199,tint,face);
  for(const i of ends)for(const j of ends){
    const anchor=[i*.473,.135,j*.414],corner=[i*.193,.993,j*.171];
    m.box(stone,anchor[0],.078,anchor[2],.167,.155,.167,{side:foot,front:foot,top:foot});
    m.box(steel,anchor[0],.164,anchor[2],.092,.037,.091);
    m.ring(iron,anchor[0],.204,anchor[2],.061,.009,{yaw:.66*i*j});
    m.link(iron,anchor,corner,.014);
    m.link(grey,[i*.425,.277,j*.372],[i*.381,.411,j*.331],.03);
    m.box(iron,i*.217,.147,j*.185,.074,.076,.077);
    m.link(steel,[i*.214,.117,j*.186],corner,.044,.044,{side:face});
    m.link(grey,[i*.239,.117,j*.195],[i*.209,.993,j*.18],.012);
    for(let n=0;n<3;n++){
      const y=.178+.261*n,a=.214-.006*n,b=.184-.005*n;
      m.link(i*j>0?steel:grey,[i*a,y,j*b],[-i*(a-.006),y+.25,j*(b-.005)],.024);
      m.link(i*j>0?grey:steel,[i*a,y,j*b],[i*(a-.006),y+.25,-j*(b-.005)],.024);
      m.box(grey,i*a,y,j*b,.058,.047,.05);
      m.drum(iron,i*a,y,j*(b+.028),.024,.014,{pitch:quarter,steps:6});
    }
  }
  for(let a=0;a<4;a++){
    const y=.172+a*.26;
    for(const i of ends){
      m.box(steel,i*(.214-a*.006),y,0,.026,.035,.369-a*.009);
      m.box(steel,0,y,i*(.189-a*.006),.421-a*.009,.035,.023);
    }
  }
  m.box(iron,0,.591,0,.037,.896,.036);
  for(const j of ends)m.box(grey,.247,.552,-.047+j*.054,.014,.898,.014);
  for(let n=0;n<12;n++)m.box(grey,.249,.155+n*.073,-.047,.016,.015,.113);
  m.box(steel,.248,.463,.071,.133,.176,.136,{side:face,front:face,cut:.01});
  m.box(grey,.322,.467,.071,.023,.144,.124,{side:face});
  m.wire(iron,.014,[.24,.376,.115],[.243,.322,.115],[.222,.252,.098],[.189,.118,.098]);
  m.box(iron,0,.986,0,.611,.049,.561);
  m.box(red,0,1.021,0,.636,.066,.593,{front:patch(161,156,221,168,6),side:patch(238,167,298,146,6)});
  m.box(steel,0,1.056,0,.587,.031,.559,{top:foot});
  for(const i of ends){
    for(const y of [1.119,1.191]){
      m.box(steel,0,y,i*.278,.619,.018,.016);
      m.box(steel,i*.298,y,0,.018,.016,.575);
    }
    for(let n=-2;n<=2;n++){
      m.box(steel,n*.148,1.123,i*.278,.015,.15,.015);
      m.box(steel,i*.299,1.123,n*.135,.015,.15,.015);
      m.drum(iron,n*.123,1.018,i*.297,.019,.012,{pitch:quarter});
    }
  }
  lamp(m,-.243,1.104,.251,tint);
  c.drum(iron,0,1.134,-.04,.264,.152);c.drum(grey,0,1.214,-.04,.299,.054);
  c.drum(steel,0,1.272,-.04,.196,.075);
  c.box(iron,0,1.304,-.016,.127,.097,.192);
  c.drum(grey,.101,1.29,-.008,.099,.171,{roll:quarter});
  c.drum(black,.188,1.29,-.008,.076,.014,{roll:quarter});
  c.drum(0xd89765,.197,1.29,-.008,.038,.011,{roll:quarter,glow:.31});
  // The screen is broadside to the grating and has a solid rear casing.
  c.box(steel,0,1.405,-.017,.133,.188,.641,{cut:.023});
  c.box(iron,.067,1.405,-.017,.031,.173,.618);
  c.box(grey,.084,1.405,-.017,.014,.148,.594,{side:patch(193,40,273,20,21),mix:1});
  for(let i=-8;i<=8;i++)c.box(steel,.094,1.405,-.017+i*.033,.009,.135,.006);
  for(let i=-2;i<=2;i++)c.box(grey,.094,1.405+i*.029,-.017,.01,.006,.583);
  for(const i of ends)c.link(grey,[-.073,1.397,i*.224],[-.084,1.306,-.021],.031,.028);
}

function barrier(m,tint){
  const base=patch(320,336,352,341,17),stoneWall=patch(381,235,405,224,68);
  const stripes=patch(339,261,372,268,24),metal=patch(134,246,224,265,35);
  // Bare tracks between separate piers instead of a slab covering the rails.
  for(let k=0;k<7;k++){
    const z=-.185+k*.14;
    m.box(0x6b5e53,0,.026,z,.837,.052,.079,{top:base,front:base,cut:.006});
    for(const i of ends)m.box(iron,i*.171,.061,z,.105,.026,.061);
  }
  for(const i of ends){
    m.box(iron,i*.173,.079,.322,.041,.061,1.048);
    m.box(grey,i*.173,.113,.322,.058,.015,1.05);
    const x=i*.51;
    m.box(stone,x,.057,0,.371,.112,.538,{front:base,side:base,top:base});
    m.box(steel,x,.396,-.093,.225,.594,.25,{front:metal,side:stoneWall});
    m.box(stone,x,.325,.092,.223,.437,.244,{front:base,top:base,side:stoneWall});
    m.box(grey,x,.482,.096,.229,.212,.266,{cut:.041,side:stoneWall,top:metal});
    m.box(iron,x,.474,.229,.146,.125,.031);
    for(let j=0;j<3;j++)m.box(grey,x,.442+j*.033,.251,.129,.014,.02);
    m.box(0xb08f49,x,.318,.219,.198,.145,.023,{front:stripes,mix:.97});
    m.box(steel,x,.192,.223,.148,.092,.024,{front:metal});
    const gx=i*.38;
    m.box(iron,gx,.429,-.127,.109,.562,.173);
    for(const h of [.389,.589]){
      m.box(steel,gx,h,-.004,.142,.133,.156,{front:metal,side:stoneWall});
      m.drum(iron,gx,h,.082,.092,.058,{pitch:quarter});
      m.drum(grey,gx,h,.118,.046,.027,{pitch:quarter,steps:6});
    }
    m.box(red,i*.381,.221,.18,.117,.315,.154,{front:patch(302,284,318,285,39)});
    m.wire(steel,.017,[x,.56,.116],[x,.668,.114],[x,.667,-.158],[x,.559,-.157]);
    lamp(m,x,.58,.097,tint);
    for(const j of ends)for(let a=0;a<6;a++){
      const dx=j*.16+.023*Math.sin(1.4*a),z=.248;
      m.link(a%2?0x605e3b:0x807341,[x+dx,.013,z],[x+dx+.038*Math.sin(2*a),.06+.019*(a%4),z+.041*Math.cos(a)],.014,.007);
    }
  }
  m.box(iron,0,.199,.153,.681,.246,.166,{pitch:-.17});
  m.box(stone,0,.217,.214,.659,.207,.113,{front:metal,side:base,top:base,pitch:-.21});
  for(let i=-2;i<=2;i++)m.link(steel,[i*.13,.048,.326],[i*.13,.211,.262],.048,.07,{top:base});
  for(const y of [.389,.589]){
    m.box(steel,0,y,-.011,.696,.064,.072);
    for(let j=-3;j<=3;j++){
      const color=j%2?0xb7afa6:red;
      m.box(color,.089*j,y,-.006,.089,.076,.091,{skew:.44,cut:0});
    }
  }
}

function flare(m,c,tint){
  const base=patch(145,313,233,340,21),panel=patch(280,263,317,252,27);
  const bronze=patch(250,85,286,102,21),can=patch(153,239,177,236,39);
  pad(m,1.132,.989,.146,base);
  m.box(iron,0,.166,.026,1.024,.048,.861);
  m.box(steel,0,.193,-.003,.992,.032,.829,{top:base});
  for(let i=-3;i<=3;i++)m.box(iron,i*.129,.212,.003,.011,.011,.779);
  m.box(iron,.049,.258,-.045,.747,.116,.621);
  m.box(red,.049,.31,-.045,.733,.151,.616,{front:panel,side:panel,top:base});
  m.drum(steel,.044,.383,-.037,.424,.078);
  m.drum(iron,.044,.432,-.037,.352,.054);
  for(const x of [-.407,-.264])for(const z of [.193,.342]){
    m.drum(iron,x,.342,z,.135,.286);
    m.drum(grey,x,.352,z,.139,.242,{wrap:can,mix:.63});
    for(const y of [.221,.313,.431,.467])
      m.drum(y===.431?red:steel,x,y,z,.147,y===.431?.045:.015);
    m.drum(iron,x,.479,z,.056,.024);m.drum(grey,x,.498,z,.029,.016);
  }
  for(const i of ends){
    const x=i*.512;
    for(const z of [-.368,0,.368])m.box(steel,x,.306,z,.019,.238,.021);
    for(const y of [.303,.431])m.box(grey,x,y,0,.023,.023,.752);
    m.wire(grey,.021,[i*.478,.139,-.41],[i*.478,.446,-.41],
      [i*.244,.446,-.41],[i*.244,.157,-.41]);
    m.box(steel,i*.168,.029,-.536,.081,.047,.147);
  }
  m.drum(iron,.399,.337,-.311,.06,.296);lamp(m,.399,.467,-.311,tint);
  c.box(iron,0,.507,-.031,.319,.191,.263,{pitch:.6});
  c.box(steel,0,.616,.003,.286,.292,.257,{front:panel,side:base,pitch:.604});
  for(const i of ends){
    c.link(grey,[i*.166,.426,-.241],[i*.132,.687,.091],.102,.073,{side:base});
    c.box(red,i*.166,.595,.014,.047,.318,.169,{pitch:.59,side:panel});
    c.drum(iron,i*.192,.671,.051,.116,.029,{roll:quarter});
    c.drum(grey,i*.214,.671,.051,.068,.026,{roll:quarter,steps:6});
  }
  const pitch=.606;
  for(const [dist,d,h,color] of [[.047,.253,.168,iron],[.274,.236,.417,grey],[.144,.271,.044,steel],
         [.241,.242,.086,red],[.446,.256,.036,iron],[.478,.266,.042,grey],[.502,.221,.022,brass],
         [.519,.184,.016,0xf89a4d],[.532,.119,.027,0xffe4a1],[.549,.076,.029,0xffb660],[.566,.043,.026,0xffe6c1]]){
    const y=.688+Math.cos(pitch)*dist,z=.054+Math.sin(pitch)*dist;
    c.drum(color,0,y,z,d,h,{pitch,wrap:bronze,mix:dist<.45?.57:0,r:.54,glow:dist>.51?1.7:0});
  }
}

export function sculptTower(name,m,c,tint){
  switch(name){
    case '경비 초소': return outpost(m,c,tint);
    case '산탄 포대': return gunTower(m,c,tint,true);
    case '관통 포대': return gunTower(m,c,tint,false);
    case '전자기 교란기': return disruptor(m,tint);
    case '신호 감시탑': return watch(m,c,tint);
    case '선로 차단기': return barrier(m,tint);
    case '조명탄 발사대': return flare(m,c,tint);
    default: throw new Error('Unknown tower model');
  }
}
