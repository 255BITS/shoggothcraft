// Physics acceptance test. First run "node qa/play.mjs --all". This
// replays real controls without overwriting inventory, timing or terrain.
import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';

const bytes=readFileSync('site/game.wasm');
const controls=JSON.parse(readFileSync('target/checks/inputs.json'));
async function boot() {
 const {instance:{exports:e}}=await WebAssembly.instantiate(bytes,{env:{sinf:Math.sin,cosf:Math.cos}});
 assert.equal(e.boot(),1);
 const h=new Float32Array(e.memory.buffer,e.info_ptr(),384);
 const state=new Uint8Array(e.memory.buffer,e.state_ptr(),e.state_size());
 const instances=new Int32Array(e.memory.buffer,e.inst(4),6);
 return {e,h,state,instances};
}
const {e,h,instances}=await boot();
const distance=(i,j)=>Math.hypot(h[i]-h[j],h[i+1]-h[j+1],h[i+2]-h[j+2]);
const counts=new Set(),stocks=new Set();
let frame=0,peak=0,distanceIn=0,contact=0,through=0,checks=0;
let garden=0,swallows=0,firstGrip=false,firstArm=false,seed=false;
let budCount=0,layer=-1,prevFed=0,prevArrivals=0,area=-1,arrivals=0;
let orbitVisible=false,orbitGrip=false;
for(const [n,buttons,right,forward,dx,dy,slot] of controls) {
 for(let i=0;i<n;i++){
  e.step(right,forward,i?0:dx,i?0:dy,buttons,0,i?-1:slot);
  if(++frame%3)continue;
  e.status();
  const [zone,mass,,,gifts,,arms]=h;
  if(area===zone && layer===h[30] && zone!==2) {
    assert.equal(h[48]-prevFed,h[162]-prevArrivals,'growth without throat entry');
    swallows+=h[162]-prevArrivals;
  }
  area=zone;layer=h[30];prevFed=h[48];prevArrivals=h[162];
  assert.equal(mass,1+h[48]+h[154]);
  assert.ok(h[158]<=h[23]);
  assert.ok(h[164]<=.002,'a claw missed its target');
  assert.ok(h[165]<.092,'credited a distant block');
  if(!zone) {
   assert.ok(h[160]>=budCount,'existing socket disappeared');
   budCount=h[160];
  }
  if(arms)counts.add(arms);
  if(!zone&&!gifts&&h[171]){
   assert.equal(mass,1);
   assert.equal(h[172],0);
   if(!h[158])assert.equal(h[161],0);
   if(h[173]===9){
    assert.equal(h[158],1);
    assert.ok(distance(175,178)<.001,'gift moved before contact');
    firstGrip=true;distanceIn=distance(178,181);
   }
   if(h[173]>9 && distance(178,175)>.1 && distance(178,181)<distanceIn*.47)through++;
  }
  if(h[171]){
    const source=h[172],age=h[173];
    const id=e.inspect(Math.round(h[175]),Math.floor(h[176]),Math.round(h[177]))&63;
    if(source===3||source===4){
      assert.equal(id,0);
      if(age===0)assert.ok(distance(175,178)<.001);
      if(!zone && h[6]===1 && age>1 && distance(175,178)>.2)firstArm=true;
    }
    if(source===5 || source===6) {
      const reserved=age<(source===5?8:18);
      assert.equal(id,reserved?h[171]:0,'orbital block lost before contact or duplicated');
      if(source===5){if(reserved)orbitVisible=true;else orbitGrip=true}
      if(source===6 && !reserved)seed=true;
    }
    stocks.add(source);
  }
  if(zone===1){
    assert.equal(h[14],h[15]+h[23],'lost or duplicated Garden voxel');
    garden=h[15];
    assert.ok(h[159]===arms);
  }
  if(zone===2&&h[136]){
    assert.equal(h[35],h[33]+h[23]);
  }
  if(frame%387===0){
    e.draw(0,16/9,.565,.67,1,1,0);
    assert.ok(instances[5]<20000,'skin batch overflow');
    peak=Math.max(peak,instances[5]);
    const skin=new Float32Array(e.memory.buffer,e.inst(6),instances[5]*24);
    assert(skin.every(Number.isFinite));
    checks++;
  }
  arrivals=Math.max(arrivals,h[165]);contact=Math.max(contact,h[164]);
 }
 e.consume_audio();
}
assert.ok(firstGrip && through>0 && firstArm);
assert.ok(orbitVisible && orbitGrip && seed);
assert.equal(garden,65536);
assert.equal(h[137],9207);
assert.equal(h[39],3);
assert.deepEqual([...counts],[1,2,4,8,16,32,64,128,256,512,1024]);
assert.deepEqual([...stocks].sort(),[0,1,2,3,4,5,6]);
console.log({frames:frame,swallows,garden,sky:h[137],peak,checks,contact,largestMouthGap:arrivals,arms:[...counts]});

