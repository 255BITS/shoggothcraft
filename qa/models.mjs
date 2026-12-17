import {readFileSync,existsSync} from 'node:fs';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';

const names=["geode","charter","weather","chord","vortex","lattice","aurora","appetite","instinct","tendril","gaze","resonance","reflex","dentition","pulse","roots","rapture","bloom","vein","prospector","writhe","approval","nursery","rift","reach","grip","pull","forage","fracture","swarm","gullet","eclipse"];
const {instance:{exports: e}}=await WebAssembly.instantiate(readFileSync('site/game.wasm'),{env:new Proxy({},{get:(o,k)=>Math[k.replace(/f$/,'')]})});
console.time('inference');
assert.equal(e.boot(),1);
console.timeEnd('inference');
let worst=0, count=0;
for (const [i,name] of names.entries()){
 const meta=JSON.parse(readFileSync('models/'+name+'.json'));
 const digest=createHash('sha256').update(readFileSync('models/'+name+'.pgn')).digest('hex');
 assert.equal(meta.sha256,digest);
 const data=new Float32Array(e.memory.buffer,e.particles(i),3072);
 const path=process.argv[2]+'/'+name+'.f32';
 const full=existsSync(path);
 const ref=full?new Float32Array(Uint8Array.from(readFileSync(path)).buffer):meta.reference.flat();
 for(let j=0;j<ref.length;j++){
   const k=full?j:2*[0,17,322,910,1535][j>>1]+(j&1);
   const error=Math.abs(ref[j]-data[k]);
   assert(error<1e-5,name+' '+j+' '+ref[j]+' vs '+data[k]);
   worst=Math.max(worst,error);count++;
 }
 assert(data.every(Number.isFinite));
}
console.log(names.length,'models', count/2,'pairs, max error',worst);
