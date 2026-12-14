"""Local checks. Configure tools in PATH, run from the project root."""
import argparse
import json
from pathlib import Path
import subprocess
import os
os.chdir(Path(__file__).resolve().parents[1])

def run(*cmd):
    subprocess.run(cmd, check=True)

out=Path("build/tests")
out.mkdir(exist_ok=True,parents=True)
regs=json.loads(Path("contracts/register-map.json").read_text())["offsets"]
for name,value in regs.items():
    assert f"#define EA_{name} 0x{value:03x}u" in Path("software/ea_regs.h").read_text().splitlines()
    assert f"`define EA_{name} 12'h{value:03x}" in Path("ip/hdl/ea_regs.vh").read_text().splitlines()
def sim(top, *params):
    file=out/top
    run("iverilog","-g2012","-DEA_SIM","-Iip/hdl","-s",top,"-o",file,*params,
        *Path("ip/adapters").glob("*.sv"),*Path("ip/hdl").glob("*.v"),*Path("ip/hdl").glob("*.sv"),"tests/"+top+".sv")
    run("vvp",file)

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--quick",action="store_true")
    parser.add_argument("--result",type=Path)
    args=parser.parse_args()
    if args.quick:sim("tb_audio")
    else:
        for rate in json.loads(Path("contracts/pcm-contract.json").read_text())["sample_rates_hz"]:
            for bits,slot in [(16,16),(16,32),(24,32)]:
                sim("tb_audio",f"-Ptb_audio.RATE={rate}",f"-Ptb_audio.BITS={bits}",f"-Ptb_audio.SLOT={slot}")
        sim("tb_axil")
        sim("tb_held")
        run("gcc","-std=c11","-Wall","-Wextra","-Werror","-Isoftware","software/ssm2603.c","tests/codec.c","-o",out/"codec")
        run(out/"codec")
        run("yosys","-q","-p","read_verilog -formal -sv ip/hdl/ea_queue.sv; chparam -set DEPTH 4 ea_queue; prep -top ea_queue; memory_map; async2sync; chformal -lower; opt; sat -verify -prove-asserts -set-assumes -seq 12")
        print("EA_CHECK_OK")
        if args.result:
            args.result.parent.mkdir(parents=True,exist_ok=True)
            args.result.write_text("held PCM, 21 serial profiles, AXI-Lite, codec host and FIFO BMC passed\n")
