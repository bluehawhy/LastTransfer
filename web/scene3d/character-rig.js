import * as T from './vendor/three.module.min.js';
import {clamp} from './shapes.js';
import {characterMesh, joints} from './character-mesh.js';

const WALK=[7,8,9,13,14,15], ARMS=[4,5,6,10,11,12];
const maxSpan=.25+.246-.0015;
const zero=[0,0,.34,0,0,0,0,.25,.25,.86,1.14,0,0,.18,0];
export const closeRigLimit=width=>width<700?7:10;
export const closeRigThreshold=34;

// Planar two-link IK for the skin rig. C++ provides irregular gait phase,
// shoulder/arm gestures and contact response. This leaves toes on the ground
// during the supporting part of the gait, including when paused mid pose.
export function flex(down,forward,upper,lower,sign=1) {
  const dist=clamp(Math.hypot(down,forward),Math.abs(upper-lower)+.001,upper+lower-.001);
  const bend=sign*Math.acos(clamp((dist*dist-upper*upper-lower*lower)/(2*upper*lower),-1,1));
  return [Math.atan2(forward,down)+Math.atan2(lower*Math.sin(bend),upper+lower*Math.cos(bend)),bend];
}

// Uses only current battle state and the shared WASM snapshot. No renderer
// clock creep when a dialog pauses the game, no asynchronous pose reads.
export function rigPose(b, kind, pose, contact) {
  const [rise,sway,hunch,twist,neck,lt,rt,lk,rk,la,ra,reach,lean,jaw,stagger]=pose;
  const crawler=kind===1, heavy=kind===2, attack=contact>=0;
  const body=b[0], spine=b[1], chest=b[2], head=b[3];
  const pelv=crawler?.55+(hunch-1.09)*.16:.04+(hunch-.34)*.1;
  body.position.set(sway*.73,(crawler?.219:.545)+rise*(crawler?.4:.63),lean);
  body.rotation.set(pelv,0,0,'YXZ');
  const a=hunch*.59-pelv;
  spine.rotation.set(a,twist*.38,0,'YXZ');
  chest.rotation.set(hunch*.41,twist*.62,-sway*.23,'YXZ');
  head.rotation.set((crawler?-.72:-.53)*hunch-.08*jaw,twist*.32,neck*.64,'YXZ');
  for(let i=0;i<2;i++){
    const side=i?1:-1, arm=b[ARMS[i*3]], elbow=b[ARMS[i*3+1]], wrist=b[ARMS[i*3+2]];
    const gesture=i?ra:la, thigh=i?rt:lt, knee=i?rk:lk;
    const hip=b[WALK[i*3]], shin=b[WALK[i*3+1]], foot=b[WALK[i*3+2]];
    const hipY=body.position.y-.016*Math.cos(pelv);
    let ground=.069, stride=0, heel=0;
    if(crawler) {
      // Braced rear feet; alternating boot lift moves alongside the hands.
      ground+=attack?.014:Math.max(0,knee-.26)*.11;
      stride=-.255+thigh*.096+side*.041-(reach??0)*.047;
    } else if(attack) {
      stride=side*.071-.025*reach;
    } else {
      stride=thigh*(heavy?.37:.44);
      ground+=Math.max(0,knee-.29)*(heavy?.15:.23);
      heel=Math.max(0,knee-.26)*.38;
    }
    const down=Math.min(hipY-ground,maxSpan);
    const [leg,bend]=flex(down,stride,.25,.246);
    hip.rotation.set(-leg-pelv,0,side*(crawler?.42:.036),'YXZ');
    shin.rotation.set(bend,0,0,'YXZ');
    foot.rotation.set(leg-bend+heel,-side*.1,side*(crawler?-.32:-.034),'YXZ');

    if(crawler&&(!attack||gesture<.83)){
      // Keep the low crawler's hands on alternating supporting reaches.
      const y=body.position.y+.125*Math.cos(pelv)+.138*Math.cos(pelv+a)+.058*Math.cos(hunch);
      const wristGround=.074+(!attack?Math.max(0,thigh-.52)*.19:0);
      const [reachArm,bent]=flex(Math.min(y-wristGround,.341),.13+thigh*.13,.19,.162,-1);
      arm.rotation.set(-reachArm-hunch,0,side*.23,'YXZ');
      elbow.rotation.set(bent,0,0,'YXZ');
      wrist.rotation.set(reachArm-bent-.6,-side*.16,0,'YXZ');
    } else {
      const shoulder=gesture+hunch*(attack?.94:.58);
      const curl=(heavy?.26:.46)+(reach??0)*.07;
      arm.rotation.set(-shoulder,side*.08,side*(heavy?.25:.16),'YXZ');
      elbow.rotation.set(-curl,side*.1,0,'YXZ');
      wrist.rotation.set(.22+stagger*.26,side*.21,-side*.14,'YXZ');
    }
  }
}

function bind(geometry,material, kind) {
  const mesh=new T.SkinnedMesh(geometry,material);
  const bones=joints.map((_,i)=>{const b=new T.Bone();b.name='metro-joint-'+i;return b});
  for(let i=0;i<joints.length;i++){
    const [p,x,y,z]=joints[i], [,px,py,pz]=joints[p]??[-1,0,0,0];
    (bones[p]??mesh).add(bones[i]);
    bones[i].position.set(x-px,y-py,z-pz);
  }
  mesh.bind(new T.Skeleton(bones));
  rigPose(bones,kind,zero,-1);
  mesh.frustumCulled=false; // The caller already culls, after placing the rig.
  mesh.visible=false;
  return {mesh,bones,seen:0,kind};
}

