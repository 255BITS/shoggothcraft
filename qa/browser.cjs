const {chromium}=require('playwright-core');
const assert=require('node:assert/strict');
const url=process.argv[2]||'http://127.0.0.1:8146/';
const prefix=process.argv[3]||'web';
(async()=>{
 const b=await chromium.launch({executablePath:process.env.TEST_BROWSER,headless:true,args:['--enable-unsafe-swiftshader','--no-sandbox','--ignore-gpu-blocklist','--disable-dev-shm-usage']});
 try{
  const p=await b.newPage({viewport:{width:1080,height:608}});
  const errors=[];
  p.on('pageerror',e=>{errors.push(e.message);console.error(e)});
  p.on('console',m=>{if(m.type()==='error')console.log(m.text().slice(0,500))});
  const shot=name=>p.screenshot({path:'target/checks/'+prefix+'-'+name+'.png',timeout:30000});
  const loaded=async()=>{await p.waitForFunction(()=>document.getElementById('play').innerText.trim()!=='Reload'&&!document.getElementById('play').disabled,null,{timeout:12000})};
  let tries=0;
  if(prefix==='retry'){
   await p.route('**/game.wasm*',route=>++tries<3?route.fulfill({status:503,body:'unavailable'}):route.continue());
  }
  await p.goto(url);await loaded();
  assert.equal(await p.evaluate(()=>getComputedStyle(document.getElementById('front')).position),'absolute');
  assert.equal(await p.innerText('#play span'),'Play');
  if(prefix==='retry')assert.equal(tries,3);
  await shot('title');
  console.log('title',url);
  await p.click('#play');
  await p.waitForFunction(()=>playing&&h[119]>0);
  await shot('start');
  await p.mouse.down();
  await p.waitForFunction(()=>h[5]>0,null,{timeout:18000});
  await p.mouse.up();
  console.log('cut',await p.evaluate(()=>[h[5],h[45],!!document.pointerLockElement]));
  const stamp=await p.evaluate(()=>{
   const hash=checksum(new Uint8Array(e.memory.buffer,e.state_ptr(),e.state_size()));
   lastSave=0;save();return hash
  });
  await p.waitForFunction(hash=>{
    const record=JSON.parse(localStorage.getItem(saveKey+slot));
    return record&&record.hash===hash&&checksum(unpack(record))===hash
  },stamp,{timeout:10000});
  assert.equal(await p.evaluate(()=>!!encoder&&!localOnly),true);
  console.log('background snapshot verified');
  await p.keyboard.press('e');await p.waitForSelector('#panel .bag');
  await shot('bag');
  const old=await p.evaluate(()=>[h[5],h[1],h[45],h[8]]);
  await p.reload();await loaded();
  assert.equal(await p.innerText('#play span'),'Continue');
  await p.click('#play');
  await p.waitForFunction(()=>playing);
  const restored=await p.evaluate(()=>[h[5],h[1],h[45],h[8]]);
  assert.equal(old[0],restored[0]);assert.equal(old[1],restored[1]);assert.ok(restored[2]>=old[2]);
  console.log('restored',old,restored);
  await p.keyboard.press('p');await p.getByText('Settings',{exact:true}).filter({visible:true}).click({timeout:5000});
  await shot('options');
  await p.keyboard.press('Escape');
  await p.getByText('Save and quit').click();
  await p.setViewportSize({width:390,height:844});
  await p.waitForTimeout(600);
  await shot('mobile');
  assert.deepEqual(errors,[]);
  console.log('browser ok');
 } finally {await b.close()}
})().catch(err=>{console.error(err);process.exitCode=1});
