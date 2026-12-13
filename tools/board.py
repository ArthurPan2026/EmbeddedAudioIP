"""JTAG-only smoke. Digilent's JTAG serial includes an A suffix."""
from pathlib import Path
import serial
import sys
import subprocess
import time
import hashlib
import json
import re
import threading

serialno=sys.argv[1]
port,=Path('/dev/serial/by-id').glob(f'*_{serialno}-if01-port0')
evidence=Path("build")/("run-"+str(time.time_ns()))
evidence.mkdir()
files=["build/zybo/ea_system_wrapper.bit","build/zybo/audio.xsa","build/vitis-final/audio_demo/build/audio_demo.elf",
       "build/vitis-final/ea_platform/hw/sdt/ps7_init.tcl"]
identity={p:hashlib.sha256(Path(p).read_bytes()).hexdigest() for p in files}
(evidence/"identity.json").write_text(json.dumps(identity,indent=2))
print(evidence,flush=True)
with serial.Serial(str(port),115200,timeout=.3,exclusive=True) as uart:
    uart.reset_input_buffer()
    job=subprocess.Popen(["xsdb","tools/jtag.tcl",serialno+"A"],stdout=(evidence/"jtag.log").open("w"),stderr=subprocess.STDOUT)
    start=time.monotonic()
    rows=[]
    with (evidence/"uart.log").open("w") as log:
        while time.monotonic()-start<90:
            line=uart.readline().decode(errors="replace").strip()
            if line: print(f"{time.monotonic()-start:.5f} {line}",file=log,flush=True)
            if line.startswith("[EA]"):
                print(line,flush=True)
                rows.append(line)
                if "PASS" in line or "FAIL" in line:break
            if job.poll() not in (None,0):break
    if job.wait(timeout=30)!=0:raise SystemExit((evidence/"jtag.log").read_text()[-1300:])
    assert rows and rows[-1]=="[EA] PASS muted=1", rows
    assert len([r for r in rows if "errors=0 valid=1" in r])==2
    assert "[EA] SSM2603 init=0" in rows
    print("EA_JTAG_PASS")