function characterMaterial(hit=false) {
  const material=new T.MeshStandardMaterial({
    vertexColors:true,roughness:.81,metalness:.055,
    emissive:hit?0xad5b3a:0x000000,emissiveIntensity:hit?.22:0,
  });
  // Fine cloth grain and broad worn patches in bind space. They follow the
  // animation, unlike a world-space noise overlay. Inexpensive derivatives
  // fade the weave when the texel would be smaller than a screen pixel.
  material.onBeforeCompile=shader=>{
    shader.vertexShader='attribute float surfaceTag;\nvarying float finishTag;\nvarying vec3 fiberCoord;\n'+shader.vertexShader;
    shader.vertexShader=shader.vertexShader.replace('#include <begin_vertex>',
      '#include <begin_vertex>\nfiberCoord=position;finishTag=surfaceTag;');
    shader.fragmentShader='varying float finishTag;\nvarying vec3 fiberCoord;\n'+shader.fragmentShader;
    shader.fragmentShader=shader.fragmentShader.replace('#include <color_fragment>',
      `#include <color_fragment>
      vec3 fabric=fiberCoord*136.0;
      float density=length(fwidth(fabric));
      float woven=cos(fabric.x+fabric.z)*cos(fabric.y*1.21);
      float wrinkle=sin(19.0*fiberCoord.y+8.7*fiberCoord.x)*sin(24.0*fiberCoord.z-3.6*fiberCoord.y);
      float isSkin=1.0-smoothstep(.14,.4,abs(finishTag-1.0));
      float isPlate=smoothstep(1.6,1.99,finishTag);
      float skinMottle=sin(dot(fiberCoord,vec3(72.,118.,48.)))*sin(dot(fiberCoord,vec3(141.,-71.,98.)));
      float grain=(1.0-smoothstep(.6,3.7,density));
      float variation=mix(.97+.081*wrinkle+.051*woven*grain,.992+.034*skinMottle,isSkin);
      diffuseColor.rgb*=mix(variation,.97+.075*wrinkle,isPlate);`);
    shader.fragmentShader=shader.fragmentShader.replace('#include <roughnessmap_fragment>',
      '#include <roughnessmap_fragment>\nroughnessFactor *= mix(.99+.052*wrinkle,.69+.054*skinMottle,isSkin)-.14*isPlate;');
  };
  return material;
}

export class CharacterPool {
  constructor(scene) {
    this.scene=scene;
    this.geometries=[];
    this.slots=new Map();
    this.generation=0;
    this.free=Array.from({length:8},()=>[]);
    this.field=false;
    this.material=null;
    this.hitMaterial=null;
    // A soft cool rim and a weak warm face fill pick out the anatomy against
    // the evening city without adding a light (or shadow draw) per character.
    const cool=new T.DirectionalLight(0x90b5ce,.96);
    cool.position.set(80,100,-130);
    const warm=new T.DirectionalLight(0xffd6a0,.48);
    warm.position.set(40,110,120);
    this.scene.add(cool,warm);
  }

  select(units,width,field=false) {
    const visible=[];
    for (const u of units) if(!u.dead&&u.size>=closeRigThreshold)visible.push(u);
    visible.sort((a,b)=>(
      (Math.hypot(a.x,a.z)-(a.kind===2?72:0)-(this.slots.has(a.id)?8:0)) -
      (Math.hypot(b.x,b.z)-(b.kind===2?72:0)-(this.slots.has(b.id)?8:0))
    ));
    const picked=visible.slice(0,closeRigLimit(width));
    // Free old slots before allocating to a new wave. Never retain an
    // unbounded number of per-zombie skeletons through a whole campaign.
    for(const [id,s] of this.slots) if(this.field!==field||!picked.some(u=>u.id===id&&u.kind===s.kind)){
      s.mesh.removeFromParent();
      s.mesh.visible=false;
      if(this.free[s.variant].length<(s.variant>=4?2:3))this.free[s.variant].push(s);
      else s.mesh.skeleton.dispose();
      this.slots.delete(id);
    }
    this.field=field;
    this.generation++;
    return new Set(picked.map(u=>u.id));
  }

  place({id,x,z,kind,size,yaw,contact},pose) {
    let slot=this.slots.get(id);
    if(!slot){
      this.material??=characterMaterial();
      const palette=kind===0&&(id%3===1)?1:0;
      const variant=(palette?3:kind)+(this.field?4:0);
      const geo=this.geometries[variant]??=characterMesh(kind,palette,this.field);
      slot=this.free[variant].pop()??bind(geo,this.material,kind);
      slot.variant=variant;
      this.slots.set(id,slot);
      this.scene.add(slot.mesh);
    }
    const {mesh,bones}=slot;
    mesh.visible=true;
    slot.seen=this.generation;
    mesh.position.set(x,.08,z);
    mesh.rotation.set(0,yaw,0);
    mesh.scale.setScalar(size*(kind===2?1.08:1.01));
    rigPose(bones,kind,pose,contact);
    if(pose[14]>.48) {
      this.hitMaterial??=characterMaterial(true);
      mesh.material=this.hitMaterial;
    } else mesh.material=this.material;
  }

  end() {
    for(const slot of this.slots.values())if(slot.seen!==this.generation)slot.mesh.visible=false;
  }

  dispose() {
    for(const slot of this.slots.values()){
      slot.mesh.removeFromParent();
      slot.mesh.skeleton.dispose();
    }
    this.slots.clear();
    for (const list of this.free)for(const slot of list)slot.mesh.skeleton.dispose();
    this.free=Array.from({length:8},()=>[]);
    for(const geo of this.geometries)geo?.dispose();
    this.material?.dispose();
    this.hitMaterial?.dispose();
  }
}
