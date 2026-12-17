package shoggothcraft

// Soft-body rig. Twenty fixed steps per second with interpolated drawing.
// The moving jaw is also the termination constraint for every carried block.
// Nothing in this solver reads the render clock, frame rate or field of view.
SPINE :: 16
CROWN :: 28
ARMS :: 12
Pose :: struct {
    center, right, up, forward, mouth: V,
    scale, joy, open, twist, appetite: f32,
}
Chain :: struct {
    x, last: [SPINE+1]V,
    width: [SPINE+1]f32,
    force: [SPINE+1]V,
    born: int,
}
Rig :: struct {
    ready, reconcile: bool,
    face, old: Pose,
    mantle: [CROWN]Chain,
    trunk: [ARMS]Chain,
    roots, trunks: int,
    bounce, speed, squeeze, pressure: f32,
    jerk, impulse: V,
    approaches, contacts, arrivals, bends, misses: int,
    worst_contact, worst_arrival: f32,
}
rig: Rig

// The asymmetry of the smile, teeth, crown and arm sockets belongs to Pip.
// A different meal can stretch them, but never randomises their placement.
growth_level :: proc()->int {
    if island() {return level(s.mass)}
    return 14+s.rank+(s.sky.layer/2 if sky() else 0)
}
crown_count :: proc()->int {return min(CROWN,6+growth_level()+s.tech/3)}
arm_count :: proc()->int {
    if garden(){return 6+2*s.rank}
    if sky(){return 4+s.sky.layer}
    return clamp(s.tech-2,1,8)
}
pose :: proc(cam:V,t:f32,title,snap:bool)->Pose{
    prior:=rig.face
    g:=growth_level()
    body0:=source_body()
    scale:=0.87+f32(g)*0.109
    if island(){
        body0.y+=(scale-0.87)*0.16
        body0.z-=(scale-0.87)*3.81
    }
    if garden(){scale=8.56+3.74*f32(s.planet_eaten)/65536}
    if sky(){scale=4.28+f32(s.sky.layer)*0.216}
    want:=ease(f32(s.rapture)/17)
    gape:=max(0.8*want,rig.pressure)
    if !island() || g>=7 {gape=max(gape,0.32+0.058*sin(t*1.65))}
    if garden() && s.ending>=58 {gape=0}
    if sky() && s.sky.outcome==1 {scale*=1-0.87*ease(f32(s.sky.timer)/96);gape=0}
    if sky() && s.sky.outcome==2 {
        arrive:=ease(f32(s.sky.timer)/81)
        body0=lerp(body0,V{8,0.27,4.8},arrive)
        scale+=(5.93-scale)*arrive
        want=max(want,0.58*arrive)
        gape=1-ease((f32(s.sky.timer)-62)/40)
    }
    if title {
        body0=MOUTH+Y*0.82;scale=1.66;want=0.12;gape=0.27+0.075*sin(t*1.47)
    }
    pulse:=gan(.Pulse,47,18)
    reflex:=gan(.Reflex,s.meal)
    appetite:=gan(.Gullet,s.meal)
    turn:=reflex.x*0.079
    throat:=appetite.x
    if !snap{
        want=prior.joy+(want-prior.joy)*0.24
        gape=prior.open+(gape-prior.open)*(0.39 if gape>prior.open else 0.19)
        turn=prior.twist+(turn-prior.twist)*0.13
        throat=prior.appetite+(throat-prior.appetite)*0.15
    }
    scale*=1+0.022*sin(2.35*t+pulse.y)+0.012*sin(t*4.82)+0.055*want
    body0.y+=scale*0.065*sin(t*1.9)
    if !title{
        // The nest is fixed. Only give way if the player walks INTO Pip.
        if island(){body0.z-=max(0,3.45*scale-length(cam-body0))}
        body0+=rig.jerk*scale
        scale*=1+rig.bounce
    }
    if !snap{
        body0=lerp(prior.center,body0,0.32)
        scale=prior.scale+(scale-prior.scale)*0.33
    }
    normal:=unit(cam-body0)
    if !snap && dot(normal,prior.forward)> -0.75 {normal=unit(lerp(prior.forward,normal,0.21))}
    u:=unit(cross(Y,normal))
    if len2(u)<0.1{u=X}
    v:=cross(normal,u)
    roll:= -0.077+0.073*sin(t*1.18)+want*turn+0.12*rig.bounce
    if title {roll=0.122+0.045*sin(t)}
    right:=u*cos(roll)+v*sin(roll)
    up:=cross(normal,right)
    mouth:=body0-up*(scale*0.336)+normal*(scale*1.061)
    return {body0,right,up,normal,mouth,scale,want,gape,turn,throat}
}
between :: proc(a,b:Pose,t:f32)->Pose{
    return {lerp(a.center,b.center,t),lerp(a.right,b.right,t),lerp(a.up,b.up,t),
        lerp(a.forward,b.forward,t),lerp(a.mouth,b.mouth,t),
        a.scale+(b.scale-a.scale)*t,a.joy+(b.joy-a.joy)*t,a.open+(b.open-a.open)*t,
        a.twist+(b.twist-a.twist)*t,a.appetite+(b.appetite-a.appetite)*t}
}

