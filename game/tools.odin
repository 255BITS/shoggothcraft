package shoggothcraft

formation :: proc(i,count:int)->V{
    // Use the same eyes for the smile that survives the planet.
    r:=f32(i)/f32(count)
    loc:V
    if r<0.48{
        a:=TAU*r/0.48
        loc={cos(a)*24,sin(a)*24,0}
    }else if r<0.74 {
        b:=(r-0.48)/0.26
        a:=b*TAU*2
        loc={(-8 if b<0.5 else 8)+2.4*cos(a),6+4.3*sin(a),0}
    }else{
        z:=((r-0.74)/0.26-0.5)*2
        loc={z*15,-13+8*z*z,0}
    }
    n:=gan(.Swarm,3111,i)
    return loc+V{n.x,n.y,sin(f32(i)+time)}*1.1
}
cutters :: proc(){
    n:=tips()
    if garden() && s.ending>0 || sky() && s.sky.outcome!=0 {
        // The arms unfurl into one final expression after the last bite.
        fold:=ease(f32(s.ending)/81)
        if sky() {fold=ease(f32(s.sky.timer)/86)}
        for i in 0..<n{
            goal:=formation(i,n)
            if sky() && s.sky.outcome==1{
                g:=gan(.Bloom,177,i)
                goal=V{8,5.7,4.1}+V{g.x*4.1,g.y*3.74,2.6*sin(f32(i)+time*0.2)}
            }else if sky(){goal=goal*0.39+V{8,1.6,3.2}}
            at:=lerp(body,goal,fold)
            radius:f32=(0.41 if garden() else 0.165)*fold
            if sky() && s.sky.outcome==1 {
                if i%3==0 {glow(at,0.52,MINT,fold*0.55)}
                radius*=1-0.98*ease(f32(s.sky.timer)/93)
            }
            if radius>0.016{bud(at,radius,i,true,false)}
        }
    }
    if sky() && s.sky.round==10 && s.sky.layer==8 && s.sky.outcome==1 {
        growth0:=ease(f32(s.sky.timer)/90)
        cube(V{8,0.8,6},0.55+growth0*1.12,6)
        tube({8,0.8,6},{8,0.81+growth0*6,6},0.35*growth0,0x66c579)
        for i in 0..<9 {
            if (s.sky.relics&(1<<uint(i)))==0 {continue}
            a:=f32(i)*2.4
            at:=V{8,0.8,6}+V{cos(a)*2.43,4.6+sin(a)*1.14,sin(a)*2.33}*growth0
            cube(at,growth0*0.34,11+i%5,time*0.6+f32(i))
            glow(at,1.73,GOLD,0.44*growth0)
        }
        for i in 0..<7 {
            a:=f32(i)*2.4
            cube(V{8,0.8,6}+V{cos(a)*1.3,6+sin(a)*1.14,sin(a)*1.3}*growth0,growth0*1.03,8)
        }
    }
}
tool :: proc(){
    if near || sky() && s.sky.round==10 {return}
    u:=rightward;v:=upward;f:=front
    swing:=sin(f32(p.swing)*PI/7)
    motion0:=0.024*sin(p.gait)*motion
    kick:=sat((f32(p.pulse)-partial)*0.2)
    // The rig is anchored in the lower right in view space. Its separation
    // from the reticle scales with both aspect and field of view.
    base0:=view+f*0.99+u*(lens*min(ratio*0.61,0.91))-v*(lens*0.78-motion0)
    if island() && p.drill==0 {
        at:=base0+u*0.18+f*0.08-v*(0.235+0.04*swing)-u*(0.32*swing)
        blade:=unit(v*(1-0.42*swing)-u*0.37+f*(0.20+1.04*swing))
        wide:=unit(cross(blade,f))
        w:=cross(wide,blade)
        end:=at+blade*0.43
        box(at,wide*0.034,blade*0.41,w*0.036,0x794536)
        for j in 0..<6{
            loc:=at+blade*(f32(j)*0.081-0.15)
            box(loc,wide*0.04,blade*0.016,w*0.041,0xe89844 if j==5 else 0x47263b)
        }
        t:u32=0x86ebef if s.tech<3 else (0xe596f9 if s.tech<6 else GOLD)
        box(end,wide*0.202,blade*0.051,w*0.056,0x29213c)
        box(end+blade*0.034,wide*0.185,blade*0.04,w*0.059,t)
        for k in 0..<2{
            for j in 0..<3{
                b:=end+wide*(f32(k*2-1)*(0.183+f32(j)*0.043))-blade*(f32(j*j)*0.022)
                box(b,wide*0.039,blade*0.051,w*0.046,t)
                box(b-blade*0.045,wide*0.039,blade*0.025,w*0.047,0x493951)
            }
        }
        box(end,wide*0.062,blade*0.081,w*0.067,0xcc7331)
        box(end,wide*0.032,blade*0.039,w*0.073,0xffdb77,-1)
        if p.sel!=0 {cube(base0-u*0.16,0.128,p.sel,time*0.42)}
        if target.id!=0 && !near {
            c:=center(target.id)
            for k in 0..<3{
                a,b,d:=X,Y,Z
                if k==1 {a,b,d=Y,Z,X}
                if k==2 {a,b,d=Z,X,Y}
                for side in 0..<4{
                    corner:=c+b*(0.503* f32(2*(side%2)-1))+d*(0.503*f32(2*(side/2)-1))
                    tube(corner-a*0.503,corner+a*0.503,0.006,0xd2f8ff if editable(target.id) else 0xcf7991,-1)
                }
            }
            if p.progress>0 {
                face:=target.at-unit(target.at-view)*0.024
                for k in 0..<p.progress+2{
                    a:=f32(k)*2.39
                    dir:=u*cos(a)+v*sin(a)
                    e:=face+dir*(0.08+0.24*f32(p.progress)/f32(pick_speed()))
                    tube(face,e,0.012,0x211831)
                }
            }
        }
        return
    }
    if p.drill==0{return}
    hot:=ease(f32(p.heat)/18)
    power:=f32(s.tech-3+s.rank)/10
    charged:=p.streak==3
    tone:u32=0x7cf3ff if s.tech<=4 else (0xff9c56 if s.tech<7 else 0xf89eff)
    if charged {tone=0x6affd5}
    at:=base0-v*(0.074+0.051*kick)+u*(0.082*power)-f*0.048*kick
    d:=unit(f-u*0.45+v*0.38)
    h:=unit(cross(d,v))
    z:=cross(h,d)
    r:=0.108+0.096*power
    last:=at-d*0.33
    for j in 0..<8 {
        loc:=at+d*(0.046*f32(j)-0.29)
        tube(last,loc,r*(1.01+0.06*sin(time*4+f32(j))),0x311e51,-2)
        if j%2==0 {tube(loc,loc+d*0.027,r*1.08,tone if j/2<p.streak else 0x9b679e,-1)}
        last=loc
    }
    if s.tech>=5{
        pos:=at-v*0.022-d*0.13+v*r*0.82-u*r*0.53
        orb:=r*0.51
        ball(pos,orb*1.24,INK)
        round(pos-f*0.039,u*orb,v*orb,-f*(orb*0.64),tone,-4)
    }
    ball(at-d*0.24,r*1.04,0x351d4b,-2)
    round(at-d*0.316,u*r*0.61,v*r*0.59,-f*r*0.72,tone,-4)
    n:=3+(s.tech-3+s.rank)/2
    for i in 0..<n{
        g:=gan(.Dentition,662,i)
        theta:=f32(i)*TAU/f32(n)+time*(1.2+power)*hot
        radial:=h*cos(theta)+z*sin(theta)
        first:=at+radial*r
        mid:=at+d*0.19+radial*r*(1.24+hot*0.36+0.15*g.x)
        tip:=at+d*(0.36+0.24*power+0.06*g.y)+radial*r*(0.55+kick*0.66)
        tube(first,mid,0.042+0.018*power,0x653783,-2)
        ball(mid,0.052,tone,-1)
        tube(mid,tip,0.03,TOOTH)
    }
    tip:=at+d*0.35
    ball(tip,0.054+0.04*kick,tone,-1)
    glow(tip,0.41,tone,0.55)
    if !dig_hit {return}
    if p.pulse>0 {
        hit:=dig_point-front*0.15
        a:=(1-kick+0.26)*(0.71+power*1.5)
        ring(hit,u*a,v*a,0.035,tone,-1,18)
        glow(hit,1.8+power*1.7,tone,0.76*kick)
    }
}
