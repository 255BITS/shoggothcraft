// Pass game.wasm from the 1.0.0 web ZIP. Replay normal controls on that
// module, then resume its saved memory in the new build at three scales.
import {readFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import assert from 'node:assert/strict';

async function game(path){
 const {instance:{exports:e}}=await WebAssembly.instantiate(readFileSync(path),{env:{sinf:Math.sin,cosf:Math.cos}});
 assert.equal(e.boot(),1);
 const bytes=new Uint8Array(e.memory.buffer,e.state_ptr(),e.state_size());
 const h=new Float32Array(e.memory.buffer,e.info_ptr(),384);
 return {e,bytes,h}
}
const prior=await game(process.argv[2]);
const current=await game('site/game.wasm');
assert.equal(current.bytes.length,prior.bytes.length);
const state=h=>[...h.slice(0,49),...h.slice(50,118),...h.slice(122,134),...h.slice(135,140),...h.slice(150,156)];
const tested=new Set();
// The production rates changed. Buy upgrades on the old game's schedule.
const out='target/checks/upgrade';
execFileSync(process.execPath,['qa/play.mjs','--all'],{env:{...process.env,SC_WASM:process.argv[2],SC_OUTPUT:out}});
for(const [n,b,r,f,dx,dy,slot] of JSON.parse(readFileSync(out+'/inputs.json','utf8'))){
 for(let i=0;i<n;i++)prior.e.step(r,f,i?0:dx,i?0:dy,b,0,i?-1:slot);
 prior.e.status();prior.e.consume_audio();
 const h=prior.h;
 if(tested.has(h[0])||!h[23])continue;
 if(h[0]===0&&h[3]!==10||h[0]===1&&h[17]!==3||h[0]===2&&h[30]<5)continue;
 const original=prior.bytes.slice();
 current.bytes.set(original);
 assert.equal(current.e.resume(),1);
 current.e.status();
 assert.deepEqual(state(current.h),state(h));
 assert.deepEqual(current.bytes,original);
 tested.add(h[0]);
 console.log('restored zone',h[0],'incoming',h[23],'tips',h[6],'prior sky',h[30]);
 for(let i=0;i<180;i++)current.e.step(0,0,0,0,0,0,-1);
 current.e.status();
 assert.equal(current.h[45],h[45]+60);
 if(tested.size===3)break;
}
assert.equal(tested.size,3);
