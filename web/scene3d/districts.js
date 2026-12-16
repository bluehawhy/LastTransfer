import * as T from './vendor/three.module.min.js';
import {mapTiles} from './city-tiles.js';
import {texture, seedAt} from './shapes.js';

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

function groundMap(ctx,n) {
  ctx.fillStyle='#999b96';ctx.fillRect(0,0,n,n);
  const r=seedAt(17,4,31);
  for(let i=0;i<6200;i++){
    ctx.fillStyle=r()<.45?'#30414c24':'#fff4df1a';
    ctx.fillRect(r()*n,r()*n,r()*4+1,r()*3+1);
  }
}

export function makeDistrict(world,invalidate,surfaces) {
  const [title,accent,ground,warm,sky]=districts[world.region];
  const scene=new T.Scene();
  scene.add(new T.HemisphereLight(sky,0x55535c,1.66));
  const sun=new T.DirectionalLight(warm,2.65);
  sun.position.set(-160,360,190);scene.add(sun);
  const fill=new T.DirectionalLight(0x91bfff,.55);
  fill.position.set(45,70,-80);scene.add(fill);
  const map=texture(256,groundMap);
  map.anisotropy=2;
  const mat=new T.MeshLambertMaterial({map,color:ground});
  const floor=new T.Mesh(new T.PlaneGeometry(1,1),mat);
  floor.rotation.x=-Math.PI/2;floor.position.y=-2;scene.add(floor);
  const atlas=mapTiles(world,invalidate,surfaces);
  scene.add(atlas.root);
  function update(view){
    const size=Math.max(view.width,view.height)*1.18;
    floor.scale.set(size,size,1);
    map.repeat.set(size/185,size/185);
    return atlas.update(view);
  }
  return {title,accent,scene,update,hasInfrastructure:atlas.hasInfrastructure,dispose(){
    atlas.dispose();floor.geometry.dispose();mat.dispose();map.dispose();scene.clear();
  }};
}
