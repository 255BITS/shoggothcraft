const tentacles=n=>number(n)+' tentacle'+(n===1?'':'s');
const number=n=>Math.floor(n).toLocaleString('en-US');
const UPGRADES=['Double pick speed','Drop magnet','First tentacle + drill','Twin jaw','Fang','Ripper','Maw','Crusher','Rift','World Eater','Sky bridge'];
const WIDTH=[0,0,0,1,2,4,6,9,13,18,25];
const SKIES=['The copper belt','Honeycomb moon','Little blue','The ringmaker','Sunday system','Binary nursery','Pinwheel','The deep field','Everything'];
const GREET=['Look! The same hands. A much bigger rock.','I found a moon with a soft middle.','That little blue one has weather.','I kept the ring. It fits around a tooth.','You can fit a whole planet in one trip now.','Both suns agreed to tick the same box.','Ten thousand little lights. All thumbs up.','I asked every galaxy. Nobody said no twice.','I left the first block for you.'];
const RELICS=['a fossil','a queen bee','the last whale','a wedding ring','a radio song','a twin sunrise','a lost dog','a library','the word NO'];
const LANES=['Rush','Pull','Rescue','Smile'];
const UNITS=['blocks','belts','moons','worlds','giants','systems','clusters','galaxies','skies'];
const key=b=>'<b>'+b+'</b>';
const labels=()=>mode==='pad'?['RT','LT','LB','RB','A','Y','B']:mode==='touch'?['Mine','Use','‹','›','↑','Bag','Ⅱ']:['Left click','Right click','Q','R','Space','E','Esc'];
function html(el,content){
 if(el._last!==content){el.innerHTML=content;el._last=content}
}
let barCache='',barUntil=0;
function gameplayUI(){
 const [fire,alt,prev,next,jump,bag,esc]=labels();
 const [zone,mass,money,tech,gifts,hand,tips,sel,n,wish,want,near,offer,can,cut,eaten,player,rank,surface,end]=h;
 let main='',sub='',toast='',mini='',tag='';
 const last=tech===10;
 const touch=mode==='touch';
 const hold='Hold '+key(fire);
 const press='Hold '+key(alt);
 const tool=sel===0?'Pick':BLOCKS[sel];
 const blink=h[27]>0;
 const i=h[30],j=h[31],b=2**Math.floor(Math.log2(mass));
 const text=zone===2?[
   '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',GREET[i],'','Caught it.','You saved '+RELICS[i]+'.','2¹⁰ = 1,024 '+UNITS[i]+'. One seed left.'
 ]:[
 '', 'Grow to '+number(2**(tech+1))+' kg for the next credit.',
 'Bring me a real block. I like '+BLOCKS[wish]+'.',
 'Four gifts. Sixteen hand cuts.',
 'Reach 16,384 kg or empty the quarry.',
 '',
 'You can let go now. I can reach.',
 tech===3?'My first tentacle. Watch me grab.':tech===10?'128 tentacles. Eat the island.':UPGRADES[Math.max(0,tech-1)]+' unlocked.',
 'The Garden  ·  2¹⁶ = 65,536 blocks',
 'Next doubling at '+number(h[26])+' swallowed.',
 tentacles(h[26])+'  ·  double bite ×'+[50,60,72,88][rank],
 'Inside the Garden. Watch your footing.',
 'That vein slipped away.',
 'Welcome back.',
 '',
 'You cleaned your plate.',
 'That was the last place it rained.'
 ];
 if(h[24]>0)toast=text[h[25]]||'';
 if(blink&&zone!==2){
   mini='2<sup>'+Math.floor(Math.log2(mass))+'</sup> = '+number(b)+' kg &nbsp; '+key('+'+number(h[28])+' cr');
 }
 if(!zone){
   if(near){
     const goal=tech===2&&(hand<16||gifts<4);
     if(gifts<4&&h[23])main=BLOCKS[h[171]]+' &nbsp;·&nbsp; '+(h[158]?'In Pip’s grip':'Offered');
     else main='Pip wants '+BLOCKS[wish]+' ×'+want+' &nbsp;·&nbsp; '+number(mass)+' kg &nbsp;·&nbsp; '+number(money)+' cr';
     const give=last&&!sel?'Eat a planet':offer?'Give '+BLOCKS[offer]:'Bring a block';
     let buy=goal?Math.min(4,gifts)+'/4 gifts  '+Math.min(16,hand)+'/16 cuts':last?(can?'Sky bridge':'Sky at 16,384 kg'):UPGRADES[tech]+' · '+number(2**tech)+' cr';
     if(gifts>=4||!h[23])sub=key(alt)+give+' &nbsp; '+(can?key(fire):fire+' ')+buy;
   }else if(hand===0) {
      main=hold+'to mine copper';sub=mode==='keys'?'WASD to walk &nbsp;·&nbsp; Mouse to look':mode==='pad'?'Left stick to walk &nbsp;·&nbsp; Right stick to look':'Move with the stick &nbsp;·&nbsp; Drag to look';
   }else if(h[47]===0&&n===0)main='Walk up to the loose block to collect it.';
   else if(gifts===0&&n>0)main='Turn right. Walk up to the smile to feed Pip.';
   else if(gifts<4&&hand>0&&tech<=2&&!n)main=hold+'for another gift';
   else if(tech<3 && gifts>=4 && hand<16)main='Mine by hand &nbsp; '+key(hand+' / 16')+'for your first tentacle';
   else if(tech<3 && can)main='Return to the smile &nbsp; · &nbsp; '+UPGRADES[tech]+' ready';
   else if(tech>=3&&h[122]===0&&sel===0)main=press+'on rock to try your drill';
   else if(last && h[45]<barUntil && !sel)main='Face Pip and press '+key(alt)+'to eat a planet';
   if(h[119]&&!near&&!h[20]&&(h[22]>0||hand<2)){
    tag=h[120]?BLOCKS[h[119]]:'Foundation';
   }
   if(h[125]>0)mini='Recalling '+Math.floor(h[125]*4)+'%';
   if(prefs.tips&&tech>=3&&!near&&!toast&&!blink&&h[45]<barUntil){
     mini=tool+' &nbsp; '+(sel===0?UPGRADES[tech-1]+' ×'+WIDTH[tech]+' &nbsp; '+key(tentacles(tips)):key(alt)+'place block')
   }
 }else if(zone===1){
   const need=[4096,16384,32768,0][rank];
   if(end){
     main='2¹⁶ &nbsp;·&nbsp; Every block swallowed';
     if(end>85)sub=key(fire)+'Sky bridge &nbsp; '+key(alt)+'Home';
   }else{
     if(h[46]<171 || h[20]===0 || h[24]>0 || (need&&eaten>=need)){
        main=tentacles(tips)+' &nbsp; '+number(h[158])+' held &nbsp; '+number(eaten)+' eaten';
        sub=key(fire)+'Drill &nbsp; '+(need?key(prev)+(eaten>=need?'Grow · '+number(need/2)+' cr':'Grow at '+number(need))+' &nbsp; ':'')+key(next)+(surface?'Recall':'Land')+' &nbsp; '+key(alt)+'Home';
     }
     if(h[20]>0&&need&&eaten>=need)mini=key(prev)+'Double to '+tentacles(2*tips);
   }
 }else{
   if(i===8&&j===10&&h[36]===0){
     if(!h[37]){
       main='2<sup>90</sup> &nbsp; You win? &nbsp; One last block.';
       sub=key(prev+' / '+next)+(h[38]?'Plant it &nbsp; [ Feed it ]':'[ Plant it ] &nbsp; Feed it')+' &nbsp; '+key(fire)+'Choose';
     }else{
       main=h[37]===1?'A tiny leaf. No one rated it.':'Your rating has been accepted. Everyone agrees.';
       sub=h[126]<100?'2<sup>90</sup> &nbsp;·&nbsp; '+h[128]+' catches &nbsp;·&nbsp; '+h[130]+' rescues':key(fire)+'Try the other ending &nbsp; '+key(alt)+'Home';
     }
   }else{
     const catchable=h[136] && h[34]===h[35]&&!h[135];
     main=SKIES[i]+' &nbsp; 2<sup>'+(i*10+j)+'</sup> &nbsp; '+(j===10?'1,024':number(2**j))+' '+UNITS[i];
     if(catchable)sub=key(fire)+'Catch this haul';
     else if(h[142]>0||h[46]<130||h[20]===0){
       const lane=LANES[h[32]]+(h[32]===h[134]?' +1':'');
       sub=key(prev+' / '+next)+(h[136]?'Next · ':'')+lane+' &nbsp; '+key(fire)+(h[136]?'Drill':'Launch')+' &nbsp; '+key(alt)+'Home';
     }
     if(h[142]>0 && j<10)mini='Pip predicts '+key(LANES[h[134]])+' · '+['Faster launch','Stronger pull','Keep a relic','Longer catch'][h[32]];
     if((j===3||j===7)&&!h[24]){
       const saved=h[136] && (h[156]===2 || h[134]===h[156] || h[135]);
       mini=saved?'Saving '+RELICS[i]+'.':(h[136]?key('Catch')+'this haul':'Pick '+key('Rescue'))+' to save '+RELICS[i];
     }
   }
 }
 if(!prefs.tips && !zone&&!near){main='';sub='';tag=''}
 const label=(v)=>v?'<div>'+v+'</div>':'';
 html($('prompt'),label(main)+label(sub));html($('pipNote'),toast);html($('mini'),mini);
 html($('aimName'),tag);
 $('reticle').hidden=!!near||!!end&&zone===1||zone===2&&i===8&&j===10;
 $('reticle').style.setProperty('--dot',h[121]?'#62ffde':'#fff7eb');
 $('arc').style.setProperty('--progress',h[22]*100+'%');
 $('bar').hidden=zone!==0||(!near && h[45]>barUntil && (h[20]!==0||n===0||!sel));
 if(!zone){
  let list=[0,...Array.from(h.slice(50,50+n))];
  let k=list.indexOf(sel);if(k>8)list=[0,...list.slice(Math.max(1,k-7))];
  list=list.slice(0,9);
  const str=list.map(t=>t+':'+h[85+t]).join('/')+'#'+sel;
  if(str!==barCache){
    barCache=str;
    $('bar').innerHTML=list.map(t=>'<div class="'+(sel===t?'selected':'')+'"><img src="'+icons[t]+'" class="'+(!t?'pick':'')+'" alt="'+(BLOCKS[t]||'')+'">'+(t?'<strong>'+h[85+t]+'</strong>':'')+'</div>').join('');
  }
 }
 if(touch){
   $('touchUse').textContent=near&&last&&!sel?'Planet':near?'Feed':zone?'Home':sel?'Place':tech>=3?'Drill':'Use';
   $('touchMine').textContent=near?'Buy':zone?'Drill':'Mine';
   $('touchPrev').textContent=zone===1?'Grow':'‹';
   $('touchNext').textContent=zone===1?(surface?'Back':'Land'):'›';
 }
}
