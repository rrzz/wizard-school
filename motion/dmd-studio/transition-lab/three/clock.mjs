// The bright point, the fold of light and the title reveal share a 400 ms beat.
// One world unit per dot. The mounted display only plays the finished exposures.
import * as T from './three.module.js';
const gpu = new T.WebGLRenderer({alpha:true,antialias:true,preserveDrawingBuffer:true});
gpu.setClearColor(0,0);
const sample=6;
const V=(...p)=>new T.Vector3(...p);
const stroke=(c,r)=>new T.TubeGeometry(c,50,r,7,false);
const paint=(color,opacity=1)=>new T.MeshBasicMaterial({color,transparent:true,opacity,depthWrite:false});
function shape(parent,geometry,material){
  const obj=new T.Mesh(geometry,material);
  parent.add(obj);return obj;
}
function light(parent,r){
  const star=new T.Group();
  parent.add(star);
  const s=new T.Shape();
  for(let i=0;i<8;i++){
    const a=i*Math.PI/4, d=i%2?r*.23:r;
    s[i?'lineTo':'moveTo'](Math.cos(a)*d,Math.sin(a)*d*1.27);
  }
  s.closePath();
  shape(star,new T.ShapeGeometry(s),paint(0xfff4c5));
  shape(star,new T.SphereGeometry(r*.32,10,8),paint(0xffffff));
  return star;
}
function mechanism(scene,sign,big){
  // Coupled motions. Cast the thread, bring its tip to rest, transfer the
  // impulse to three leaves in sequence. The text lane stays clear.
  const arm=new T.Group();scene.add(arm);
  const path=big?new T.CubicBezierCurve3(V(0,-31,0),V(84,-35,8),V(130,-30,-5),V(120,14,0)):
    new T.CubicBezierCurve3(V(0,-6.4,0),V(40,-6.5,1),V(86,-6.3,0),V(111,-6.4,0));
  const ink=paint(0xffb54d), line=shape(arm,stroke(path,big?.57:.39),ink);
  const flare=light(arm,big?3.1:1.6);
  const leaves=[];
  for(let i=0;i<3;i++){
    const hinge=new T.Group();arm.add(hinge);
    hinge.position.copy(path.getPoint(1));
    const d=big?9+i*5:1.6+i*1.8;
    const curve=new T.CubicBezierCurve3(V(0,0,0),V(-d*.47,d*.12,d*.28),V(-d*.5,d*.55,-d*.15),V(-d,d*.55,.1));
    shape(hinge,stroke(curve,big?.46:.27),paint(i===1?0xffe9ae:0xf4ae57));
    leaves.push(hinge);
  }
  const wake=Array.from({length:9},()=>light(arm,big?1.35:.76));
  arm.scale.x=sign;
  const step=(x,a,b)=>T.MathUtils.smootherstep(x,a,b);
  return beat=>{
    // At the cut the outgoing and incoming clips share a stationary pose.
    const u=big?Math.min(beat,2-beat):beat;
    const travel=step(u,0,big?.86:.46);
    const force=big?step(u,0,.6):1-step(u,3.4,4);
    line.geometry.setDrawRange(0,Math.round(50*travel)*42);
    ink.opacity=force*(big?.82:.65);
    flare.position.copy(path.getPoint(travel));
    flare.scale.setScalar(force*(.12+Math.sin(travel*Math.PI)*.78+.76*step(u,.74,.96)));
    flare.rotation.z=travel*Math.PI/2;
    leaves.forEach((obj,i)=>{
      const q=step(u,.49+i*.105,.77+i*.10);
      obj.rotation.y=(1-q)*1.5;
      obj.rotation.z=-i*.38*q;
      obj.scale.setScalar(force*q);
    });
    wake.forEach((obj,i)=>{
      const t=step(u-i*.032-.03,0,big?.86:.46);
      obj.position.copy(path.getPoint(t));
      obj.scale.setScalar((1-i/10)*Math.sin(Math.PI*t)*force);
      obj.rotation.z=t*Math.PI/2;
    });
  };
}
async function send(key,data){
  const response=await fetch(key,{method:'POST',body:data});
  if(!response.ok)throw Error(key);
}
async function expose(name,h,n,big){
  gpu.setSize(256*sample,h*sample,false);
  const cam=new T.OrthographicCamera(-128,128,h/2,-h/2,.1,300);cam.position.z=106;
  const scene=new T.Scene(), drive=[-1,1].map(side=>mechanism(scene,side,big));
  const canvas=document.createElement('canvas');canvas.width=256;canvas.height=h;
  const ctx=canvas.getContext('2d',{willReadFrequently:true});
  ctx.imageSmoothingEnabled=true;ctx.imageSmoothingQuality='high';
  const out=new Uint8Array(n*256*h*4);
  for(let i=0;i<n;i++){
    const beat=big?2*i/(n-1):i/10;
    drive.forEach(fn=>fn(beat));
    gpu.render(scene,cam);
    ctx.clearRect(0,0,256,h);ctx.drawImage(gpu.domElement,0,0,256,h);
    out.set(ctx.getImageData(0,0,256,h).data,i*256*h*4);
  }
  await send('film/'+name,out);
}
try{
  await expose('thread',14,40,false);
  await expose('transfer',70,24,true);
  await send('done','ok');
}catch(e){await send('error',String(e.stack||e))}
