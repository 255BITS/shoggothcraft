package shoggothcraft

// All three attacks commit to the same exposed cell list. Newly exposed
// faces immediately become valid for the next cut in a burst.
Chip :: struct {pos,vel:V,life,kind:int,scale:f32}
chips:[1240]Chip
chip_head:int
burst :: proc(loc:V,mat,num:int,scale:f32){
    for j in 0..<num{
        q:=gan(.Fracture,s.serial*27+s.clock+int(loc.y),j+chip_head)
        r:=gan(.Geode,s.clock+19,j+chip_head)
        chips[chip_head]=Chip{loc,V{q.x,r.x*0.9+0.7,q.y}*(0.15*scale),12+int((r.y+1)*4),mat,scale*(0.075+0.024*r.y)}
        chip_head=(chip_head+1)%len(chips)
    }
}
decay :: proc(){
    for &c in chips {if c.life>0 {c.pos+=c.vel;c.vel.y-=0.019;c.life-=1}}
}
cut :: proc(id:int,kind:Source,i:int)->bool{
    if !room() || !mineable(id) || !exposed(id){return false}
    if !safe(id,p.pos) && (kind!=.Hand || garden()){return false}
    mat:=field[id]&63
    loc:=center(id)
    if island(){
        s.cove_left-=1
        if kind==.Hand {s.island_drilled+=1}
    }else{
        s.planet_cut+=1
        if kind==.Hand {s.planet_drill+=1}
    }
    change(id,0)
    send(mat,kind,loc,i)
    if kind==.Hand {
        if s.serial%3==0 || jaw()<6 {burst(loc,int(mat),3,1)}
    }else{
        if i<16 || s.serial%13==0 {burst(loc,int(mat),3,0.86)}
    }
    return true
}
drill_tick :: proc(active:bool){
    p.cooldown=smin(p.cooldown,1);p.pulse=smin(p.pulse,1)
    dig_hit=false
    if !active{
        p.drill=0;p.heat=0;p.streak=0;p.recall=0;aim_time=0
        return
    }
    p.drill=1;p.heat=min(p.heat+1,180)
    d:=look();v:=eye()
    r:=f32(RANGE[s.tech]) if island() else 132
    hit:=trace(v,d,r)
    if island() && d.y>0.88 && hit.id==0 {
        p.recall+=1
        if p.recall>=25 {recall()}
        return
    }
    p.recall=0
    if hit.id==0 && p.heat>10 && ((aim_time>0 && dot(d,unit(dig_point-v))>0.89) || garden()){
        // Follow the rim while the crosshair is inside a fresh hole.
        u:=unit(cross(d,Y));w:=cross(u,d)
        for k in 0..<19{
            q:=gan(.Tendril,focus_id,k)
            angle:=f32(k)*2.39996+q.x
            ray:=unit(d+(u*cos(angle)+w*sin(angle))*((0.011+0.012*f32(k))*(1+0.18*q.y)))
            alt:=trace(v,ray,r)
            if mineable(alt.id){hit=alt;break}
        }
        // The last vein on a hollow planet can be narrower than the gap
        // between search rays. Look up a real, forward-facing rim and cast
        // again to verify that no nearer surface blocks the shot.
        if hit.id==0 && garden() {
            high:f32=0.895
            best:=0
            for j in 0..<visible{
                id:=surface[j]
                if !mineable(id) || !safe(id,p.pos){continue}
                ray:=center(id)-v
                score:=dot(unit(ray),d)
                if (score>high || score==high && id<best) && len2(ray)<r*r{high=score;best=id}
            }
            if best>0 {hit=trace(v,unit(center(best)-v),r)}
        }
    }
    aim_time=smin(aim_time,1)
    if !mineable(hit.id){return}
    dig_point=hit.at;dig_hit=true;aim_time=27
    if p.cooldown>0 || !room() {return}
    heavy:=p.streak==3
    capacity:=width()
    // Flood only from actually accepted cells. A wall, the deck, or a
    // failed edit cannot seed a new layer behind the obstruction.
    queue:[552]int
    queue[0]=hit.id;a,n,total:=0,1,0
    first:=center(hit.id)
    k:=s.serial+hit.id
    while_loop: for a<n && total<capacity{
        id:=queue[a];a+=1
        if !cut(id,.Hand,-1){continue}
        total+=1
        bias:=gan(.Vein,k,total)
        off:=int(3.5+2.3*bias.x)
        for j in 0..<6{
            nb:=id+STEPS[(j+off)%6]
            if !mineable(nb) {continue}
            if n>=len(queue){break while_loop}
            queue[n]=nb;n+=1
        }
    }
    if garden() && total>0 && total<capacity {
        // A split jaw can bite disconnected fragments on the same side
        // of the vein. Each fork casts its own ray from the player.
        up:=unit(cross(d,Y))
        side:=cross(up,d)
        primary:=unit(first-v)
        for j in 0..<60 {
            if total>=capacity || !room(){break}
            twist:=gan(.Tendril,k,j)
            angle:=f32(j)*2.39996+twist.x
            scatter:=unit(primary+(up*cos(angle)+side*sin(angle))*(0.014+0.0028*f32(j)+0.012*twist.y))
            chip:=trace(v,scatter,r)
            if !mineable(chip.id) || !cut(chip.id,.Hand,-1){continue}
            total+=1
            for off in STEPS {
                if total>=capacity {break}
                if cut(chip.id+off,.Hand,-1){total+=1}
            }
        }
    }
    if total==0{return}
    p.cooldown=PERIOD[s.tech]
    if garden(){p.cooldown=4-(s.rank+1)/2}
    if s.bonus>0 && s.boon==1 {p.cooldown=max(2,p.cooldown-1)}
    p.pulse=5;p.streak=(p.streak+1)%4
    focus_id=k
    if heavy{
        focus_time=18;focus_cell=hit.id
        burst(first,19,19,1.75)
    }
    last_power=f32(total)
    last_action=s.clock
    sound(12 if heavy else 9,min(1.2,0.6+f32(total)*0.014))
}
line_open :: proc(id:int,where_from,d:V)->bool {
    length_d:=length(d)
    return trace(where_from,d/max(0.001,length_d),length_d+0.4).id==id
}
candidate :: proc(i:int,origin:V,nearby:bool)->int{
    remaining:=totals[1]
    if remaining==0{return 0}
    k:=s.clock*151+i*941+1337
    view:=look();cam:=eye()
    call:=focus_time>0 && dot(view,unit(center(focus_cell)-cam))>0.83
    best:=0
    top:f32= -99999
    tests:=min(remaining,21 if island() else 10)
    for j in 0..<tests {
        id:=nth_target(j if tests==remaining else int(hash(u64(k+j))%u64(remaining)))
        if !safe(id,p.pos){continue}
        pos:=center(id)
        d:=pos-cam
        aim:=dot(unit(d),view)
        mat:=int(field[id]&63)
        rarity:=3 if mat==s.wish else (2 if mat>=10 && mat<=15 else (1 if pos.y<0 else 0))
        score:=condition(.Prospector,rarity,k+j)*2.9+aim*10 -length(d)*0.05
        if aim>0.76 && line_open(id,cam,d) {score+=22}
        if mat==s.wish {score+=2}
        if nearby {score-=length(pos-origin)*2}
        if call {
            reach_gain:=gan(.Reach,k,j).x
            distance:=length(pos-center(focus_cell))
            if distance<13+reach_gain*4 {score+=31-distance}
        }
        if score>top{best=id;top=score}
    }
    return best
}

