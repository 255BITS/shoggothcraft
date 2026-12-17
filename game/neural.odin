package shoggothcraft

// ParticleGAN generators. Each learned two-dimensional prior feeds three
// affine layers with LeakyReLU hidden units. Evaluate once per page load.
Net :: enum { Geode, Charter, Weather, Chord, Vortex, Lattice, Aurora, Appetite, Instinct, Tendril, Gaze, Resonance, Reflex, Dentition, Pulse, Roots, Rapture, Bloom, Vein, Prospector, Writhe, Approval, Nursery, Rift, Reach, Grip, Pull, Forage, Fracture, Swarm, Gullet, Eclipse }
PRIOR :: 1536
Weights :: struct {
    magic: [4]u8,
    width, rows: u16,
    prior: [PRIOR][2]f32,
    a: [32][2]f32, ab: [32]f32,
    b: [32][32]f32, bb: [32]f32,
    c: [2][32]f32, cb: [2]f32,
}

Samples :: struct {
    point: [PRIOR][2]f32,
    bin: [4][PRIOR]u16,
    counts: [4]int,
}
samples: [Net]Samples
loaded: bool

model_file :: proc(n: Net) -> []u8 {
    switch n {
    case .Geode: return #load("../models/geode.pgn")
    case .Charter: return #load("../models/charter.pgn")
    case .Weather: return #load("../models/weather.pgn")
    case .Chord: return #load("../models/chord.pgn")
    case .Vortex: return #load("../models/vortex.pgn")
    case .Lattice: return #load("../models/lattice.pgn")
    case .Aurora: return #load("../models/aurora.pgn")
    case .Appetite: return #load("../models/appetite.pgn")
    case .Instinct: return #load("../models/instinct.pgn")
    case .Tendril: return #load("../models/tendril.pgn")
    case .Gaze: return #load("../models/gaze.pgn")
    case .Resonance: return #load("../models/resonance.pgn")
    case .Reflex: return #load("../models/reflex.pgn")
    case .Dentition: return #load("../models/dentition.pgn")
    case .Pulse: return #load("../models/pulse.pgn")
    case .Roots: return #load("../models/roots.pgn")
    case .Rapture: return #load("../models/rapture.pgn")
    case .Bloom: return #load("../models/bloom.pgn")
    case .Vein: return #load("../models/vein.pgn")
    case .Prospector: return #load("../models/prospector.pgn")
    case .Writhe: return #load("../models/writhe.pgn")
    case .Approval: return #load("../models/approval.pgn")
    case .Nursery: return #load("../models/nursery.pgn")
    case .Rift: return #load("../models/rift.pgn")
    case .Reach: return #load("../models/reach.pgn")
    case .Grip: return #load("../models/grip.pgn")
    case .Pull: return #load("../models/pull.pgn")
    case .Forage: return #load("../models/forage.pgn")
    case .Fracture: return #load("../models/fracture.pgn")
    case .Swarm: return #load("../models/swarm.pgn")
    case .Gullet: return #load("../models/gullet.pgn")
    case .Eclipse: return #load("../models/eclipse.pgn")
    }
    return nil
}
hash :: proc(x0: u64) -> u64 {
    x := x0 + 0x9e3779b97f4a7c15
    x = (x ~ (x >> 30)) * 0xbf58476d1ce4e5b9
    x = (x ~ (x >> 27)) * 0x94d049bb133111eb
    return x ~ (x >> 31)
}
group :: proc(v: f32) -> int { return clamp(int(v*1.6666666+2),0,3) }
neural_init :: proc() -> bool {
    if loaded {return true}
    for n in Net {
        blob := model_file(n)
        if len(blob) != size_of(Weights) {return false}
        w := cast(^Weights)raw_data(blob)
        if w.width != 32 || w.rows != PRIOR || w.magic != ([4]u8{'P','G','N','1'}) {return false}
        model := &samples[n]
        for p in 0..<PRIOR {
            x := w.prior[p]
            a, b := w.ab, w.bb
            for r in 0..<32 {
                a[r] += x[0]*w.a[r][0]
                a[r] += x[1]*w.a[r][1]
                if a[r] < 0 {a[r] *= 0.2}
            }
            for r in 0..<32 {
                for c in 0..<32 {b[r] += a[c]*w.b[r][c]}
                if b[r] < 0 {b[r] *= 0.2}
            }
            y := w.cb
            for r in 0..<2 {
                for c in 0..<32 {y[r] += b[c]*w.c[r][c]}
            }
            model.point[p] = y
            g := group(y.x)
            model.bin[g][model.counts[g]] = u16(p)
            model.counts[g] += 1
        }
    }
    loaded = true
    return true
}
keyed :: proc(n: Net, seed: int) -> u64 {
    return hash(u64(seed) ~ ((u64(n)+1)<<54))
}
gan :: proc(n: Net, seed: int, i := 0) -> [2]f32 {
    start := int(keyed(n,seed) % PRIOR)
    v:=samples[n].point[(start+541*(i%PRIOR))%PRIOR]
    return {clamp(v.x,-1.15,1.15),clamp(v.y,-1.15,1.15)}
}
condition :: proc(n: Net, g, seed: int) -> f32 {
    m := &samples[n]
    i := clamp(g,0,3)
    if m.counts[i] == 0 {return gan(n,seed).y}
    row := m.bin[i][int(keyed(n,seed)%u64(m.counts[i]))]
    return clamp(m.point[row].y,-1.15,1.15)
}
@(export)
particles :: proc "c" (n: i32) -> rawptr {
    return &samples[Net(clamp(n,0,31))].point
}
