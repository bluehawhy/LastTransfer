import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {landFrame} from '../../web/scene3d/aerial.js';
import {stationConcourse,streetscape} from '../../web/scene3d/urban-props.js';
import {streetSection} from '../../web/scene3d/street-details.js';

const read=path=>readFileSync(new URL('../../'+path,import.meta.url));
const regions=JSON.parse(read('web/scene3d/osm/index.json')).regions;
test('One bounded north-up development mask per campaign region',()=>{
  const names=Object.keys(regions);
  assert.equal(names.length,8);
  const unique=new Set();
  for(const key of names){
    const data=read('web/scene3d/landcover/'+key+'.webp');
    assert.equal(data.subarray(8,16).toString(),'WEBPVP8 ');
    assert.equal(data.readUInt16LE(26)&0x3fff,2048);
    assert.equal(data.readUInt16LE(28)&0x3fff,1126);
    assert.ok(data.length<600000);
    unique.add(data.subarray(128,256).toString('hex'));
  }
  assert.equal(unique.size,8);
});

test('Ground texture and details stay on the same projected metre grid after resize, zoom and pan',()=>{
  for(const world of Object.values(regions)){
    for(const [width,height,ppm] of [[320,627,.07],[412,594,.8],[1200,640,2.35]]){
      const view={x:812,z:658,width,height,scale:ppm*world.meters};
      const frame=landFrame(world,view);
      assert.ok(frame.size>Math.max(width,height));
      assert.ok(Math.abs(frame.size/frame.span-ppm)<1e-8);
      for(const [axis,p] of [[0,812],[1,658]]){
        assert.equal(frame.origin[axis],p*world.meters);
        assert.ok(Math.abs(frame.origin[axis]/frame.extent[axis]-p/(axis?919.6:1672))<1e-8);
      }
      const moved=landFrame(world,{...view,x:view.x+40/view.scale});
      assert.ok(Math.abs(moved.origin[0]-frame.origin[0]-40/ppm)<1e-8);
    }
  }
});

test('Seeded street furniture is stable, bounded, and excluded from small access ways',()=>{
  function fixture(){
    const rows=[],sink={quad:(...p)=>rows.push(p),triangle:(...p)=>rows.push(p)};
    return {trees:sink,props:sink,shade:sink,rows,count:0};
  }
  const a=fixture(),b=fixture();
  for(let type=0;type<4;type++)for(let k=0;k<800;k++){
    const section=streetSection([type,24,k,0,k+120,10]);
    streetscape(a,section);streetscape(b,section);
    if(!type)assert.equal(a.rows.length,0);
  }
  assert.equal(a.count,340);assert.deepEqual(a.rows,b.rows);
});

test('Station detailing uses the existing marker anchor and finite batched dimensions',()=>{
  for(const yaw of [-2,.2,1.4]){
    const parts=[];
    stationConcourse({shape:(...row)=>parts.push(row)},105,-72,yaw,76,0xcccc99,true);
    assert.ok(parts.length>65&&parts.length<150);
    assert.ok(parts.every(([kind,...args])=>['light','box'].includes(kind)&&args.every(Number.isFinite)));
    assert.ok(parts.some(([, ,x,,z])=>x===105&&z===-72));
  }
});
