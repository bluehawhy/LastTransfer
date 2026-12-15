import * as T from './vendor/three.module.min.js';

// Same-origin shared cache. Failure leaves the original fallback material.
export class Surfaces {
  constructor(invalidate){this.invalidate=invalidate;this.entries=new Map();this.closed=false;}
  fetch(name,complete){
    if(this.closed)return;
    let e=this.entries.get(name);
    if(e){if(e.ready)complete(e.map);else if(!e.failed)e.waiters.push(complete);return;}
    e={waiters:[complete]};this.entries.set(name,e);
    e.map=new T.TextureLoader().load(new URL('./materials/'+name+'.webp',import.meta.url).href,map=>{
      if(this.closed){map.dispose();return;}
      if(name.endsWith('-color')||name==='sky')map.colorSpace=T.SRGBColorSpace;
      if(name==='sky')map.mapping=T.EquirectangularReflectionMapping;
      map.wrapS=map.wrapT=T.RepeatWrapping;map.anisotropy=4;
      e.ready=true;for(const fn of e.waiters)fn(map);e.waiters.length=0;this.invalidate();
    },undefined,()=>{e.failed=true;e.waiters.length=0;});
  }
  apply(mat,name,color,normal=.32){
    for(const [type,key] of [['color','map'],['normal','normalMap'],['roughness','roughnessMap']])
      this.fetch(name+'-'+type,map=>{
        mat[key]=map;
        if(type==='color')mat.color.set(color);
        if(type==='normal')mat.normalScale.setScalar(normal);
        mat.needsUpdate=true;
      });
  }
  dispose(){
    this.closed=true;
    for(const e of this.entries.values()){e.waiters.length=0;e.map.dispose();}
    this.entries.clear();
  }
}