// Additional fingers branch out with hunger. An upgraded finger still
// needs its own contact, its own block and a free hand after delivery.
workers :: proc()->int{
    count:=tips()
    if !island() || count==0{return count}
    forks:=1
    if level(s.mass)>=6{forks+=1}
    if s.tech>=7{forks+=2}
    if p.samples==15{forks*=2}
    extra:=min(128,1<<uint(min(7,max(0,level(s.mass)-6)))) if level(s.mass)>=6 else 0
    return min(MAX_WORK,count*forks+extra)
}
swarm_tick :: proc(){
    count:=workers()
    if sky() || count==0{return}
    main_count:=tips()
    socket:=rig.face.mouth
    for i in 0..<count{
        b:=&s.fleets[idx()][i]
        if b.returning>0{continue}
        if b.age==0 && b.cell==0 && b.pos==(V{}){
            b.pos=socket;b.prev=socket
            b.duration=1+(i*13)%22
        }
        vel:=b.pos-b.prev
        b.prev=b.pos
        b.age+=1;b.gold=smin(b.gold,1)
        wild:=island() && i>=main_count
        if b.cell!=0 && (!mineable(b.cell) || !safe(b.cell,p.pos)){
            release(b.cell);b.cell=0;b.age=0;b.duration=5
            rig.misses+=1
        }
        if b.cell==0 && b.age>=b.duration && (!garden() || s.planet_cut<65536){
            id:=candidate(i,source_body(),wild && i%3==0)
            if id!=0 {
                b.cell=id;leases[id]=i16(i+1);b.age=0;update_target(id,false)
                b.target=center(id)
                move:=gan(.Swarm,188,i)
                stretch:=condition(.Reach,min(3,level(s.mass)/3),id+i)
                b.duration=clamp(14+int(3.5*move.x+2*stretch),10,19)
                if island(){
                    b.duration+=int(min(18,length(b.target-source_body())*0.51))
                    if s.tech<5{b.duration+=5}
                }
                if s.bonus>0 && s.boon==2 {b.duration=max(8,b.duration*3/4)}
                if focus_time>0 && length(b.target-center(focus_cell))<16 {b.gold=b.duration}
                picked[i]=0
                rig.approaches+=1
            }else{b.duration=7;b.age=0}
        }
        if b.cell==0{
            b.pos=lerp(b.pos,socket,0.38)
            continue
        }
        route:=route_for_arm(i,b)
        q:=ease(f32(b.age)/f32(max(1,b.duration)))
        goal:=path(route,b.target,q,1,socket)
        b.pos=drive(b.pos,vel,goal,0.67,min(0.12+rig.face.scale*0.031,(1-q)*3))
        if q<1 || len2(b.pos-b.target)>0.013{continue}
        id:=b.cell
        b.age=0;b.duration=5
        leases[id]=0;b.cell=0
        if !cut(id,.Wild if wild else .Tip,i){release(id);continue}
        rig.contacts+=1
        rig.worst_contact=max(rig.worst_contact,length(b.pos-center(id)))
        if i==0 || (i<9 && s.clock%9==0) {sound(14,0.4)}
    }
}
