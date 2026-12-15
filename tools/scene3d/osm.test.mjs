import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {gunzipSync} from 'node:zlib';
import {districts} from '../../web/scene3d/districts.js';

const read = p => readFileSync(new URL(p,import.meta.url));
const data = JSON.parse(read('../../web/scene3d/osm/index.json'));
const plan = JSON.parse(read('../../design/stage-difficulty.json'));
const CAP = 480_000, DaeguRatio=.967699190398124;
function projected(region,n,meters,stations){
  if(region==='daegu'){
    return [((n.lon+180)/360*16384-14036)*2048*DaeguRatio,
      ((1-Math.asinh(Math.tan(n.lat*Math.PI/180))/Math.PI)*8192-6435)*2048*DaeguRatio];
  }
  const west=Math.min(...stations.map(s=>s.lon)), east=Math.max(...stations.map(s=>s.lon));
  const north=Math.max(...stations.map(s=>s.lat)), south=Math.min(...stations.map(s=>s.lat));
  const rate=111320*Math.cos((north+south)*Math.PI/360);
  return [836*meters+(n.lon-(east+west)*.5)*rate,459.8*meters-(n.lat-(north+south)*.5)*111320];
}

test('Each atlas has compact offline packs and actual streets, apartment footprints and height provenance', () => {
  assert.equal(data.version,1);
  assert.equal(data.tile,640);
  assert.deepEqual(Object.keys(data.regions).sort(),Object.keys(districts).sort());
  for(const [region,spec] of Object.entries(data.regions)){
    let buildings=0,streets=0,apartments=0,tagged=0,measured=0,tileCount=0;
    for(const [i,file] of spec.files.entries()){
      const bytes=read('../../web/scene3d/osm/'+file);
      assert.ok(bytes.length<=CAP,file+' overflow');
      const pack=JSON.parse(gunzipSync(bytes));
      for(const [cell,[roads,footprints]] of Object.entries(pack)){
        assert.equal(spec.chunks[cell],i,file+' missing grid ownership');
        assert.match(cell,/^-?\d+,-?\d+$/); tileCount++;
        for(const row of roads){
          assert.equal(row.length,6); assert.ok(row.every(Number.isInteger));
          assert.ok(row[0]>=0&&row[0]<=3&&row[1]>=5&&row[1]<=96);
          streets++;
        }
        for(const row of footprints){
          assert.ok(row.length>=9&&row.length%2===1&&row.every(Number.isInteger));
          assert.ok(row[0]>=0&&row[0]<=2&&row[1]>=2&&row[2]>=0&&row[2]<=2);
          buildings++;apartments+=row[0]===1;tagged+=row[2]>0;measured+=row[2]===2;
        }
      }
    }
    assert.equal(tileCount,Object.keys(spec.chunks).length);
    assert.deepEqual(spec.counts,[streets,buildings,apartments,tagged,measured],region);
    assert.ok(streets>1000&&apartments>25&&tagged>0,region+' very sparse');
  }
});

test('Campaign targets lie near exported geometry in the same game projection',()=>{
  for(const [region,spec] of Object.entries(data.regions)){
    const config=plan.maps[region];
    const {stations}=JSON.parse(read('../../design/'+config.network));
    for(const target of config.targets){
      const node=stations[target.station_id];
      const [x,z]=projected(region,node,spec.meters,Object.values(stations));
      const ix=Math.floor(x/data.tile), iz=Math.floor(z/data.tile);
      let hits=0;
      for(let i=ix-1;i<=ix+1;i++)for(let j=iz-1;j<=iz+1;j++)if(spec.chunks[i+','+j]!==undefined)hits++;
      assert.ok(hits>=3,region+'/'+target.name);
    }
  }
});
