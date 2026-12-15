import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import test from 'node:test';

const root=new URL('../../web/audio/',import.meta.url);
const manifest=JSON.parse(readFileSync(new URL('manifest.json',root)));
const game=JSON.parse(readFileSync(new URL('../../design/stage-difficulty.json',import.meta.url)));
const expected=['dispatch','build','upgrade','unlock','hit','breach','tower-lost',
                'boss-arrival','boss-down','reward','clear','failed'];

function decode(file){
  const source=fileURLToPath(new URL(file,root));
  const result=spawnSync('ffmpeg',['-hide_banner','-loglevel','error','-i',source,'-f','f32le','-'],
    {maxBuffer:24*1024*1024});
  if(result.error)throw result.error;
  assert.equal(result.status,0,result.stderr.toString());
  const samples=new Float32Array(result.stdout.buffer,result.stdout.byteOffset,result.stdout.length/4);
  let peak=0, rms=0;
  for(const s of samples){
    peak=Math.max(Math.abs(s),peak);
    rms+=s*s;
  }
  return {samples,peak,rms:20*Math.log10(Math.sqrt(rms/samples.length))};
}

test('Every campaign region gets a distinct original compact loop and the complete effects set',()=>{
  assert.deepEqual(Object.keys(manifest.score).sort(),Object.keys(game.maps).sort());
  assert.deepEqual(Object.keys(manifest.fx).sort(),expected.sort());
  assert.equal(new Set(Object.values(manifest.score).map(s=>s.bpm+'/'+s.beats)).size,8);
  const bytes=[...Object.values(manifest.score).map(x=>x.file),...Object.values(manifest.fx)]
    .map(p=>readFileSync(new URL(p,root)).length);
  assert.ok(bytes.every(size=>size<435_000));
  assert.ok(bytes.reduce((a,b)=>a+b,0)<3_000_000);
});

test('Loops decode gaplessly, are comfortably mixed, and do not clip',()=>{
  for(const score of Object.values(manifest.score)){
    const {samples,peak,rms}=decode(score.file);
    assert.equal(samples.length/2,score.samples,score.file+' MP3 trim');
    assert.ok(peak<.49&&rms>-28&&rms<-20,score.file+' loudness');
    assert.ok(Math.abs(samples[0]-samples.at(-2))<.018,score.file+' L seam');
    assert.ok(Math.abs(samples[1]-samples.at(-1))<.018,score.file+' R seam');
  }
});

test('Each cue is short, finite and peaks below the simultaneous-playback limiter',()=>{
  const durations={};
  for(const [name,file] of Object.entries(manifest.fx)){
    const {samples,peak,rms}=decode(file);
    durations[name]=samples.length/88200;
    assert.ok(peak<.80&&rms>-30&&rms<-13,file);
    assert.ok(durations[name]>.10&&durations[name]<3,file);
  }
  assert.ok(durations.clear>durations['boss-down']&&durations.clear>durations.failed);
  assert.ok(durations['boss-arrival']>durations['boss-down']);
});
