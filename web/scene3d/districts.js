import * as T from './vendor/three.module.min.js';
import {mapTiles} from './city-tiles.js';
import {aerial} from './aerial.js';
import {districtPilot} from './city-pilot.js';

export const districts = {
  gwangju:      ['광주',        0xffd595, 0x50584f, 0xffd7a6, 0xcde1ed],
  daejeon:      ['대전',        0x88e4df, 0x435458, 0xffd2ad, 0xb6dcf5],
  'busan-city': ['부산광역시',  0xffc28c, 0x404f58, 0xffc6a0, 0xaecee6],
  daegu:        ['대구',        0xffb27e, 0x56514c, 0xffc8a0, 0xd2dfed],
  incheon:      ['인천',        0xa6e4ff, 0x465260, 0xe8d0be, 0xb3d3f4],
  'seoul-city': ['서울특별시',  0xffb4b5, 0x48485a, 0xffcbac, 0xbdc9ed],
  busan:        ['부산권',      0xffd597, 0x415255, 0xf8d39d, 0xc6ddee],
  capital:      ['수도권',      0xbcc5ff, 0x505065, 0xf0c9b5, 0xc1cbe9],
};

export function makeDistrict(world,invalidate,surfaces) {
  const [title,accent,,warm,sky]=districts[world.region];
  const scene=new T.Scene();
  scene.add(new T.HemisphereLight(sky,0x5e7387,1.52));
  const sun=new T.DirectionalLight(warm,4.85);
  sun.position.set(-362,335,-173);scene.add(sun);
  const fill=new T.DirectionalLight(0xacc9ef,.88);
  fill.position.set(55,28,130);scene.add(fill);
  const ground=aerial(world,invalidate);
  scene.add(ground.floor);
  const atlas=mapTiles(world,invalidate,surfaces,ground.texture);
  scene.add(atlas.root);
  const pilot=districtPilot(world,invalidate,surfaces);
  if(pilot)scene.add(pilot.group);
  function update(view){
    ground.update(view);
    const measured=pilot?.prepare(view);
    // Eliminate the legacy theatrical relief under a coherent street-level
    // frame; otherwise the ground behind a 12 cm curb drops by 55 cm.
    const underground=view.field&&pilot?.profile.keepStreetOnFallback&&pilot.isTarget(view.station);
    if(view.field&&(measured||underground))ground.floor.position.y=-.028;
    return atlas.update({...view,pilot:measured});
  }
  function credits(){
    if(!pilot?.state.active)return '© OpenStreetMap contributors';
    return '© OpenStreetMap contributors · Overture Maps · '+pilot.profile.credit;
  }
  return {title,accent,scene,pilot,update,credits,hasInfrastructure:atlas.hasInfrastructure,
    measuredLight(active){
      const fieldTone=world.region==='gwangju'?0xf1e2c7:0xdeecf4;
      sun.color.set(active?fieldTone:warm);sun.intensity=active?(world.region==='gwangju'?2.15:2.42):4.85;
    },dispose(){
    pilot?.dispose();atlas.dispose();ground.dispose();scene.clear();
  }};
}
