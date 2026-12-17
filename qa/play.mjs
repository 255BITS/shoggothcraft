import {mkdirSync,readFileSync,writeFileSync} from 'node:fs';
import assert from 'node:assert/strict';
const output=process.env.SC_OUTPUT||'target/checks';
mkdirSync(output,{recursive:true});
const {instance:{exports:e}}=await WebAssembly.instantiate(readFileSync(process.env.SC_WASM||'site/game.wasm'),{env:new Proxy({},{get:(o,k)=>Math[k.replace(/f$/,'')]})});
assert.equal(e.boot(),1);
const h=new Float32Array(e.memory.buffer,e.info_ptr(),384);
const all=process.argv.includes('--all');
const log=(...args)=>console.log(...args);
const summary=()=>[h[0],h[1],h[2],h[3],h[4],h[5],h[6],h[8],h[11],h[23],h[29],h[119]].join(' ');
const loc=()=>Array.from(h.slice(40,45)).map(x=>Number(x.toFixed(2))).join(',');
const input=[];
function step(n=1,b=0,r=0,f=0,yaw,pitch,slot=-1){
 const dx=yaw==null?0:yaw-h[43],dy=pitch==null?0:pitch-h[44];
 input.push([n,b,r,f,dx,dy,slot]);
 for(let i=0;i<n;i++)e.step(r,f,i?0:dx,i?0:dy,b,0,i?-1:slot);
 e.status();e.consume_audio();
}
function tap(b,wait=6){step(4,b);step(wait)}
function aim(x,y,z){let dx=x-h[40],dy=y-h[41]-1.59,dz=z-h[42];step(4,0,0,0,Math.atan2(dx,-dz),Math.atan2(dy,Math.hypot(dx,dz)))}
function walk(x,z){
  for(let n=0;n<250;n++){
    const dx=x-h[40],dz=z-h[42],v=Math.hypot(dx,dz);
    if(v<.14)break;
    step(3,0,0,Math.min(1,v*1.1),Math.atan2(dx,-dz),0);
  }
  step(15);
}
function save(label){
 const bytes=new Uint8Array(e.memory.buffer,e.state_ptr(),e.state_size()).slice();
 const before=[...h.slice(0,19)];
 e.fresh();
 new Uint8Array(e.memory.buffer,e.state_ptr(),e.state_size()).set(bytes);
 assert.equal(e.resume(),1);
 e.status();
 assert.deepEqual([...h.slice(0,19)],before);
 writeFileSync(output+'/'+label+'.sav',bytes)
}
e.status();log('start',summary(),loc(),h[155]);assert.equal(h[155],16994)
const fire=(x,y,z,n=30)=>{aim(x,y+.5,z);step(n,1);step(8)}
fire(0,1,-3);fire(0,0,-3);fire(0,1,-4);fire(0,0,-4);
walk(0,-2.7);step(20);log('opening',summary(),loc(),'inventory',Array.from(h.slice(85,100)))
assert(h[47]>=4);assert.equal(h[5],4);
walk(4,-4);
function face(){aim(4,1.6,-7.85);step(5);assert(h[11],loc())}
face();
for(let i=0;i<4;i++){
 step(13,2);assert.equal(h[4],i);step(112);
 log('gift',i+1,summary());assert.equal(h[4],i+1);
 if(h[3]<2&&h[13])tap(1,9);
}
assert.equal(h[3],2);
save('start');
walk(0,-3);
const row=[[-1,0,-3],[-1,1,-3],[-1,0,-4],[-1,1,-4],[-1,2,-4],[-1,0,-5],[-1,1,-5],[-2,0,-3],[-2,1,-3],[-2,2,-3],[-2,0,-4],[-2,1,-4],[-2,0,-5],[-2,1,-5],[-2,2,-5],[-3,0,-3],[-3,1,-3]];
for(let [x,y,z] of row){
 if(e.inspect(x,y,z)&64)fire(x,y,z,16);
 if(h[5]>=17)break;
}
step(42);log('sixteen',summary(),loc());
assert(h[5]>=16);walk(4,-4);face();tap(1);log('first tip',summary());assert.equal(h[3],3);
let tries=0;
while(h[3]<10 && tries++<80){
 aim(0,0,8);
 step(165,2);step(6);
 if(h[2]>=1<<h[3]){face();tap(1);log('buy',summary(),Math.round(h[45]/20),'seconds')}
}
assert.equal(h[3],10);
step(100);aim(7,1,10);step(135,2);log('final jaw',h[122],h[146]);step(8);
save('cove');face();tap(2);log('garden',summary(),loc());assert.equal(h[0],1);
if(all){
 step(100);
 for(let j=0;j<134&&h[15]<65536;j++){
   aim(13*Math.cos(j*1.47),13*Math.sin(j*1.47),0);
   step(100,1);
   if(h[17]<3 && h[15]>=[4096,16384,32768][h[17]]){tap(32);log('rank',h[17],h[14],h[15],h[16]);save('rank'+h[17])}
   if(j==4){tap(64);assert.equal(h[18],1);step(97,1);tap(64);assert.equal(h[18],0)}
 }
 log('planet done',h[14],h[15],h[16],h[29],h[23]);
 assert.equal(h[15],65536);assert.equal(h[17],3);
 step(300);save('smile');tap(1);
 assert.equal(h[0],2);
 let prev=-1;
 for(let j=0;j<800 && (h[30]!=8 || h[31]!=10);j++){
   if(prev!=h[30]){log('sky',h[30],h[137]);prev=h[30];save('sky'+prev);tap(64)}
   aim(3*Math.sin(j),3*Math.cos(j*1.22),0);
   step(82,1);step(7);
 }
 step(240);assert.equal(h[137],9207);
 tap(1,330);assert.equal(h[37],1);tap(1);tap(1,330);assert.equal(h[37],2);assert.equal(h[39],3);
 tap(2);assert.equal(h[0],0);
 log('All 90 rounds, both endings and home',h[45]/20);
}
writeFileSync(output+'/inputs.json',JSON.stringify(input));

