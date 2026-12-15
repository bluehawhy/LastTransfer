import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import vm from 'node:vm';
import test from 'node:test';

const player=readFileSync(new URL('../../web/audio/player.js',import.meta.url),'utf8');
const manifest=JSON.parse(readFileSync(new URL('../../web/audio/manifest.json',import.meta.url)));
function harness(){
  const actions=[],requests=[],keys=new Map(),listeners={};
  class Context extends EventTarget {
    state='suspended';
    currentTime=0;
    destination={};
    constructor(){super();actions.push(['context',this]);}
    resume(){this.state='running';return Promise.resolve();}
    suspend(){this.state='suspended';return Promise.resolve();}
    createGain(){
      return {gain:{value:0,cancelScheduledValues(){},setValueAtTime(){},setTargetAtTime(){}},
        connect(){},disconnect(){}};
    }
    createDynamicsCompressor(){
      return {threshold:{},ratio:{},attack:{},release:{},connect(){}};
    }
    decodeAudioData(data){return Promise.resolve({duration:data.duration});}
    createBufferSource(){
      return new class extends EventTarget {
        connect(){}
        disconnect(){}
        start(t, offset=0){actions.push(['start',this.loop,this.buffer.duration,t,offset]);}
        stop(t){actions.push(['stop',this.loop,t]);}
      };
    }
  }
  const window={AudioContext:Context};
  const doc={hidden:false,currentScript:{src:'https://example.test/sub/audio/player.js'},
    addEventListener:(type,fn)=>{listeners[type]=fn;}};
  const sandbox={window,document:doc,URL,performance:{now:()=>0},
    localStorage:{getItem:key=>keys.get(key)??null,setItem:(k,v)=>keys.set(k,v)},
    addEventListener:(type,fn)=>{listeners[type]=fn;},
    fetch:async url=>{
      const file=url.pathname.split('/').at(-1);
      assert.equal(url.origin,'https://example.test');
      assert.ok(url.pathname.startsWith('/sub/audio/'));
      requests.push(file);
      const tracks=Object.values(manifest.score),s=tracks.find(x=>x.file===file);
      return {ok:true,json:async()=>manifest,arrayBuffer:async()=>({duration:s?s.samples/s.rate:1})};
    }};
  vm.runInNewContext(player,sandbox);
  const sound=window.LastTransferSound;
  const tick=()=>new Promise(resolve=>setImmediate(resolve));
  const count=(type,loop)=>actions.filter(a=>a[0]===type&&a[1]===loop).length;
  return {doc,sound,requests,actions,tick,count,keys,fire:(type,value)=>listeners[type](value)};
}

test('Audio waits for a trusted interaction, resumes at the same point, and uses one loop per stage',async()=>{
  const h=harness();
  h.sound.begin(1,'gwangju');h.sound.pause(1,false);
  h.fire('pointerup',{isTrusted:false});await h.tick();
  assert.deepEqual(h.requests,[]);
  h.fire('pointerup',{isTrusted:true});await h.tick();
  assert.equal(h.count('start',true),1);
  const ctx=h.actions[0][1];
  ctx.currentTime=3;
  h.sound.pause(1,true);h.sound.pause(1,true);await h.tick();
  assert.equal(h.count('stop',true),1);
  h.sound.pause(1,false);await h.tick();
  assert.equal(h.count('start',true),2);
  const last=h.actions.filter(a=>a[0]==='start'&&a[1]).at(-1);
  assert.ok(Math.abs(last[4]-3)<.1);
  h.sound.begin(2,'capital');h.sound.pause(2,false);
  h.sound.leave(1);await h.tick();
  assert.equal(h.count('start',true),3);
  assert.equal(h.count('stop',true),2);
  assert.ok(h.requests.includes('capital.mp3'));
});

test('Mix settings persist; low-priority and stale effects do not stack',async()=>{
  const h=harness();
  h.sound.begin(1,'daegu');h.sound.pause(1,false);
  h.fire('touchend',{isTrusted:true});await h.tick();
  h.sound.play(1,'hit');h.sound.play(1,'hit');h.sound.play(1,'hit');await h.tick();
  assert.equal(h.count('start',undefined),1);
  h.sound.play(1,'boss-down');h.sound.end(1,true);h.sound.end(1,true);await h.tick();
  const cues=h.actions.filter(a=>a[0]==='start'&&!a[1]);
  assert.equal(cues.length,3);
  assert.ok(cues[2][3]-cues[1][3]>=1.2);
  h.sound.configure(false,.33,.46);h.sound.play(1,'build');await h.tick();
  assert.equal(h.count('start',undefined),3);
  assert.deepEqual(JSON.parse(h.keys.get('lastTransfer.audio.v1')),{enabled:false,music:.33,effects:.46});
  h.sound.leave(1);h.sound.play(1,'clear');await h.tick();
  assert.equal(h.count('start',undefined),3);
});