// Two renewals of the same game, one receiving a different number of
// render calls. Restoring in the middle of a grip may never mint a cut.
const [a,b]=await Promise.all([boot(),boot()]);
for(const phase of ['cove','rank3','sky5']){
 const snapshot=readFileSync('target/checks/'+phase+'.sav');
 for(const test of [a,b]){
  test.state.set(snapshot);assert.equal(test.e.resume(),1);
  assert.equal(Buffer.compare(test.state,snapshot),0);
 }
 for(let i=0;i<240;i++){
  for(const t of [a,b])t.e.step(0,0,0,0,0,0,-1);
  if(i%4===0)b.e.draw(0,1.8,.61,.4,.2,.7,0);
  if(i===77){assert.equal(b.e.resume(),1)}
 }
 a.e.status();b.e.status();
 for(const k of [0,1,2,3,14,15,16,17,23,29,33,35,48,123,124,137,158,169]){
   assert.equal(a.h[k],b.h[k],phase+' replay divergence at '+k);
 }
 console.log(phase,'same production after a mid-grip reload and different render rates');
}

// Ablation on disposable instances. Keep inputs, ore and camera fixed,
// then neutralise one inference buffer to prove the weights affect play.
const tensors=await boot();
function response(net){
 const {e,h}=tensors;
 const data=net===null?null:new Float32Array(e.memory.buffer,e.particles(net),3072);
 const original=data?.slice();
 data?.fill(0);
 e.fresh();
 let duration=0;
 const hand=[];
 let shape;
 for(const [n,b,r,f,dx,dy,slot] of controls) {
  for(let i=0;i<n;i++){
   e.step(r,f,i?0:dx,i?0:dy,b,0,i?-1:slot);
   e.status();
   if(h[171]&&h[172]===0){
    duration=h[174];
    if(h[173]===14&&shape===undefined) {
     e.draw(0,16/9,.565,.61,.1,1,0);
     shape=new Float32Array(e.memory.buffer,e.inst(6),16*24).slice();
    }
    hand.push(...h.slice(178,181));
   }
   if(h[4])break;
  }
  if(h[4])break;
 }
 if(data)data.set(original);
 assert(shape&&hand.length);
 return {hand,shape,duration};
}
const reference=response(null);
assert.deepEqual(response(null),reference);
assert.notDeepEqual(response(20).shape,reference.shape,'Writhe should bend the crown');
assert.notDeepEqual(response(14).shape,reference.shape,'Pulse should move the body');
assert.notDeepEqual(response(26).hand,reference.hand,'Pull should alter the handoff');
assert.notDeepEqual(response(4).hand,reference.hand,'Vortex should curve the approach');
assert.notDeepEqual(response(25).duration,reference.duration,'Grip should influence the duration');
console.log('Writhe, Pulse, Pull, Vortex and Grip have measurable effects on the first gift');

// The fully grown fleet must finish actual terrain without player help,
// then go quiet instead of repeatedly sampling an empty quarry.
{
 const {e,h,state}=await boot();
 state.set(readFileSync('target/checks/cove.sav'));
 assert.equal(e.resume(),1);e.status();
 const owed=h[29]+h[23],fed=h[48];
 for(let j=0;j<180&&h[29]+h[23]>0;j++){
   for(let i=0;i<60;i++)e.step(0,0,0,0,0,0,-1);
   e.status();e.consume_audio();
 }
 assert.equal(h[29],0);assert.equal(h[23],0);assert.equal(h[169],0);
 assert.equal(h[48]-fed,owed);
 console.log('Cove completed autonomously. All',owed,'remaining blocks accounted for.');
}
