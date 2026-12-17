package shoggothcraft

// Growth is accounted on arrival. There is no exchange counter for mining.
JAW := [11]int{0,0,0,1,2,4,6,9,13,18,25}
RANGE := [11]int{0,0,0,13,16,19,23,27,32,39,54}
PERIOD := [11]int{9,9,9,9,8,7,7,6,6,5,5}
RANK_JAW := [4]int{25,30,36,44}
RANK_NEED := [4]int{4096,16384,32768,0}
BEAT := [11]int{44,44,40,32,24,16,10,6,4,2,1}
reach :: proc()->f32 {
    return min(86,5.3+0.33*f32(int(1)<<uint(min(8,max(0,level(s.mass)-2)))))
}
jaw :: proc()->int {
    if island() {return JAW[s.tech]}
    return RANK_JAW[s.rank]
}
width :: proc()->int{
    size:=1+int(f32(max(0,jaw()-1))*ease(f32(p.heat)/20)+0.5)
    return size*(2 if p.streak==3 else 1)
}
room :: proc()->bool {return s.charges[idx()]<MAX_FOOD}
source_body :: proc()->V {
    if garden() {return {40.1,9.0,-8.2}}
    if sky() {return {17.6,5.2,-4}}
    return MOUTH
}
send :: proc(tile:u8,kind:Source,origin:V,worker:int) {
    if !room(){return}
    s.serial+=1
    d:=length(origin-source_body())
    k:=s.serial*43+int(tile)
    reach_time:=condition(.Reach,min(3,level(s.mass)/3),k)
    pull:=condition(.Pull,min(3,level(s.mass)/3),k)
    grip:=gan(.Grip,k)
    span:=int(19+min(19,d*0.45)+2*reach_time-3*pull+2*grip.x)
    if garden(){span=20+int(2*grip.y-2*pull)}
    if sky(){span=26+int(2*pull)}
    if kind==.Seed{span=38}
    if kind==.Gift && s.gifts<4{span=21+int(3*grip.y)}
    if kind==.Hand {span=max(14,span-4)}
    a:=idx()
    b:=&s.inputs[a][s.charges[a]]
    b^=Bite{origin,origin,0,max(12,span)+catch_time(kind),k,worker,tile,kind}
    init_load(s.charges[a],b)
    if on_arm(b) {s.fleets[a][worker].returning+=1}
    s.charges[a]+=1
}
want_next :: proc(){
    if s.fed<4 {s.wish=12;s.want=2;return}
    menu:=[4]int{11,12,10,13}
    if s.fed>=12 {menu[2]=1}
    if s.fed>=32 {menu[1]=9;menu[2]=6}
    if s.fed>=64 {menu={15,12,1,14}}
    favorite:=[4]int{}
    for i in 0..<6 {favorite[(s.tastes>>uint(i*2))&3]+=1}
    most:=0
    for j in 1..<4 {if favorite[j]>favorite[most] {most=j}}
    k:=group(condition(.Appetite,most,s.fed+17*s.tastes))
    if menu[k]==s.wish {k=(k+1)%4}
    s.wish=menu[k]
    demand:=gan(.Charter,s.fed+s.tastes)
    s.want=1<<uint(clamp(1+int((demand.x+1)*1.5),1,clamp(level(s.mass)/2,1,3)))
    s.misses=0
}
digest :: proc(b:^Bite){
    if b.kind==.Seed{sound(5);return}
    if sky(){s.sky.delivered+=1;return}
    prior:=level(s.mass)
    happy:=int(b.tile)==s.wish
    if b.kind==.Gift {s.gifts+=1}
    if b.kind==.Tip {s.tendril_total+=1}
    if b.kind==.Wild {s.torn+=1}
    if b.kind==.Hand {s.bored+=1}
    if b.kind==.Pack {s.strip+=1}
    if garden(){s.planet_eaten+=1}
    s.fed+=1;s.last=int(b.tile)
    s.mass+=1+int(happy);s.favorites+=int(happy)
    s.tastes=((s.tastes<<2)|(s.last%4))&4095
    s.meal=b.key
    if happy {
        s.boon=group(condition(.Instinct,clamp(prior/3,0,3),b.key))
        s.bonus=min(278,s.bonus/2+94+int(38*gan(.Charter,b.key).y))
    }
    if happy || s.fed<=4{s.want-=1;s.misses=0}else{s.misses+=1}
    if s.want<=0 || s.misses>=4+min(8,prior){want_next()}
    after:=level(s.mass)
    payoff:=(1<<uint(after))-(1<<uint(prior))
    if payoff>0{
        s.credits+=payoff;s.payment=payoff;s.flash=50
        s.weather=group(gan(.Weather,b.key).x);s.season=98
        sound(6,0.95)
    }
    if s.rapture<6 || b.kind==.Gift || payoff>0 {
        intensity:=clamp(int(happy)+int(payoff>0)+int(s.gifts>3),0,3)
        joy:=condition(.Rapture,intensity,b.key)
        s.rapture=13+3*intensity+int(6*joy)
        if b.kind==.Gift || after<6 || payoff>0 || s.clock%6==0 {
            sound(5,0.67+0.33*joy)
        }
    }
    if s.gifts==4 && b.kind==.Gift {note(6,67)}
}
deliver :: proc(){
    a:=idx()
    n:=0
    for i in 0..<s.charges[a] {
        b:=&s.inputs[a][i];b.age+=1
        if carry(i,b) {
            digest(b)
        }else{
            if n!=i {s.inputs[a][n]=b^; loads[n]=loads[i]}
            n+=1
        }
    }
    s.charges[a]=n
    if garden() && s.planet_eaten==65536 {
        s.ending+=1
        if s.ending==1 {sound(13);note(15,64)}
        if s.ending==67 {note(16,84)}
    }
}
offering :: proc(manual:bool)->u8 {
    if manual && p.sel!=0 && p.pack[p.sel]>0{return u8(p.sel)}
    mode:=group(condition(.Forage,min(3,s.fed/6),s.serial+s.tastes))
    high:=-1
    chosen:u8
    for i in 0..<p.kinds {
        t:=p.order[i]
        n:=min(64,p.pack[t])
        score:=1+128*int(int(t)==s.wish)
        if !manual{
            switch mode{
            case 0:score+=n
            case 1:score=n*2+int(int(t)==s.wish)
            case 2:score=n+128*int(int(t)==p.sel)+64*int(int(t)==s.wish)
            case 3:score=65-n
            }
        }
        if score>high {high=score;chosen=t}
    }
    return chosen
}
offer :: proc(manual:bool){
    if s.feed_lock>0 || !room() || (s.gifts<4 && s.charges[0]>0){return}
    if !manual && (s.gifts<4 || s.raid>0 || length(eye()-MOUTH)>reach() || protected_pack()){return}
    t:=offering(manual)
    if t==0 || !spend(t) {
        if manual {note(2,38);sound(11)}
        return
    }
    from:=eye()+look()*1.69+unit(cross(look(),Y))*0.728-Y*0.284
    send(t,.Gift if manual else .Pack,from,0)
    pull:=condition(.Pull,min(3,s.fed/6),s.serial)
    s.raid=max(1,int(f32(BEAT[min(10,level(s.mass))])*(0.96-0.17*pull)))
    if s.bonus>0 && s.boon==3 {s.raid=max(1,s.raid/2)}
    if manual {
        s.feed_lock=27 if s.gifts<4 else 6
        p.swing=6
    }
    if manual || s.raid>=10 {sound(4)}
}
grow :: proc(){
    if garden(){
        if s.rank>=3{return}
        need:=RANK_NEED[s.rank]
        if s.planet_eaten>=need && s.credits>=need/2{
            s.credits-=need/2;s.rank+=1;s.rapture=32
            note(10,57,tips());sound(7)
        }else{note(9,55,need);sound(11)}
        return
    }
    if !afford(){
        note(3 if s.tech==2 && (p.mined<16 || s.gifts<4) else (4 if s.tech>=10 else 1),55)
        sound(11);return
    }
    if s.tech==10{travel(.Sky);return}
    s.credits-=price()
    s.tech+=1;s.rapture=29
    note(7,60,s.tech);sound(7)
}
