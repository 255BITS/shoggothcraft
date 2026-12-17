package shoggothcraft

// First-person movement, crosshair and inventory. Physics runs at 60 Hz,
// with actions at 20 Hz. Button presses survive very short clicks.
collide :: proc(pos:V)->bool {
    lo:=grid(pos-V{0.295,-0.001,0.295})
    hi:=grid(pos+V{0.295,1.79,0.295})
    for x in lo.x..=hi.x {for y in lo.y..=hi.y {for z in lo.z..=hi.z {
        if solid({x,y,z}) {return true}
    }}}
    return false
}
spawn :: proc(here:V,yaw,pitch:f32) {
    p.pos=here;p.yaw=yaw;p.pitch=pitch
    old_pos=here;p.vel={};p.grounded=false
    p.progress=0;p.mine_cell=0;p.drill=0;p.heat=0;p.streak=0;p.recall=0
    p.swing=0;p.cooldown=0;p.pulse=0
    aim_time=0;focus_time=0;dig_hit=false;near=false
    p.surface=false;target={}
    click_lock=held&(PRIMARY|SECONDARY)
    last_action=0
}
recall :: proc(){
    if island() {spawn(NEST,0,0.04)}
    if garden(){spawn(DECK,-0.028,-0.056)}
    if sky(){spawn(BRIDGE,-0.115,-0.036)}
    sound(8);note(13,35)
}
move_player :: proc(right,forward:f32){
    crouch:=(held&SNEAK)!=0
    speed:f32=4.94
    if (held&DASH)!=0 {speed=7.5}
    if crouch {speed=2.14}
    aim:=direction(p.yaw,0)
    wish:=aim*forward+cross(aim,Y)*right
    wish=wish/max(1,length(wish))*speed
    accel:f32=0.36 if p.grounded else 0.15
    p.vel.x+=(wish.x-p.vel.x)*accel
    p.vel.z+=(wish.z-p.vel.z)*accel
    if (held&JUMP)!=0 && p.grounded {
        p.vel.y=8.3;p.grounded=false;sound(10,0.38)
    }
    p.vel.y=max(-27,p.vel.y-0.413)
    for j in ([3]int{0,2,1}){
        d:V;d[j]=p.vel[j]/60
        if j==1 {p.grounded=false}
        if d[j]==0 {continue}
        next:=p.pos+d
        if j!=1 && crouch && p.grounded && !collide(next-Y*0.08){p.vel[j]=0;continue}
        if collide(next) {
            if j!=1 && p.grounded && !crouch && !collide(next+Y*1.03) && !collide(p.pos+Y*1.03) {
                // Auto-step onto a single ledge, including on a touch screen.
                p.pos=next+Y*1.02
                continue
            }
            a:f32=0;b:f32=1
            for _ in 0..<8{
                f:=(a+b)*0.5
                if collide(p.pos+d*f){b=f}else{a=f}
            }
            p.pos+=d*a
            if j==1 && p.vel.y<0 {p.grounded=true}
            p.vel[j]=0
        }else{p.pos=next}
    }
    if p.grounded {p.gait+=length(p.vel)*0.034}
    if (island() && p.pos.y< -20) || (garden() && p.pos.y< -33) || (sky() && p.pos.y< -4) || abs(p.pos.x)>34 || p.pos.z>65 || p.pos.z< -34 {recall()}
}
facing :: proc()->bool{
    if !island() || (held&SNEAK)!=0{return false}
    delta:=MOUTH-eye()
    return len2(delta)<25 && dot(unit(delta),look())>0.665
}
pick :: proc(tile:u8){
    if tile==0 || tile>32 {return}
    if p.pack[tile]==0{
        p.order[p.kinds]=tile;p.kinds+=1
    }
    p.pack[tile]+=1
}
spend :: proc(tile:u8)->bool {
    if tile==0 || p.pack[tile]==0{return false}
    p.pack[tile]-=1
    if p.pack[tile]==0 {
        for i in 0..<p.kinds{
            if p.order[i]==tile{
                for j in i..<p.kinds-1{p.order[j]=p.order[j+1]}
                p.kinds-=1;p.order[p.kinds]=0
                break
            }
        }
        if p.sel==int(tile){p.sel=0}
    }
    return true
}
select_index :: proc(i:int) {
    if i==0 {p.sel=0}
    else if i<=p.kinds && i>0 {p.sel=int(p.order[i-1])}
    p.progress=0
    click_lock|=held&SECONDARY
}
cycle :: proc(dir:int) {
    i:=0
    for j in 0..<p.kinds {if int(p.order[j])==p.sel {i=j+1;break}}
    select_index((i+dir+p.kinds+1)%(p.kinds+1))
}
pick_speed :: proc()->int {
    if s.tech==0 {return 9}
    if s.bonus>0 && s.boon==0{return 3}
    return 5
}
hand_cut :: proc() {
    if !editable(target.id) || target.distance>5.65 {
        p.progress=0;p.mine_cell=0
        return
    }
    if p.mine_cell!=target.id {p.mine_cell=target.id;p.progress=0}
    p.progress+=1
    if p.progress==1 || p.progress==5 {p.swing=6;sound(1,0.5)}
    if p.progress<pick_speed(){return}
    id:=target.id;tile:=field[id]&63
    if field[id]&NATURAL!=0 {
        p.mined+=1
        if quarry(id){s.cove_left-=1}
        if tile>=11 && tile<=14 {p.samples |= 1<<uint(tile-11)}
    }
    loc:=center(id)
    change(id,0)
    // Loose blocks live at the real break position before collection.
    if s.loose<len(s.drops) {
        v:=gan(.Fracture,id+p.mined)
        s.drops[s.loose]=Drop{loc,V{v.x*0.10,0.13,v.y*0.10},tile,0}
        s.loose+=1
    }else{pick(tile)}
    burst(loc,int(tile),14,0.98)
    p.progress=0;p.swing=6;p.mine_cell=0
    sound(2,1 if tile>=10 && tile<=15 else 0.72)
}
drop_tick :: proc(){
    i:=0
    for i<s.loose {
        b:=&s.drops[i];b.age+=1
        dest:=p.pos+Y*0.86
        d:=dest-b.pos
        reached:=false
        vacuum:=s.tech>=2
        if b.age>=3 && (len2(d)<(81 if vacuum else 8.8) || b.pos.y< -14) {
            b.pos=lerp(b.pos,dest,0.41 if vacuum else 0.31)
            if len2(d)<0.47 || b.age>150{
                pick(b.tile);p.recovered+=1
                sound(3,0.76)
                reached=true
            }
        }else if s.gifts>=4 && !protected_pack() && b.age>18 && s.tech>=3 && length(b.pos-MOUTH)<reach() && room(){
            send(b.tile,.Pack,b.pos,0)
            reached=true
        }else{
            b.vel.y=max(-0.45,b.vel.y-0.026)
            next:=b.pos+b.vel
            if !solid(grid(next-Y*0.16)) {b.pos=next}
            else {b.vel.y=0}
            b.vel.x*=0.87;b.vel.z*=0.87
        }
        if reached{s.loose-=1;s.drops[i]=s.drops[s.loose]}else{i+=1}
    }
}
place :: proc(){
    if target.id==0 || target.distance>5.65 || p.sel==0 {return}
    a:=address(target.id)+target.normal
    id:=cell(a)
    if id==0 || a.x< -25 || a.x>25 || a.z< -14 || a.z>32 || a.y>25 || field[id]!=0 || !safe(id,p.pos) || (abs(a.x-4)<2 && abs(a.z+8)<3 && a.y>=0) || (abs(a.x-4)<1 && a.z== -4 && a.y>=0) || (a.x==0 && a.z==0 && a.y>=0){return}
    mat:=u8(p.sel)
    if spend(mat){
        change(id,mat);p.placed+=1;p.swing=5;sound(1)
    }
}
protected_pack :: proc()->bool{return (held&SNEAK)!=0}

