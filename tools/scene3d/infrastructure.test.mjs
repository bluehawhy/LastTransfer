import assert from 'node:assert/strict';
import test from 'node:test';
import {readFileSync} from 'node:fs';
import {gunzipSync} from 'node:zlib';
import {streetSection,streetMeshes,roofFits,apartmentRoof} from '../../web/scene3d/street-details.js';
import {clipRailSegment,railShape,crossingShape,readInfrastructure} from '../../web/scene3d/track-details.js';

const root=new URL('../../',import.meta.url);
const load=path=>JSON.parse(gunzipSync(readFileSync(new URL(path,root))));
function q(){
  const shapes=[];
  return {shapes,quad:(...args)=>shapes.push(args.slice(0,4))};
}
test('Asphalt, shoulders and markings follow the same OSM bearing and width',()=>{
  const faces={asphalt:q(),walk:q(),paint:q()};
  const row=[3,24,8,11,8,90];
  const a=streetSection(row);
  assert.equal(a.half,6);
  assert.equal(a.ux,0);assert.equal(a.uz,1);
  streetMeshes(faces,row,false,true);
  assert.equal(faces.asphalt.shapes.length,1);
  assert.deepEqual([...new Set(faces.asphalt.shapes.flat().map(p=>p[0]))].sort((a,b)=>a-b),[2,14]);
  assert.ok(faces.walk.shapes.length>4&&faces.paint.shapes.length>10);
  assert.ok(faces.paint.shapes.flat().every(([, ,z])=>z>11&&z<90));
  assert.equal(streetSection([0,20,0,0,10,0],true),null);
  assert.equal(streetSection([2,20,0,0,0,0]),null);
});
test('Only reported marked crossings create transverse stripes with the OSM heading',()=>{
  const faces=q();
  crossingShape(faces,[32,84,0,12]);
  assert.ok(faces.shapes.length>10);
  for(const [x,y,z] of faces.shapes.flat()){
    assert.ok(x>26&&x<38&&y>0&&z>=82.6&&z<=85.4);
  }
  let bad=q();crossingShape(bad,[32,84,0,0]);assert.equal(bad.shapes.length,0);
});
test('Rail details clip to the same center line, maintain gauge, and keep tunnels off the surface',()=>{
  const box=[-9,-14,9,26];
  assert.deepEqual(clipRailSegment(0,-30,0,50,box),[.2,.7]);
  assert.equal(clipRailSegment(10,-30,10,50,box),null);
  const rail=[0,0,-30,0,50],main=q(),bridge=q(),tunnel=q();
  railShape(main,rail,box,true);railShape(bridge,[1,...rail.slice(1)],box,true);
  railShape(tunnel,[2,...rail.slice(1)],box,true);
  assert.equal(tunnel.shapes.length,0);
  assert.ok(bridge.shapes.flat().every(p=>p[1]>4.7));
  const tops=main.shapes.filter(face=>face.every(p=>p[1]>.4&&p[1]<.5));
  assert.equal(tops.length,2);
  const gauge=tops.map(f=>f.reduce((sum,p)=>sum+p[0],0)/4).sort((a,b)=>b-a);
  assert.ok(Math.abs(gauge[0]-gauge[1]-1.436)<1e-9);
  assert.ok(main.shapes.length>70);
});
test('Apartment equipment remains in the original, possibly concave, roof polygon',()=>{
  const points=[[0,0],[28,0],[28,6],[9,6],[9,19],[0,19]].map(([x,y])=>({x,y}));
  assert.equal(roofFits(points,7,3,1,1),true);
  assert.equal(roofFits(points,16,9,1,1),false);
  assert.equal(roofFits(points,8,6,1.2,1.2),false);
  const slab=[[0,0],[32,0],[32,19],[0,19]].map(([x,y])=>({x,y}));
  const roof=q();apartmentRoof(roof,slab,16,true);
  assert.ok(roof.shapes.length>=30);
  assert.ok(roof.shapes.flat().every(([x,y,z])=>x>0&&x<32&&z>0&&z<19&&y>=16));
});
test('All eight infrastructure packs retain the surface-pack metre projections and valid local features',()=>{
  const names=['gwangju','daejeon','busan-city','daegu','incheon','seoul-city','busan','capital'];
  let marked=0,elevated=0,underground=0,amount=0;
  for(const name of names){
    const pack=load('web/scene3d/infrastructure/'+name+'.json.gz');
    const surface=load('assets/maps/surface/'+name+'.json.gz');
    const world={region:name,meters:surface.meters};
    const rendered=readInfrastructure(pack,world);
    assert.equal(rendered.rails.length,pack.rails.length,name);
    assert.equal(rendered.crossings.length,pack.crossings.length,name);
    assert.ok(pack.rails.length>0,name);
    for(const [k,...xy] of rendered.rails){
      assert.ok(xy.every(v=>Math.abs(v)<300000),name);
      assert.ok(xy.some((v,i)=>i>1&&v!==xy[i%2]),name);
      if(k===1)elevated++;if(k===2)underground++;
      amount++;
    }
    marked+=pack.crossings.length;
  }
  assert.ok(amount>400&&elevated>0&&underground>0);
  assert.ok(marked>0);
});
test('Missing or incompatible infrastructure never feeds an invalid map',()=>{
  assert.throws(()=>readInfrastructure({version:1,region:'abc',meters:1,rails:[],crossings:[]},{region:'def',meters:1}));
  assert.throws(()=>readInfrastructure({version:1,region:'abc',meters:2,rails:[],crossings:[]},{region:'abc',meters:1}));
  const filtered=readInfrastructure({version:1,region:'abc',meters:1,rails:[[9,0,0,4,4]],crossings:[[0,0,3],['bad',0,0,4]]},{region:'abc',meters:1});
  assert.deepEqual(filtered,{rails:[],crossings:[]});
});
