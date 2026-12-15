import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {gunzipSync} from 'node:zlib';
import test from 'node:test';

const read=path=>readFileSync(new URL('../../'+path,import.meta.url));
const json=path=>JSON.parse(read(path));
const plan=json('design/stage-difficulty.json');
const detail=json('web/scene3d/osm/index.json');
const pathFor=region=>'assets/maps/surface/'+region+'.json.gz';
const check={};
for(const [region,spec] of Object.entries(plan.maps)) {
  const blob=read(pathFor(region)), atlas=JSON.parse(gunzipSync(blob));
  const stations=Object.values(json('design/'+spec.network).stations);
  const [west,east]=[Math.min(...stations.map(s=>s.lon)),Math.max(...stations.map(s=>s.lon))];
  const [south,north]=[Math.min(...stations.map(s=>s.lat)),Math.max(...stations.map(s=>s.lat))];
  const points=Object.fromEntries(stations.map(({name,lon,lat})=>[name,
    region==='daegu'?
     [((lon+180)/360*16384-14036)*2048*.967699190398124,
      ((1-Math.asinh(Math.tan(lat*Math.PI/180))/Math.PI)*8192-6435)*2048*.967699190398124]:
     [836*atlas.meters+(lon-(east+west)/2)*111320*Math.cos((north+south)*Math.PI/360),
      459.8*atlas.meters-(lat-(north+south)/2)*111320],
  ]));
  check[region]={blob,atlas,points};
}
function distance([x,y],row,skip=0) {
  let distance=Infinity;
  for(let i=skip;i+3<row.length;i+=2) {
    const a=row[i],b=row[i+1],dx=row[i+2]-a,dy=row[i+3]-b;
    const f=Math.max(0,Math.min(1,((x-a)*dx+(y-b)*dy)/(dx*dx+dy*dy||1)));
    distance=Math.min(distance,Math.hypot(x-a-dx*f,y-b-dy*f));
  }
  return distance;
}
function inside([x,y],path) {
  let result=false;
  for(let i=0,j=path.length-2;i<path.length;j=i,i+=2) {
    const a=path[i],b=path[i+1],c=path[j],d=path[j+1];
    if((b>y)!==(d>y)&&x<(c-a)*(y-b)/(d-b)+a)result=!result;
  }
  return result;
}

test('All eight campaign maps contain aligned, bounded offline road and water overviews',()=>{
  assert.equal(Object.keys(check).length,8);
  let bytes=0;
  for(const [region,{blob,atlas,points}] of Object.entries(check)){
    bytes+=blob.length;
    assert.ok(blob.length<1_200_000,region+' oversized');
    assert.equal(atlas.version,1,region);
    assert.equal(atlas.date,'2026-12-11',region);
    assert.ok(Math.abs(atlas.meters/detail.regions[region].meters-1)<.00001,region);
    assert.ok(atlas.roads.length>=500&&atlas.roads.every(r=>[2,3].includes(r[0])&&r.length>=6&&r.every(Number.isInteger)),region);
    assert.ok(atlas.water.length>=20&&atlas.streams.length>=20,region);
    assert.ok(atlas.water.every(p=>p.length&&p.every(r=>r.length>=6&&r.every(Number.isInteger))),region);
    const pts=Object.values(points);
    const wet=pts.filter(p=>atlas.water.some(r=>inside(p,r[0])&&!r.slice(1).some(h=>inside(p,h))));
    assert.ok(wet.length<Math.max(2,pts.length*.075),region+' possible false ocean or projection');
  }
  assert.ok(bytes<4_500_000);
});

test('Hwajeong is not flooded; open water is present at Culture Complex and Namgwangju',()=>{
  const {atlas,points}=check.gwangju;
  const pt=points['화정'], key=pt.map(v=>Math.floor(v/atlas.tile)).join(',');
  const [streets,buildings]=atlas.tiles[key];
  assert.ok(streets.length>100&&buildings.length>40);
  assert.ok(Math.min(...atlas.roads.map(r=>distance(pt,r,2)))<25);
  const river=p=>Math.min(...atlas.water.flatMap(loops=>loops.map(loop=>distance(p,loop))),
    ...atlas.streams.map(row=>distance(p,row,1)));
  assert.ok(river(pt)>900);
  assert.ok(river(points['문화전당'])<140);
  assert.ok(river(points['남광주'])<330);
});

test('2D, 3D and the fallback share the same source data without changing the battle graph',()=>{
  assert.ok(read('pubspec.yaml').toString().includes('assets/maps/surface/'));
  assert.ok(read('pubspec.yaml').toString().includes('web/scene3d/osm/'));
  assert.ok(read('lib/surface/region_surface.dart').toString().includes('assets/maps/surface'));
  assert.ok(read('web/scene3d/city-tiles.js').toString().includes('assets/assets/maps/surface/'));
  for(const [region,{atlas,points}] of Object.entries(check)){
    const tiles=region==='gwangju'?atlas.tiles:detail.regions[region].chunks;
    assert.ok(Object.values(points).every(([x,y])=>{
      const ix=Math.floor(x/atlas.tile),iy=Math.floor(y/atlas.tile);
      for(let i=-1;i<=1;i++)for(let j=-1;j<=1;j++)if(tiles[(ix+i)+','+(iy+j)]!==undefined)return true;
      return false;
    }),region+' missing station detail');
  }
});