// Resolve a joint against the nearest voxel face. An arm can pass one
// side of the player without covering the camera when it swings back.
deflect :: proc(pos:V,r:f32,cam:V)->V {
    x:=pos
    d:=pos-cam
    safe_radius:=0.88+r
    if len2(d)<safe_radius*safe_radius {
        x=cam+unit(d+Y*0.01)*safe_radius
    }
    if !island() && !p.surface {return x}
    id:=cell(grid(x))
    if field[id]==0 {return x}
    local:=x-center(id)
    best:f32=2
    axis:=0
    offset:f32=0
    for k in 0..<6{
        if field[id+STEPS[k]]!=0{continue}
        sign:f32=1 if k%2==0 else -1
        dist:=0.5-local[k/2]*sign
        if dist<best{best=dist;axis=k/2;offset=sign*(dist+r)}
    }
    x[axis]+=offset
    return x
}

// Damped Verlet prediction, muscle forces and inextensible segment
// constraints. The root is pinned. The free end has inertia and droops
// under load. Rest lengths change slowly with the desired muscle pose.
solve_chain :: proc(c:^Chain,rest:^[SPINE+1]V,r:f32,snap,backbone:bool){
    if snap{
        c.x=rest^;c.last=c.x
        return
    }
    cam:=eye()
    c.last[0]=c.x[0];c.x[0]=rest[0]
    lengths:[SPINE+1]f32
    stiffness:f32=0.132 if backbone else 0.111
    for j in 1..=SPINE{
        current:=c.x[j]
        inertia:=(current-c.last[j])*0.78
        c.last[j]=current
        force:=c.force[j]
        if len2(force)>r*r*0.0009 {force=unit(force)*(r*0.03)}
        c.x[j]=current+inertia+(rest[j]-current)*stiffness-Y*(r*0.0027)+force
        c.force[j]={}
        lengths[j]=length(rest[j]-rest[j-1])
    }
    for k in 0..<4 {
        for n in 1..=SPINE{
            j:=SPINE+1-n if k%2==0 else n
            d:=c.x[j]-c.x[j-1]
            delta:=d*(1-lengths[j]/max(0.0001,length(d)))
            if j==1 {c.x[j]-=delta}
            else {c.x[j]-=delta*0.51;c.x[j-1]+=delta*0.49}
        }
        if k==1 || k==3 {
            for j in 1..=SPINE {c.x[j]=deflect(c.x[j],c.width[j],cam)}
        }
    }
    rig.bends+=SPINE
}
crown :: proc(c:^Chain,f:Pose,t:f32,i:int,snap,title:bool) {
    bend:=gan(.Tendril,42,i)
    fold:=gan(.Writhe,39,i)
    socket:=gan(.Roots,196,i)
    a:=f32(i)*2.399963+0.17+socket.x*0.089
    radial:=f.right*cos(a)+f.up*sin(a)
    tangent:=cross(f.forward,radial)
    r:=f.scale
    phase:=t*(1.13+fold.y*0.3)+f32(i)*7.37
    reach:=(1.16+0.34*socket.y+0.24*bend.y+0.21*f.joy)*(1.13 if title else 1)
    if !title && c.born>0 {reach*=ease(f32(s.clock-c.born+2)/17)}
    rest:[SPINE+1]V
    for j in 0..=SPINE {
        q:=f32(j)/SPINE
        theta:=phase+q*(4.72+1.15*bend.x)
        sway:=sin(theta)*0.56+0.34*worm(phase,j)+0.161*sin(theta*1.6+socket.x)
        d:=0.54+q*reach*(1.28-0.21*q+0.192*q*q*cos(1.6*theta))
        dir:=radial*d+tangent*(q*sway)+f.forward*(0.13+q*(0.35*sin(theta+1.7)+fold.y*0.28))
        rest[j]=f.center+dir*r
        c.width[j]=r*(0.231*(1-q)+0.018)*(0.91+0.14*fold.x)*(1+0.11*sin(14*q-phase*2.25))
        if island(){rest[j].y=max(c.width[j]*0.63,rest[j].y)}
    }
    solve_chain(c,&rest,r,snap,false)
}


