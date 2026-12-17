package shoggothcraft

// Every worker has a single gripping end. Close it on an exposed voxel,
// remove that voxel, hold that same tile rigidly, then pull it into the
// current throat. A timer drives the muscle, never the credit counter.
Catch :: struct {
    lane: int,
    bend, offset: V,
    direct, small: bool,
}
Load :: struct {
    route: Catch,
    wrist, last, velocity: V,
}
loads: [MAX_FOOD]Load
reaches: [MAX_WORK]Catch
picked: [MAX_WORK]int
catch_time :: proc(kind:Source)->int {
    switch kind{
    case .Tip,.Wild:return 0
    case .Gift:return 9
    case .Pack:return 6
    case .Orbit:return 8
    case .Hand:return 9
    case .Seed:return 18
    }
    return 0
}
on_arm :: proc(b:^Bite)->bool{
    return !sky() && (b.kind==.Tip || b.kind==.Wild) && b.worker>=0 && b.worker<MAX_WORK
}
route_for :: proc(origin:V,key:int,small:bool)->Catch{
    k:=0
    direct:=small && length(origin-rig.face.mouth)<6.8
    curl:=gan(.Vortex,key)
    pull:=gan(.Pull,key)
    grip:=gan(.Grip,key)
    if !direct{
        best:f32=1e6
        for j in 0..<rig.trunks{
            d:=len2(origin-rig.trunk[j].x[SPINE])
            if d<best {best=d;k=j}
        }
    }
    bend:=V{1.7*curl.x,1.92+1.1*pull.y,1.54*curl.y}
    if direct{
        bend=V{0.34*curl.x,-0.21-0.19*pull.y,0.15*curl.y}
    }else if !island(){
        bend.z=3.82+1.39*curl.y
        bend.y=1.76*pull.y
    }
    if !small && !sky(){
        // Draw a fresh rock out along an open face before it arcs up.
        // Prefer a face the player can see if more than one is exposed.
        id:=cell(grid(origin))
        if id!=0{
            cam:=unit(eye()-origin)
            best:f32= -2
            normal:V
            for j in 0..<6{
                if field[id+STEPS[j]]!=0{continue}
                side:=center(id+STEPS[j])-origin
                score:=dot(cam,side)+0.23*side.y
                if score>best {normal=side;best=score}
            }
            bend+=normal*(1.35 if island() else 2.24)
        }
    }
    spacing:f32=0.58 if island() else (1.27 if garden() else 0.79)
    offset:=V{grip.x,curl.y,grip.y}*spacing
    return {k,bend,offset,direct,small}
}
route_for_arm :: proc(i:int,b:^Tip)->Catch{
    if picked[i]!=b.cell{
        picked[i]=b.cell
        reaches[i]=route_for(b.target,i*331+b.cell,false)
    }
    return reaches[i]
}
FORK :: f32(0.6)
spine_pos :: proc(k:int,q,alpha:f32)->V{
    f:=sat(q)*SPINE
    j:=min(SPINE-1,int(f))
    c:=&rig.trunk[k]
    return lerp(lerp(c.last[j],c.last[j+1],f-f32(j)),lerp(c.x[j],c.x[j+1],f-f32(j)),alpha)
}
// A load follows a curved finger, then one of several moving muscle
// bundles. All paths, including a hand-off, end inside the same jaw.
path :: proc(route:Catch,origin:V,amount,alpha:f32,mouth:V,loaded:=false)->V{
    q:=sat(amount)
    if route.direct {
        bell:=q*(1-q)*4
        // Lead with the wrist toward the player. Avoid a straight line
        // through the smile when the block starts above Pip's head.
        return lerp(mouth,origin,q)+(route.bend+Z*(1-q)*0.24)*bell
    }
    offset:=route.offset
    if loaded {
        // The working surface of an arm is its outside. Keep the palm
        // above the muscle all the way to the lips, even on giant arms.
        f:=rig.face
        outset:=f.scale*0.164+0.37+abs(offset.z)*0.51
        // Each wrist rounds the last bend in front of the lips.
        // Otherwise a neighbouring arm can hide the entire last bite.
        lip:=f.scale*0.24*(1-ease(q*3.6))
        if island(){outset=f.scale*0.077+0.24+abs(offset.z)*0.25;lip*=0.28}
        offset=f.forward*(outset+lip)+f.right*offset.x+f.up*(offset.y*0.89)
    }
    if q<=FORK{
        t:=q/FORK
        return spine_pos(route.lane,t,alpha)+offset*ease(t*10)
    }
    t:=(q-FORK)/(1-FORK)
    end:=spine_pos(route.lane,1,alpha)+offset
    return lerp(end,origin,t)+route.bend*(t*(1-t)*4)
}
progress :: proc(age:f32,life,catch:int)->f32{
    if age<f32(catch){return ease(age/f32(catch))}
    return 1-ease((age-f32(catch))/f32(max(1,life-catch)))
}
carriage :: proc(age:f32,b:^Bite,route:Catch)->f32{
    catch:=catch_time(b.kind)
    q:=progress(age,b.life,catch)
    if age<=f32(catch) || route.direct {return q}
    // Keep bursts from collapsing into one stack at a bend. The phase
    // shift vanishes at both ends and stays monotonic throughout.
    return q+q*(1-q)*clamp(route.offset.x*0.42,-0.45,0.45)
}
init_load :: proc(i:int,b:^Bite){
    l:=&loads[i]
    l^={}
    l.route=route_for(b.origin,b.key,b.kind==.Gift || b.kind==.Pack)
    if b.kind==.Seed{l.route.direct=true;l.route.bend={-1.8,1.35,0.86}}
    if on_arm(b) && b.age==0 && picked[b.worker]>0 {l.route=reaches[b.worker]}
    // In builds before 1.1, dest was an unused copy of the body pivot.
    legacy:=b.dest==MOUTH || b.dest==(V{42,5,3}) || b.dest==(V{30,2,1})
    catch:=catch_time(b.kind)
    l.wrist=b.dest
    if legacy || b.age<catch {
        q:=carriage(f32(b.age),b,l.route)
        l.wrist=path(l.route,b.origin,q,1,rig.face.mouth,b.age>=catch)
    }
    l.last=l.wrist
}
// Damped point mass driven by the contracting muscle. Limit separation
// from the centreline for tight turns and moving targets. The claw and
// its block use the same transform for the entire return trip.
drive :: proc(pos,vel,target:V,mass,slack:f32)->V{
    diff:=target-pos
    force:=diff*(0.72-0.125*mass)-Y*(0.012*mass)
    next:=pos+vel*(0.37+0.06*mass)+force
    delta:=next-target
    if len2(delta)>slack*slack {next=target+unit(delta)*slack}
    return next
}
carry :: proc(i:int,b:^Bite)->bool{
    l:=&loads[i]
    f:=rig.face
    catch:=catch_time(b.kind)
    q:=carriage(f32(b.age),b,l.route)
    goal:=path(l.route,b.origin,q,1,f.mouth,b.age>=catch)
    l.last=l.wrist
    weight:=0.61+f32(b.tile%5)*0.117
    slack:=min(f.scale*0.058+q*0.73,0.09+0.047*f.scale,(1-q)*2)
    l.wrist=drive(l.wrist,l.velocity,goal,weight,slack)
    l.velocity=l.wrist-l.last
    if b.age>=catch && !l.route.direct {
        // A grip tugs the free end. Weight then travels down the joints
        // with the block, so a busy branch visibly sags and springs back.
        j:=clamp(int(q/FORK*SPINE+0.5),1,SPINE)
        force:= -Y*(weight*0.0036)
        if b.age<=catch+2 && j==SPINE {
            force+=unit(b.origin-rig.trunk[l.route.lane].x[j])*(0.025*weight)
        }
        rig.trunk[l.route.lane].force[j]+=force
    }
    if b.age==catch {
        // Drilling releases a loose block first. In orbit the material
        // stays part of the world until the tips have actually gripped it.
        if b.kind==.Orbit{
            id:=cell(grid(b.origin))
            if editable(id) && field[id]&63==b.tile {
                change(id,0)
                if b.worker%5==0 {burst(b.origin,int(b.tile),4,0.77)}
            }
        }
        if b.kind==.Seed && sky(){change(cell({8,0,5}),0)}
        rig.contacts+=1
        rig.worst_contact=max(rig.worst_contact,length(l.wrist-b.origin))
    }
    b.dest=l.wrist
    if on_arm(b){
        tip:=&s.fleets[idx()][b.worker]
        tip.prev=l.last;tip.pos=l.wrist
    }
    if b.age<=catch || q>0{return false}
    // Wait for real overlap. The spring can settle late if the mouth
    // recoils, or a turn/teleport moves the target in the last tick.
    dist:=length(f.mouth-l.wrist)
    if dist>max(0.061,f.scale*0.091) || f.open<0.21{
        if b.age>b.life+3{l.velocity+= (f.mouth-l.wrist)*0.28}
        return false
    }
    if on_arm(b){
        t:=&s.fleets[idx()][b.worker]
        t.returning=max(0,t.returning-1)
        t.age=0;t.duration=2
    }
    rig.arrivals+=1
    rig.worst_arrival=max(rig.worst_arrival,dist/f.scale)
    nudge:f32=0.037 if b.kind==.Gift else 0.007
    rig.speed=min(0.057,rig.speed+nudge)
    if b.kind==.Gift {rig.squeeze=0.95}
    else {rig.squeeze=min(0.25,rig.squeeze+nudge*5)}
    rig.impulse-=f.forward*max(0,min(nudge,0.046-length(rig.impulse)))
    return true
}
