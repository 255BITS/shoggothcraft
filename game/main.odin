package shoggothcraft

// Public interface between the deterministic game and a thin web host.
// Only contiguous numerical buffers cross the WebAssembly boundary.
import "core:math"

V :: [3]f32
I :: [3]int
X :: V{1,0,0}
Y :: V{0,1,0}
Z :: V{0,0,1}
TAU :: f32(6.283185307179586)
PI :: f32(3.141592653589793)
sin :: math.sin_f32
cos :: math.cos_f32
sqrt :: math.sqrt_f32
fl :: proc(x:f32)->int { return int(math.floor(x)) }
sat :: proc(x:f32)->f32{return clamp(x,0,1)}
ease :: proc(a:f32)->f32{x:=sat(a);return x*x*(3-2*x)}
lerp :: proc(a,b:V,t:f32)->V{return a+(b-a)*t}
dot :: proc(a,b:V)->f32{return a.x*b.x+a.y*b.y+a.z*b.z}
cross :: proc(a,b:V)->V{return {a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x}}
len2 :: proc(a:V)->f32{return dot(a,a)}
length :: proc(a:V)->f32{return sqrt(len2(a))}
unit :: proc(a:V)->V{return a / max(length(a),0.00001)}
rand :: proc(n:int)->f32{return f32(hash(u64(n))&0xffffff)/16777216}
smin :: proc(a,b:int)->int{return max(0,a-b)}
level :: proc(n:int)->int {
    l:=0
    for 1<<uint(l+1)<=n && l<27 {l+=1}
    return l
}

PRIMARY :: 1
SECONDARY :: 2
JUMP :: 4
SNEAK :: 8
DASH :: 16
PREV :: 32
NEXT :: 64
HOME :: 128
USE :: 256
NEST :: V{4,0,-4}
MOUTH :: V{4,1.6,-7.85}
START :: V{0,0,0}
DECK :: V{13,4,59}
BRIDGE :: V{12,0,26}
GAME_ID :: 0x50495001
MAX_BITE :: 88
MAX_FOOD :: 6144
MAX_WORK :: 1024

Source :: enum u8 {Gift, Pack, Hand, Tip, Wild, Orbit, Seed}
Bite :: struct {
    origin: V, // Original voxel centre or the player's offering point.
    dest: V,   // Current wrist, including during the approach.
    age, life, key, worker: int,
    tile: u8,
    kind: Source,
}
Tip :: struct {
    pos, prev, target: V,
    cell, age, duration, returning, gold: int,
}
Drop :: struct {
    pos,vel: V,
    tile:u8,
    age:int,
}
Rock :: struct {
    cell, wave: int,
    tile:u8,
}
Area :: enum {Cove, Garden, Sky}
Player :: struct {
    pos,vel: V,
    yaw,pitch:f32,
    grounded, surface:bool,
    mine_cell, progress, swing, cooldown, recall: int,
    gait:f32,
    sel:int,
    pack:[33]int,
    order:[33]u8,
    kinds:int,
    mined, recovered, placed, samples:int,
    drill, heat, streak, pulse, hold, trophy: int,
    seated:bool,
}
Cosmos :: struct {
    active, finished: bool,
    layer, round, lane, choice, outcome, endings:int,
    delay, travel, timer, want, taken, delivered, transit:int,
    earned, lost, relics, rescues, links, smiles, rush, hint:int,
    agenda:[4]int,
    caught:bool,
    rock:[1023]Rock,
    // Use five words of the 1.0 orbit scratch area. Keep the stored
    // layout stable for players who are already halfway across a sky.
    memory: [4]int,
    flight: int,
    reserved: [507]int,
    used:[1023]bool,
}
State :: struct {
    magic:u32,
    clock, age, frame:int,
    area:Area,
    p: Player,
    mat:[3][SIZE]u8,
    planet_loaded, orbit_loaded:bool,
    mass, credits, tech, gifts, fed, favorites, wish, want, misses, tastes, bonus, boon, season, weather:int,
    first, last, payment, flash, rapture, satisfied, feed_lock, raid, serial, meal:int,
    tipped, torn, bored, taken, sealed, planet_cut, planet_drill, planet_eaten, rank, ending:int,
    cove_left, island_total, island_drilled, strip, tendril_total, served_sky:int,
    fleets:[2][MAX_WORK]Tip,
    inputs:[3][MAX_FOOD]Bite,
    charges:[3]int,
    drops:[256]Drop,
    loose:int,
    sky: Cosmos,
    message,msg_time,aux,hint:int,
    seed:int,
}

s: State
p:^Player
hud:[384]f32
camera:[24]f32
sounds:[256]f32
n_sounds:int
old_pos:V
previous, edges, held, click_lock:int
target: Hit
focus_cell, focus_time, focus_id, aim_time:int
dig_point:V
dig_hit:bool
near:bool
last_power:f32
last_action:int
pitch_cap :: f32(1.52)
direction :: proc(yaw,pitch:f32)->V {
    cp:=cos(pitch)
    return {sin(yaw)*cp,sin(pitch),-cos(yaw)*cp}
}
eye :: proc()->V{return p.pos+Y*1.59}
look :: proc()->V{return direction(p.yaw,p.pitch)}
island :: proc()->bool{return s.area==.Cove}
garden :: proc()->bool{return s.area==.Garden}
sky :: proc()->bool{return s.area==.Sky}
idx :: proc()->int{return int(s.area)}
tips :: proc()->int {
    if s.tech<3 {return 0}
    return 1 << uint(s.tech-3+(0 if island() else s.rank))
}
unlocked :: proc()->bool{return s.tech==10 && (s.mass>=16384 || s.cove_left<=0 || s.orbit_loaded)}
price :: proc()->int{return 1<<uint(s.tech)}
afford :: proc()->bool{
    if s.tech==10 {return unlocked()}
    return s.credits>=price() && (s.tech!=2 || (s.gifts>=4 && p.mined>=16))
}
sound :: proc(kind:int, v:f32=1) {
    if n_sounds>=32 {return}
    i:=n_sounds*4
    k:=s.clock*17+kind*47+s.serial
    note:=gan(.Chord,k)
    sounds[i]=f32(kind);sounds[i+1]=v
    sounds[i+2]=note.x;sounds[i+3]=gan(.Pulse,k).y
    n_sounds+=1
}
note :: proc(msg:int, time:=60, num:=0) {
    s.message=msg;s.msg_time=time;s.aux=num
}
@(export)
boot :: proc "c" () -> i32 {
    context = {}
    if !neural_init(){return 0}
    reset()
    return 1
}
@(export)
state_ptr :: proc "c" ()->rawptr{return &s}
@(export)
state_size :: proc "c" ()->i32{return size_of(State)}
@(export)
info_ptr :: proc "c" ()->rawptr{return &hud}
@(export)
camera_ptr :: proc "c" ()->rawptr{return &camera}
@(export)
audio_ptr :: proc "c" ()->rawptr{return &sounds}
@(export)
consume_audio :: proc "c" ()->i32 {
    n:=n_sounds
    n_sounds=0
    return i32(n)
}

reset :: proc(){
    s={}
    s.magic=GAME_ID
    s.mass=1;s.wish=11;s.want=2;s.seed=5245
    p=&s.p;p.pitch= -0.067
    load_island()
    bind_area()
    old_pos=p.pos
    n_sounds=0
    held=0;edges=0;click_lock=0
    hud[0]=f32(s.island_total);hud[1]=f32(n_faces)
    hud[2]=f32(field[cell({0,1,-3})]);hud[3]=f32(visible)
}
