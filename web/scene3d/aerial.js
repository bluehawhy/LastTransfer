import * as T from './vendor/three.module.min.js';
import {seedAt} from './shapes.js';

// One compact, mipmapped noise field. Shared between paving, rooftops and
// water; sample coordinates are in world metres, never screen pixels.
function grain(){
  const random=seedAt(31,19,71),data=new Uint8Array(256*256*4);
  for(let i=0;i<data.length;i++)data[i]=random()*256;
  const map=new T.DataTexture(data,256,256);
  map.wrapS=map.wrapT=T.RepeatWrapping;
  map.generateMipmaps=true;
  map.magFilter=T.LinearFilter;map.minFilter=T.LinearMipMapLinearFilter;
  map.needsUpdate=true;return map;
}

export function landFrame(world,view){
  const size=Math.max(view.width,view.height)*1.24;
  return {size,origin:[view.x*world.meters,view.z*world.meters],
    span:size*world.meters/view.scale,
    extent:[(world.width??1672)*world.meters,(world.height??919.6)*world.meters]};
}

export function aerial(world,invalidate){
  const texture=grain();
  const uniforms={grain:{value:texture},cover:{value:null},available:{value:0},
    span:{value:1},origin:{value:new T.Vector2()},extent:{value:new T.Vector2()}};
  let closed=false;
  const atlas=new T.TextureLoader().load(new URL('./landcover/'+world.region+'.webp',import.meta.url).href,map=>{
    if(closed){map.dispose();return;}
    uniforms.cover.value=map;
    uniforms.available.value=1;
    invalidate();
  },undefined,()=>{}); // Optional surface, not a dependency of play.
  const mat=new T.ShaderMaterial({
    uniforms,
    vertexShader:`
      uniform float span;
      uniform vec2 origin;
      varying vec2 ground;
      void main(){
        ground=origin+vec2(uv.x-.5,.5-uv.y)*span;
        gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);
      }`,
    fragmentShader:`
      uniform sampler2D grain,cover;
      uniform vec2 extent;
      uniform float available;
      varying vec2 ground;
      void main(){
        vec2 uv=ground/extent;
        float interior=smoothstep(0.,.017,min(min(uv.x,uv.y),min(1.-uv.x,1.-uv.y)));
        vec3 density=mix(vec3(.17,.08,.53),texture2D(cover,vec2(uv.x,1.-uv.y)).rgb,
                         available*interior);
        float pixel=length(fwidth(ground));
        float detail=1.-smoothstep(4.,36.,pixel);
        vec4 zones=texture2D(grain,ground/65536.);
        vec4 earth=texture2D(grain,ground/9594.);
        vec4 grass=texture2D(grain,ground/1834.);
        vec4 gravel=texture2D(grain,ground/398.);
        vec4 grit=texture2D(grain,ground/96.);
        float green=smoothstep(.36,.87,density.g);
        float block=clamp(.88*density.r+.24*(earth.g-.4),0.,1.)*(1.-green);
        float belt=smoothstep(.33,.73,density.r+.36*(grass.a-.52)+.16*(gravel.r-.5))*(1.-green);
        vec3 grassland=mix(vec3(.055,.083,.065),vec3(.225,.193,.116),.68*zones.x+.46*earth.r);
        vec3 developed=mix(vec3(.097,.113,.116),vec3(.232,.211,.175),earth.y);
        vec3 land=mix(grassland,developed,clamp(block+.37*belt,0.,1.));
        // Multi-scale crown light and shadow give woodland / verges a soft
        // raised profile without drawing speculative buildings or roadways.
        vec2 crownUv=ground/1224.;
        float high=texture2D(grain,crownUv).r;
        float shade=texture2D(grain,crownUv-vec2(3.,1.9)/1224.).r;
        float plants=clamp(.14+green*.56+.42*(1.-belt)+.45*(earth.b-.5),0.,1.);
        float bush=smoothstep(.36,.75,.63*high+.27*gravel.y+.31*grass.b+.26*(plants-.62));
        vec3 leaves=mix(vec3(.016,.043,.037),vec3(.175,.208,.088),clamp(.39+high-shade+.23*grit.r,0.,1.));
        land*=1.-plants*.53*shade*detail;
        land=mix(land,leaves,plants*(.46+.65*bush));
        land*=.63+.34*grass.r+.23*gravel.r+.17*grit.g;
        land*=.89+.21*zones.y+.13*earth.a;
        // Context roads and roofs fade as the vector surfaces resolve.
        land*=1.+(density.b-.53)*mix(1.47,.28,detail);
        gl_FragColor=vec4(land,1.);
        #include <colorspace_fragment>
      }`,
  });
  const floor=new T.Mesh(new T.PlaneGeometry(1,1),mat);
  floor.rotation.x=-Math.PI/2;
  return {floor,texture,update(view){
    const {size,origin,span,extent}=landFrame(world,view);
    uniforms.span.value=span;uniforms.origin.value.set(...origin);uniforms.extent.value.set(...extent);
    floor.scale.set(size,size,1);floor.position.y=-.55*view.scale/world.meters;
  },dispose(){closed=true;texture.dispose();atlas.dispose();floor.geometry.dispose();mat.dispose();}};
}

