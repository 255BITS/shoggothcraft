package shoggothcraft

// Anatomy is built in a local frame looking toward the player. The mask
// slides away from the jaw during a feeding response. No sprite warping.
INK :: 0x211437
PULP :: 0xad345e
VIOLET :: 0x583580
GOLD :: 0xffbd31
MINT :: 0x62ffe1
ROSE :: 0xff7598
TOOTH :: 0xffe9bc
tip_color :: proc(i:int)->u32{return 0x47326a if i%3==0 else (0x382455 if i%3==1 else 0x5f3b77)}
worm :: proc(t:f32,j:int)->f32{
    x:=abs(t*1.78)
    n:=int(x)%48
    a:=min(n,48-n)
    b:=min((n+1)%48,48-((n+1)%48))
    w:=x-f32(int(x))
    return sin(0.001*(f32(TRACE[a][j%16])*(1-w)+f32(TRACE[b][j%16])*w))
}
bud :: proc(at:V,r:f32,i:int,lit:bool,full:bool){
    if dot(front,at-view)<0 || length(at-view)<r*1.2{return}
    f:=unit(view-at)
    u:=unit(cross(Y,f));v:=cross(f,u)
    b:=gan(.Gaze,123,i)
    phase:=time*(2+0.27*b.y)+b.x*14
    blink:=1-0.87*ease((sin(phase*0.55)-0.971)*34)
    if full{
        ball(at,r*1.16,INK,-2)
        offset:=u*(r*0.09*sin(phase))+v*(r*0.07*b.y)
        round(at+f*(0.63*r)+offset,u*r,v*(r*blink),f*(0.78*r),GOLD if lit else ROSE,-4)
        for k in 0..<2{
            dir:=u*(1 if k==0 else -1)
            joint:=at+dir*r*(1.16+0.15*sin(phase))-v*r*0.93
            tube(at+dir*r*0.5,joint,r*0.21,0xa04689,-2)
            tube(joint,at+dir*r*0.67-v*r*1.48+f*r*0.55,r*0.105,TOOTH)
        }
    }else{
        round(at,u*r,v*r*blink,f*r,GOLD if lit else 0xff8797,-4)
    }
    if lit || i<12 {glow(at+f*r,r*3.8,GOLD if lit else 0xf85093,0.28)}
}
pip :: proc(){
    growth=level(s.mass)
    joy=ease(f32(s.rapture)/17)
    anger=0
    if poster {growth=6;joy=0.10+0.09*sin(time*1.3)}
    if !island() && !poster {growth=14+s.rank}
    t:=time*(0.32+0.68*motion)
    pulse:=gan(.Pulse,47,s.meal)
    breath:=0.028*sin(2.35*t+pulse.y)+0.013*sin(t*5.1)
    tremor:=motion*joy*(0.04+0.03*pulse.x)
    body=source_body()
    size=0.87+0.109*f32(growth)
    if island(){
        body.y+=(size-0.87)*0.53+sin(t*1.9)*0.071
        if !poster {body.z-=max(0,2.65+2.11*(size-0.87)-length(view-body))}
    }
    if garden(){size=7.8+4.1*f32(s.planet_eaten)/65536}
    if sky(){size=5.7+f32(s.sky.layer)*0.24}
    if poster{body=MOUTH+Y*0.82;size=1.66}
    size*=1+breath+0.079*joy
    if sky() && s.sky.outcome==1 && !poster{size*=1-0.87*ease(f32(s.sky.timer)/96)}
    if sky() && s.sky.outcome==2 && !poster{
        arrive:=ease(f32(s.sky.timer)/81)
        body=lerp(body,V{8,0.27,4.8},arrive)
        size+=(5.93+0.19*sin(2.3*t)-size)*arrive
        joy=max(joy,0.58*arrive)
    }
    if dot(front,body-view)< -size*3.95{return}
    w:=unit(view-body)
    u0:=unit(cross(Y,w));v0:=cross(w,u0)
    roll:=-0.077+0.088*sin(t*1.18)+tremor*sin(t*21)
    if poster {roll=0.122+0.045*sin(t)}
    u:=u0*cos(roll)+v0*sin(roll);v:=cross(w,u)
    r:=size
    body+=u*(r*tremor*sin(t*17))+v*(r*tremor*cos(t*14))
    // Violet-black mantle and individually flexed limbs. The crawling bend
    // uses the measured worm trace in addition to the trained Writhe model.
    round(body,u*(r*1.05),v*(r*1.015),w*(r*0.91),0x291949,-2)
    n:=min(24,8+growth)
    if poster {n=13}
    for i in 0..<n{
        curl:=gan(.Tendril,42,i)
        fold:=gan(.Writhe,39,i)
        root:=gan(.Roots,196,i)
        a:=f32(i)/f32(n)*TAU+root.x*0.13+0.12*sin(t*0.51+f32(i))
        outward:=u*cos(a)+v*sin(a)
        tangent:=cross(w,outward)
        d:=r*(1.16+0.33*root.y+0.23*curl.y)
        if poster{d*=1.12}
        heaviness:=0.84+0.21*fold.x
        last:=body+outward*(r*0.51)
        clock:=t*(0.95+fold.y*0.28+joy*0.46)+f32(i)*7.37
        part:=tip_color(i)
        if i%5==0 {part=0x78407c}
        for k in 1..=15 {
            q:=f32(k)/15
            angle:=q*(4.7+curl.x*1.05)+clock
            sway:=sin(angle)*0.53+sin(angle*1.6+root.x)*0.19+0.23*worm(clock,k)
            radial:=r*0.51+d*q*(1.24-0.16*q)+r*joy*0.28*q
            loc:=body+outward*radial+tangent*(r*q*sway)+w*(r*(0.16+q*(0.37*sin(angle+1.7)+fold.y*0.27)))
            loc+=outward*(r*q*q*q*0.215*cos(1.6*angle))
            if island() {loc.y=max(0.09,loc.y)}
            radius:=r*(0.22*(1-q)+0.021)*heaviness*(1+0.13*sin(14*q-clock*2.25))
            tube(last,loc,radius,part,-2)
            if k<14 {ball(loc,radius*0.98,part,-2)}
            if k%3==0 && k<14 {
                bump:=loc+w*radius*0.88
                ball(bump,radius*(0.55 if k<10 else 0.37),0xbc5995 if i%2==0 else 0x935893,-2)
                if (i+k)%7==0 {ball(bump+w*radius*0.30,radius*0.24,ROSE,-1)}
            }
            last=loc
        }
        if i%3==0 && growth>=3 {bud(last,r*0.074,i,i%2==0,false)}
        else{ball(last,r*0.026,0xff8fb3,-1)}
    }
    // Satellite eyes rim the mask. In later skies they learn to smile too.
    eyes:=min(24,6+growth)
    for i in 0..<eyes{
        a:=(f32(i)+0.2)*TAU/f32(eyes)
        g:=gan(.Gaze,16,i)
        d:=u*cos(a)+v*sin(a)
        rr:=r*(0.146+0.038*g.y+0.021*sin(t*2+f32(i)))
        pos:=body+d*(r*(0.99+0.095*g.x+joy*0.115))+w*(0.29*r)
        ball(pos,rr*1.28,0x241636,-2)
        val:u32=ROSE if i%3!=1 else GOLD
        tiny:=cos(t*(1.17+g.x*0.28)+f32(i*5))
        if growth>9 && i%4==0 {
            round(pos+w*rr*0.81,u*rr,v*rr,w*rr*0.52,GOLD,-3)
        }else{
            round(pos+w*rr*0.68,u*rr,v*rr*(1-0.87*ease((tiny-0.965)*29)),w*rr*0.67,val,-4)
        }
    }
    // The grin rides up to uncover a second, contracting mouth.
    appetite:=gan(.Gullet,s.meal)
    open:=sat(joy*1.22+f32(max(0,growth-5))*0.053+0.028*sin(2*t))
    if garden() && s.ending>58 {open=0}
    if poster {open=0.32+0.1*sin(t*1.47)}
    pivot:=body-v*r*0.24+w*r*0.69
    if open>0.045 {
        round(pivot,u*r*0.85,v*r*(0.48+0.21*open),w*r*0.32,0x4c102f)
        round(pivot+w*r*0.18,u*r*0.79,v*r*(0.43+0.22*open),w*r*0.245,0x170c29)
        for j in 0..<24{
            theta:=f32(j)*TAU/24
            tooth:=gan(.Dentition,912,j)
            rim:=pivot+u*(r*0.754*cos(theta))+v*(r*(0.48+0.151*open)*sin(theta))+w*r*0.181
            inside:=unit(pivot-rim+w*r*0.2)
            ball(rim,0.101*r,0xc03e6b)
            base:=rim+w*r*0.05
            end:=base+inside*(r*(0.162+0.068*tooth.x))+w*(r*(0.06+tooth.y*0.033))
            tube(base,lerp(base,end,0.61),0.052*r,TOOTH)
            tube(lerp(base,end,0.58),end,0.03*r,0xfff3d1)
        }
        round(pivot+w*r*0.437-v*r*0.26,u*r*0.36,v*r*(0.139+appetite.x*0.04),w*r*0.08,0xd14b7d)
    }
    g:=gan(.Reflex,s.meal)
    mask:=body+w*r*(0.93+open*0.19)+v*r*(0.06+open*0.80)+u*r*(0.032*sin(t)+0.122*g.x*open)
    mr:=r*(0.837-open*0.24)
    b:=0.032*sin(t*1.41)+open*(0.115+0.06*g.y)
    mv:=v*cos(b)-w*sin(b);mw:=cross(u,mv)
    round(mask-w*mr*0.065,u*mr*1.07,mv*mr*1.07,mw*mr*0.31,0x160d28)
    round(mask,u*mr,mv*mr,mw*mr*0.316,GOLD,-3)
    glow(mask+mw*mr*0.34,1.64*mr,0xff9539,0.12)
}
