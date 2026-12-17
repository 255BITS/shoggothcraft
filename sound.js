// Event parameters come from the Odin game. Resonant shimmers follow the
// current phase while the body has its own biased pitch and swallowing voice.
class AudioGarden{
 constructor(){
  this.on=true;this.volume=.52;this.last={};this.solo=false;
 }
 activate(){
  if(!this.on)return;
  try{
    if(!this.ctx){
      this.ctx=new AudioContext();
      this.bus=this.ctx.createGain();
      const comp=this.ctx.createDynamicsCompressor();
      comp.threshold.value=-21;comp.ratio.value=6;
      this.bus.connect(comp);comp.connect(this.ctx.destination);
      const rate=this.ctx.sampleRate;
      this.noise=this.ctx.createBuffer(1,Math.floor(rate*.5),rate);
      let a=this.noise.getChannelData(0);for(let j=0;j<a.length;j++)a[j]=Math.random()*2-1;
    }
    if(this.ctx.state==='suspended')this.ctx.resume().catch(()=>{});
    this.adjust();
  }catch{}
 }
 adjust(){
  if(this.bus)this.bus.gain.setTargetAtTime(this.on?this.volume:0,this.ctx.currentTime,.035);
 }
 voice(type,f,to,dt,gain,delay=0,attack=.008){
  const c=this.ctx;if(!c||!this.on||gain<.0001)return;
  const t=c.currentTime+delay,end=t+dt;
  const env=c.createGain(),g=env.gain;
  g.setValueAtTime(.0001,t);g.exponentialRampToValueAtTime(gain,t+attack);g.exponentialRampToValueAtTime(.0001,end);
  let v;
  if(type==='dust'){
    v=c.createBufferSource();v.buffer=this.noise;
    const filter=c.createBiquadFilter();filter.type='lowpass';
    filter.frequency.setValueAtTime(f,t);filter.frequency.exponentialRampToValueAtTime(to,end);
    v.connect(filter);filter.connect(env);
  }else{
   v=c.createOscillator();v.type=type;
   v.frequency.setValueAtTime(f,t);v.frequency.exponentialRampToValueAtTime(to,end);v.connect(env);
  }
  env.connect(this.bus);v.start(t);v.stop(end+.04);
 }
 play(kind,vol=1,a=.09,b=.32){
  if(!this.ctx||!this.on)return;
  const now=this.ctx.currentTime;
  if(now-(this.last[kind]??-1)<(kind===14?.09:.046))return;
  this.last[kind]=now;
  const voice=(t,f,g,d,v,delay=0,attack=.008)=>this.voice(t,f,g,d,v*vol,delay,attack);
  const tone=(f,d=.28,v=.2,delay=0)=>voice('sine',f*1.025,f,d,v,delay);
  const key=220*2**([0,3,5,7,10][Math.min(4,Math.max(0,Math.floor((a+1)*2.5)))]/12);
  switch(kind){
   case 1:voice('triangle',155,62,.14,.44);voice('dust',1550,290,.12,.37);break;
   case 2:voice('dust',4100,340,.32,.32);voice('triangle',200,46,.19,.31);tone(key*2,.21,.12,.05);break;
   case 3:tone(key*2,.18,.21);tone(key*3,.2,.12,.06);break;
   case 4:voice('sine',93,347,.44,.29);voice('dust',700,2500,.29,.083);break;
   case 5:voice('triangle',192+a*65,43,.23,.34);voice('sine',60,205+b*50,.72,.26,.14,.093);tone(key,.5,.105,.13);break;
   case 6:case 7:case 13:
    for(const [j,n] of (kind===6?[0,7,12]:[0,5,7,12,15,19]).entries())tone(294*2**(n/12),kind===13?2.4:.94,.17,j*(kind===13?.23:.087));
    voice('sine',89,55,1,.24);break;
   case 8:voice('sine',90,650,1,.27);voice('dust',300,5200,.49,.15,0,.2);break;
   case 9:case 12:case 14:{
    const slam=kind===12;
    voice('sawtooth',slam?148:248,39,slam?.38:.149,.104);
    voice('sine',177,slam?27:60,slam?.51:.19,.34);
    voice('dust',slam?6400:2900,200,slam?.47:.17,.195);
    if(slam){voice('triangle',48,36,.45,.28,.09);tone(key,.42,.16,.12)}
    break;
   }
   case 10:voice('sine',147,262,.19,.135);break;
   case 11:voice('triangle',219,121,.32,.149);break;
   default:voice('sine',182,410,.67,.16);
  }
 }
 tick(h){
   if(!this.on||!this.ctx||this.solo)return;
   const t=this.ctx.currentTime;
   if((this.next??0)>t)return;
   this.index=(this.index??-1)+1;
   const i=this.index,f=[110,130.81,164.81,146.83,98,130.81,123.47,110][Math.floor(i/4)%8];
   this.next=t+1.65;
   if(i%4===0)for(const [k,n] of [1,1.498,2.003,2.378].entries())
      this.voice('sine',f*n,f*n*.997,8.6,.06-k*.007,k*.21,1.68);
   if(i%2===0||h[14])this.voice('sine',f*(i%3===1?3:4),f*(i%3===1?3:4),3,.019,0,.16);
 }
}
