package shoggothcraft

island_tick :: proc(){
    if edges&PREV!=0 {cycle(-1)}
    if edges&NEXT!=0 {cycle(1)}
    if edges&HOME!=0 {p.sel=0}
    here:=facing()
    if here!=near {
        click_lock|=held&(~edges)&(PRIMARY|SECONDARY)
    }
    near=here
    drop_tick()
    if near {
        p.progress=0
        if edges&PRIMARY!=0 {
            grow()
            if !island(){return}
        }else if edges&SECONDARY!=0 {
            if s.tech==10 && p.sel==0 {travel(.Garden);return}
            offer(true)
        }else{offer(false)}
    }else {
        if ((held&(~click_lock))|edges)&PRIMARY!=0 {hand_cut()}else{p.progress=0;p.mine_cell=0}
        if edges&SECONDARY!=0 && p.sel!=0 {place()}
        offer(false)
    }
    drilling:=!near && p.sel==0 && s.tech>=3 && ((held&(~click_lock))|edges)&SECONDARY!=0
    drill_tick(drilling)
    swarm_tick()
}
tick :: proc(){
    s.clock+=1;s.age+=1
    s.feed_lock=smin(s.feed_lock,1)
    s.raid=smin(s.raid,1)
    s.season=smin(s.season,1);s.bonus=smin(s.bonus,1)
    s.flash=smin(s.flash,1);s.rapture=smin(s.rapture,1)
    p.swing=smin(p.swing,1)
    s.msg_time=smin(s.msg_time,1)
    focus_time=smin(focus_time,1)
    decay()
    solve_rig()
    deliver()
    switch s.area{
    case .Cove:island_tick()
    case .Garden:garden_tick()
    case .Sky:orbit_tick()
    }
    // Rebuild the exact aiming bias when a drill is saved mid-burst.
    s.sky.reserved[0]=focus_id;s.sky.reserved[1]=focus_time
    s.sky.reserved[2]=focus_cell;s.sky.reserved[3]=aim_time
    for j in 0..<3{s.sky.reserved[4+j]=transmute(int)dig_point[j]}
    edges=0
}
@(export)
step :: proc "c" (right,forward,dx,dy:f32,buttons,press,slot:i32) {
    context={}
    p.yaw+=dx
    if abs(p.yaw)>TAU {p.yaw-=TAU if p.yaw>0 else -TAU}
    p.pitch=clamp(p.pitch+dy,-pitch_cap,pitch_cap)
    held=int(buttons)
    click_lock&=held
    edges|=(held&(~previous))|int(press)
    previous=held
    if slot>=0 && island(){select_index(int(slot))}
    old_pos=p.pos
    move_player(right,forward)
    target=trace(eye(),look(),5.65)
    s.frame+=1
    if s.frame%3==0 {tick()}
}
@(export)
fresh :: proc "c" (){
    context={}
    reset()
    previous=0;focus_time=0;aim_time=0;near=false;dig_hit=false
    chips={}
}
@(export)
resume :: proc "c" ()->i32 {
    context={}
    p=&s.p
    if s.magic!=GAME_ID || s.mass<1 || s.mass!=1+s.fed+s.favorites || s.tech<0 || s.tech>10 || s.rank<0 || s.rank>3 ||
       idx()<0 || idx()>2 || s.sky.layer<0 || s.sky.layer>=9 || s.sky.round<0 || s.sky.round>10 || s.sky.lane<0 || s.sky.lane>3 || p.sel<0 || p.sel>32 ||
       p.kinds<0 || p.kinds>32 || s.loose<0 || s.loose>len(s.drops) {return 0}
    for c in s.charges {if c<0 || c>MAX_FOOD{return 0}}
    for id in p.order {if id>32{return 0}}
    for i in 0..<2 {for b in s.fleets[i][:] {if b.cell<0 || b.cell>=SIZE{return 0}}}
    bind_area()
    held=0;previous=0;click_lock=0;edges=0;near=facing();n_sounds=0
    focus_id=s.sky.reserved[0];focus_time=clamp(s.sky.reserved[1],0,18)
    focus_cell=clamp(s.sky.reserved[2],0,SIZE-1);aim_time=clamp(s.sky.reserved[3],0,27)
    for j in 0..<3 {dig_point[j]=transmute(f32)s.sky.reserved[4+j]}
    dig_hit=false
    old_pos=p.pos;target=trace(eye(),look(),5.65)
    return 1
}
@(export)
inspect :: proc "c" (x,y,z:i32)->i32 {
    context={}
    return i32(field[cell({int(x),int(y),int(z)})])
}
// Numeric HUD. Positions and input use the same world space as the renderer.
@(export)
status :: proc "c" (){
    context={}
    a:=&s.sky
    hud[0]=f32(idx());hud[1]=f32(s.mass);hud[2]=f32(s.credits);hud[3]=f32(s.tech)
    hud[4]=f32(s.gifts);hud[5]=f32(p.mined);hud[6]=f32(tips());hud[7]=f32(p.sel)
    hud[8]=f32(p.kinds);hud[9]=f32(s.wish);hud[10]=f32(s.want)
    hud[11]=f32(int(near));hud[12]=f32(offering(true));hud[13]=f32(int(afford()))
    hud[14]=f32(s.planet_cut);hud[15]=f32(s.planet_eaten);hud[16]=f32(s.planet_drill)
    hud[17]=f32(s.rank);hud[18]=f32(int(p.surface));hud[19]=f32(s.ending)
    hud[20]=f32(p.heat);hud[21]=f32(p.streak);hud[22]=f32(p.progress)/f32(pick_speed())
    hud[23]=f32(s.charges[idx()]);hud[24]=f32(s.msg_time);hud[25]=f32(s.message);hud[26]=f32(s.aux)
    hud[27]=f32(s.flash);hud[28]=f32(s.payment);hud[29]=f32(s.cove_left)
    hud[30]=f32(a.layer);hud[31]=f32(a.round);hud[32]=f32(a.lane);hud[33]=f32(a.delivered)
    hud[34]=f32(a.want);hud[35]=f32(a.taken);hud[36]=f32(a.delay);hud[37]=f32(a.outcome)
    hud[38]=f32(a.choice);hud[39]=f32(a.endings)
    hud[40]=p.pos.x;hud[41]=p.pos.y;hud[42]=p.pos.z;hud[43]=p.yaw;hud[44]=p.pitch
    hud[45]=f32(s.clock);hud[46]=f32(s.age);hud[47]=f32(p.recovered);hud[48]=f32(s.fed)
    hud[49]=f32(s.loose)
    for i in 0..<33{hud[50+i]=f32(p.order[i]);hud[85+i]=f32(p.pack[i])}
    hud[119]=f32(field[target.id]&63);hud[120]=f32(int(editable(target.id)));hud[121]=f32(int(dig_hit))
    hud[122]=f32(s.island_drilled);hud[123]=f32(s.tendril_total);hud[124]=f32(s.torn);hud[125]=f32(p.recall)
    hud[126]=f32(a.timer);hud[127]=f32(a.travel);hud[128]=f32(a.links);hud[129]=f32(a.relics);hud[130]=f32(a.rescues)
    hud[131]=f32(a.smiles);hud[132]=f32(a.earned);hud[133]=f32(a.rush);hud[134]=f32(sky_choice())
    hud[135]=f32(int(a.caught));hud[136]=f32(int(a.active));hud[137]=f32(s.served_sky)
    hud[138]=f32(p.samples);hud[139]=f32(s.last);hud[140]=f32(s.bonus);hud[141]=f32(s.boon)
    hud[142]=f32(a.hint);hud[143]=f32(s.rapture);hud[144]=f32(int(protected_pack()))
    hud[145]=f32(p.placed);hud[146]=last_power;hud[147]=f32(last_action)
    hud[148]=f32(s.planet_cut-s.planet_drill);hud[149]=f32(p.swing)
    hud[150]=f32(s.charges[0]);hud[151]=f32(s.charges[1]);hud[152]=f32(s.charges[2]);hud[153]=f32(s.strip)
    hud[154]=f32(s.favorites);hud[155]=f32(s.island_total)
    hud[156]=f32(flight_lane());hud[157]=f32(a.lost)
    // Live anatomy and contact counters. The HUD only needs the number
    // of held blocks. The rest let a replay audit the full physics loop.
    carried:=0
    for i in 0..<s.charges[idx()] {
        bite:=&s.inputs[idx()][i]
        if bite.age>=catch_time(bite.kind) {carried+=1}
    }
    hud[158]=f32(carried);hud[159]=f32(workers())
    hud[160]=f32(crown_count());hud[161]=f32(rig.contacts);hud[162]=f32(rig.arrivals)
    hud[163]=f32(rig.approaches);hud[164]=rig.worst_contact;hud[165]=rig.worst_arrival
    hud[166]=f32(rig.bends);hud[167]=rig.face.open;hud[168]=rig.face.scale
    hud[169]=f32(totals[1]);hud[170]=f32(arm_count())
    if s.charges[idx()]>0{
        b:=&s.inputs[idx()][0]
        hud[171]=f32(b.tile);hud[172]=f32(b.kind);hud[173]=f32(b.age);hud[174]=f32(b.life)
        for j in 0..<3{hud[175+j]=b.origin[j];hud[178+j]=b.dest[j]}
    }else{for j in 171..<181{hud[j]=0}}
    for j in 0..<3{hud[181+j]=rig.face.mouth[j]}
    hud[184]=f32(rig.misses)
}
