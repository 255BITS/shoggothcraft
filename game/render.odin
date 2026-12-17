package shoggothcraft

// Instanced shapes. A 3×4 basis places each cube, round joint or tube.
// Shader material IDs below zero are Pip's skin, pupils, mask and light.
Model :: [16]f32
boxes: [12288]Model
rounds: [4900]Model
small_rounds: [4900]Model
tubes: [10000]Model
flares: [3072][8]f32
nb,nr,nt,nf,ns:int
view,front,rightward,upward: V
time,partial,ratio,lens,motion: f32
poster:bool
body:V
size,joy,anger:f32
growth:int
tip_pos:[1024]V
art_count:[5]i32

@(export)
inst :: proc "c" (which:i32)->rawptr{
    switch which{
    case 0:return &boxes
    case 1:return &rounds
    case 2:return &tubes
    case 3:return &flares
    case 5:return &small_rounds
    }
    return &art_count
}
rgb :: proc(color:u32)->V{
    return V{f32(color>>16),f32((color>>8)&255),f32(color&255)}/255
}
shape :: proc(pos,u,v,w:V,c:u32,m:f32)->Model {
    a:=rgb(c)
    return {pos.x,pos.y,pos.z,m,u.x,u.y,u.z,a.x,v.x,v.y,v.z,a.y,w.x,w.y,w.z,a.z}
}
box :: proc(pos,u,v,w:V,c:u32,m:f32=0) {
    if nb>=len(boxes) {return}
    boxes[nb]=shape(pos,u,v,w,c,m)
    nb+=1
}
cube :: proc(pos:V,r:f32,tile:int,spin:f32=0) {
    cs:=cos(spin);sn:=sin(spin)
    u:=V{cs,0,sn}*r;w:=V{-sn,0,cs}*r
    b:=sin(spin*0.7);a:=cos(spin*0.7)
    box(pos,u,Y*(r*a)+w*b,w*a-Y*(r*b),0xffffff,f32(tile))
}
round :: proc(pos,u,v,w:V,c:u32,m:f32=0) {
    // Spend triangles on the mask and nearer eyes. Small distant buds
    // share a lighter sphere mesh, with the same pupil shader and pose.
    extent:=max(len2(u),len2(v),len2(w))
    depth:=dot(front,pos-view)
    if depth<0 && depth*depth>extent {return}
    if extent<0.00030*depth*depth && ns<len(small_rounds) {
        small_rounds[ns]=shape(pos,u,v,w,c,m)
        ns+=1
        return
    }
    if nr>=len(rounds) {return}
    rounds[nr]=shape(pos,u,v,w,c,m)
    nr+=1
}
ball :: proc(pos:V,r:f32,c:u32,m:f32=0){
    round(pos,X*r,Y*r,Z*r,c,m)
}
glow :: proc(pos:V,r:f32,c:u32,a:f32){
    if nf>=len(flares) || dot(pos-view,front)<0.16{return}
    col:=rgb(c)
    flares[nf]={pos.x,pos.y,pos.z,r,col.x,col.y,col.z,a}
    nf+=1
}
tube :: proc(a,b:V,r:f32,c:u32,m:f32=0){
    if nt>=len(tubes) || r<=0.0004{return}
    d:=(b-a)*0.5
    if len2(d)<0.000000001{return}
    v:=unit(d)
    u:=unit(cross(v,Y if abs(v.y)<0.95 else X))*r
    w:=cross(u,v)
    tubes[nt]=shape((a+b)*0.5,u,d+v*r*0.21,w,c,m)
    nt+=1
}
ring :: proc(pos,u,v:V,r:f32,c:u32,m:f32=-1,n:=22){
    last:=pos+u
    for j in 1..=n{
        f:=f32(j)/f32(n)*TAU
        at:=pos+u*cos(f)+v*sin(f)
        tube(last,at,r,c,m);last=at
    }
}
flare_cloud :: proc(){
    n:=135 if island() else 240
    for i in 0..<n{
        a:=gan(.Aurora,151,i)
        b:=gan(.Bloom,411,i)
        t:=time*(0.34+0.14*b.y)+f32(i)
        pos:=V{a.x*13+sin(t),a.y*7+2+0.63*cos(t),b.x*16+sin(0.7*t)}
        if !island(){pos=V{pos.x*3,pos.y*3,pos.z*2}+view*0.62}
        if dot(pos-view,front)<1{continue}
        light:u32=0xffcb63 if i%3==0 else (0x67ffd5 if i%3==1 else 0xd1b8ff)
        r:=(0.019+0.015*cos(t*2.4))*(1 if island() else 1.95)
        box(pos,X*r,Y*r,Z*r,light,-1)
        glow(pos,r*10,light,0.24)
    }
}
flying :: proc(){
    if island() {
        for i in 0..<s.loose{
            b:=&s.drops[i]
            at:=b.pos+Y*(0.09+0.05*sin(time*3+f32(i)))
            cube(at,0.185,int(b.tile),time*1.64+f32(i))
            glow(at,0.61,0x82ffdb,0.27)
        }
    }
    a:=idx()
    for i in 0..<s.charges[a] {
        b:=&s.inputs[a][i]
        q:=sat((f32(b.age)+partial)/f32(b.life))
        bend:=gan(.Vortex,b.key)
        suction:=gan(.Pull,b.key)
        travel:=ease(q)*(1-0.14*q)+0.14*q*q
        start:=b.origin
        dest:=body+(unit(view-body)*0.7-Y*0.22)*size
        r:=min(8,length(start-dest)*0.32)
        elbow:=V{bend.x*0.95,0.69+suction.y*0.41,bend.y}*r
        if b.kind==.Gift || b.kind==.Pack{
            elbow=rightward*(0.45*bend.x)+Y*(0.42+0.35*suction.y)
        }
        loc:=lerp(start,dest,travel)+elbow*sin(PI*q)
        radius:=0.48*(1-ease((q-0.72)/0.28)*0.93)
        if b.kind==.Gift || b.kind==.Pack {
            radius*=0.57
            // Two fingers reach before the block moves. Track the actual
            // carried cube with the same release phase as the mouth.
            if i<3{
                for j in 0..<2{
                    side:=rightward*(1 if j==0 else -1)
                    root:=dest+side*size*0.52
                    joint:=lerp(root,loc,0.57)+side*(0.39+0.1*bend.x)-Y*0.36
                    grip:=lerp(root,loc+side*(radius+0.035),ease(q*6))
                    tube(root,joint,0.083*size,0x553667,-2)
                    tube(joint,grip,0.061,0xc05787,-2)
                    ball(grip,0.068,0xffac88)
                }
            }
        }else{
            radius*=1-0.29*ease(q*5)
            radius=min(radius,length(loc-view)*0.076)
        }
        cube(loc,max(0.005,radius),int(b.tile),q*(3.4+2*bend.x))
        if i%8==0 || i<8 {glow(loc,1.7*radius,0xffb24a,0.28)}
        // A halo of resonant fragments follows each of the first gifts.
        if b.kind==.Gift || (b.kind==.Pack && i<4) {
            for j in 0..<26 {
                note_point:=gan(.Resonance,b.key,j)
                halo:=(rightward*note_point.x+upward*note_point.y)*(radius*(1.38+1.4*sin(q*PI)))
                mote:=loc+halo+front*(0.16*sin(q*6+f32(j)))
                light:u32=0xffd25a if j%3==0 else 0x72ffdc
                dot_size:=radius*0.072
                box(mote,X*dot_size,Y*dot_size,Z*dot_size,light,-1)
                glow(mote,dot_size*8,light,0.66)
            }
        }
    }
    for c in chips{
        if c.life==0{continue}
        q:=sat((f32(c.life)-partial)/7)
        at:=c.pos+c.vel*partial
        cube(at,c.scale*q*0.5,c.kind,f32(c.life)*0.4+partial)
    }
}
backdrop :: proc(){
    // Unreachable mineral islands beyond the level. Their silhouettes
    // supply a horizon at the rim without changing any cell or target.
    for i in 0..<18 {
        g:=gan(.Lattice,900,i)
        a:=f32(i)*2.39996+g.x*0.15
        mid:=V{sin(a)*(56+g.y*9),-7+g.x*16+sin(time*0.12+f32(i)),cos(a)*(58+g.x*8)}
        if dot(mid-view,front)<0 {continue}
        d:=1.6+0.58*g.y
        for x in -2..=2{
            for z in -1..=1 {
                at:=mid+V{f32(x)*d,0,f32(z)*d}
                h:=1.4+rand(i*157+31*x+z)*1.09-0.35*f32(abs(x)+abs(z))
                box(at-Y*d*h,X*d*0.501,Y*d*h,Z*d*0.501,0xffffff,2)
                cube(at+Y*(0.48*d),d*0.504,6)
            }
        }
        trunk:=mid+Y*d
        box(trunk+Y*d,X*0.24*d,Y*d,Z*0.24*d,0xffffff,7)
        cube(trunk+Y*2.34*d,d,8)
        cube(trunk+Y*3.3*d+X*0.4*d,d*0.73,8)
        glow(trunk+X*d*1.2+Y*2.1*d,1.5,0x42ffe0,0.33)
    }
}
draw_scene :: proc(){
    if island(){backdrop()}
    flare_cloud()
    pip()
    if !poster{
        cutters()
        flying()
        tool()
    }else{
        for i in 0..<10 {
            a:=f32(i)*2.39996+time*0.13
            loc:=body+V{cos(a)*(2.4+0.7*rand(i)),sin(a)*(1.8+rand(i)),rand(i*18)-0.38}
            if loc.y>0.3{
                cube(loc,0.115+0.17*rand(i+113),11+i%5,0.49*time+f32(i))
                glow(loc,0.85,0xffdb78,0.16)
            }
        }
    }
}
@(export)
draw :: proc "c" (dt,aspect,fov,alpha,ui_time,strength:f32,title:i32) {
    context={}
    nb=0;nr=0;nt=0;nf=0;ns=0
    poster=title!=0;motion=strength
    ratio=aspect;partial=(f32(s.frame%3)+alpha)/3
    time=(f32(s.clock)+partial)/20
    view=lerp(old_pos,p.pos,alpha)+Y*1.59
    front=look();lens=fov
    if sky() && s.sky.layer==8 && s.sky.round==10 && s.sky.outcome!=0 {
        // The last choice is a short vignette, centred from the deck.
        // Blend out of the player's view without moving their character.
        seed:=V{8,0.5,5}
        t:=ease(f32(s.sky.timer)/38)
        target0:=seed+Y*(3.05 if s.sky.outcome==1 else 1.21)
        deck_cam:=BRIDGE+Y*1.59+V{-0.87,0.58,-2.45}*motion
        view=lerp(view,deck_cam,t)
        front=unit(lerp(front,unit(target0-view),t))
        lens+=(0.53*max(1,0.84/ratio)-lens)*t
    }
    if poster {
        time=ui_time
        view=V{3.28,2.12,1.69}+V{0.21*cos(time*0.19),0.11*sin(time*0.23),0}*motion
        lens=0.50
        if ratio<1.06 {
            lens=0.77
            view=V{3.76,1.77,1.1}
            front=direction(0,0.155)
        }else{
            front=direction(-0.176*min(2.05,ratio)+0.016*sin(time*0.19)*motion,0.035)
        }
    }
    rightward=unit(cross(front,Y));upward=cross(rightward,front)
    draw_scene()
    camera={view.x,view.y,view.z,lens,front.x,front.y,front.z,time,
            rightward.x,rightward.y,rightward.z,ratio,upward.x,upward.y,upward.z,f32(idx()),
            f32(s.sky.layer),f32(s.season)/110,f32(s.weather),f32(growth),0,0,0,0}
    art_count={i32(nb),i32(nr),i32(nt),i32(nf),i32(ns)}
}
