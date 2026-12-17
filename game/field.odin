package shoggothcraft

// Integer cell centres in X/Z, lower face in Y. No world data crosses
// into the renderer until an edit has committed in this volume.
W :: 76
H :: 72
D :: 104
WH :: W*H
SIZE :: W*H*D
STEPS := [6]int{1,-1,W,-W,WH,-WH}
AXES := [6]I{{1,0,0},{-1,0,0},{0,1,0},{0,-1,0},{0,0,1},{0,0,-1}}
LOCKED :: u8(128)
NATURAL :: u8(64)
COVE_DATA: []u8 = #load("../maps/cove.cells")
GARDEN_DATA: []u8 = #load("../maps/garden.cells")
SKY_DATA: []u8 = #load("../maps/skies.cells")

field: ^[SIZE]u8
leases: [SIZE]i16
// Dense surface index with reverse links for constant-time removal.
surface:[90000]int
reverse:[SIZE]i32
visible:int
// Three byte-sized coordinates fit exactly in one float at these world
// sizes. The second carries material, normal and four samples of voxel AO.
#assert(W<256 && H<256 && D<256)
Face :: [2]f32
faces:[435000]Face
outward:[435000]Face
face_ids:[435000]int
where_face:[SIZE*6]int
n_faces,revision:int
uploaded,n_outward,version:int
last_camera:I
Hit :: struct {id:int, normal:I, distance:f32, at:V}
cell :: proc(v:I)->int {
    x:=v.x+38;y:=v.y+36;z:=v.z+36
    if x<1 || x>=W-1 || y<1 || y>=H-1 || z<1 || z>=D-1{return 0}
    return x+W*y+WH*z
}
address :: proc(id:int)->I{return {id%W-38,(id/W)%H-36,id/WH-36}}
base :: proc(id:int)->V{a:=address(id);return {f32(a.x),f32(a.y),f32(a.z)}}
center :: proc(id:int)->V{return base(id)+Y*0.5}
grid :: proc(a:V)->I{return {fl(a.x+0.5),fl(a.y),fl(a.z+0.5)}}
solid :: proc(a:I)->bool{return field[cell(a)]!=0}
safe :: proc(id:int,feet:V)->bool{
    delta:=center(id)-feet
    return abs(delta.x)>0.94 || abs(delta.z)>0.94 || delta.y>2.37 || delta.y< -0.69
}
exposed :: proc(id:int)->bool {
    for d in STEPS {if field[id+d]==0{return true}}
    return false
}
editable :: proc(id:int)->bool {
    return id!=0 && field[id]!=0 && (field[id]&LOCKED)==0
}
quarry :: proc(id:int)->bool {
    return (field[id]&NATURAL)!=0 && (field[id]&LOCKED)==0 && id/WH>=36
}
mineable :: proc(id:int)->bool {
    return editable(id) && (garden() || quarry(id))
}

trace :: proc(from,ray:V,reach:f32)->Hit {
    v:=grid(from)
    q:=from+V{0.5,0,0.5}
    step:I
    next,delta:V
    for j in 0..<3 {
        step[j]=1 if ray[j]>0 else -1
        if abs(ray[j])<0.000001 {
            delta[j]=10000;next[j]=10000
        } else {
            delta[j]=abs(1/ray[j])
            stop:=v[j]+(1 if ray[j]>0 else 0)
            next[j]=(f32(stop)-q[j])/ray[j]
        }
    }
    for _ in 0..<210 {
        j:=0
        if next.y<next.x {j=1}
        if next.z<next[j] {j=2}
        t:=next[j]
        if t>reach {break}
        v[j]+=step[j];next[j]+=delta[j]
        id:=cell(v)
        if field[id]!=0 {
            face:I;face[j]= -step[j]
            return {id,face,t,from+ray*t}
        }
    }
    return {}
}

