import sys,csv
from pathlib import Path
import numpy as np
from scipy.signal import butter,sosfiltfilt
for d in map(Path,sys.argv[1:]):
 pcm=np.fromfile(d/'pcm.bin','<i4').reshape(-1,24000,2)/8388608
 windows=[list(map(int,l.split()[1:])) for l in (d/'uart.log').read_text().splitlines() if l.startswith('WIN ')]
 with (d/'guard.csv').open('w',newline='') as out:
  w=csv.writer(out)
  w.writerow('gap_frames,guard,underruns,stepL,stepR,hfpeakL,hfpeakR,recoveredL,recoveredR'.split(','))
  for i,y in enumerate(pcm[2:]):
   dur=[1,4,8,16,30,32,33,34,35,36,40,64,128,500][i//2]
   if 'START_PASS 48000 1024 ' in (d/'uart.log').read_text():dur=[8,34,35,128,500,512,600,768,1000,1024,1026,1027,1100,1200][i//2]
   z=y[:22400].reshape(8,-1,2)
   hf=sosfiltfilt(butter(6,5000,btype='highpass',fs=48000,output='sos'),y,axis=0)[:22400].reshape(8,-1,2)
   values=[dur,1-i%2,windows[i+2][18],*abs(np.diff(z[:,400:2390],axis=1)).max(axis=(0,1)),*20*np.log10(abs(hf[:,400:2390]).max(axis=(0,1))),*z[:,2400:2784].std(axis=(0,1))]
   w.writerow(values)
   print(dur,values[1],values[2],round(values[3],4),round(values[5],2),round(values[7],4))
