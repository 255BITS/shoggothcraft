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
// The lip is a continuous pair of muscle rings. Its centre is the same
// world-space point used by the physics engine for the final contact.
jaw_art :: proc(f:Pose,t:f32){
    u:=f.right;v:=f.up;w:=f.forward;r:=f.scale
    open:=f.open
    if open<0.025{return}
    pivot:=f.mouth
    rx:=r*(0.52+0.217*open)
    ry:=r*(0.084+0.39*open)
    round(pivot-w*r*0.18,u*rx*1.19,v*ry*1.18,w*r*0.167,0x42122f)
    round(pivot-w*r*0.114,u*rx*1.04,v*ry*1.06,w*r*0.108,0x130921)
    // A second ring, and a tongue just behind the lower teeth.
    round(pivot-v*ry*0.19,u*rx*0.63,v*ry*0.62,w*r*0.023,0x310d2b)
    round(pivot+w*r*0.013,u*rx*0.54,v*ry*0.518,w*r*0.024,0x0e061c)
    round(pivot-v*ry*0.66+w*r*0.037,u*rx*0.49,v*ry*(0.223+f.appetite*0.046),w*ry*0.083,0xb82961)
    ring0:Sweep
    for half in 0..<2{
        for k in 0..=SPINE{
            j:=k+half*SPINE
            angle:=f32(j)*TAU/(SPINE*2)
            x:=cos(angle);y:=sin(angle)
            bulge:=sin(angle*6+t*3.5)*0.044
            at:=pivot+u*x*rx+v*y*ry+w*r*0.058
            ring0.at[k]=at
            ring0.r[k]=r*(0.073+open*0.019)*(1+bulge)
            if k==SPINE || j%2!=0 && abs(y)<0.835{continue}
            seed:=gan(.Dentition,912,j)
            fang:=r*(0.112+0.057*seed.x+0.086*abs(y))*ease(open*2.3)
            if fang<0.009*r{continue}
            dir:=unit(u*(-x*0.62)+v*(-y))
            tooth:Sweep
            tooth.at[0]=at+w*r*0.056
            tooth.at[1]=tooth.at[0]+dir*fang*0.51+w*r*0.028
            tooth.at[2]=tooth.at[0]+dir*fang+w*r*(0.019+0.028*seed.y)
            tooth.r[0]=r*0.049;tooth.r[1]=r*0.037;tooth.r[2]=r*0.003
            sleeve(&tooth,2,3.1)
        }
        sleeve(&ring0,SPINE,1.2)
    }
}
pip :: proc(){
    growth=growth_level()
    t:=time
    if poster{
        growth=6;t*=0.32+0.68*motion
        face=pose(view,t,true,true)
    }else{face=between(rig.old,rig.face,partial)}
    f:=face
    size=f.scale;joy=f.joy;body=f.center
    if !in_view(body,size*3.3){return}
    u:=f.right;v:=f.up;w:=f.forward;r:=f.scale
    round(body,u*(r*1.051),v*(r*1.032),w*(r*0.916),0x281741,-2)
    n:=13 if poster else rig.roots
    for i in 0..<n{
        c:=&rig.mantle[i]
        preview:Chain
        if poster{c=&preview;crown(c,f,t,i,true,true)}
        paint:=0.245+0.184*f32(i%4)
        draw_chain(c,paint,1,true,i)
        end:=lerp(c.last[SPINE],c.x[SPINE],partial)
        if i%3==0 && growth>=3 {bud(end,r*0.076,i,false,false)}
        else{ball(end,r*0.029,0xf47d9e,-1)}
    }
    // Each new eye sprouts in its own socket between existing eyes.
    eyes:=min(23,6+growth)
    for i in 0..<eyes{
        g:=gan(.Gaze,16,i)
        a:=f32(i)*2.399963+0.31+0.04*g.x
        d:=u*cos(a)+v*sin(a)
        rr:=r*(0.142+0.031*g.y+0.012*sin(t*2+f32(i)))
        pos:=body+d*(r*(0.949+0.063*g.x+joy*0.052))+w*(0.37*r)
        ball(pos,rr*1.31,0x1b102e,-2)
        val:u32=ROSE if i%3!=1 else GOLD
        tiny:=cos(t*(1.17+g.x*0.28)+f32(i*5))
        if growth>10 && i%5==0 {
            round(pos+w*rr*0.81,u*rr,v*rr,w*rr*0.52,GOLD,-3)
        }else{
            round(pos+w*rr*0.68,u*rr,v*rr*(1-0.87*ease((tiny-0.965)*29)),w*rr*0.67,val,-4)
        }
    }
    jaw_art(f,t)
    // The cheerful mask slides up before the bite, then settles back
    // onto the jaw. Keep the same face through a whole rush of meals.
    open:=f.open
    mask:=body+w*r*(0.951+open*0.158)+v*r*(0.045+open*0.768)+u*r*(0.019*sin(t)+f.twist*open)
    mr:=r*(0.836-open*0.242)
    pitch:=0.028*sin(t*1.41)+open*0.093
    mv:=v*cos(pitch)-w*sin(pitch);mw:=cross(u,mv)
    round(mask-w*mr*0.065,u*mr*1.072,mv*mr*1.072,mw*mr*0.31,0x160d28)
    round(mask,u*mr,mv*mr,mw*mr*0.316,GOLD,-3)
    glow(mask+mw*mr*0.34,1.64*mr,0xff9539,0.1)
}
