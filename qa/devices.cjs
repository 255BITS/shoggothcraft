// Browser input smoke tests. The pad is synthetic and touch uses a mobile
// viewport. Run on the intended hardware as well to verify feel and speed.
const {chromium}=require('playwright-core');
const assert=require('node:assert/strict');
const url=process.argv[2]||'http://127.0.0.1:8146/';
(async()=>{
 const b=await chromium.launch({executablePath:process.env.TEST_BROWSER,headless:true,args:['--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--disable-dev-shm-usage','--no-sandbox']});
 const errors=[];
 try{
  for(const touch of [false,true]){
   const p=await b.newPage({hasTouch:touch,isMobile:touch,viewport:touch?{width:390,height:844}:{width:866,height:488}});
   p.setDefaultTimeout(22000);
   p.on('pageerror',err=>{errors.push(err.message);console.error(err)});
   if(!touch)await p.addInitScript(()=>{
    const pad={connected:true,id:'QA standard controller',axes:[0,0,0,0],mapping:'standard',buttons:Array.from({length:17},()=>({value:0,pressed:false}))};
    Object.defineProperty(navigator,'getGamepads',{value:()=>[pad]});
    window.pad=pad;
   });
   await p.goto(url);
   await p.waitForFunction(()=>!document.getElementById('play').disabled);
   if(touch){
    await p.tap('#play');await p.waitForFunction(()=>playing&&h[119]>0);
    await p.screenshot({path:'target/checks/touch-start.png'});
    const c=await p.context().newCDPSession(p);
    async function send(type,b,dx=0,dy=0){
     const touchPoints=b?[{id:1,x:b.x+b.width/2+dx,y:b.y+b.height/2+dy}]:[];
     await c.send('Input.dispatchTouchEvent',{type,touchPoints});
    }
    const mine=await p.locator('#touchMine').boundingBox();
    await send('touchStart',mine);await p.waitForFunction(()=>h[5]>=1);await send('touchEnd');
    const stick=await p.locator('#stick').boundingBox();
    await send('touchStart',stick);await send('touchMove',stick,0,-35);
    await p.waitForFunction(()=>h[42]<-.4);await send('touchEnd');
    await p.tap('#touchBag');await p.waitForSelector('.bag');
    console.log('touch mine, walk, pack ok');
    await p.tap('#close');await p.setViewportSize({width:844,height:390});
    await p.waitForFunction(()=>playing&&canvas.width>canvas.height);
    await p.screenshot({path:'target/checks/touch-wide.png'});
    await p.tap('#pauseKey');await p.waitForFunction(()=>activePanel==='pause');
   }else{
    const button=async(i,on)=>{
     await p.evaluate(([i,on])=>{window.pad.buttons[i]={value:on?1:0,pressed:on}},[i,on]);
     if(!on)await p.waitForFunction(()=>prevPad===0);
    };
    const tap=async i=>{await button(i,true);await p.waitForFunction(()=>prevPad!==0);await button(i,false)};
    await tap(0);await p.waitForFunction(()=>playing&&mode==='pad'&&h[119]!==0);
    await button(7,true);await p.waitForFunction(()=>h[5]>0);await button(7,false);
    await p.evaluate(()=>pad.axes[1]=-1);await p.waitForFunction(()=>h[42]<-.3);
    await p.evaluate(()=>{pad.axes[1]=0;pad.axes[2]=.8});await p.waitForFunction(()=>h[43]>.05);await p.evaluate(()=>pad.axes[2]=0);
    await tap(3);await p.waitForFunction(()=>activePanel==='bag');await tap(1);await p.waitForFunction(()=>playing);
    await tap(9);await p.waitForFunction(()=>activePanel==='pause');
    await tap(13);await tap(13);await tap(0);await p.waitForFunction(()=>activePanel==='options');
    await tap(15);assert.equal(await p.evaluate(()=>prefs.fov),60);
    console.log('gamepad start, mine, move, turn, inventory, pause, menu navigation and FOV ok');
   }
   await p.close()
  }
  assert.deepEqual(errors,[]);
 }finally{await b.close()}
})().catch(err=>{console.error(err);process.exitCode=1});
