// OpenGL ES 3.0. Static terrain is an index of exposed faces maintained by
// Odin. Animation uses one instanced draw per shape irrespective of growth.
const glHeader=`#version 300 es
precision highp float;
precision highp int;
uniform vec4 cam, fwd, side, up, weather;
const vec3 sun=vec3(-0.40,0.77,-0.52);
float hash(vec2 p){
  vec3 m=fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
  m+=dot(m,m.yzx+33.33);return fract((m.x+m.y)*m.z);
}
vec4 project(vec3 r){
  float depth=dot(r,fwd.xyz);
  return vec4(dot(r,side.xyz)/(side.w*cam.w),dot(r,up.xyz)/cam.w,depth*1.0004-.08,depth);
}
vec3 grad(float h){
  float sky=clamp(h+.14,0.,1.);
  vec3 low=vec3(.965,.571,.54);
  vec3 mid=vec3(.464,.32,.636);
  vec3 hi=vec3(.098,.082,.252);
  vec3 c=mix(low,mid,smoothstep(.0,.38,sky));
  c=mix(c,hi,smoothstep(.19,.84,sky));
  c=mix(c,vec3(.22,.15,.38),(1.-smoothstep(-.62,-.12,h)));
  if(up.w>.5){
    vec3 neb=.5+.5*cos(vec3(.6,1.7,2.9)+weather.x*1.31);
    c=vec3(.026,.031,.103)+(.07+neb*.11)*(1.-smoothstep(.0,.48,abs(h)));
  }
  return c;
}
`;
const skyV=glHeader+`
out vec2 screen;
void main(){
  screen=vec2(float((gl_VertexID<<1)&2),float(gl_VertexID&2))*2.-1.;
  gl_Position=vec4(screen,1.,1.);
}`;
const skyF=glHeader+`
in vec2 screen; out vec4 outCol;
void main(){
  vec3 d=normalize(fwd.xyz+cam.w*(up.xyz*screen.y+side.xyz*screen.x*side.w));
  vec3 c=grad(d.y);
  vec3 n=normalize(d+vec3(.0,.18,0.));
  float t=fwd.w;
  vec3 a=abs(d);
  vec2 s=d.xy*vec2(1.,sign(d.z))/a.z;
  if(a.x>max(a.y,a.z))s=d.zy*vec2(1.,-sign(d.x))/a.x;
  if(a.y>max(a.x,a.z))s=d.xz/a.y;
  float h=d.y;
  float curtain=sin(d.x*4.+d.z*3.6+h*3.8+.021*t);
  float y=h-.2+.155*curtain;
  if(up.w<.5){
    vec3 light=normalize(vec3(.21,.32,-1.));
    float disk=length(d-light);
    c+=vec3(1.,.69,.29)*exp(-disk*5.)*.63;
    c=mix(c,vec3(1.,.88,.635),1.-smoothstep(.094,.096,disk));
    c+=vec3(.39,.21,.46)*exp(-10.*y*y)*max(0.,curtain)*.32;
    // Stepped banks of clouds in three parallax layers.
    for(int i=0;i<3;i++){
      float layer=float(i);
      vec2 p=floor(vec2((d.x+d.z*.64)*116.+t*(.65+.24*layer),
              (h+.11+sin(d.x*4.+layer)*.05)*106.))/116.;
      float line=.08+.18*layer+.045*sin(8.*p.x+layer);
      float height=sin(p.x*17.+layer*2.)*.025+sin(p.x*51.)*.012+.021;
      float b=p.y-line;
      if(b>0. && b<height){
        vec3 tint=mix(vec3(.56,.36,.615),vec3(1.,.70,.642),step(b,.009));
        c=mix(c,tint,.48-.09*layer);
      }
    }
  }else{
    float band=exp(-14.*y*y);
    float ripple=.42+.16*sin(d.x*16.+d.z*22.+t*.02)+.13*sin(d.z*62.+d.x*38.);
    c+=vec3(.169,.061,.327)*band*ripple+vec3(.016,.137,.163)*exp(-7.*(y-.24)*(y-.24));
  }
  // Hashing in world direction keeps stars fixed to the sky.
  vec2 st=s*65.;
  float seed=hash(floor(st));
  vec2 r=abs(fract(st)-.5);
  float fade=up.w>.5?1.:smoothstep(-.07,.34,h);
  float star=step(.918,seed)*(1.-smoothstep(.024,.089,length(r)));
  if(seed>.997)star+=max(0.,1.-min(r.x,r.y)*25.)*max(0.,1.-length(r)*3.);
  c+=vec3(.86,.89,1.)*star*fade*(.72+.27*sin(seed*841.+t*2.));
  c*=1.-.13*dot(screen,screen);
  outCol=vec4(c,1.);
}`;
const varyingV=`
out vec3 normal, local, rel, color;
out vec2 uv;
out float occ;
flat out float mat;
flat out float face;
`;
const terrainV=glHeader+varyingV+`
layout(location=0) in vec2 data;
void main(){
  int code=int(data.x),key=int(data.y),axis=key/64%8;
  vec3 cell=vec3(code&255,(code>>8)&255,code>>16)-vec3(38.,35.5,36.);
  mat=float(key & 63);
  // Each outward-facing quad keeps its original UV and AO diagonal.
  uv=vec2(gl_VertexID%2,gl_VertexID/2);
  if(axis==0||axis==2||axis==5)uv=uv.yx;
  int k=int(uv.x+2.*uv.y);
  occ=float((key>>(9+2*k))&3);
  float sg=(axis%2==0)?1.:-1.;
  vec2 pos=uv-.5;
  if(axis<2){normal=vec3(sg,0,0);local=vec3(.5*sg,pos.y,pos.x);}
  else if(axis<4){normal=vec3(0,sg,0);local=vec3(pos.x,.5*sg,pos.y);}
  else {normal=vec3(0,0,sg);local=vec3(pos,.5*sg);}
  face=axis==2?1.:(axis==3?2.:0.);
  rel=cell.xyz+local-cam.xyz;color=vec3(1.);
  gl_Position=project(rel);
}`;
const modelV=glHeader+varyingV+`
layout(location=0) in vec3 vert;
layout(location=1) in vec3 norm;
layout(location=2) in vec2 tex;
layout(location=3) in vec4 center;
layout(location=4) in vec4 i;
layout(location=5) in vec4 j;
layout(location=6) in vec4 k;
void main(){
  local=vert;uv=tex;occ=0.;
  normal=normalize(i.xyz*norm.x/max(dot(i.xyz,i.xyz),1e-10)+j.xyz*norm.y/max(dot(j.xyz,j.xyz),1e-10)+k.xyz*norm.z/max(dot(k.xyz,k.xyz),1e-10));
  rel=center.xyz-cam.xyz+i.xyz*vert.x+j.xyz*vert.y+k.xyz*vert.z;
  color=vec3(i.w,j.w,k.w);mat=center.w;face=norm.y>.95?1.:(norm.y<-.95?2.:0.);
  gl_Position=project(rel);
}`;
const materialF=glHeader+`
uniform highp sampler2DArray atlas;
in vec3 normal,local,rel,color;
in vec2 uv;
in float occ;
flat in float mat;
flat in float face;
out vec4 outCol;
float oval(vec2 p,vec2 r){return 1.-smoothstep(.94,1.05,length(p/r));}
vec3 mask(vec2 q,vec3 n){
  vec3 ink=vec3(.084,.039,.128);
  vec3 c=mix(vec3(.995,.573,.07),vec3(1.,.891,.257),clamp(q.y*.52+.57,0.,1.));
  c+=vec3(.12,.125,.069)*max(0.,1.-dot(q,q));
  float rad=length(q);
  c=mix(vec3(.76,.345,.096),c,1.-smoothstep(.928,.987,rad));
  c+=vec3(.117,.106,.137)*smoothstep(.77,.9,rad)*clamp(.57+q.y,0.,1.);
  vec2 p=vec2(abs(q.x),q.y);
  vec2 b=p-vec2(.343,.137);
  float wink=1.-.944*smoothstep(.983,.999,sin(fwd.w*1.25-1.26));
  c=mix(c,vec3(1.,.29,.20),.68*oval(p-vec2(.567,-.088),vec2(.136,.078)));
  float eye=oval(b,vec2(.087,.164*wink));
  c=mix(c,ink,eye);
  c=mix(c,vec3(1.,.945,.78),oval(b-vec2(-.018,.065),vec2(.031,.044))*eye);
  float mouthDistance=abs(length(q-vec2(0,.115))-.605);
  float smile=(1.-smoothstep(.037,.052,mouthDistance))*(1.-smoothstep(-.218,-.204,q.y));
  smile=max(smile,oval(p-vec2(.504,-.212),vec2(.052)));
  c=mix(c,ink,smile);
  c+=vec3(.17,.18,.15)*oval(q-vec2(-.297,.661),vec2(.155,.061));
  if(weather.w>7.){
    float crack=abs(p.x-.576-.056*sin(floor((q.y+1.)*14.)));
    c*=1.-.43*(1.-smoothstep(.005,.011,crack))*smoothstep(.51,.59,abs(q.y));
  }
  return c;
}
void main(){
  vec3 n=normalize(normal);
  vec3 v=normalize(-rel);
  if(dot(n,v)<0.)n=-n;
  float fres=pow(max(0.,1.-max(0.,dot(n,v))),3.);
  vec3 c=color;
  float light=.62+.28*n.y+.16*n.x+.21*n.z;
  vec3 lighting=vec3(.66,.63,.8)+vec3(.41,.4,.32)*clamp(.5+.5*n.y,0.,1.)+vec3(.23,.14,.034)*max(dot(n,sun),0.);
  if(mat>.5){
    vec2 u=clamp(uv,vec2(.001),vec2(.999));
    c=texture(atlas,vec3(u,mat*3.+face)).rgb;
    vec2 edge=abs(u-.5);
    float bevel=smoothstep(.466,.496,max(edge.x,edge.y));
    c*=1.-.108*bevel;
    c+=.064*bevel*max(0.,u.y-u.x);
    c*=lighting*(1.-.126*occ);
    // Reflected light gives a held voxel a readable rim in dark seams.
    if(color.r<.96)c=c*1.21+vec3(.074,.05,.083)+vec3(.18,.21,.27)*bevel;
    if(mat==9.||mat==19.||mat==23.||mat==14.) c+=c*.22;
    if(mat==24.) c+=vec3(.07,.18,.28)*fres;
  }else if(mat== -3.){
    c=mask(local.xy,n);
  }else if(mat== -4.){
    vec2 z=local.xy;
    float q=length(z);
    c=mix(vec3(1.,.9,.72),color,1.-smoothstep(.57,.62,q));
    c=mix(c,vec3(.073,.019,.117),max(oval(z,vec2(.246,.56)),smoothstep(.85,1.,q)));
    c=mix(c,vec3(1.),oval(z-vec2(-.18,.27),vec2(.091)));
  }else if(mat== -2.){
    float spec=pow(max(0.,dot(normalize(sun+v),n)),16.);
    c=c*clamp(light,.4,1.35)+vec3(.321,.149,.43)*fres+vec3(.44,.18,.35)*spec;
    c+=.13*max(0.,n.y)*vec3(.4,.28,.74);
  }else if(mat!= -1.){
    c=color*lighting*.96;
  }
  float dist=length(rel);
  float fog=up.w>.5?smoothstep(54.,121.,dist)*.19:smoothstep(7.,76.,dist)*.85;
  c=mix(c,grad(rel.y/dist),fog);
  outCol=vec4(c,1.);
}`;
// A transported pair of rings per bone. The width, bending plane and
// material travel together as one 3D surface, including the small claws.
const skinV=glHeader+`
layout(location=0) in vec4 fromRing;
layout(location=1) in vec4 toRing;
layout(location=2) in vec4 fromU;
layout(location=3) in vec4 fromV;
layout(location=4) in vec4 toU;
layout(location=5) in vec4 toV;
out vec3 normal,rel;
out vec2 st;
flat out float dye;
const float cs[9]=float[9](1.,.707107,0.,-.707107,-1.,-.707107,0.,.707107,1.);
void main(){
  int i=gl_VertexID>>1;
  bool dest=(gl_VertexID&1)!=0;
  vec4 a=dest?toU:fromU,b=dest?toV:fromV,c=dest?toRing:fromRing;
  float x=cs[i],y=cs[(i+6)%8];
  vec3 d=a.xyz*x+b.xyz*y;
  vec3 slope=toRing.xyz-fromRing.xyz;
  normal=d+slope*(fromRing.w-toRing.w)/max(.00001,dot(slope,slope));
  rel=c.xyz+d*c.w-cam.xyz;
  dye=a.w;st=vec2(b.w,y);
  gl_Position=project(rel);
}`;
const skinF=glHeader+`
in vec3 normal,rel;in vec2 st;
flat in float dye;
out vec4 outCol;
void main(){
  vec3 v=normalize(-rel),n=normalize(normal);
  if(dot(n,v)<0.)n=-n;
  float s=fract(dye);
  vec3 albedo=mix(vec3(.157,.073,.272),vec3(.483,.216,.552),s);
  float rim=1.-max(0.,dot(n,v));
  float spec=max(0.,dot(n,normalize(v+sun)));
  spec*=spec;spec*=spec;spec*=spec;spec*=spec;
  float edge=smoothstep(.54,.99,st.y);
  if(dye<1. || dye>=4.){
    albedo+=vec3(.157,.038,.076)*edge;
    float wave=sin(st.x*26.+3.7*fwd.w+s*12.);
    albedo+=vec3(.037,.015,.022)*wave;
    if(dye>=4.){
      float pulse=smoothstep(.35,.98,wave)*(.27+.72*edge);
      albedo+=vec3(.26,.038,.13)*pulse;
    }
  }else if(dye<2.){
    albedo=mix(vec3(.424,.047,.235),vec3(.92,.245,.395),.27+.6*edge);
  }else if(dye<3.){
    albedo=mix(vec3(.508,.138,.394),vec3(1.,.56,.61),st.x);
  }else{
    albedo=mix(vec3(1.,.682,.509),vec3(1.,.953,.815),.28+.84*st.x);
  }
  vec3 c=albedo*clamp(.73+.24*n.y+.14*n.x+.14*n.z,.49,1.26);
  c+=vec3(.376,.15,.443)*(rim*rim)+vec3(.49,.293,.371)*spec;
  float dist=length(rel);
  float fog=up.w>.5?smoothstep(54.,121.,dist)*.16:smoothstep(7.,76.,dist)*.71;
  outCol=vec4(mix(c,grad(rel.y/dist),fog),1.);
}`;
const sparkV=glHeader+`
layout(location=0) in vec4 pos;
layout(location=1) in vec4 tint;
out vec2 coord;out vec4 col;
void main(){
  coord=vec2(gl_VertexID%2,gl_VertexID/2)*2.-1.;col=tint;
  gl_Position=project(pos.xyz-cam.xyz+(side.xyz*coord.x+up.xyz*coord.y-fwd.xyz*.34)*pos.w);
}`;
const sparkF=glHeader+`
in vec2 coord;in vec4 col;out vec4 outCol;
void main(){float x=max(0.,1.-length(coord));outCol=vec4(col.rgb*(x*x*x*col.a),1.);}
`;
function mesh(kind){
 const pts=[],indices=[];
 const vertex=(x,y,z,nx,ny,nz,u=0,v=0)=>pts.push(x,y,z,nx,ny,nz,u,v);
 function cell(a,b,c,d,flip=true){
  if(flip)indices.push(a,c,b,b,c,d);else indices.push(a,b,c,b,d,c)
 }
 if(kind===0){
  for(let f=0;f<6;f++){
   const axis=f>>1, normal=[0,0,0],s=f%2?-1:1;normal[axis]=s;
   const a=pts.length/8;
   for(let k=0;k<4;k++){
    const u=k%2,v=k>>1,x=u*2-1,y=v*2-1;
    const p=axis===0?[s,y,x]:axis===1?[x,s,y]:[x,y,s];
    vertex(...p,...normal,u,v);
   }
   cell(a,a+1,a+2,a+3,f===0||f===2||f===5);
  }
 }else{
  const sphere=kind!==2;
  const lon=kind===1?20:sphere?9:7,lat=kind===1?12:sphere?6:1;
  for(let j=0;j<=lat;j++){
   const p=(j/lat-.5)*Math.PI, r=sphere?Math.cos(p):1,y=sphere?Math.sin(p):2*j-1;
   for(let i=0;i<=lon;i++){
    const a=i/lon*Math.PI*2,x=Math.cos(a)*r,z=Math.sin(a)*r;
    if(i&&j){let ix=j*(lon+1)+i;cell(ix-lon-2,ix-lon-1,ix-1,ix)}
    vertex(x,y,z,x,sphere?y:0,z);
   }
  }
 }
 return [new Float32Array(pts),new Uint16Array(indices)];
}
function graphics(canvas,e,tiles){
 const gl=canvas.getContext('webgl2',{alpha:false,antialias:false,depth:true,desynchronized:false,powerPreference:'high-performance'});
 if(!gl)throw Error('WebGL 2 is disabled. Enable hardware acceleration and reload.');
 const counts=new Int32Array(e.memory.buffer,e.inst(4),6);
 const cam=new Float32Array(e.memory.buffer,e.camera_ptr(),24);
 const program=(v,f)=>{
   const p=gl.createProgram();
   for(const [src,type] of [[v,gl.VERTEX_SHADER],[f,gl.FRAGMENT_SHADER]]){
    const sh=gl.createShader(type);gl.shaderSource(sh,src);gl.compileShader(sh);
    if(!gl.getShaderParameter(sh,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(sh));gl.attachShader(p,sh);
   }
   gl.linkProgram(p);if(!gl.getProgramParameter(p,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(p));
   const locs=['cam','fwd','side','up','weather'].map(n=>gl.getUniformLocation(p,n));
   return ()=>{gl.useProgram(p);locs.forEach((loc,i)=>gl.uniform4fv(loc,cam,4*i,4))};
 };
 const sky=program(skyV,skyF),terrain=program(terrainV,materialF),models=program(modelV,materialF),glow=program(sparkV,sparkF),skin=program(skinV,skinF);
 const tex=gl.createTexture();gl.bindTexture(gl.TEXTURE_2D_ARRAY,tex);
 gl.texImage3D(gl.TEXTURE_2D_ARRAY,0,gl.RGBA8,16,16,99,0,gl.RGBA,gl.UNSIGNED_BYTE,tiles);
 gl.texParameteri(gl.TEXTURE_2D_ARRAY,gl.TEXTURE_MAG_FILTER,gl.NEAREST);
 gl.texParameteri(gl.TEXTURE_2D_ARRAY,gl.TEXTURE_MIN_FILTER,gl.NEAREST_MIPMAP_LINEAR);
 gl.generateMipmap(gl.TEXTURE_2D_ARRAY);
 function batch(shape,width,offset,vertices=4){
   const vao=gl.createVertexArray();gl.bindVertexArray(vao);
   function attrib(i,n,stride,o,div=0){
    gl.enableVertexAttribArray(i);gl.vertexAttribPointer(i,n,gl.FLOAT,false,stride*4,o*4);gl.vertexAttribDivisor(i,div);
   }
   let size=0;
   if(shape){
    gl.bindBuffer(gl.ARRAY_BUFFER,gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER,shape[0],gl.STATIC_DRAW);
    attrib(0,3,8,0);attrib(1,3,8,3);attrib(2,2,8,6);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,gl.createBuffer());gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,shape[1],gl.STATIC_DRAW);size=shape[1].length;
   }
   const buf=gl.createBuffer();
   gl.bindBuffer(gl.ARRAY_BUFFER,buf);
   for(let i=0;i<width;i+=4)attrib((shape?3:0)+i/4,Math.min(width-i,4),width,i,1);
   gl.bindVertexArray(null);
   return (n,reload=true)=>{
    if(!n)return;
    gl.bindVertexArray(vao);
    if(reload){
     gl.bindBuffer(gl.ARRAY_BUFFER,buf);
     gl.bufferData(gl.ARRAY_BUFFER,new Float32Array(e.memory.buffer,offset,n*width),gl.DYNAMIC_DRAW);
    }
    if(shape)gl.drawElementsInstanced(gl.TRIANGLES,size,gl.UNSIGNED_SHORT,0,n);
    else gl.drawArraysInstanced(gl.TRIANGLE_STRIP,0,vertices,n);
   }
 }
 const ground=batch(null,2,e.terrain());
 const set=[0,1,2].map(k=>batch(mesh(k),16,e.inst(k)));
 const arms=batch(null,24,e.inst(6),18);
 const stars=batch(null,8,e.inst(3));
 const distant=batch(mesh(5),16,e.inst(5));
 let ver=-1;
 return ()=>{
  gl.viewport(0,0,canvas.width,canvas.height);
  gl.depthMask(true);gl.disable(gl.BLEND);gl.clear(gl.DEPTH_BUFFER_BIT);
  gl.enable(gl.DEPTH_TEST);gl.depthFunc(gl.LESS);gl.enable(gl.CULL_FACE);
  const tick=e.surface_version();
  terrain();ground(e.face_count(),tick!==ver);ver=tick;
  models();set[0](counts[0]);set[1](counts[1]);distant(counts[4]);
  gl.disable(gl.CULL_FACE);set[2](counts[2]);
  skin();arms(counts[5]);
  // Shade the sky only on pixels still uncovered by the solid world.
  gl.depthFunc(gl.LEQUAL);gl.bindVertexArray(null);
  sky();gl.drawArrays(gl.TRIANGLES,0,3);gl.depthFunc(gl.LESS);
  gl.enable(gl.BLEND);gl.blendFunc(gl.ONE,gl.ONE);gl.depthMask(false);
  glow();stars(counts[3]);
 };
}
