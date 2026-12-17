const canvas=$('game'),sound=new AudioGarden();
const tiles=makeTiles(),icons=inventoryIcons(tiles);
let e,h,render,playing=false,ready=false,started=false,frameTime=0,sim=0,saved=null,lastSave=0;
const prefKey='shoggothcraft.options',saveKey='shoggothcraft.slot.';
const mobile=matchMedia('(pointer:coarse)').matches||navigator.maxTouchPoints>1;
let mode=mobile?'touch':'keys';
const prefs={sound:true,volume:.54,music:true,fov:59,sens:1,invert:false,quality:0,tips:true,motion:matchMedia('(prefers-reduced-motion: reduce)').matches?.3:1};
try{Object.assign(prefs,JSON.parse(localStorage.getItem(prefKey)||'{}'))}catch{}
let keys=new Set(),buttons=0,pressed=0,nextSlot=-1,mx=0,my=0,touchX=0,touchY=0,gamepadX=0,gamepadY=0,gamepadBits=0,prevPad=0,padFocus=null,activePanel='',returnTo='',showPointer=false,drag=null,joyId=null,virtual=new Map(),resumeWait=false;
let autoCap=!mobile&&innerWidth>=2560?8.3e6:2.32e6,raf=0,warningTimer=0;
let windowTime=0,windowFrames=0,misses=0,steady=0;
const clamp=(v,l,h)=>Math.max(l,Math.min(h,v));
const isPhone=()=>mode==='touch';
function notify(msg,ms=4000){$('problem').textContent=msg;$('problem').hidden=false;clearTimeout(warningTimer);if(ms)warningTimer=setTimeout(()=>$('problem').hidden=true,ms)}
function applySettings(){
 sound.on=prefs.sound;sound.volume=prefs.volume;sound.solo=!prefs.music;sound.adjust();
 $('sound').innerHTML=icon(sound.on?'sound':'mute');$('sound').setAttribute('aria-pressed',String(!sound.on));
 try{localStorage.setItem(prefKey,JSON.stringify(prefs))}catch{}
}
function resize(){
 let d=Math.max(1,window.devicePixelRatio||1);
 const budget=[autoCap,1.05e6,2.2e6,8.3e6][prefs.quality]||autoCap;
 d=Math.min(d,Math.sqrt(budget/Math.max(innerWidth*innerHeight,1)));
 const w=Math.max(2,Math.floor(innerWidth*d)),ht=Math.max(2,Math.floor(innerHeight*d));
 if(canvas.width!==w||canvas.height!==ht){canvas.width=w;canvas.height=ht}
}
function setMode(m){
 if(m===mode)return;
 mode=m;document.body.classList.toggle('touch',m==='touch');
 if(m!=='pad'){padFocus?.classList.remove('focused');padFocus=null}
}
function checksum(bytes){
 let x=2166136261;for(let i=0;i<bytes.length;i++)x=Math.imul(x^bytes[i],16777619);return x>>>0;
}
function pack(data,mass,clock,when){
 // Save the complete physical state including reserved cells and cargo.
 const buf=new Uint8Array(data.length*2);
 let used=0;
 for(let i=0;i<data.length;){
   const v=data[i++];buf[used++]=v;
   if(!v){
    let n=1;
    while(n<65535&&i<data.length&&data[i]===0){n++;i++}
    buf[used++]=n&255;buf[used++]=n>>8;
   }
 }
 let str='';
 for(let i=0;i<used;i+=8192)str+=String.fromCharCode(...buf.subarray(i,Math.min(i+8192,used)));
 return JSON.stringify({when,v:1,len:data.length,hash:checksum(data),mass,clock,body:btoa(str)});
}
function unpack(s){
 if(!s||s.v!==1||s.len!==e.state_size())throw Error('Old save');
 const str=atob(s.body),dest=new Uint8Array(s.len);
 let n=0;
 for(let i=0;i<str.length;){
  const u=str.charCodeAt(i++);if(u)dest[n++]=u;else n+=str.charCodeAt(i++)+(str.charCodeAt(i++)<<8);
 }
 if(n!==dest.length || checksum(dest)!==s.hash)throw Error('Bad save');
 return dest;
}
let slot=0;
function readSave(){
 try{
  const choices=[];
  for(let i=0;i<2;i++){
   try{const record=JSON.parse(localStorage.getItem(saveKey+i));if(record)choices.push({i,record})}catch{}
  }
  choices.sort((a,b)=>b.record.when-a.record.when);
  for(const candidate of choices){
    try{
      const data=unpack(candidate.record);
      new Uint8Array(e.memory.buffer,e.state_ptr(),data.length).set(data);
      if(e.resume()===1){saved=data;slot=candidate.i;e.fresh();break}
    }catch{}
    e.fresh()
  }
 }catch{}
}
// Compress and checksum periodic snapshots off the render thread. Pausing
// or leaving the page still writes synchronously. A late response must
// never replace a newer snapshot or resurrect a cleared run.
let failedSave=false,saveGeneration=0,encoder=null,localOnly=false;
function saveError(){
 if(!failedSave)notify('Saving is unavailable here. Keep this tab open.');
 failedSave=true
}
function commitSave(raw){
 try{localStorage.setItem(saveKey+(1-slot),raw);slot=1-slot;failedSave=false}
 catch{saveError()}
}
function workerEncoder(){
 const script=[checksum.toString(),pack.toString(),
   'self.onmessage=({data:d})=>postMessage([d[0],pack(d[1],d[2],d[3],d[4])]);'].join('\n');
 const url=URL.createObjectURL(new Blob([script],{type:'text/javascript'}));
 let worker;
 try{worker=new Worker(url)}finally{URL.revokeObjectURL(url)}
 worker.onmessage=({data:[id,raw]})=>{
   if(id===saveGeneration&&started)commitSave(raw)
 };
 worker.onerror=err=>{
   err.preventDefault();worker.terminate();localOnly=true;encoder=null;save(true)
 };
 return worker
}
function save(force=false){
 if(!started||!ready)return;
 const now=Date.now();
 if(!force&&now-lastSave<14000)return;
 lastSave=now;
 const id=++saveGeneration;
 const data=new Uint8Array(e.memory.buffer,e.state_ptr(),e.state_size());
 if(!force&&!localOnly){
   try{
     if(!encoder)encoder=workerEncoder();
     const snapshot=data.slice();
     encoder.postMessage([id,snapshot,h[1],h[45],now],[snapshot.buffer]);
     return
   }catch{localOnly=true}
 }
 try{commitSave(pack(data,h[1],h[45],now))}catch{saveError()}
}
function resetInputs(){
 keys.clear();buttons=pressed=gamepadBits=0;touchX=touchY=gamepadX=gamepadY=mx=my=0;
 nextSlot=-1;drag=joyId=null;virtual.clear();
 for(const el of document.querySelectorAll('.down'))el.classList.remove('down');
 $('stick').firstElementChild.style.transform='';
}
function lock(){
 if(mode!=='keys'||!canvas.requestPointerLock||document.pointerLockElement)return;
 try{
  const request=canvas.requestPointerLock();
  if(request?.catch)request.catch(()=>{if(playing&&!document.pointerLockElement)showPointer=true});
 }catch{showPointer=true}
}
function go(){
 if(!ready)return;
 sound.activate();
 if(!started){
   if(saved){new Uint8Array(e.memory.buffer,e.state_ptr(),saved.length).set(saved);if(!e.resume()){e.fresh();notify('This save could not be loaded.')}}
   saved=null;started=true;barUntil=0;lastSave=Date.now();
 }
 $('front').hidden=true;$('overlay').hidden=true;$('hud').hidden=false;
 document.body.classList.toggle('touch',isPhone());activePanel='';returnTo='';
 padFocus?.classList.remove('focused');padFocus=null;playing=true;sim=0;resetInputs();resumeWait=prevPad!==0;
 frameTime=performance.now();windowTime=windowFrames=misses=steady=0;e.status();gameplayUI();
 lock();
}
function newRun(){
 saveGeneration++;
 for(let i=0;i<2;i++)try{localStorage.removeItem(saveKey+i)}catch{}
 started=false;saved=null;e.fresh();barCache='';go();
}
function stop(){
 if(!playing)return;
 playing=false;save(true);resetInputs();
 if(document.pointerLockElement)document.exitPointerLock?.();
 $('hud').hidden=true;
}
function home(){
 stop();
 if(started){saved=new Uint8Array(e.memory.buffer,e.state_ptr(),e.state_size()).slice();started=false;e.fresh()}
 $('front').hidden=false;$('overlay').hidden=true;activePanel='';
 $('play').querySelector('span').textContent=saved?'Continue':'Play';
 padFocus=null;document.activeElement?.blur();
}
function closeMenu(){
 if(returnTo){const next=returnTo;returnTo='';menu(next);return}
 if(started)go();else home();
}
function menu(name,back=''){
 if(!ready)return;
 stop();activePanel=name;returnTo=back;padFocus=null;
 $('overlay').hidden=false;
 const panel=$('panel');panel.innerHTML='';
 $('sectionTitle').textContent=({pause:'Taking a break',guide:'How to play',options:'Settings',credits:'Credits',bag:'Your pack',reset:'Start over?'})[name];
 const block=(text,clazz='')=>{let a=document.createElement('div');a.className=clazz;a.innerHTML=text;panel.append(a);return a};
 const button=(text,action,clazz='',parent=panel)=>{
   const b=document.createElement('button');b.innerHTML=text;b.className=clazz;b.onclick=action;parent.append(b);return b
 };
 const [fire,alt,prev,next,jump,bag,esc]=labels();
 if(name==='pause'){
   block('<b>'+number(h[1])+' kg</b> &nbsp; '+number(h[2])+' credits &nbsp; '+tentacles(h[6]));
   button('Resume',go,'gold');
   const pair=block('','pair');
   button('How to play',()=>menu('guide','pause'),'',pair);button('Settings',()=>menu('options','pause'),'',pair);
   button(failedSave?'Back to title':'Save and quit',home);
   button('New game',()=>menu('reset','pause'));
   block('<small>'+(failedSave?'Progress is in this tab only.':'Progress saves automatically in this browser.')+'</small>');
 }else if(name==='reset'){
   block('<p>This erases the current island and all its skies from this browser. You’ll start again with one pick.</p>');
   button('Keep my world',closeMenu,'gold');button('Erase and start again',newRun);
 }else if(name==='guide'){
   block('<p>Mine the copper straight ahead. Walk up to the loose blocks to collect them, then approach the smiling creature on your right. Pip likes copper first.</p>');
   const walk=mode==='pad'?'Sticks':isPhone()?'Stick / drag':'WASD / mouse';
   const pairs=[[walk,'Walk / look'],[fire,'Mine · buy at the smile'],[alt,'Give one block at the smile'],[prev+' / '+next,'Select a stack or the pick'],[jump+' / '+bag,'Jump / inspect pack']];
   if(mode==='keys')pairs.push(['Shift','Protect your pack'],['← ↑ ↓ →','Look without mouse lock'],['F / X','Use / mine']);
   if(mode==='pad')pairs.push(['Right stick click','Protect your pack']);
   block(pairs.map(([a,b])=>'<span>'+a+'</span><div>'+b+'</div>').join(''),'controls');
   block('<p>Feed four gifts one at a time. Each doubling pays growth credits. Mine 16 natural blocks and buy the first tentacle. Hold <b>'+alt+'</b> on rock with your pick to drill. With a block selected it builds. Look straight up while drilling to recall.</p>');
   block('<p>In the Garden, hold <b>'+fire+'</b> to drill. Use <b>'+prev+'</b> to double your tentacles, <b>'+next+'</b> to land or recall, and <b>'+alt+'</b> to return home. In orbit, choose a route before launch. Tap to catch the returning blocks. Matching Pip’s prediction adds a bonus.</p>');
   button('Got it',closeMenu,'gold');
 }else if(name==='options'){
   const slider=(which,label,lo,hi,delta,suffix,scale=1)=>{
    let a=block('<span></span><input type="range" aria-label="'+label+'" min="'+lo+'" max="'+hi+'" step="'+delta+'">','row');
    const input=a.lastChild;input.value=prefs[which];
    input.oninput=()=>{prefs[which]=Number(input.value);a.firstChild.textContent=label+' '+Math.round(input.value*scale)+suffix;applySettings()};input.oninput();
   };
   slider('fov','Field of view',46,92,1,'°');
   slider('sens','Look speed',.25,2.5,.05,'%',100);
   slider('volume','Volume',0,1,.025,'%',100);
   function toggle(which,label){
     const update=()=>{b.textContent=label+' · '+(prefs[which]?'On':'Off');applySettings()};
     const b=button('',()=>{prefs[which]=!prefs[which];update();sound.activate()});update();
   }
   toggle('music','Ambient music');toggle('tips','Hints');toggle('invert','Invert Y');
   const quality=button('',()=>{prefs.quality=(prefs.quality+1)%4;resizeText();applySettings();resize()});
   function resizeText(){quality.textContent='Resolution · '+['Auto','720p','1080p','Native up to 4K'][prefs.quality]}
   resizeText();
   const motion=button('',()=>{prefs.motion=prefs.motion===1?.27:1;motionText();applySettings()});
   function motionText(){motion.textContent='Motion · '+(prefs.motion===1?'Full':'Reduced')}
   motionText();
   if(!started&&saved)button('New game',()=>menu('reset','options'));
   button('Done',closeMenu,'gold');
 }else if(name==='bag'){
   block('<p>'+number(h[5])+' hand cuts &nbsp; '+number(h[1])+' kg &nbsp; '+number(h[2])+' cr</p>');
   const bag=block('','bag');
   for(let i=0;i<=h[8];i++){
     const id=i?h[49+i]:0;
     button('<img alt="" src="'+icons[id]+'"><span>'+(id?BLOCKS[id]+' ×'+h[85+id]:'Pick')+'</span>',()=>{go();nextSlot=i},id===h[7]?'active':'',bag);
   }
   block('<p>Pip wants <b>'+BLOCKS[h[9]]+'</b>. Select the pick to let it choose a favorite first.</p>');
   button('Back',go);
 }else if(name==='credits'){
   block('<p><b>Shoggothcraft</b> by <a href="https://github.com/255BITS/shoggothcraft" target="_blank" rel="noopener">255BITS</a>. Built with Odin, WebAssembly and WebGL 2. Based on our <a href="https://github.com/255BITS/singularity-works" target="_blank" rel="noopener">Singularity Works</a> project.</p>');
   block('<p>All 32 trained <a href="https://github.com/255BITS/ParticleGAN" target="_blank" rel="noopener">ParticleGAN</a> generators run locally. They guide mineral selection, arm movement, appetite and the sound of each bite.</p>');
   block('<p>Arm motion includes a hand-traced, retimed study of <a href="https://commons.wikimedia.org/wiki/File:3-D-Worm-Tracker-for-Freely-Moving-C.-elegans-pone.0057484.s005.ogv" target="_blank" rel="noopener">3-D Worm Tracker for Freely Moving C. elegans, S5</a> by N. Kwon, J. Pyo, S. Lee and J. Je (2013), <a href="https://creativecommons.org/licenses/by/2.5/" target="_blank" rel="noopener">CC BY 2.5</a>.</p>');
   button('Back',closeMenu,'gold');
 }
 panel.parentElement.scrollTop=0;
 if(mode==='pad')navigate(0)
}
$('play').onclick=go;
$('guide').onclick=()=>menu('guide');$('options').onclick=()=>menu('options');$('credits').onclick=()=>menu('credits');
$('close').onclick=closeMenu;
$('sound').onclick=()=>{prefs.sound=!prefs.sound;applySettings();sound.activate();sound.play(3,.5)};
async function fullscreen(){
 try{
 if(document.fullscreenElement)await document.exitFullscreen();else if(document.documentElement.requestFullscreen)await document.documentElement.requestFullscreen();else notify('Use the browser’s full-screen option.')
 }catch{notify('Full screen needs a tap or click.')}
}
$('screen').onclick=fullscreen;
$('pauseKey').onclick=()=>menu('pause');$('touchBag').onclick=()=>menu('bag');

