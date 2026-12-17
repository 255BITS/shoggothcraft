// Run qa/play.mjs --all first. Replay exactly those inputs in the browser,
// without calls to edit terrain or grant resources. Only the repaint clock
// is stopped so slower software renderers can take reproducible screenshots.
const {chromium}=require('playwright-core');
const assert=require('node:assert/strict');
const {readFileSync}=require('node:fs');
const url=process.argv[2]||'http://127.0.0.1:8146/';
(async()=>{
 const b=await chromium.launch({executablePath:process.env.TEST_BROWSER,headless:true,args:['--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--disable-dev-shm-usage','--no-sandbox']});
 try{
  const p=await b.newPage({viewport:{width:1000,height:563}});
  const errors=[];
  p.on('pageerror',e=>{errors.push(e.message);console.error(e)});
  p.on('console',m=>{if(m.type()==='error')console.log(m.text().slice(0,200))});
  const ready=()=>p.waitForFunction(()=>!document.getElementById('play').disabled,null,{timeout:25000});
  await p.goto(url);await ready();
  const inputs=JSON.parse(readFileSync('target/checks/inputs.json','utf8'));
  let cursor=0;
  const stages=['gift','swarm','garden','rank3','empty','orbit','cosmos','choice','leaf','smile','home'];
  for(const stage of stages){
    const result=await p.evaluate(([stage,stream])=>{
      cancelAnimationFrame(raf);setMode('pad');if(!started)go();prefs.sound=false;applySettings();
      let frames=0,used=0;
      const matches=()=>({
       gift:h[23]===1&&h[4]===0,swarm:h[3]===10&&h[20]>0,
       garden:h[0]===1&&h[16]>400,rank3:h[17]===3&&h[23]>30,
       empty:h[15]===65536&&h[19]>85,orbit:h[0]===2&&h[31]===3,
       cosmos:h[30]===7&&h[31]>0,choice:h[30]===8&&h[31]===10&&!h[36],
       leaf:h[37]===1&&h[126]>=100,smile:h[37]===2&&h[126]>=100,home:h[0]===0&&h[39]===3
      })[stage];
      for(const [n,b,r,f,dx,dy,slot] of stream){
        for(let i=0;i<n;i++)e.step(r,f,i?0:dx,i?0:dy,b,0,i?-1:slot);
        e.status();e.consume_audio();used++;frames+=n;
        if(matches())break;
      }
      gameplayUI();draw(false,0);
      const ints=new Int32Array(e.memory.buffer,e.inst(4),6);
      return {matches:matches(),used,frames,zone:h[0],tips:h[6],cut:h[14],eaten:h[15],cargo:h[23],mass:h[1],skies:h[137],draws:[...ints]};
    },[stage,inputs.slice(cursor)]);
    assert.ok(result.matches,stage+' '+JSON.stringify(result));
    cursor+=result.used;
    console.log(stage,result.zone,result.tips,result.cut,result.eaten,result.cargo,result.skies,result.draws.join('/'));
    const paused=stage==='rank3';
    if(paused)assert.equal(result.eaten+result.cargo,result.cut);
    await p.screenshot({path:'target/checks/route-'+stage+'.png',timeout:30000});
    if(paused){
      const stable=await p.evaluate(()=>{save(true);return checksum(new Uint8Array(e.memory.buffer,e.state_ptr(),e.state_size()))});
      await p.reload();await ready();
      const loaded=await p.evaluate(()=>{cancelAnimationFrame(raf);setMode('pad');go();return [checksum(new Uint8Array(e.memory.buffer,e.state_ptr(),e.state_size())),h[23],h[14],h[15]]});
      assert.deepEqual(loaded,[stable,result.cargo,result.cut,result.eaten]);console.log('restored all active tips and incoming blocks');
    }
  }
  assert.deepEqual(errors,[]);
  console.log('both browser endings ok')
 }finally{await b.close()}
})().catch(err=>{console.error(err);process.exitCode=1});
