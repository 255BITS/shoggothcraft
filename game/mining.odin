package shoggothcraft

// All three attacks commit to the same exposed cell list. Newly exposed
// faces immediately become valid for the next cut in a burst.
Slice :: struct {anchor,point:V, life,worker:int, heavy:bool}
Chip :: struct {pos,vel:V,life,kind:int,scale:f32}
chips:[1240]Chip
chip_head:int
beams:[750]Slice
beam_head:int
burst :: proc(loc:V,mat,num:int,scale:f32){
    for j in 0..<num{
        q:=gan(.Fracture,s.serial*27+s.clock+int(loc.y),j+chip_head)
        r:=gan(.Geode,s.clock+19,j+chip_head)
        chips[chip_head]=Chip{loc,V{q.x,r.x*0.9+0.7,q.y}*(0.15*scale),12+int((r.y+1)*4),mat,scale*(0.075+0.024*r.y)}
        chip_head=(chip_head+1)%len(chips)
    }
}
beam :: proc(a,b:V,n,i:int,heavy:bool){
    beams[beam_head]=Slice{a,b,n,i,heavy}
    beam_head=(beam_head+1)%len(beams)
}
decay :: proc(){
    for &c in chips {if c.life>0 {c.pos+=c.vel;c.vel.y-=0.019;c.life-=1}}
    for &b in beams {if b.life>0 {b.life-=1}}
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
                if score>high && len2(ray)<r*r{high=score;best=id}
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
        pos:=center(id)
        if total==0 || total%max(2,capacity/9)==1 {
            beam(first,pos,6,-1,heavy)
        }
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
            beam(first,center(chip.id),5,-1,heavy)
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
    if visible==0{return 0}
    k:=s.clock*151+i*941+1337
    view:=look();cam:=eye()
    call:=focus_time>0 && dot(view,unit(center(focus_cell)-cam))>0.83
    best:=0
    top:f32= -99999
    tests:=30 if island() else 12
    // Sampling the indexed surface avoids a scan of the entire mass. A
    // second pass handles the last few chips mixed with permanent decking.
    for j in 0..<tests {
        id:=surface[int(hash(u64(k+j))%u64(visible))]
        if !mineable(id) || leases[id]!=0 || !safe(id,p.pos){continue}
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
    if best==0{
        for j in 0..<min(visible,360){
            id:=surface[(k+j)%visible]
            if mineable(id) && leases[id]==0 && safe(id,p.pos){return id}
        }
    }
    return best
}
station :: proc(i:int,t:f32)->V{
    a:=gan(.Swarm,77,i)
    b:=gan(.Writhe,593,i)
    yaw:=f32(i)*2.399963+0.106*t+0.13*a.x
    r:=32.4+2.3*a.y+1.24*sin(t*0.67+b.x)
    if sky(){r=13.4+1.7*a.y}
    return {r*cos(yaw),r*0.9*sin(yaw)+0.92*sin(t+b.y),b.y*r*0.39+0.11*r}
}
swarm_tick :: proc(){
    if sky(){return}
    count:=tips()
    if count==0{return}
    clock:=s.clock
    for i in 0..<count{
        b:=&s.fleets[idx()][i]
        b.prev=b.pos
        if b.age==0 && b.cell==0 && b.pos==(V{}) {
            b.pos=source_body() if island() else station(i,f32(clock)/20)
            b.prev=b.pos
            b.duration=(i*13)%21
        }
        b.age+=1;b.gold=smin(b.gold,1)
        if b.cell==0 && b.age>=b.duration && (!garden() || s.planet_cut<65536){
            id:=candidate(i,b.pos,false)
            if id!=0 {
                b.cell=id;leases[id]=i16(i+1);b.age=0
                b.target=center(id)
                b.duration=24 if garden() else max(9,min(75,int(length(b.target-b.pos)*1.54)+5))
                if focus_time>0 && length(b.target-center(focus_cell))<16 {b.gold=20}
            }else{b.duration=7;b.age=0}
        }
        if garden(){
            pos:=station(i,f32(clock)/20)
            if b.cell!=0 {
                grip:=gan(.Grip,s.clock/30,i)
                pos+=unit(b.target-pos)*(1.7+0.42*grip.y)*ease(f32(b.age)/18)
            }
            b.pos=lerp(b.pos,pos,0.16)
        }else{
            goal:=MOUTH+Y*1.3
            if b.cell!=0 {
                a:=gan(.Swarm,188,i)
                goal=b.target+V{a.x*0.6,0.93+0.19*a.y,0.5}
            }
            d:=goal-b.pos
            b.pos+=unit(d)*min(0.675,length(d)*0.39)
        }
        if b.cell==0 || b.age<b.duration{continue}
        id:=b.cell;leases[id]=0;b.cell=0
        b.age=0;b.duration=8 if garden() else 12
        if s.bonus>0 && s.boon==2 {b.duration/=2}
        if !cut(id,.Tip,i){b.duration=3;continue}
        beam(b.pos,center(id),5,i,b.gold>0)
        if !garden(){
            n:=8 if p.samples==15 else 4
            for l in 0..<n-1 {
                turn:=int(3.5+1.3*gan(.Grip,id,l).x+1.4*gan(.Vein,id,l).y)
                ok:=false
                for a in 0..<6 {
                    nb:=id+STEPS[(a+turn)%6]
                    if leases[nb]==0 && cut(nb,.Tip,i) {
                        beam(b.pos,center(nb),5,i,b.gold>0)
                        ok=true;id=nb;break
                    }
                }
                if !ok{break}
            }
        }
        if i==0 || (i<9 && s.clock%9==0) {sound(14,0.4)}
    }
    if island() && level(s.mass)>=6 && s.clock%max(1,32>>uint(min(5,level(s.mass)-6)))==0 {
        n:=clamp(level(s.mass)-8,1,6)
        for k in 0..<n {
            id:=candidate(count+k,MOUTH,true)
            if id>0 && length(center(id)-MOUTH)<reach()*1.6 && cut(id,.Wild,-2) {beam(MOUTH,center(id),4,-2,true)}
        }
    }
}
