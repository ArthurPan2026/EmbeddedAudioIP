import os,time,sys,subprocess,serial,shutil,hashlib
from pathlib import Path
name,rate,sn=sys.argv[1:]
if not name.isalnum() or not sn.isalnum() or rate.count('_')!=1 or not rate.replace('_','').isdigit():raise ValueError('name, rate_depth, serial')
short=os.environ.get('EA_SHORT')=='1'
base=Path('build/ea120' if short else 'build/ea101/final')
if short:
 assert __debug__ and rate=='48000_32'
 subprocess.run([sys.executable,str(Path('examples/loopback/timing.py').resolve())],cwd=base,check=True)
d=base/name
# Require explicit hardware selection.
port,=Path('/dev/serial/by-id').glob('*_'+sn+'-if01-port0')
bit=base/('r'+rate)/'ea_system_wrapper.bit'
assert bit.exists() and name.isalnum()
d.mkdir()
shutil.copy(base/'test.elf',d)
with (d/'sha256').open('w') as file:
 for p in [bit,d/'test.elf',*Path('examples/loopback').glob('*.*[cvl]'),*Path('ip/hdl').glob('*'),*Path('ip/adapters').glob('ea_*.*'),*Path('examples/loopback').glob('*.xdc'),*Path('software').glob('*.[ch]'),Path('build/vitis-final/ea_platform/hw/sdt/ps7_init.tcl')]:
  print(hashlib.sha256(p.read_bytes()).hexdigest(),p,file=file)
with serial.Serial(str(port),115200,timeout=.5,exclusive=True) as s,(d/'uart.log').open('w') as log,(d/'jtag.log').open('w') as jl:
 s.reset_input_buffer()
 proc=subprocess.Popen(['xsdb','examples/loopback/jtag.tcl',sn+'A',name,rate],stdout=jl,stderr=subprocess.STDOUT)
 start=time.monotonic()
 done=False
 while time.monotonic()-start<(80 if short else 580) and proc.poll() is None:
  line=s.readline().decode(errors='replace').strip()
  if line:
   print(line,file=log,flush=True)
   if line.startswith(('TRACK','CHECK','REF','WIN','RATE','INJECT','DONE')):print(line,flush=True)
   if line.startswith('DONE '):
    done=True
    (d/'tmp').write_text(line.split()[3])
    (d/'tmp').rename(d/'words')
    break
 if not done:(d/'words').write_text('0')
 ret=proc.wait(timeout=300)
 print((d/'jtag.log').read_text()[-500:])
 assert ret==0 and done and line.split()[1:3]==['0','0'] and line.split()[4]=='0' and (d/'pcm.bin').stat().st_size==4*int(line.split()[3])