const keyBits={KeyX:1,KeyF:2,Space:4,ShiftLeft:8,ShiftRight:8,ControlLeft:16,ControlRight:16,KeyQ:32,KeyR:64,Digit1:128};
addEventListener('keydown',ev=>{
 const c=ev.code;
 if(ev.metaKey||ev.altKey||!ready)return;
 if(c==='Escape'||c==='KeyP'||c==='KeyE'&&(playing||activePanel==='bag')){
   ev.preventDefault();
   if(ev.repeat)return;
   if(playing)menu(c==='KeyE'?'bag':'pause');else if(activePanel)closeMenu();
   return;
 }
 if(!playing){
   if(!activePanel&&c==='Enter'&&!ev.repeat&&document.activeElement===document.body)go();
   return
 }
 if(ev.ctrlKey&&['KeyR','KeyW','KeyT','KeyL'].includes(c)&&!keys.has('ControlLeft')&&!keys.has('ControlRight'))return;
 if(!keyBits[c]&&!/^(Digit[1-9]|Key[WASD]|Arrow(Left|Right|Up|Down))$/.test(c))return;
 ev.preventDefault();
 if(ev.repeat)return;
 setMode('keys');keys.add(c);pressed|=keyBits[c]||0;
 if(c.startsWith('Digit'))nextSlot=Number(c[5])-1;
});
addEventListener('keyup',ev=>keys.delete(ev.code));
document.addEventListener('pointerlockchange',()=>{
 showPointer=document.pointerLockElement!==canvas;
 if(playing&&showPointer&&mode==='keys')menu('pause');
});
document.addEventListener('pointerlockerror',()=>showPointer=true);
document.addEventListener('mousemove',ev=>{
 if(playing&&document.pointerLockElement===canvas){mx+=ev.movementX;my-=ev.movementY}
});
canvas.addEventListener('contextmenu',ev=>ev.preventDefault());
canvas.addEventListener('pointerdown',ev=>{
 if(!playing)return;
 const touch=ev.pointerType!=='mouse';
 setMode(touch?'touch':'keys');
 sound.activate();
 if(!touch){
   if(!document.pointerLockElement&&!showPointer)lock();
   const bit=ev.button===0?1:ev.button===2?2:0;
   buttons|=bit;pressed|=bit;
 }
 if(!document.pointerLockElement){
   canvas.setPointerCapture(ev.pointerId);
   drag={id:ev.pointerId,x:ev.clientX,y:ev.clientY,touch};
 }
 ev.preventDefault();
});
canvas.addEventListener('pointermove',ev=>{
 if(!playing||!drag||drag.id!==ev.pointerId||document.pointerLockElement)return;
 const factor=drag.touch?clamp(1160/innerHeight,1.25,2.8):1;
 mx+=(ev.clientX-drag.x)*factor;my-=(ev.clientY-drag.y)*factor;
 drag.x=ev.clientX;drag.y=ev.clientY;
});
function clearPointer(ev){
 if(ev.pointerType==='mouse')buttons=ev.buttons&3;
 if(drag?.id===ev.pointerId)drag=null;
 if(joyId===ev.pointerId){
   joyId=null;touchX=touchY=0;
   $('stick').firstElementChild.style.transform='';
 }
 const v=virtual.get(ev.pointerId);if(v)v.classList.remove('down');
 virtual.delete(ev.pointerId);
}
addEventListener('pointerup',clearPointer);addEventListener('pointercancel',clearPointer);
addEventListener('wheel',ev=>{
 if(!playing||!ev.deltaY)return;
 pressed|=ev.deltaY<0?32:64;
 ev.preventDefault();
},{passive:false});
for(const el of document.querySelectorAll('[data-bit]')){
 el.onpointerdown=ev=>{
   if(!playing)return;
   ev.preventDefault();setMode('touch');el.setPointerCapture(ev.pointerId);
   pressed|=Number(el.dataset.bit);virtual.set(ev.pointerId,el);el.classList.add('down')
 }
}
function joystick(ev){
 if(joyId!==ev.pointerId)return;
 const a=$('stick').getBoundingClientRect();
 const dx=ev.clientX-a.left-a.width/2,dy=ev.clientY-a.top-a.height/2;
 const r=Math.max(a.width*.34,Math.hypot(dx,dy));
 touchX=dx/r;touchY=-dy/r;
 $('stick').firstElementChild.style.transform='translate('+touchX*56+'%,'+(-touchY*56)+'%)';
}
$('stick').onpointerdown=ev=>{
 ev.preventDefault();setMode('touch');
 joyId=ev.pointerId;$('stick').setPointerCapture(joyId);joystick(ev)
};
$('stick').onpointermove=joystick;
function navigate(advance){
 const items=(activePanel?[...document.querySelectorAll('#panel button,#panel input')]:['play','guide','options','credits','sound','screen'].map($)).filter(b=>!b.disabled);
 if(items.length===0)return;
 let index=items.indexOf(padFocus);
 if(index<0)index=0;else index=(index+advance+items.length)%items.length;
 padFocus?.classList.remove('focused');padFocus=items[index];
 padFocus.classList.add('focused');padFocus.focus({preventScroll:true});
 padFocus.scrollIntoView({block:'nearest'})
}
const dead=x=>Math.sign(x||0)*clamp((Math.abs(x||0)-.16)/.84,0,1);
let padRight=0,padUp=0;
function pollPad(){
 const pad=Array.from(navigator.getGamepads?.()||[]).find(p=>p?.connected);
 gamepadX=gamepadY=gamepadBits=padRight=padUp=0;
 if(!pad){prevPad=0;resumeWait=false;return}
 const down=n=>pad.buttons[n]?.pressed||pad.buttons[n]?.value>.28;
 const x=dead(pad.axes[0]),y=-dead(pad.axes[1]),u=dead(pad.axes[2]),v=-dead(pad.axes[3]);
 const b=(down(7)||down(2)?1:0)|(down(6)?2:0)|(down(0)?4:0)|(down(11)?8:0)|(down(10)?16:0)|(down(4)?32:0)|(down(5)?64:0)|(down(9)?128:0)|(down(1)?256:0)|(down(3)?512:0)|(down(12)||y>.52?1024:0)|(down(13)||y<-.52?2048:0)|(down(14)||x<-.52?4096:0)|(down(15)||x>.52?8192:0);
 const edge=b&~prevPad;prevPad=b;
 if(resumeWait){if(!(b&1023))resumeWait=false;return}
 if(!edge&&Math.max(Math.abs(x),Math.abs(y),Math.abs(u),Math.abs(v))<.04&&!b)return;
 if(mode!=='pad'){setMode('pad');if(!playing)navigate(0)}
 if(!playing){
   if((edge&(128|256|512))&&activePanel){closeMenu();return}
   if(edge&(1024|2048|4096|8192)){
     if(padFocus?.type==='range'&&edge&(4096|8192)){
       if(edge&4096)padFocus.stepDown();else padFocus.stepUp();
       padFocus.oninput()
     }else navigate(edge&(2048|8192)?1:-1)
   }
   if(edge&(4|128)){
     if(!padFocus)navigate(0);
     if(padFocus?.type==='range')navigate(1);else padFocus?.click()
   }
   return;
 }
 if(edge&(128|256|512)){menu(edge&512?'bag':'pause');return}
 gamepadBits=b&127;pressed|=edge&127;
 gamepadX=x;gamepadY=y;padRight=u*Math.abs(u);padUp=v*Math.abs(v);
}
addEventListener('blur',()=>{if(playing)menu('pause')});
document.addEventListener('visibilitychange',()=>{if(document.hidden&&playing)menu('pause')});
addEventListener('pagehide',()=>save(true));
addEventListener('resize',resize);


