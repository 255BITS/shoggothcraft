package shoggothcraft

// Continuous tapered 3D sleeves. Adjacent rings share positions and
// tangent frames. One strip batch replaces the old joint sphere piles.
skin: [20000][24]f32
segments:int
Sweep :: struct {
    at: [SPINE+1]V,
    r: [SPINE+1]f32,
}
in_view :: proc(p0:V,r:f32)->bool{
    d:=p0-view
    depth:=dot(d,front)
    if depth+r<0.05{return false}
    edge:=max(0,depth+r)*lens
    return abs(dot(d,upward))<=edge+r && abs(dot(d,rightward))<=edge*ratio+r
}
sleeve :: proc(g:^Sweep,n:int,paint:f32){
    if n<=0 || segments+n>len(skin){return}
    axis:=unit(g.at[1]-g.at[0])
    if len2(axis)<0.01{axis=upward}
    across:=cross(front,axis)
    if len2(across)<0.0001 {across=cross(upward,axis)}
    across=unit(across)
    normal:=cross(axis,across)
    for j in 1..=n {
        a:=g.at[j-1];b:=g.at[j]
        d:=b-a
        after:=g.at[min(j+1,n)]-b
        tangent:=unit(unit(d)+unit(after))
        if len2(tangent)<0.01 {tangent=axis}
        // Parallel transport keeps the suckers on one side through bends.
        next:=across-tangent*dot(tangent,across)
        if len2(next)<0.001 {next=cross(normal,tangent)}
        next=unit(next)
        end:=cross(tangent,next)
        r0:=g.r[j-1];r1:=g.r[j]
        if len2(d)>0.0000005 && in_view((a+b)*0.5,max(r0,r1)+0.5*length(d)){
            skin[segments]={a.x,a.y,a.z,r0,b.x,b.y,b.z,r1,
                            across.x,across.y,across.z,paint,normal.x,normal.y,normal.z,f32(j-1)/f32(n),
                            next.x,next.y,next.z,paint,end.x,end.y,end.z,f32(j)/f32(n)}
            segments+=1
        }
        across=next;normal=end;axis=tangent
    }
}
draw_chain :: proc(c:^Chain,paint,span:f32,detail:bool,key:int){
    g:Sweep
    for j in 0..=SPINE {
        g.at[j]=lerp(c.last[j],c.x[j],partial)
        g.r[j]=c.width[j]*span
    }
    // Keep the free, unloaded curls soft through sharp reversals.
    // This only filters the ornamental crown, never a gripping end.
    raw:=g.at
    for j in 1..<SPINE {
        g.at[j]=lerp(raw[j],(raw[j-1]+raw[j+1])*0.5,0.37+0.29*(1-motion))
    }
    sleeve(&g,SPINE,paint)
    if !detail {return}
    for j:=4;j<=13;j+=3{
        at:=g.at[j]
        r:=g.r[j]
        // Pairs of soft pink pads turn with the flesh.
        if !in_view(at,r*2) || r*r<0.000071*len2(view-at){continue}
        aim:=unit(view-at)
        fingertip:=at+aim*r*0.86
        ball(fingertip,r*0.52,0xcd568b if key%2==0 else 0xbc6095,-2)
        ball(fingertip+aim*(r*0.39),r*0.243,0x621746)
    }
}
