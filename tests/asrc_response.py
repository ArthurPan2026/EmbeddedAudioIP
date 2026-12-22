"""Check the shipped, quantized banks, including the highest input frequency."""
import math
import cmath
from pathlib import Path
from functools import lru_cache

@lru_cache(None)
def wave(n,f):
    return [cmath.exp(-2j*math.pi*f*i) for i in range(n)]

def response(row, f):
    return abs(sum(v*z for v,z in zip(row,wave(len(row),f)))) / 131072

for rate in (32000,44100,48000,88200,96000,176400,192000):
    path=Path('ip/adapters') / f'ea_{rate}.mem'
    taps=64 if rate<=48000 else 128 if rate<=96000 else 256
    values=[(int(s,16)^131072)-131072 for s in path.read_text().split()]
    assert len(values)==taps*33
    band=min(rate,48000)/rate
    stop=dev=0
    for i in range(33):
        row=values[i*taps:(i+1)*taps]
        assert sum(row)==131072 and sum(map(abs,row))<4*131072
        dev=max(dev,max(abs(1-response(row,band*.4*j/64)) for j in range(65)))
        if rate>48000:
            edge=.52*band
            stop=max(stop,max(response(row,edge+(.5-edge)*j/256) for j in range(257)))
    print(rate,'max deviation',round(dev,7),'stop dB',round(20*math.log10(stop),1) if stop else 'n/a')
    assert dev<0.002 and stop<0.001
print("ASRC_RESPONSE_PASS")
