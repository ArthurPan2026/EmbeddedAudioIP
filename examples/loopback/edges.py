from pathlib import Path
import csv,sys
import numpy as np
from scipy.signal import butter,sosfiltfilt
labels=['steady','gain_step','gain_ramp','mute','fade_mute','starve','fade_starve','silent_mute','invert','fade_invert','pin_mute']
def process(d):
 fs=48000
 pcm=np.fromfile(d/'pcm.bin','<i4').reshape(-1,24000,2)/8388608
 rows=[]
 for i,y in enumerate(pcm[2:]):
  k=i%11
  hi=sosfiltfilt(butter(6,5000,btype='highpass',fs=fs,output='sos'),y,axis=0)
  for ch in (0,1):
   z=y[:22400,ch].reshape(8,-1)
   hf=hi[:22400,ch].reshape(8,-1)[:,200:2500]
   step=abs(np.diff(z[:,200:2500],axis=1))
   row=dict(path='analog' if i>=11 else 'digital',event=labels[k],channel='LR'[ch],
    peak=abs(z).max(),max_step=step.max(),hf_peak_db=20*np.log10(abs(hf).max()+1e-15),
    hf_rms_db=10*np.log10((hf**2).mean()+1e-30),over_5pct=int((step.max(axis=1)>.05).sum()),
    recovered_rms=np.std(z[:,2400:2700]),clipped=int((abs(z)>=.9999998).sum()))
   rows.append(row)
   if ch==0:print(row['path'],labels[k],*(round(float(v),4) for v in list(row.values())[3:]))
 with (d/'edges.csv').open('w',newline='') as out:
  writer=csv.DictWriter(out,fieldnames=rows[0].keys());writer.writeheader();writer.writerows(rows)
if __name__=='__main__':
 for p in sys.argv[1:]:process(Path(p))
