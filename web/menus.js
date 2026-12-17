const $=id=>document.getElementById(id);
const paths={
 alien:'M2 1h2v2h2v2h4V3h2V1h2v2h-2v2h2v2h2v6h-2v-3h-1v3H3v-3H2v3H0V7h2V5h2V3H2zM4 7v2h2V7zm6 0v2h2V7zM3 13v2H1v-2zm10 0h2v2h-2z',
 pad:'M3 3h10v2h2v3h1v6h-3v-1h-1v-2H4v2H3v1H0V8h1V5h2zM4 5v2H2v1h2v2h1V8h2V7H5V5zm6 2v2h2V7zm2-2v2h2V5z',
 play:'M3 1h2v1h2v2h3v2h3v1h2v2h-2v1h-3v2H7v2H5v1H3z',
 sound:'M1 5h3V4h2V2h2v12H6v-2H4v-1H1zM10 5h2v6h-2zM12 2h2v2h-2zm2 2h2v8h-2zm-2 8h2v2h-2z',
 mute:'M1 5h3V4h2V2h2v12H6v-2H4v-1H1zM10 5h2v2h-2zm4 0h2v2h-2zm-2 2h2v2h-2zm-2 2h2v2h-2zm4 0h2v2h-2z',
 full:'M1 1h6v2H3v4H1zm8 0h6v6h-2V3H9zM1 9h2v4h4v2H1zm12 0h2v6H9v-2h4z',
 gear:'M6 0h4v2h2V1h2v3h-1v2h3v4h-3v2h1v3h-2v-1h-2v2H6v-2H4v1H2v-3h1v-2H0V6h3V4H2V1h2v1h2zM6 5v1H5v4h1v1h4v-1h1V6h-1V5z',
 book:'M0 2h6v1h4V2h6v12h-6v1H6v-1H0zM2 4v8h4v1h1V5H6V4zm12 0h-4v1H9v8h1v-1h4z',
 close:'M2 2h3v2h2v2h2V4h2V2h3v3h-2v2h-2v2h2v2h2v3h-3v-2H9v-2H7v2H5v2H2v-3h2V9h2V7H4V5H2z',
 pause:'M3 2h4v12H3zm6 0h4v12H9z',
 jump:'M7 2h2v2h2v2h2v2h2v2h-4V8H9v6H7V8H5v2H1V8h2V6h2V4h2z',
 bag:'M5 1h6v2h2v2h2v10H1V5h2V3h2zM7 2v2h2V2zm-3 6v2h8V8z'
};
function icon(id){return '<svg viewBox="0 0 16 16" aria-hidden="true"><path fill-rule="evenodd" d="'+paths[id]+'"/></svg>'}
for(const el of document.querySelectorAll('[data-icon]'))el.innerHTML=icon(el.dataset.icon);
// The title is drawn as two strata. Each outline is a union of pixel runs.
const glyph={
 S:['0111111','1111111','1100000','1111110','0111111','0000011','0000011','1111111','1111110'],
 H:['1100011','1100011','1100011','1111111','1111111','1100011','1100011','1100011','1100011'],
 O:['0111110','1111111','1100011','1100011','1100011','1100011','1100011','1111111','0111110'],
 G:['0111111','1111111','1100000','1100000','1101111','1100111','1100011','1111111','0111110'],
 T:['1111111','1111111','0011100','0011100','0011100','0011100','0011100','0011100','0011100'],
 C:['0111111','1111111','1100000','1100000','1100000','1100000','1100000','1111111','0111111'],
 R:['1111110','1111111','1100011','1100011','1111110','1111100','1101110','1100111','1100011'],
 A:['0011100','0111110','1110111','1100011','1100011','1111111','1111111','1100011','1100011'],
 F:['1111111','1111111','1100000','1100000','1111110','1111110','1100000','1100000','1100000']
};
function letters(word,x,y,scale,gold){
 let path='',shine='',shade='';
 [...word].forEach((letter,k)=>{
  const rows=glyph[letter];
  rows.forEach((row,j)=>{
   for(const m of row.matchAll(/1+/g)){
    const i=m.index,w=m[0].length;
    path+='M'+(i+k*8)+' '+j+'h'+w+'v1h-'+w+'z';
   }
   for(let i=0;i<7;i++)if(row[i]==='1'){
     if(rows[j-1]?.[i]!=='1')shine+='M'+(i+k*8)+' '+j+'h1v.28h-1z';
     if(rows[j+1]?.[i]!=='1')shade+='M'+(i+k*8)+' '+(j+.69)+'h1v.31h-1z';
   }
  });
 });
 const draw=(off,fill,stroke,w)=>'<path d="'+path+'" transform="translate(0 '+off+')" fill="'+fill+'" stroke="'+stroke+'" stroke-width="'+w+'"/>';
 return '<g transform="translate('+x+' '+y+') scale('+scale+')">'+
  draw(1.28,'#170e27','#170e27',1.62)+draw(0,'#1e112e','#1e112e',1.62)+
  draw(1.13,gold?'#ae5029':'#8a637a','#1d122b',.45)+draw(.58,gold?'#cd6229':'#ba98a5','#24132e',.44)+
  draw(0,gold?'url(#y)':'url(#w)',gold?'url(#y)':'url(#w)',.08)+
  '<path fill="'+(gold?'#fff19a':'#ffffff')+'" d="'+shine+'"/><path fill="'+(gold?'#f09324':'#d3aeb0')+'" d="'+shade+'"/></g>';
}
$('title').innerHTML=`<svg viewBox="-2 -2 67 27.7" role="img" aria-hidden="true"><defs>
<linearGradient id="w" x2="0" y2="1"><stop stop-color="#fffde6"/><stop offset=".52" stop-color="#ffefcb"/><stop offset=".53" stop-color="#ffe4ae"/><stop offset="1" stop-color="#efc6a0"/></linearGradient>
<linearGradient id="y" x2="0" y2="1"><stop stop-color="#fff278"/><stop offset=".54" stop-color="#ffcf48"/><stop offset=".55" stop-color="#ffbb2c"/><stop offset="1" stop-color="#ff9c2a"/></linearGradient>
</defs>${letters('SHOGGOTH',0,0,1,false)}${letters('CRAFT',7.125,10.74,1.25,true)}
<path fill="#ffe174" d="M2 14h1v1h1v1H3v1H2v-1H1v-1h1zm57 3h1v1h1v1h-1v1h-1v-1h-1v-1h1zM5 20h1v1H5zM61 13h1v1h-1z"/></svg>`;