ao_code :: proc(id,k:int)->int {
    front:=id+STEPS[k]
    u:=WH if k<2 else 1
    v:=WH if k>=2 && k<4 else W
    bits:=0
    for c in 0..<4 {
        a:=-u if c%2==0 else u
        b:=-v if c<2 else v
        ao:=int(field[front+a]!=0)+int(field[front+b]!=0)
        if ao==2 {ao=3} else if field[front+a+b]!=0 {ao+=1}
        bits |= ao << uint(2*c)
    }
    return bits
}
refresh :: proc(id:int){
    raw:=field[id]
    any_face:=false
    for k in 0..<6 {
        key:=id*6+k
        mark:=where_face[key]-1
        if raw!=0 && field[id+STEPS[k]]==0 {
            any_face=true
            if mark<0 {
                mark=n_faces
                n_faces+=1
                face_ids[mark]=key
                where_face[key]=mark+1
            }
            xyz:=id%W | ((id/W)%H)<<8 | (id/WH)<<16
            bits:=int(raw&63)+64*k+512*ao_code(id,k)
            faces[mark]={f32(xyz),f32(bits)}
        } else if mark>=0 {
            n_faces-=1
            faces[mark]=faces[n_faces]
            face_ids[mark]=face_ids[n_faces]
            where_face[face_ids[mark]]=mark+1
            where_face[key]=0
        }
    }
    m:=int(reverse[id])-1
    if m<0 && any_face {
        surface[visible]=id
        visible+=1;reverse[id]=i32(visible)
        if !sky() && mineable(id) && leases[id]==0{update_target(id,true)}
    } else if m>=0 && !any_face {
        update_target(id,false)
        visible-=1
        surface[m]=surface[visible]
        reverse[surface[m]]=i32(m+1)
        reverse[id]=0
    }
}
change :: proc(id:int,tile:u8){
    field[id]=tile
    for z in -1..=1 {for y in -1..=1 {for x in -1..=1 {
        m:=id+WH*z+W*y+x
        if m==id || field[m]!=0 {refresh(m)}
    }}}
    revision+=1
}
bind_area :: proc(){
    rig={}
    field=&s.mat[idx()]
    for k in 0..<n_faces {where_face[face_ids[k]]=0}
    for k in 0..<visible {reverse[surface[k]]=0}
    n_faces=0;visible=0
    available={};totals={}
    for id in 0..<SIZE {
        leases[id]=0
        if field[id]!=0 && exposed(id) {refresh(id)}
    }
    if !sky(){
        for i in 0..<workers(){
            tip:=&s.fleets[idx()][i]
            if tip.cell>0 {leases[tip.cell]=i16(i+1);update_target(tip.cell,false)}
        }
    }
    revision+=1
}
from_map :: proc(b:[]u8,i:int)->int{
    return cell({int(i8(b[i])),int(i8(b[i+1])),int(i8(b[i+2]))})
}
load_island :: proc(){
    m:=&s.mat[0]
    for i:=0;i<len(COVE_DATA);i+=4 {
        id:=from_map(COVE_DATA,i)
        t:=COVE_DATA[i+3]
        if t<64 {t|=NATURAL}
        if t&63==16 {t=16|LOCKED}
        // Give the near tree a high, walkable arch over the camera path.
        a:=address(id)
        if a.x>=5 && a.z<0 && a.y>=3 {id+=2*W}
        m[id]=t
    }
    for h in 3..=4 {m[cell({6,h,-2})]=7|NATURAL}
    // A basalt ledge under the walkway keeps the approach intact when the
    // mining front hits the last strata. The rest of the island can vanish.
    remaining:=0
    for v,i in m[:] {if v&NATURAL!=0 && i/WH>=36{remaining+=1}}
    for z in 0..<32 {for x in -18..=18 {
        id:=cell({x,-14,z})
        if remaining>16994 && m[id]&NATURAL!=0 {m[id]=16|LOCKED;remaining-=1}
    }}
    s.cove_left=remaining;s.island_total=remaining
}
deck :: proc(m:^[SIZE]u8,at:V) {
    a:=grid(at)
    for z in -4..=4 {for x in -17..=17 {
        if abs(x)+abs(z)>19 {continue}
        t:u8=17
        if abs(z)==4 || abs(x)==17 {t=18}
        if abs(x)%5==0 && abs(z)==4 {t=19}
        if z== -3 && abs(x)%4!=0 {t=24}
        m[cell(a+I{x,-1,z})]=t|LOCKED
    }}
}
load_planet :: proc(){
    if s.planet_loaded {return}
    m:=&s.mat[1]
    for i:=0;i<len(GARDEN_DATA);i+=4 {
        id:=from_map(GARDEN_DATA,i)
        m[id]=GARDEN_DATA[i+3]|NATURAL
    }
    deck(m,DECK)
    s.planet_loaded=true
}
load_sky :: proc(){
    m:=&s.mat[2]
    for &v in m[:] {v=0}
    deck(m,BRIDGE)
    a:=&s.sky
    for i in 0..<1023{
        row:=(a.layer*1023+i)*5
        id:=from_map(SKY_DATA,row)
        tile:=SKY_DATA[row+3]
        a.rock[i]={id,int(SKY_DATA[row+4]),tile}
        m[id]=tile|NATURAL
    }
    m[cell({8,0,5})]=19|LOCKED
    s.orbit_loaded=true
}
// Visibility of an axis-aligned voxel face can only change when the
// camera crosses a cell boundary. Turning does not invalidate the upload.
prepare_terrain :: proc(){
    cam:=grid(view)
    if last_camera==cam && uploaded==revision{return}
    last_camera=cam;uploaded=revision
    v:=cam+I{38,36,36}
    n_outward=0
    for j in 0..<n_faces{
        a:=faces[j]
        axis:=int(a[1])>>6 & 7
        pos:=(int(a[0])>>uint((axis/2)*8)) & 255
        delta:=v[axis/2]-pos
        if (axis&1==0 && delta<=0) || (axis&1!=0 && delta>=0){continue}
        outward[n_outward]=a
        n_outward+=1
    }
    version+=1
}
@(export)
terrain :: proc "c" ()->rawptr{return &outward}
@(export)
surface_version :: proc "c" ()->i32{return i32(version)}
@(export)
face_count :: proc "c" ()->i32{return i32(n_outward)}