// Both roofs and facade panels come from the measured building footprint.
// Amount of glass, materials, lighting and storey treatments are illustrative.
export function skyline(mat,noise){
  mat.onBeforeCompile=shader=>{
    shader.uniforms.grain={value:noise};
    shader.vertexShader='varying vec2 facade; varying vec3 blockPos;\n'+shader.vertexShader
      .replace('#include <uv_vertex>','#include <uv_vertex>\nfacade=uv;blockPos=position;');
    shader.fragmentShader='uniform sampler2D grain; varying vec2 facade; varying vec3 blockPos;\n'+
      shader.fragmentShader.replace('#include <color_fragment>',`#include <color_fragment>
        vec2 grid=vec2(facade.x/3.15,-facade.y/3.01);
        vec2 bay=fract(grid);
        vec2 dd=fwidth(grid);
        float lod=1.-smoothstep(.24,.91,max(dd.x,dd.y));
        vec4 spall=texture2D(grain,(blockPos.xz+vec2(blockPos.y,0.))/316.);
        if(facade.y < 0.){
          float pane=smoothstep(.05,.19,bay.x)*(1.-smoothstep(.83,.95,bay.x))*
            smoothstep(.17,.31,bay.y)*(1.-smoothstep(.74,.88,bay.y));
          float rand=fract(sin(dot(floor(grid),vec2(18.6,37.4)))*1638.54);
          vec3 glass=mix(vec3(.012,.025,.044),vec3(.19,.25,.27),.38*rand+.5*bay.y);
          vec3 glow=mix(glass,vec3(.91,.54,.26),step(.89,rand));
          float ledge=1.-smoothstep(.04,.16,bay.y);
          float mullion=1.-smoothstep(.006,.055,abs(bay.x-.5));
          diffuseColor.rgb*=.75+.27*spall.z-.25*ledge*lod;
          diffuseColor.rgb=mix(diffuseColor.rgb,glow,pane*lod*(1.-.71*mullion));
          diffuseColor.rgb*=.43+.57*smoothstep(.0,6.4,blockPos.y);
        }else{
          vec4 stain=texture2D(grain,blockPos.xz/1779.);
          vec2 p=fract(blockPos.xz/vec2(4.4,5.2));
          float seal=1.-smoothstep(.01,.055,min(p.x,p.y));
          float close=1.-smoothstep(.52,2.8,length(fwidth(blockPos.xz)));
          diffuseColor.rgb*=.67+.39*spall.x+.31*stain.y-.29*seal*close;
        }`);
  };
}

export function waterways(mat,noise){
  mat.onBeforeCompile=shader=>{
    shader.uniforms.grain={value:noise};
    shader.vertexShader='varying vec2 river;\n'+shader.vertexShader
      .replace('#include <begin_vertex>','#include <begin_vertex>\nriver=position.xz;');
    shader.fragmentShader='uniform sampler2D grain; varying vec2 river;\n'+shader.fragmentShader
      .replace('#include <color_fragment>',`#include <color_fragment>
        vec2 uv=river+vec2(.07*river.y,-.07*river.x);
        vec4 chop=texture2D(grain,uv/vec2(2980.,760.));
        vec4 ripple=texture2D(grain,uv/vec2(1018.,172.));
        vec3 clouds=texture2D(grain,uv/33870.).rgb;
        diffuseColor.rgb=mix(diffuseColor.rgb*vec3(.41,.54,.66),
          vec3(.18,.32,.34),clouds.g*.77);
        diffuseColor.rgb*=.62+.44*chop.g+.39*ripple.g;
        diffuseColor.rgb+=vec3(.25,.19,.12)*smoothstep(.68,.94,ripple.x*.62+chop.r*.38);`);
  };
}
