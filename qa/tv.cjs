const {chromium}=require('playwright-core');
const assert=require('node:assert/strict');
const url=process.argv[2]||'http://127.0.0.1:8146/';
(async()=>{
 const b=await chromium.launch({executablePath:process.env.TEST_BROWSER,headless:true,args:['--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--disable-dev-shm-usage','--no-sandbox']});
 try{
  const p=await b.newPage({viewport:{width:960,height:540}});
  const errors=[];
  p.on('pageerror',e=>{errors.push(e.message);console.error(e)});
  await p.goto(url);
  await p.waitForFunction(()=>!document.getElementById('play').disabled);
  await p.evaluate(()=>{cancelAnimationFrame(raf);prefs.quality=3;applySettings()});
  await p.setViewportSize({width:3840,height:2160});
  const sizes=await p.evaluate(()=>{
   resize();draw(true,2.4);
   const gl=canvas.getContext('webgl2');
   return [gl.drawingBufferWidth,gl.drawingBufferHeight,gl.getError()];
  });
  assert.deepEqual(sizes,[3840,2160,0]);
  for(const screen of ['title','copper']){
   if(screen==='copper')await p.evaluate(()=>{
    setMode('pad');go();simulate(.1);draw(false,0);
   });
   await p.screenshot({path:'target/checks/tv-'+screen+'.jpg',quality:92,timeout:60000});
   console.log('4K',screen,sizes);
  }
  assert.deepEqual(errors,[]);
 }finally{await b.close()}
})().catch(err=>{console.error(err);process.exitCode=1});
