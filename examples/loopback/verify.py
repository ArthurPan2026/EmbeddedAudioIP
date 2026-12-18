"""Verify a completed J5 to J7 run. Use python3 verify.py <run-directory>."""
import csv, hashlib, sys, subprocess
from pathlib import Path
import numpy as np
from analyze import analyze

def verify(d):
    if not __debug__:
        raise RuntimeError('Verification requires Python assertions')
    log=(d/'uart.log').read_text()
    raw=(d/'pcm.bin').read_bytes()
    assert f'DONE 0 0 {len(raw)//4} 0' in log
    assert f'DUMPED {len(raw)//4}' in (d/'jtag.log').read_text()
    assert 'INJECT 12 mask=7' in log
    ids=(d/'sha256').read_text().splitlines()
    assert hashlib.sha256((d/'test.elf').read_bytes()).hexdigest()==ids[1].split()[0]
    rate,depth,trials=map(int,next(l for l in log.splitlines() if l.startswith('START_PASS ')).split()[1:])
    assert trials==1000
    assert f'r{rate}_{depth}/ea_system_wrapper.bit' in ids[0]
    bit=d.parent/f'r{rate}_{depth}'/'ea_system_wrapper.bit'
    if bit.exists():
        assert hashlib.sha256(bit.read_bytes()).hexdigest()==ids[0].split()[0]
    rows=analyze(d)
    assert len(rows)>=6 and len(raw)==rate*4*len(rows)
    assert [r['f'] for r in rows[:2]]==[-1,-5]
    for i,r in enumerate(rows):
        n=r['n']
        assert r['fs']==rate and r['offset']==i*rate
        assert r['frames']==r['captured']==r['received']==r['played']+r['under']==n
        assert not any(r[key] for key in ('drop','over','transport','miss','jumps'))
        if r['mode']&64:assert r['startup']==0
        assert r['irq']==int(r['under']>0)
        if 'EVENT ' not in log:assert r['irq']==0
        if i>=2:assert r['clipL']==r['clipR']==0
    if 'SWITCH_PASS' in log:
        assert 'SWITCH_PASS 128' in log
        y=np.frombuffer(raw,dtype='<i4').reshape(-1,24000,2)[2:]/8388608
        assert len(y)==16 and abs(np.diff(y,axis=1)).max()<.02
        z=y[:,:22400].reshape(-1,2800,2)
        assert abs(z[:,1120:1600]).max()<.01 and z[:,2300:2700].std(axis=1).min()>.08
    # Regenerate event measurements from PCM, never trust a stale CSV.
    events=[tuple(map(int,line.split()[1:])) for line in log.splitlines() if line.startswith('EVENT ')]
    if events and events[0]==(0,0):
        assert events==[(k,i) for k in range(2) for i in range(11)] and len(rows)==24
        from edges import process
        process(d)
        data=list(csv.DictReader((d/'edges.csv').open()))
        assert len(data)==44
        for r in data:
            if r['path']=='analog':
                if r['event']=='invert':assert float(r['max_step'])>.25
                else:assert float(r['max_step'])<.04
    elif events:
        assert events==[(1,i) for i in range(11,39)] and len(rows)==30
        subprocess.run([sys.executable,Path(__file__).with_name('guard.py'),d],check=True)
        data=list(csv.DictReader((d/'guard.csv').open()))
        assert len(data)==28
        for a,b in zip(data[::2],data[1::2]):
            gap=int(a['gap_frames'])
            assert int(b['underruns'])==8*max(0,gap-depth-2)
            assert max(float(a['stepL']),float(a['stepR']))<.04
            assert min(float(a['recoveredL']),float(a['recoveredR']))>.1
            if gap>depth+2:
                assert int(a['underruns'])>0
                for ch in 'LR':
                    assert float(a['hfpeak'+ch])+12<float(b['hfpeak'+ch])
    elif 'SWITCH_PASS' not in log and len(rows)>6:
        assert rows[-2]['n']>rate
    if rows[-2]['n']>rate:
        assert rows[-2]['n']>=30*rate
        for index,active,other in [(7,'L','R'),(8,'R','L')]:
            driven=rows[index]['bin1000'+active]
            assert -24<driven<-10 and rows[index]['bin1000'+other]<driven-60
        assert {r['level'] for r in rows if r['f']==r['g']==1000 and r['hp']==rows[7]['hp']}>=set(range(-84,1,6))
        assert rows[9]['domL']==1000 and rows[9]['domR']==2000
        assert abs(rows[10]['corrL'])>.65 and abs(rows[10]['corrR'])>.65
        assert rows[10]['lagL']==rows[10]['lagR']
        tone=next(r for r in rows if r['f']==r['g']==1000 and r['level']==-6)
        assert abs(tone['gainL']-tone['gainR'])<.5
        assert max(tone['thdnL'],tone['thdnR'])< -50
        if rate==48000:
            levels=[r for r in rows if r['f']==-6]
            assert [r['level'] for r in levels]==[-12,0]
            for ch in 'LR':
                assert abs(levels[0]['gain'+ch]-levels[1]['gain'+ch])<.1
    print('RUN_OK',d.name,rate,depth,len(rows),sum(r['frames'] for r in rows))
if __name__=='__main__':
    for name in sys.argv[1:]:verify(Path(name))
