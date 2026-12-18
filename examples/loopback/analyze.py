from pathlib import Path
import numpy as np,sys,csv
from scipy.signal import correlate
def db(x):return 20*np.log10(np.maximum(1e-15,x))
def noise(fs,seed):
 y=[]
 for _ in range(fs*2):
  seed=(1664525*seed+1013904223)&0xffffffff
  y.append(((seed+8388608)&0xffffff)-8388608)
 return np.array(y).reshape(-1,2),seed
def lag(x,y):
 c=correlate(np.tile(x.astype(float),2),y,mode='valid',method='fft')
 return int(np.argmax(abs(c[:len(x)])))
def analyze(d):
 z=np.fromfile(d/'pcm.bin','<i4').reshape(-1,2)
 rows=[]
 for line in (d/'uart.log').read_text(errors='replace').splitlines():
  if not line.startswith('WIN '): continue
  keys='offset fs f g level hp mode n pkL pkR miss jumps startup irq ticksK frames played captured under over drop transport accepted received'.split()
  row=dict(zip(keys,map(int,line.split()[1:]),strict=True))
  rows.append(row)
  fs=row['fs']; n=fs//2; f=row['f'];g=row['g']; ix=row['offset']//2
  y=z[ix:ix+n];x=y/8388608
  assert len(x)==n
  if f==-1:
   ref,seed=noise(fs,7)
   pos=lag(ref[:,0],y[:,0])
   origin=pos
   row['mismatch']=np.count_nonzero(y!=np.vstack((ref,ref))[pos:pos+n])
   print('PRNG offset',pos,'mismatches',row['mismatch'])
  if f==-5:
   _,seed=noise(fs,seed)
   row['mismatch']=np.count_nonzero((y[:,0]!=~y[:,1])|(~np.isin(y[:,0],[-8388608,8388607]))|(y[:,0]==np.roll(y[:,0],1)))
  if f==-2:
   ref,_=noise(fs,seed)
   for k,ch in enumerate('LR'):
    pos=lag(ref[:,k],y[:,k])
    row['lag'+ch]=(origin-pos+fs//2)%fs-fs//2
    row['corr'+ch]=np.corrcoef(np.vstack((ref,ref))[pos:pos+n,k],y[:,k])[0,1]
  a=abs(np.fft.rfft(x,axis=0))*2/n
  band=np.arange(len(a))*2
  for k,ch in enumerate('LR'):
   spec=a[:,k]
   row['dc'+ch]=np.mean(x[:,k])
   row['peak'+ch]=db(np.max(abs(x[:,k])))
   row['rms'+ch]=db(np.std(x[:,k]))
   row['dom'+ch]=2+2*np.argmax(spec[1:])
   row['clip'+ch]=np.count_nonzero(abs(y[:,k])>=8388607)
   sel=(band>=20)&(band<=min(20000,fs/2-2))
   row['noise'+ch]=db(np.linalg.norm(spec[sel])/np.sqrt(2))
   for hz in (1000,2000):
    row['bin'+str(hz)+ch]=db(spec[hz//2])
   freq=(f,g)[k] if f>0 and g>0 else max(f,g)
   if freq>0:
    j=freq//2
    row['amp'+ch]=db(spec[j])
    row['gain'+ch]=db(spec[j])-row['level']
    sel[j]=False
    row['res'+ch]=db(np.linalg.norm(spec[sel]))
    row['thdn'+ch]=row['res'+ch]-row['amp'+ch]
    row['thd'+ch]=db(np.linalg.norm(spec[j*2:min(10001,len(spec)-1,j*11):j]))-row['amp'+ch]
   if f==-3:row['imd'+ch]=db(np.linalg.norm(spec[[3440,3470,3530,3560]]))-db(spec[3500])
   if f==-4:row['imd'+ch]=db(spec[500])-db(spec[9500])
  print(f,g,row['level'],row['hp'],*(round(row[key],2) for key in ('peakL','peakR','domL','domR')),round(row.get('thdnL',0),2),round(row.get('thdnR',0),2),row['irq'],row['miss'],row['jumps'])
 with (d/'metrics.csv').open('w',newline='') as out:
  writer=csv.DictWriter(out,fieldnames=list(dict.fromkeys(k for r in rows for k in r)))
  writer.writeheader();writer.writerows(rows)
 assert not any(r.get('mismatch',0) for r in rows), 'digital sample mismatch'
 return rows
if __name__=='__main__':
 for path in sys.argv[1:]:analyze(Path(path))
