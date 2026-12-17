// Copper seam, quartz teeth, velvet moss and 29 more hand-authored materials.
// Each cell of the texture array has separate side, top and underside art.
const BLOCKS=['Air','Basalt','Plum slate','Rosestone','Chalk','Loam','Moss','Bluewood','Crown leaves','Glowcap','Coal','Copper','Quartz','Amethyst','Prism','Gold','Anchor rock','Deck','Brass rail','Sunstone','Girder','Marble','Bark','Star lamp','Sea glass','Copper heart','Quartz heart','Pelagic rock','Frost','Mantle','Coral','Shallows','Orchid'];
const PALETTE=['000000','766d89','514865','af6961','d4bec4','855441','58a94e','257080','319576','f29142','2b2138','ed8047','ffeadb','b060e5','4fe2d0','ffbb39','393249','423756','c57940','ffdd76','573445','838499','93603e','81e7e4','5794c0','d16d48','f7e8ca','31669f','d7f4ff','ec5c37','de5482','51bcba','9146a5'];
const rgbHex=x=>[parseInt(x.slice(0,2),16),parseInt(x.slice(2,4),16),parseInt(x.slice(4,6),16)];
function makeTiles(){
 const N=16,pixels=new Uint8ClampedArray(99*N*N*4);
 let s=295737;
 const rand=n=>{s=(Math.imul(s,1664525)+1013904223)>>>0;return Math.floor(s/4294967296*n)};
 for(let k=0;k<=32;k++)for(let side=0;side<3;side++){
  const o=(k*3+side)*N*N*4;
  const fill=(x,y,w,h,c,shade=0)=>{
   const [r,g,b]=rgbHex(typeof c==='number'?PALETTE[c]:c);
   for(let v=Math.max(y,0);v<Math.min(16,y+h);v++)for(let u=Math.max(x,0);u<Math.min(16,x+w);u++){
    const i=o+(v*N+u)*4;pixels[i]=r+shade;pixels[i+1]=g+shade;pixels[i+2]=b+shade;pixels[i+3]=255;
   }
  };
  const px=(x,y,c,v=0)=>fill(x,y,1,1,c,v);
  function noise(c,density=53,range=36){
   fill(0,0,16,16,c);
   for(let i=0;i<density;i++)fill(rand(16),rand(16),rand(3)+1,rand(2)+1,c,rand(range)-range/2);
  }
  const ore=k>=10&&k<=15;
  let base=ore?(k===12?'7d4961':(k===14?'3c365c':'625f73')):k;
  if(k===6&&side!==1)base=5;
  noise(base);
  if([1,2,3,4,16,21].includes(k)||ore){
    for(let j=0;j<10;j++){
      let x=rand(16),y=rand(16),n=1+rand(6);
      fill(x,y,n,1,base,-26);fill(x+1,y+1,n,1,base,14);
      if(j%2===0)px(x+n,y+1,base,-17);
    }
  }
  if(k===6&&side!==2){
    for(let x=0;x<16;x+=2){
      let y=side===1?-1:9+rand(4);
      fill(x,y-1,2,2,'4f3d38');fill(x,y,2,16-y,'39724a');fill(x,y+1,2,16-y,6,rand(27)-18);
      for(let j=0;j<8;j++)px(x+rand(2),y+rand(16-y),['86c351','459654','a7d554','61ac47'][rand(4)]);
    }
  }
  if(k===7||k===22){
    if(side===0)for(let x=0;x<16;x+=2){
      let dy=rand(8);
      fill(x,dy,1,15-dy,k,-22);fill(x+1,14-dy,1,dy,k,20);
      fill(x+1,dy,1,4,k,28);
    } else for(let i=1;i<8;i+=3){
      fill(i,i,16-i*2,16-i*2,k,24);fill(i+1,i+1,14-i*2,14-i*2,k,-12);
    }
  }
  if(k===8){
    noise('1b645d');
    for(let j=0;j<40;j++){
     let x=rand(16),y=rand(16),c=['35997b','388e80','77c886','45b89c'][rand(4)];
     fill(x,y,3,2,c,-27);fill(x+1,y+1,2,2,c);
    }
  }
  if(ore||k===9){
    let c=PALETTE[k],high=['ffb445','626078','ffd08a','fffaf3','f3c4ff','e3fff3','fff693'][k-9];
    let clusters=[[2,10,3],[5,11,4],[11,12,3],[12,7,3],[4,5,3],[7,6,3],[10,2,3],[1,1,2]];
    for(let [x,y,w] of clusters){
     x+=rand(2)-1;y+=rand(2)-1;
     fill(x-1,y-1,w+2,w+1,'352943');
     fill(x,y-1,w,w,c,-50);fill(x,y,w,w,c,rand(16)-5);
     fill(x,y+w-1,w-1,1,high);px(x,y+w-2,high);
     if(k===13||k===14){px(x+w-1,y,c,-64);px(x+1,y+1,high,-8)}
    }
  }
  if([17,18,19,20,23,24,25,26].includes(k)){
    const rim=k===19||k===23?'654054':PALETTE[k];
    fill(0,0,16,1,rim,-46);fill(0,0,1,16,rim,-32);
    fill(1,15,15,1,k,26);fill(15,0,1,15,k,-22);
    for(let x of [2,12])for(let y of [2,12]){
      fill(x,y,2,2,rim,-39);px(x,y+1,rim,38);
    }
    if(k===17||k===20)for(let j of [5,10])fill(j,1,1,14,k,-19);
    if(k===24)for(let j=3;j<11;j++)px(j,j+1,k,58);
    if(k===19||k===23){fill(4,4,8,8,k,38);fill(6,6,4,4,'fffbe0')}
  }
  if(k===27||k===31)for(let j=0;j<17;j++)fill(rand(16),rand(16),3+rand(6),1,k,rand(49)-17);
 }
 return new Uint8Array(pixels.buffer);
}
function inventoryIcons(pixels){
 const icons=[];
 for(let id=0;id<=32;id++){
  const c=document.createElement('canvas');c.width=64;c.height=68;
  const dst=c.getContext('2d');dst.imageSmoothingEnabled=false;
  if(!id){
   dst.scale(4,4);
   const shape=['       ddd      ','     ddaaadd    ','   ddaaahhaad   ','   ddddddhaaad  ','       dbdhaad  ','      dbbd dhad ','     dbbd   dad ','    dbbd     dd ','   dbbd         ','  dbbd          ',' dbbd           ',' dbd            ','  d             '];
   shape.forEach((row,y)=>[...row].forEach((v,x)=>{if(v!==' '){dst.fillStyle=({d:'#261531',a:'#4ccbce',h:'#caffef',b:'#f6a353'})[v];dst.fillRect(x,2+y,1,1)}}));
  }else{
   const tile=document.createElement('canvas');tile.width=16;tile.height=16;
   const ctx=tile.getContext('2d');
   function paint(k,transform,dim){
     const o=(3*id+k)*1024;
     ctx.putImageData(new ImageData(new Uint8ClampedArray(pixels.slice(o,o+1024)),16),0,0);
     dst.setTransform(...transform);dst.drawImage(tile,0,0);
     if(dim){dst.fillStyle='rgba(24,8,39,'+dim+')';dst.fillRect(0,0,16,16)}
   }
   paint(1,[1.875,.94,1.875,-.94,2,17],0);
   paint(0,[1.875,.94,0,-2,2,49],.13);
   paint(0,[1.875,-.94,0,-2,32,64],.32);
  }
  icons.push(c.toDataURL());
 }
 return icons;
}
