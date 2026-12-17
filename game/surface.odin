package shoggothcraft

import "base:intrinsics"

// Rank-select index of exposed, unclaimed minerals. A particular sample
// names the same cell before and after a save, regardless of the order
// in which rendering removed faces. No scans of the deck at endgame.
BUCKETS :: 1<<14
#assert(BUCKETS*64>=SIZE)
available: [BUCKETS]u64
totals: [2*BUCKETS]int
update_target :: proc(id:int,free:bool){
    bucket:=id>>6
    bit:=u64(1)<<uint(id&63)
    if (available[bucket]&bit!=0)==free{return}
    available[bucket]~=bit
    j:=BUCKETS+bucket
    delta:=1 if free else -1
    for j>0 {totals[j]+=delta;j>>=1}
}
release :: proc(id:int){
    leases[id]=0
    update_target(id,reverse[id]!=0 && mineable(id))
}
nth_target :: proc(index:int)->int{
    j:=1
    rank:=index
    for j<BUCKETS{
        j*=2
        n:=totals[j]
        if rank>=n {rank-=n;j+=1}
    }
    mask:=available[j-BUCKETS]
    for _ in 0..<rank {mask&=mask-1}
    return (j-BUCKETS)*64+int(intrinsics.count_trailing_zeros(mask))
}