let samples,posterTime=0;
function simulate(dt){
 let bits=buttons|gamepadBits;
 for(const el of virtual.values())bits|=Number(el.dataset.bit);
 for(const code of keys)bits|=keyBits[code]||0;
 const k=c=>Number(keys.has(c));
 const x=k('KeyD')-k('KeyA')+touchX+gamepadX,y=k('KeyW')-k('KeyS')+touchY+gamepadY;
 const yaw=(padRight*2.7+k('ArrowRight')*1.8-k('ArrowLeft')*1.8)/60;
 const pitch=(padUp*2.1+k('ArrowUp')*1.45-k('ArrowDown')*1.45)/60;
 const old=h[3],which=h[7],found=h[47];
 sim+=dt;
 while(sim>=1/60){
   e.step(x,y,(mx*.00235+yaw)*prefs.sens,(my*.00235+pitch)*prefs.sens*(prefs.invert?-1:1),bits,pressed,nextSlot);
   pressed=mx=my=0;nextSlot=-1;
   sim-=1/60;
 }
 e.status();
 if(h[3]!==old||h[7]!==which||h[47]!==found)barUntil=h[45]+61;
 const count=e.consume_audio();
 for(let j=0;j<count*4;j+=4)sound.play(samples[j],samples[j+1],samples[j+2],samples[j+3]);
 sound.tick(h);gameplayUI();
 save();
}
function draw(title,time){
 e.draw(0,canvas.width/canvas.height,Math.tan(prefs.fov*Math.PI/360),sim*60,time,prefs.motion,title?1:0);
 render()
}
// Count missed frames in a short interval. Alternating 16 and 33 ms
// frames need a little more room even though half of them are on time.
function adapt(dt){
 if(prefs.quality||dt<=0)return;
 windowTime+=dt;windowFrames++;if(dt>.024)misses++;
 if(windowTime<.78)return;
 const fps=windowFrames/windowTime;
 const limit=Math.min(8.3e6,innerWidth*innerHeight*Math.max(1,devicePixelRatio||1)**2);
 const budget=Math.min(autoCap,limit);
 if(fps<52 && (misses>=3||fps<35)){
   const factor=fps<45?.67:.82;
   autoCap=Math.min(limit,Math.max(360000,budget*factor));
   steady=0;resize()
 }else if(fps>57&&misses<=1){
   if(++steady>=8 && budget<limit){
     autoCap=Math.min(limit,budget*1.13);steady=0;resize()
   }
 }else steady=0;
 windowTime=windowFrames=misses=0;
}
function loop(now){
 if(document.hidden){frameTime=0;raf=requestAnimationFrame(loop);return}
 pollPad();
 const dt=frameTime?clamp((now-frameTime)/1000,0,.2):0;
 frameTime=now;
 if(playing){
   adapt(dt);
   simulate(dt);
   draw(false,now/1000);
 }else if(!started&&!activePanel&&now-posterTime>=1000/(now<30000?30:12)){
   draw(true,now/1000);
   posterTime=now;
 }
 raf=requestAnimationFrame(loop)
}
async function fetchGame(){
 // The host, shaders, styles and controls are already here. A transient
 // CDN failure should not strand a player at the Play button.
 for(let attempt=0;attempt<3;attempt++){
   try{
     const res=await fetch('game.wasm',{cache:attempt?'reload':'default'});
     if(res.ok)return await res.arrayBuffer();
     if(res.status<500&&res.status!==429)break
   }catch{}
   if(attempt<2)await new Promise(resolve=>setTimeout(resolve,350*(attempt+1)));
 }
 throw Error('Game file unavailable. Check your connection or open the offline edition.')
}
async function bootGame(){
 try{
   let bytes;
   if(window.SHOGGOTH_WASM){
     bytes=Uint8Array.from(atob(window.SHOGGOTH_WASM),c=>c.charCodeAt(0));delete window.SHOGGOTH_WASM;
   }else{
     bytes=await fetchGame()
   }
   const {instance}=await WebAssembly.instantiate(bytes,{env:{sinf:Math.sin,cosf:Math.cos}});
   e=instance.exports;
   if(!e.boot())throw Error('Could not start the particle networks.');
   samples=new Float32Array(e.memory.buffer,e.audio_ptr(),256);
   h=new Float32Array(e.memory.buffer,e.info_ptr(),384);
   readSave();e.status();render=graphics(canvas,e,tiles);
   applySettings();resize();draw(true,0);document.body.classList.toggle('touch',mobile);
   $('play').querySelector('span').textContent=saved?'Continue':'Play';
   ready=true;$('play').disabled=false;
   raf=requestAnimationFrame(loop)
 }catch(err){
   console.error(err);notify('Could not open Shoggothcraft. '+err.message,0);
   $('play').querySelector('span').textContent='Reload';
   $('play').disabled=false;$('play').onclick=()=>location.reload()
 }
}
canvas.addEventListener('webglcontextlost',ev=>{
 ev.preventDefault();cancelAnimationFrame(raf);if(playing)menu('pause');
 notify('Graphics interrupted. Reconnecting…',0);
});
canvas.addEventListener('webglcontextrestored',()=>{
 render=graphics(canvas,e,tiles);draw(!started,performance.now()/1000);
 $('problem').hidden=true;raf=requestAnimationFrame(loop)
});
bootGame();
