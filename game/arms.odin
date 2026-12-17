package shoggothcraft

// Draw the actual simulated wrists. Each gripped block shares its
// position and orientation with the claws. Even distant tips use solid
// geometry so rocks and terrain can hide a hand passing behind them.
arm_lanes:[ARMS]f32
extension :: proc(route:Catch,origin,at:V,q,r:f32,key:int,far,loaded:bool){
    if q<=0.005 || r<0.002{return}
    g:Sweep
    n:=9 if route.direct else (3 if far else 6)
    base:f32=0
    if !route.direct{
        arm_lanes[route.lane]=max(arm_lanes[route.lane],q)
        base=min(FORK,q)
        if q<=FORK {n=1}
    }
    for j in 0..=n{
        u:=f32(j)/f32(n)
        h:=base+(q-base)*u
        if j==0 && !route.direct{g.at[j]=spine_pos(route.lane,base/FORK,partial)}
        else{g.at[j]=path(route,origin,h,partial,face.mouth,loaded)}
        if j==n{g.at[j]=at}
        g.r[j]=r*(1.37-u*0.59)
    }
    sleeve(&g,n,0.29+0.137*f32(key%4))
}
pinch :: proc(at:V,r,closed,angle:f32,held_block,far:bool,key,tile:int){
    depth:=dot(front,at-view)
    if depth<0.28 || !in_view(at,r*2.3){return}
    w:=unit(view-at)
    side0:=unit(cross(Y,w))
    if abs(w.y)>0.994{side0=rightward}
    u:=side0*cos(angle)+cross(w,side0)*sin(angle)
    v:=cross(w,u)
    // Orient the tile and both pincers together. A slight yaw reveals
    // a textured side of the voxel, even on a straight-on hand-off.
    right:=u*0.931+w*0.365
    forward:=w*0.931-u*0.365
    up:=v*0.976-forward*0.218
    forward=forward*0.976+v*0.218
    if held_block{
        box(at,right*r,up*r,forward*r,0xdeffff,f32(tile))
    }else if !far{
        bud(at,r*0.59,key,false,false)
    }
    // Curl around the sides, leaving the material legible in the centre.
    half:=1.75-0.59*closed
    for side in 0..<2{
        d:=right*(1 if side==0 else -1)
        stem:=at-forward*(r*0.88)-up*r*0.38
        mid:=at+d*(half*r)-up*(r*0.13)
        end:=at+d*(r*(half-0.41*closed))+forward*(r*1.18)+up*(r*0.37)
        g:Sweep
        g.at[0]=stem;g.r[0]=r*0.42
        g.at[1]=mid;g.r[1]=r*0.283
        if far{
            g.at[2]=end;g.r[2]=r*0.099
            sleeve(&g,2,2.36)
            continue
        }
        g.at[2]=mid+forward*r*0.979+up*r*0.26
        g.r[2]=r*0.225
        g.at[3]=end;g.r[3]=r*0.047
        sleeve(&g,3,2.36)
        ball(mid,r*0.316,0xb24a91,-2)
        if closed>0.65 {
            ball(g.at[2]+forward*r*0.11,r*0.138,TOOTH)
        }
    }
}
reach_art :: proc(i:int,b:^Tip) {
    if b.cell==0 || b.returning>0{return}
    at:=lerp(b.prev,b.pos,partial)
    q:=ease((f32(b.age)-1+partial)/f32(max(1,b.duration)))
    if q<0.007{return}
    route:=route_for_arm(i,b)
    dist:=length(at-view)
    far:=dist>18 && !route.direct
    radius:=min(0.373,dist*0.069)*ease(q*8)
    if !route.direct && !island(){radius*=0.82}
    if !route.direct && q<FORK {
        // A reaching finger travels inside its shared muscle. The
        // gripping end emerges at the fork before approaching the rock.
        arm_lanes[route.lane]=max(arm_lanes[route.lane],q)
        radius*=ease((q-FORK+0.12)/0.12)
        if radius<0.006{return}
    }
    grip:=gan(.Grip,b.cell,i)
    width0:=radius*(0.38 if route.direct else (0.2 if far else 0.29))
    extension(route,b.target,at,q,width0,i,far,false)
    close:=ease((q-0.88)*8)
    pinch(at,radius,close,grip.y*0.34,false,far,i,0)
    if close>0.31 && !far{glow(at,radius*2.8,MINT if b.gold>0 else ROSE,close*0.41)}
}
carried_art :: proc(i:int,b:^Bite){
    l:=&loads[i]
    at:=lerp(l.last,l.wrist,partial)
    catch:=catch_time(b.kind)
    age:=max(0,f32(b.age)-1+partial)
    q:=carriage(age,b,l.route)
    held_block:=age>=f32(catch)
    dist:=length(at-view)
    far:=dist>18 && !l.route.direct
    small:=l.route.small
    radius:f32=0.475 if !small else 0.196
    if !held_block{
        if b.kind!=.Seed && (b.kind!=.Orbit || !editable(cell(grid(b.origin)))){
            cube(b.origin,radius,int(b.tile))
        }
        radius*=ease(q*7)
    }else{
        if !small && island() {
            crowd:=ease(f32(s.charges[0])/160)
            radius*=1-(0.18+crowd*0.157)*(1-ease((q-0.87)/0.13))
        }
        // Hold the full size until the wrist enters the mouth.
        radius*=ease(q*(15 if island() else 24))
    }
    radius=min(radius,dist*(0.121 if small else 0.082))
    if radius<0.004{return}
    fit:=gan(.Grip,b.key)
    angle:=(1-q)*(fit.y+0.37)*0.67
    closed:f32=1 if held_block else ease((q-0.85)/0.14)
    width0:=radius*(0.376 if l.route.direct else (0.245 if far else 0.32))
    extension(l.route,b.origin,at,q,width0,b.key,far,held_block)
    pinch(at,radius,closed,angle,held_block,far,b.key,int(b.tile))
    if held_block && small {
        glow(at,radius*2.09,0xb9fbf6,0.13)
        for j in 0..<13 {
            point:=gan(.Resonance,b.key,j)
            halo:=(rightward*point.x+upward*point.y)*(radius*(1.62+0.91*sin(q*PI)))
            mote:=at+halo+front*(0.13*sin(q*6+f32(j)))
            light:u32=0xffc5ab if j%3==0 else 0x77ffe6
            dot_size:=radius*0.052
            box(mote,X*dot_size,Y*dot_size,Z*dot_size,light,-1)
            glow(mote,dot_size*7,light,0.5)
        }
    }
}
draw_arms :: proc(){
    arm_lanes={}
    if !sky(){
        for i in 0..<workers(){reach_art(i,&s.fleets[idx()][i])}
    }
    for i in 0..<s.charges[idx()] {carried_art(i,&s.inputs[idx()][i])}
    // The fingers grow out of a common spine. Stop each spine at its
    // last live wrist when retracting the last few blocks of a meal.
    for i in 0..<rig.trunks{
        q:=sat(arm_lanes[i]/FORK)
        if q<=0.001{continue}
        c:=&rig.trunk[i]
        g:Sweep
        n:=min(SPINE,int(q*SPINE)+1)
        for j in 0..=n {
            f:=min(q,f32(j)/SPINE)
            g.at[j]=spine_pos(i,f,partial)
            g.r[j]=c.width[j]*ease(q*9)*(0.76+0.24*ease(f*9))
        }
        sleeve(&g,n,4.21+f32(i%4)*0.102)
    }
}
