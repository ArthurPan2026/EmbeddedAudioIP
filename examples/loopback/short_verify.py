"""Check only the 48 kHz EA120 short fixture. Never certifies a soak."""
from pathlib import Path
import sys
import numpy as np
from analyze import analyze

if not __debug__:
    raise RuntimeError("assertions required")

def verify(d):
    log=(d/'uart.log').read_text().splitlines()
    def records(name):
        return [list(map(int,line.split()[1:])) for line in log if line.startswith(name+' ')]
    assert [x for x in log if x.startswith('RATE ')]==['RATE 48000 INPUT 1']
    assert records('DONE')==[[0,0,576000,0]]
    assert (d/'pcm.bin').stat().st_size==576000*4
    ref=records('REF')
    assert [r[:2] for r in ref]==[[8,1],[24,2],[8,3],[0,0],[8,1],[40,2],[8,3],[0,0]]
    for _,flags,n in ref:
        assert (47<=n<=52 if flags&1 else n==0)
    rows=analyze(d)
    assert [(r['f'],r['g']) for r in rows]==[(-1,-1),(0,0),(1000,0),(0,1000),
        (1000,2000),(1000,1000),(250,250),(250,250),(1000,1000)]
    for i,r in enumerate(rows):
        assert r['fs']==48000 and r['n']==r['frames']==r['captured']==24000
        assert r['offset']==48000*i and r['played']+r['under']==24000
        assert not any(r[k] for k in ('startup','over','transport','drop','miss','jumps'))
        assert r['irq']==int(i==7) and (r['under']>0)==(i==7)
        if i: assert r['hp']==118 and r['clipL']==r['clipR']==0
    for i,a,b in [(2,'L','R'),(3,'R','L')]:
        drive=rows[i]['bin1000'+a]
        leakage=rows[i]['bin1000'+b]-drive
        assert -24<drive<-10 and leakage<-60
        print('Leakage dB',a,round(leakage,2))
    assert rows[4]['domL']==1000 and rows[4]['domR']==2000
    tone=rows[5]
    assert tone['level']==-6 and abs(tone['gainL']-tone['gainR'])<.5
    assert max(tone['thdnL'],tone['thdnR'])<-50
    print('Gain delta',abs(tone['gainL']-tone['gainR']))
    z=np.fromfile(d/'pcm.bin','<i4').reshape(12,24000,2)/8388608
    for i in (6,7):
        for j in range(0,22400,2800):
            x=z[i,j:j+2800]
            assert np.all(x[1200:1400].std(axis=0)<.003)
            assert np.all(x[2350:2700].std(axis=0)>.1)
    assert rows[8]['domL']==rows[8]['domR']==1000
    checks=records('CHECK')
    tracks=records('TRACK')
    assert len(checks)==3 and len(tracks)==18
    for i,ppm in enumerate((0,1000,-1000)):
        assert checks[i]==[ppm,0,240000,240000,240000,0,0,0,0,240000,240000]
        hz=44100*(1+ppm/1e6)
        t=tracks[i*6:i*6+6]
        for sec,(rate,offset,k,status,src,out,tick,adj,refs,span,ident) in enumerate(t):
            assert (rate,offset,k)==(ppm,432000+i*48000,sec)
            assert ident&0xffffffff==0xea120005 and status&127==5
            assert abs(out-tick)<=1 and abs(refs-tick)<=6
            assert abs(tick-(9600+sec*48000))<=2
            assert abs(src-(sec+.2)*hz)<=2
            # Min/max latch at dst_ce before retirement. The live read
            # may follow that tick's single retirement or the next write.
            lo,hi,live=span&1023,span>>10,status>>16
            assert 64<=lo<=hi<512 and 64<=live<512 and lo-1<=live<=hi+1
        # Replay the servo with nominal integer arrivals; allow one frame
        # for the relative phase of source and destination at each endpoint.
        step=((1<<28)*44100+24000)//48000
        level=128
        phase=filt=0
        for n in range(5*48000):
            corr=min(step//500,max(-step//500,filt>>3))
            filt+=(((level-128)<<16)-filt)>>8
            advance,phase=divmod(phase+step+corr,1<<28)
            level+=int((n+1)*hz/48000)-int(n*hz/48000)-advance
        assert abs(level-(status>>16))<=2
        assert abs((t[-2][3]>>16)-(status>>16))<=2
        assert abs(adj/step*1e6-ppm)<15
        assert abs((t[-1][4]-t[-2][4])-hz)<2
        x=z[9+i]
        peaks=2*np.argmax(abs(np.fft.rfft(x,axis=0))[1:],axis=0)+2
        assert np.all(abs(peaks-hz/32)<2) and np.all(x.std(axis=0)>.05)
        assert np.max(abs(x))<.99
        print('ASRC',ppm,'min/max',span&1023,span>>10,'level',status>>16,
              'model',level,'correction ppm',round(adj/step*1e6,2),'Hz',peaks)
    print('EA_SHORT_PASS',d)

if __name__=='__main__':
    if len(sys.argv)!=2: raise SystemExit('short_verify.py CAPTURE_DIR')
    verify(Path(sys.argv[1]))
