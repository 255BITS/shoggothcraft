package shoggothcraft

travel :: proc(dest:Area){
    if dest==.Garden{load_planet()}
    if dest==.Sky && !s.orbit_loaded {load_sky();s.sky.delay=48}
    s.area=dest;s.age=0
    bind_area()
    recall()
    s.msg_time=0;s.flash=0;s.rapture=0
    beams={};chips={}
    if garden(){note(8,50)}
    if sky(){note(19,53)}
    if island(){p.sel=0}
}
landing :: proc(){
    if p.surface{recall();return}
    ray:=trace(eye(),look(),128)
    origin:=I{0,0,16}
    if ray.id!=0 && mineable(ray.id){origin=address(ray.id)}
    for n in 0..<18 {
        for dx in -n..=n {for dz in -n..=n{
            if abs(dx)!=n && abs(dz)!=n {continue}
            x:=origin.x+dx;z:=origin.z+dz
            for y:=30;y>= -30;y-=1 {
                id:=cell({x,y,z})
                if !mineable(id){continue}
                spawn(base(id)+Y*1.002,0,-0.48)
                p.surface=true
                sound(8);note(11,55);return
            }
        }}
    }
    note(12,38)
}
garden_tick :: proc(){
    if (edges&SECONDARY)!=0 {travel(.Cove);return}
    if s.ending>0 {
        drill_tick(false)
        if s.ending>=86 && (edges&PRIMARY)!=0 {travel(.Sky);return}
        return
    }
    if (edges&NEXT)!=0 {landing()}
    if (edges&PREV)!=0 {grow()}
    if s.age>=22 {
        drill_tick((held&PRIMARY)!=0 || (edges&PRIMARY)!=0)
        swarm_tick()
    }
}

