/* LastTransfer's original, same-origin Web Audio score. No autoplay or fetch
 * until a real gesture and either an operation or an opt-in settings preview. */
(() => {
  'use strict';
  const base = new URL('.', document.currentScript.src);
  const prefsKey = 'lastTransfer.audio.v1';
  const defaults = {enabled:true, music:.52, effects:.70};
  const clamp = (v,min,max) => Math.min(max,Math.max(min,v));
  const validPrefs = value => ({
    enabled:typeof value?.enabled==='boolean'?value.enabled:defaults.enabled,
    music:Number.isFinite(value?.music)?clamp(value.music,0,1):defaults.music,
    effects:Number.isFinite(value?.effects)?clamp(value.effects,0,1):defaults.effects,
  });
  let prefs=defaults;
  try {prefs=validPrefs(JSON.parse(localStorage.getItem(prefsKey)));} catch (_) {}
  let context, bg, fx, compressor, manifest;
  let operation=null, theme=null, lastTheme=null, revision=0, generation=0, pending=null;
  let paused=true, hidden=document.hidden, cueSequence=0, nowPlaying, position=0, releaseAt=0;
  let lastHit=-Infinity, lastBossDown=-Infinity, importantUntil=-Infinity, ending=false, primed=null;
  const activeCues=new Set(), clips=new Map();
  const priority=new Set(['boss-arrival','boss-down','clear','failed','breach','tower-lost']);
  const themes=new Set(['gwangju','daejeon','busan-city','daegu','incheon','seoul-city','busan','capital']);
  const allowed=new Set(['dispatch','build','upgrade','unlock','hit','breach','tower-lost',
    'boss-arrival','boss-down','reward','clear','failed']);

  function createContext(){
    const Engine=window.AudioContext||window.webkitAudioContext;
    if(!Engine)return false;
    try{
      context=new Engine();
      bg=context.createGain();
      fx=context.createGain();
      compressor=context.createDynamicsCompressor();
      compressor.threshold.value=-8;
      compressor.ratio.value=5;
      compressor.attack.value=.005;
      compressor.release.value=.18;
      bg.connect(compressor);fx.connect(compressor);compressor.connect(context.destination);
      bg.gain.value=0;
      fx.gain.value=prefs.enabled?prefs.effects:0;
      context.addEventListener('statechange',sync);
      return true;
    }catch(_){context=null;return false;}
  }

  function unlock(event){
    if(event && !event.isTrusted)return;
    if(hidden||!prefs.enabled)return;
    // On touch browsers activation is granted on pointer-up/touch-end, not
    // first contact. Invoke resume directly inside the trusted event callback.
    if(!context && !createContext())return;
    const res=context.state==='running'?Promise.resolve():context.resume();
    res.then(()=>{sync();flush();}).catch(()=>{});
  }
  for(const type of ['pointerup','touchend','keydown'])
    addEventListener(type,unlock,{passive:true,capture:true});

  async function asset(path) {
    const res=await fetch(new URL(path,base));
    if(!res.ok)throw Error('Audio asset unavailable');
    return res;
  }
  function catalog(){
    return manifest??=(asset('manifest.json').then(r=>r.json())
      .catch(err=>{manifest=null;throw err;}));
  }
  async function clip(name, music=false){
    const index=await catalog();
    const spec=music?index.score[name]:{file:index.fx[name]};
    if(!spec?.file||(music&&name!==theme))throw Error('Inactive score or unknown cue');
    if(!clips.has(spec.file)){
      const res=asset(spec.file).then(r=>r.arrayBuffer()).then(data=>context.decodeAudioData(data))
        .catch(err=>{if(clips.get(spec.file)===res)clips.delete(spec.file);throw err;});
      clips.set(spec.file,res);
    }
    return {spec,buffer:await clips.get(spec.file)};
  }

  function ramp(param,value,seconds=.055){
    const t=context.currentTime;
    param.cancelScheduledValues(t);
    param.setTargetAtTime(value,t,seconds);
  }
  function disconnect(node){
    try{node.disconnect();}catch(_){}
  }
  function stopMusic(remember){
    if(!nowPlaying)return;
    const {node,level,start,offset,duration}=nowPlaying;
    const t=context.currentTime;
    releaseAt=t+.042;
    if(remember)position=(offset+Math.max(0,releaseAt-start))%duration;
    nowPlaying=null;
    try{
      level.gain.setTargetAtTime(0,t,.009);
      node.stop(releaseAt);
    }catch(_){disconnect(node);disconnect(level);}
  }
  function stopCues(){
    cueSequence++;
    for(const node of activeCues){
      try{node.stop();}catch(_){}
      disconnect(node);
    }
    activeCues.clear();
  }
  function wantsMusic(){
    return !!context && context.state==='running' && !hidden && !paused && !ending
      && prefs.enabled && prefs.music>0 && theme!==null;
  }
  function sync(){
    if(!context)return;
    ramp(fx.gain,prefs.enabled&&!hidden?prefs.effects:0);
    if(!wantsMusic()){
      pending=null;
      stopMusic(true);
      return;
    }
    if(nowPlaying){
      ramp(bg.gain,prefs.music*(context.currentTime<importantUntil?.44:1));
      return;
    }
    if(pending!==null)return;
    const wanted=theme, ticket=pending={};
    const token=generation;
    clip(wanted,true).then(({spec,buffer})=>{
      if(pending!==ticket||!wantsMusic()||token!==generation)return;
      pending=null;
      const node=context.createBufferSource(), level=context.createGain();
      const duration=Math.min(buffer.duration,spec.samples/spec.rate);
      node.buffer=buffer;
      node.loop=true;
      node.loopStart=0;
      node.loopEnd=duration;
      node.connect(level);level.connect(bg);
      node.addEventListener('ended',()=>{disconnect(node);disconnect(level);},{once:true});
      const start=Math.max(context.currentTime,releaseAt);
      const offset=position%duration;
      bg.gain.cancelScheduledValues(start);
      bg.gain.setValueAtTime(0,start);
      bg.gain.setTargetAtTime(prefs.music*(start<importantUntil?.44:1),start,.10);
      node.start(start,offset);
      nowPlaying={node,level,start,offset,duration};
    }).catch(()=>{if(pending===ticket)pending=null;});
  }

  function warm(id){
    if(!context||context.state!=='running'||operation!==id||!prefs.enabled||hidden)return;
    if(primed===id)return;
    primed=id;
    // A single request per asset; no third-party dependencies. Later-operation
    // cues stay cached for the browser session and only the active BGM is read.
    for(const name of allowed)clip(name).catch(()=>{});
  }
  let queued=null;
  function flush(){
    if(operation!==null)warm(operation);
    if(queued){
      const {id,name,expires}=queued;
      queued=null;
      if(expires>=performance.now())play(id,name);
    }
  }
  function play(id,name){
    if((id!==0&&id!==operation)||!allowed.has(name)||hidden||!prefs.enabled||prefs.effects===0)return;
    if(ending&&!['clear','failed','boss-down'].includes(name))return;
    if(!context||context.state!=='running'){
      // Route clicks can precede the async resume notification. Never replay a
      // stale combat event after leaving a stage or returning from background.
      if(id===0||name==='dispatch')queued={id,name,expires:performance.now()+700};
      return;
    }
    const t=context.currentTime;
    if(name==='hit'){
      if(t-lastHit<.86||t<importantUntil||activeCues.size>1)return;
      lastHit=t;
    }
    if(name==='boss-down')lastBossDown=t;
    const wait=name==='clear'?Math.max(0,lastBossDown+1.28-t):0;
    if(priority.has(name)){
      importantUntil=t+wait+1.31;
      if(nowPlaying){
        ramp(bg.gain,prefs.music*.44,.028);
        bg.gain.setTargetAtTime(prefs.music,t+wait+1.19,.22);
      }
    }
    const order=cueSequence, version=revision, token=generation;
    clip(name).then(({buffer})=>{
      if(cueSequence!==order||revision!==version||generation!==token||hidden
        ||!prefs.enabled||!prefs.effects||context.state!=='running'
        ||(context.currentTime-t>.65&&name==='hit'))return;
      if(name==='hit'&&context.currentTime<importantUntil)return;
      if(activeCues.size>=5 && !priority.has(name))return;
      const src=context.createBufferSource(), level=context.createGain();
      level.gain.value=name==='hit'?.115:name==='dispatch'?.76:1;
      src.buffer=buffer;src.connect(level);level.connect(fx);
      activeCues.add(src);
      src.addEventListener('ended',()=>{
        activeCues.delete(src);disconnect(src);disconnect(level);
      },{once:true});
      src.start(Math.max(context.currentTime,t+wait));
    }).catch(()=>{});
  }

  document.addEventListener('visibilitychange',()=>{
    hidden=document.hidden;
    if(hidden){
      queued=null;stopCues();sync();
      if(context?.state==='running')context.suspend().catch(()=>{});
    }else if(context?.state==='suspended'&&prefs.enabled){
      context.resume().then(sync).catch(()=>{});
    }
  });
  addEventListener('pagehide',()=>{queued=null;stopCues();stopMusic(false);});
  window.LastTransferSound={
    preferences:()=>JSON.stringify(prefs),
    configure(enabled,music,effects){
      const next=validPrefs({enabled,music,effects});
      if(next.enabled!==prefs.enabled||!next.effects)revision++;
      prefs=next;
      if(!prefs.enabled||!prefs.effects){queued=null;stopCues();}
      try{localStorage.setItem(prefsKey,JSON.stringify(prefs));}catch(_){}
      if(prefs.enabled&&context?.state==='suspended')context.resume().then(()=>{sync();flush();}).catch(()=>{});
      sync();
    },
    begin(id,region){
      if(id===operation)return;
      generation++;queued=null;stopMusic(false);stopCues();pending=null;position=0;
      operation=id;theme=themes.has(region)?region:null;
      // AudioBuffers hold decoded PCM, not the small MP3 bytes. Retain the
      // most recent theme for retries, not all eight as the campaign advances.
      if(lastTheme!==null && lastTheme!==theme)clips.delete(lastTheme+'.mp3');
      lastTheme=theme;
      paused=true;ending=false;
      lastHit=lastBossDown=importantUntil=-Infinity;
      warm(id);
    },
    pause(id,value){
      if(operation!==id||paused===value)return;
      paused=value;sync();
    },
    end(id,won){
      if(operation!==id||ending)return;
      ending=true;sync();play(id,won?'clear':'failed');
    },
    leave(id){
      if(operation!==id)return;
      generation++;queued=null;stopMusic(false);stopCues();pending=null;
      operation=null;theme=null;position=0;paused=true;ending=false;
    },
    play,
  };
})();
