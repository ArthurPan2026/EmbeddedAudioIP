"""Independent arrival clock, bounded FIFO, fixed-point servo, no simulated RTL clock."""
def run(rate,ppm):
    size=64 if rate<=48000 else 128 if rate<=96000 else 256
    level=target=size+64
    scale={64:1,128:2,256:4}[size]
    step=((1<<28)*rate+24000)//48000
    bound=step//500
    phase=filtered=arrival=0
    low=high=level
    total=0
    for i in range(240000):
        correction=min(bound,max(-bound,(filtered>>3)*scale))
        filtered+=(((level-target)<<16)-filtered)>>8
        advance,phase=divmod(phase+step+correction,1<<28)
        added,arrival=divmod(arrival+rate*(1000000+ppm),48000000000)
        level+=added-advance
        low=min(low,level)
        high=max(high,level)
        if i>=192000: total+=correction
    # Q28 rounding and packet boundaries allow 2 samples per second of error.
    residual=abs((total/48000+step)/(1<<28)*48000-rate*(1+ppm/1e6))
    assert low>=size and high<512 and residual<2,(rate,ppm,low,high,residual)
    return low-target,high-target,residual

if __name__=="__main__":
    r=[run(rate,p) for rate in (32000,44100,48000,88200,96000,176400,192000)
       for p in (-1000,-100,0,100,1000)]
    print("DRIFT_MODEL_PASS",len(r),min(x[0] for x in r),max(x[1] for x in r),
          max(x[2] for x in r))