// One physical seed survives each sky. Each of the ten orders takes
// 2^round cells, so one seed + all ten orders is exactly 1024.
sky_choice :: proc()->int {
    a:=&s.sky
    high:=0
    key:=a.round*251+a.layer*11
    for value,i in a.memory {
        if value>a.memory[high] {high=i}
        key+=value*(37+179*i)
    }
    return group(condition(.Approval,high,key))
}
flight_lane :: proc()->int {
    a:=&s.sky
    if !a.active || a.flight<1 || a.flight>4 {return a.lane}
    return a.flight-1
}
launch_order :: proc(){
    a:=&s.sky
    a.active=true;a.taken=0;a.delivered=0;a.timer=0;a.caught=false
    a.want=1<<uint(a.round)
    a.flight=a.lane+1
    a.travel=26-7*int(a.lane==0)-3*int(sky_choice()==0)
    a.transit=0
    sound(15,0.6)
}
sky_cut :: proc(aim:V,steer:bool)->bool {
    a:=&s.sky
    best:=-1;score:f32= -99999
    cluster:=gan(.Nursery,a.layer*57+a.round,a.taken/24)
    for r,j in a.rock{
        if a.used[j]{continue}
        loc:=center(r.cell)
        // A fixed order makes arms finish coherent moon-sized groups.
        bias:=f32(abs(r.wave-a.round))*2
        priority:=gan(.Eclipse,a.layer*71+j).x*1.3-bias
        if steer {priority-=length(loc-aim)*8}
        else {
            // Move the focus of each group across the sky. A player aiming
            // a charged drill always takes priority over this learned route.
            priority+=loc.z*0.64+gan(.Rift,a.round,j).y
            priority-=length(V{loc.x-9*cluster.x,loc.y-9*cluster.y,0})*0.23
        }
        if priority>score {best=j;score=priority}
    }
    if best<0 || !room() {return false}
    r:=a.rock[best]
    if field[r.cell]&63!=r.tile{return false}
    a.used[best]=true
    change(r.cell,0)
    at:=center(r.cell)
    send(r.tile,.Orbit,at,a.taken%tips())
    if a.taken%3==0 {beam(station(a.taken%tips(),f32(s.clock)/20),at,5,a.taken%tips(),steer)}
    if steer {beam(aim,at,5,-1,p.streak==3)}
    if a.taken%5==0{burst(at,int(r.tile),5,0.8)}
    s.served_sky+=1;a.taken+=1
    return true
}
settle :: proc(){
    a:=&s.sky
    lane:=flight_lane()
    old:=sky_choice()
    a.agenda[lane]+=1
    extra:=int(a.caught)+int(old==lane)
    // Favour recent choices and reinforce a precisely caught delivery.
    // In the later skies Pip also starts voting for its previous answer.
    for &v in a.memory {v=v*3/4}
    a.memory[lane]+=36 if a.caught else 22
    if a.layer>=6 {a.memory[old]+=14}
    if a.layer>=8 {a.memory[3]+=12}
    switch lane {
    case 0: a.rush+=2+extra
    case 1: a.earned+=2+extra
    case 2: a.rescues+=1+extra
    case 3: a.smiles+=1+extra
    }
    if a.round==3 || a.round==7 {
        if a.caught || lane==2 || lane==old {
            a.relics |= 1<<uint(a.layer);note(22,49,a.layer)
        }else if a.round==7 && a.relics&(1<<uint(a.layer))==0 {a.lost+=1}
    }
    a.round+=1;a.active=false;a.hint=29
    a.delay=max(9,26-min(17,a.rush/3+extra*4))
    s.rapture=24;s.meal=s.serial+17
    sound(6)
    if a.round==10 {a.delay=67;note(23,67,a.layer)}
}
orbit_tick :: proc(){
    a:=&s.sky
    if edges&SECONDARY!=0 {travel(.Cove);return}
    if a.delay>0 {a.delay-=1}
    a.hint=smin(a.hint,1)
    d:=int((edges&NEXT)!=0)-int((edges&PREV)!=0)
    fire:=(edges&PRIMARY)!=0
    if a.round==10 {
        p.drill=0;p.heat=0
        if a.delay>0 {return}
        if a.layer<8{
            a.layer+=1;a.round=0;a.used={};a.delay=56
            a.want=0;a.taken=0;a.delivered=0
            load_sky()
            bind_area()
            note(19,53);sound(8)
            return
        }
        if a.outcome==0 {
            if d!=0 {a.choice=1-a.choice;sound(3)}
            if fire {
                a.outcome=a.choice+1;a.endings|=1<<uint(a.choice)
                a.timer=0;sound(13);s.rapture=32
                if a.outcome==2 {change(cell({8,0,5}),0)}
            }
        }else{
            a.timer+=1
            if a.timer==43 {sound(5 if a.outcome==2 else 8)}
            if a.timer==89 {sound(12 if a.outcome==2 else 7)}
            if fire && a.timer>=100 {a.choice=2-a.outcome;a.outcome=0;a.timer=0;change(cell({8,0,5}),19|LOCKED);sound(8)}
        }
        return
    }
    if d!=0 {a.lane=(a.lane+d+4)%4;a.hint=49;sound(3)}
    p.pulse=smin(p.pulse,1)
    p.drill=int((held&PRIMARY)!=0)
    if p.drill!=0{
        p.heat=min(p.heat+1,140)
        hit:=trace(eye(),look(),88)
        dig_hit=hit.id!=0 && editable(hit.id)
        dig_point=hit.at if dig_hit else eye()+look()*29
    }else{p.heat=0;p.streak=0;dig_hit=false}
    if !a.active {
        if a.delay==0 || fire {launch_order()}
        return
    }
    a.timer+=1
    if a.timer<a.travel{return}
    if a.taken<a.want{
        if p.drill==1 && !dig_hit {
            // Lock onto a nearby survivor when a fresh hole opens.
            high:f32=0.935
            for r,j in a.rock {
                if a.used[j]{continue}
                pos:=center(r.cell)
                score:=dot(unit(pos-eye()),look())
                if score>high {high=score;dig_point=pos;dig_hit=true}
            }
        }
        step:=1+min(2,a.earned/36)
        if p.heat>=6 && dig_hit {step=2+a.layer/3+int(p.streak==3)}
        span:=13+a.round*2-3*int(flight_lane()==1)-2*int(sky_choice()==1)
        prior:=a.taken
        a.transit+=step
        cap:=min(a.want,prior+24,max(prior,a.transit*a.want/span))
        for a.taken<cap {if !sky_cut(dig_point,dig_hit){break}}
        if a.taken>prior {
            if dig_hit {
                p.pulse=5;p.streak=(p.streak+1)%4
                if p.streak==0 || s.clock%5==0{sound(12 if p.streak==0 else 9,0.72)}
            }else if s.clock%5==0{sound(14)}
        }
        if a.taken==a.want {a.timer=a.travel}
        return
    }
    if fire && a.timer-a.travel<26+min(5,a.smiles/4)+3*int(flight_lane()==3) && !a.caught {
        a.caught=true;a.links+=1
        sound(6);note(21,26)
    }
    if a.delivered==a.want {settle()}
}
