import csv,re,hashlib
from pathlib import Path
if not __debug__: raise RuntimeError("Checks require assertions")
rows=[]
for bit in sorted(Path('.').glob('r*/ea_system_wrapper.bit')):
 d=bit.parent
 def read(name):return (d/(name+'.rpt')).read_text(errors='replace')
 if not bit.stat().st_size: raise ValueError("empty image")
 if Path.cwd().name=='ea120':
  assert "of nets with routing errors" in read('route')
  assert re.search(r'of nets with routing errors\.*\s*:\s*0\s*:',read('route'))
  assert 'CDC-' in read('cdc') and 'DRC' in read('drc')
  assert (d/'audio.xsa').stat().st_size
 timing=read('timing')
 s=timing.split('WNS(ns)',1)[1].splitlines()[2].split()
 assert float(s[0])>=.5 and float(s[4])>=.2 and float(s[8])>=0
 skew=re.findall(r'Slack \(MET\)\s*:\s*([\d.]+)ns',read('skew'))
 def io(name,kind):return min(float(x) for x in re.findall(r'Slack \(MET\)\s*:\s*([\d.]+)ns\s+\('+kind,read(name)))
 assert len(skew)==3 and 'VIOLATED' not in read('skew')
 assert 'All user specified timing constraints are met' in timing and 'Critical' not in read('cdc')
 assert 'checking no_clock (0)' in timing and 'checking unconstrained_internal_endpoints (0)' in timing
 assert not re.search('Error|Critical Warning',read('drc'))
 rows.append(dict(image=d.name,setup=s[0],hold=s[4],pulse=s[8],skew_min=min(map(float,skew)),tx_setup=io('tx','required'),tx_hold=io('tx','arrival'),rx_setup=io('rx','required'),rx_hold=io('rx','arrival'),cdc6=len(re.findall(r'^\s*\d+\s+CDC-6 ',read('cdc'),re.M)),cdc15=len(re.findall(r'^\s*\d+\s+CDC-15 ',read('cdc'),re.M)),sha256=hashlib.sha256(bit.read_bytes()).hexdigest()))
if not rows: raise FileNotFoundError("no routed loopback image")
with open('timing.csv','w',newline='') as f:
 w=csv.DictWriter(f,fieldnames=rows[0].keys());w.writeheader();w.writerows(rows)