// Opposite banks reach over and under the planet. Extra sockets are
// interleaved with the old ones so a purchase never rotates a whole fleet.
SWEEP := [6]f32{0.35,1.44,2.66,0.89,2.06,3.07}
FAN := [8]f32{-0.43,0.43,-0.86,0.86,-0.21,0.21,-0.64,0.64}
backbone :: proc(c:^Chain,f:Pose,t:f32,i:int,snap:bool) {
    socket:=gan(.Roots,82,i)
    curl:=gan(.Writhe,451,i)
    bend:=gan(.Tendril,315,i)
    wave:=t*(1.38+curl.y*0.38)+f32(i)*2.67
    rest:[SPINE+1]V
    side:f32=1 if i%2==0 else -1
    for j in 0..=SPINE{
        q:=f32(j)/SPINE
        bell:=q*(1-q)*4
        sway:=(sin(q*6-wave)+0.65*worm(wave,j))
        radius:=f.scale*(0.086+0.018*socket.y)*(1-0.46*q)*(1+0.087*cos(wave*1.6-19*q))
        radius*=0.26+0.74*ease(q*5)
        if island(){
            lane:=FAN[i]
            dest:=V{lane*17,5.6+socket.y*1.9,10+6*bend.x}
            sign:f32=1 if lane>0 else -1
            cheek:=f.mouth+f.right*(sign*f.scale*1.38)-f.up*(0.15*f.scale)
            around:=V{4+sign*(6+abs(lane)*5),2.8+3.4*abs(lane),-2.51}
            a:=ease(q/0.31);b:=ease((q-0.14)/0.54);d:=ease((q-0.45)/0.55)
            root:=lerp(f.mouth,cheek,a)
            offset:=V{0.75*sway+lane*2,1.5+0.57*curl.x+0.43*sway,0.97*cos(wave+3*q)}
            rest[j]=lerp(lerp(root,around,b),dest,d)+offset*bell*b
            radius*=1.32
        }else{
            a:=SWEEP[i/2]
            span:=30.8*(1-0.37*ease((f32(s.planet_cut)-34000)/31536))
            if sky(){span=12.7}
            phi:=a*q
            radius0:=span*(1-0.17*q+0.031*sway+0.037*bend.x)
            arc:=V{radius0*cos(phi),radius0*sin(phi)*side*0.87,span*(0.33+0.103*bend.y+0.34*q)}
            // Leave the lips to the left first. Split above and below
            // the planet after the hands have cleared Pip's mask.
            offset:=V{-0.10,side*(0.094+0.044*socket.y)*ease(q*2.52),0.06+0.015*sway}*(span*bell)
            lead:=-f.right*(f.scale*0.91*ease(q*5.8))
            rest[j]=lerp(f.mouth+lead,arc,ease(q*2.18))+offset
            // Let distant arms wrap to the far side of the rock.
            rest[j].x-=max(0,cos(phi))*span*0.24*ease(q*2.4)
        }
        c.width[j]=radius
    }
    solve_chain(c,&rest,f.scale,snap,true)
}

ensure_rig :: proc(){
    if rig.ready{return}
    picked={}
    rig.ready=true
    rig.reconcile=true
    rig.pressure=1 if s.charges[idx()]>0 else 0
    t:=f32(s.clock)/20
    rig.face=pose(eye(),t,false,true)
    rig.old=rig.face
    rig.trunks=arm_count()
    rig.roots=crown_count()
    for i in 0..<rig.roots {
        rig.mantle[i].born=s.clock-24
        crown(&rig.mantle[i],rig.face,t,i,true,false)
    }
    for i in 0..<rig.trunks{backbone(&rig.trunk[i],rig.face,t,i,true)}
    for j in 0..<s.charges[idx()] {init_load(j,&s.inputs[idx()][j])}
}
solve_rig :: proc(){
    ensure_rig()
    if rig.reconcile {
        // The old build could issue several loads per arm. Let every
        // outstanding block finish before the owner seeks another one.
        if !sky(){
            for &b in s.fleets[idx()][:]{b.returning=0}
            for i in 0..<s.charges[idx()]{
                b:=&s.inputs[idx()][i]
                if !on_arm(b){continue}
                owner:=&s.fleets[idx()][b.worker]
                owner.returning+=1
                if owner.cell!=0{release(owner.cell);owner.cell=0}
            }
        }
        rig.reconcile=false
    }
    rig.pressure=0
    if !sky() && tips()>0 && (garden() && s.planet_cut<65536 || island() && s.cove_left>0) {
        rig.pressure=0.48
    }
    for j in 0..<s.charges[idx()]{
        b:=&s.inputs[idx()][j]
        remaining:=b.life-b.age
        if b.kind==.Gift {rig.pressure=max(rig.pressure,0.66*ease(f32(b.age)/9))}
        if remaining<=14 {
            rig.pressure=max(rig.pressure,ease(f32(15-remaining)/8))
            if rig.pressure>=1 {break}
        }
    }
    // Spring recoil is capped per step, even when a whole seam lands.
    rig.speed=rig.speed*0.67-rig.bounce*0.28
    rig.bounce+=rig.speed
    rig.impulse=rig.impulse*0.68-rig.jerk*0.21
    rig.jerk+=rig.impulse
    rig.squeeze*=0.67
    rig.old=rig.face
    t:=f32(s.clock)/20
    rig.face=pose(eye(),t,false,false)
    rig.face.open*=1-rig.squeeze
    for i in 0..<crown_count(){
        if i>=rig.roots {rig.mantle[i].born=s.clock}
        crown(&rig.mantle[i],rig.face,t,i,i>=rig.roots,false)
    }
    rig.roots=crown_count()
    for i in 0..<arm_count(){
        backbone(&rig.trunk[i],rig.face,t,i,i>=rig.trunks)
    }
    rig.trunks=arm_count()
}
