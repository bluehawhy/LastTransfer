import * as T from './vendor/three.module.min.js';
import {Batch,browning,color,colors,retained,solid} from './pilot-mesh.js';
import {insideRing} from './pilot-buildings.js';
import {foliage} from './urban-props.js';
import {seedAt} from './shapes.js';

const grass=colors([0x5f6b53,0x676d55,0x65704e,0x776e51]);
const bark=color(0x525047), crown=colors([0xc3ccad,0xadb7a4,0xb6c29a,0xc7c6ac]);

// Only documented park polygons decide the location and outer boundary.
// Grading, distribution and species of canopy, and wear are game dressing.
export function measuredGreens(data,binding,buildingMask){
  const root=new T.Group(), ground=new Batch(3.5), stems=new Batch(), leaves=new Batch();
  const chunks=data.greens??[];
  let trees=0;
  for(const [i,green] of chunks.entries()){
    const rings=green.rings.map(r=>r.map(p=>new T.Vector2(...p)));
    if(!rings.length)continue;
    const tris=T.ShapeUtils.triangulateShape(rings[0],rings.slice(1));
    const vertices=rings.flat(),p=v=>[v.x,.013,v.y];
    for(const [a,b,c] of tris)ground.tri(p(vertices[c]),p(vertices[b]),p(vertices[a]),grass[i%grass.length]);
    const main=rings[0];
    const ext=main.reduce((b,p)=>[Math.min(b[0],p.x),Math.min(b[1],p.y),Math.max(b[2],p.x),Math.max(b[3],p.y)],
      [Infinity,Infinity,-Infinity,-Infinity]);
    for(let x=Math.floor(ext[0]/9)*9;x<ext[2]&&trees<42;x+=9)
      for(let z=Math.floor(ext[1]/9)*9;z<ext[3]&&trees<42;z+=9){
        const random=seedAt(x,z,64+i),u=x+random()*5,v=z+random()*5;
        if(random()<.16||!insideRing([u,v],green.rings[0])||
           green.rings.slice(1).some(r=>insideRing([u,v],r))||buildingMask.owns(u,v))continue;
        const path=binding.nearest(u,v,()=>true,16);
        if(path&&path.distance<path.road.width*.5+1.24)continue;
        const h=3.0+random()*2.28,w=1.45+random()*1.10;
        trees++;
        solid(stems,u,v,.022,.17,.19,h,bark,bark);
        if(typeof document!=='undefined')for(let q=0;q<3;q++){
          const angle=q*Math.PI/3+random()*.28,a=Math.sin(angle)*w,b=Math.cos(angle)*w;
          leaves.quad([u-a,h-w*.61,v-b],[u+a,h-w*.61,v+b],
            [u+a,h+w*1.13,v+b],[u-a,h+w*1.13,v-b],crown[(q+i)%crown.length],
            [[0,0],[1,0],[1,1],[0,1]]);
        }
      }
  }
  const materials=[],maps=[];
  if(ground.triangles){
    const mat=new T.MeshStandardMaterial({vertexColors:true,roughness:.96,side:T.DoubleSide});
    browning(mat,'pilot-park');materials.push(mat);
    const floor=ground.mesh(mat,'pilot:documented greens',true);floor.castShadow=false;
    retained(root,floor);
  }
  if(stems.triangles){
    const mat=new T.MeshStandardMaterial({vertexColors:true,roughness:.89});
    materials.push(mat);retained(root,stems.mesh(mat,'pilot:decorative tree stems',true));
  }
  if(leaves.triangles){
    const mat=foliage();materials.push(mat);maps.push(mat.map);
    const cloud=leaves.mesh(mat,'pilot:decorative tree canopy');
    retained(root,cloud);
  }
  return {root,materials,maps,treeCount:trees,parkCount:chunks.length};
}
