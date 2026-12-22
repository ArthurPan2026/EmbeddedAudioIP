"""Local checks. Configure tools in PATH, run from the project root."""
import argparse
import shutil
import re
import tempfile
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
def simulate(quick):
    sources = [path.resolve() for folder in ("ip/adapters", "ip/hdl", "tests")
               for pattern in ("*.v", "*.sv") for path in sorted(Path(folder).glob(pattern))]
    rates = json.loads(Path("contracts/pcm-contract.json").read_text())["sample_rates_hz"]
    jobs = [("tb_audio", rate, bits, slot) for rate in rates
            for bits, slot in [(16, 16), (16, 32), (24, 32)]]
    if quick:
        jobs = [("tb_audio", 48000, 24, 32)]
    else:
        jobs += [("tb_envelope",),("tb_managed",48000,24,32),("tb_managed",96000,16,16),
                 ("tb_managed",8000,16,32),("tb_axil",), ("tb_held",), ("tb_guard",), ("tb_asrc",)]
        jobs += [("tb_queue",d) for d in (16,32,64,128,256,512,1024)]
        jobs += [("tb_protected",r,b,s) for r in rates
                 for b,s in [(16,16),(16,32),(24,32)]]
    with tempfile.TemporaryDirectory(dir=out) as work:
        def invoke(log, *args):
            result = subprocess.run(args, cwd=work, stdout=subprocess.PIPE,
                                    stderr=subprocess.STDOUT, text=True, errors="replace")
            (out / log).write_text(result.stdout, encoding="utf-8")
            if result.returncode or re.search(r"^(?:Fatal|ERROR):", result.stdout, re.M):
                raise RuntimeError(result.stdout[-2000:])
            return result.stdout

        for table in Path("ip/adapters").glob("ea_*.mem"):
            shutil.copyfile(table,Path(work)/table.name)
        invoke("xvlog.log", "xvlog", "--sv", "-d", "EA_SIM", "-i", Path("ip/hdl").resolve(), *sources)
        for top, *params in jobs:
            name = "_".join(map(str, [top, *params]))
            overrides = []
            keys=("D",) if top=="tb_queue" else ("RATE", "BITS", "SLOT")
            for key, value in zip(keys, params):
                overrides.extend(["-generic_top", f"{key}={value}"])
            log = invoke(name + ".xsim.log", "xelab", *(["-L", "xpm"] if top=="tb_asrc" else []), "-a", "-R", "-timescale", "1ns/1ps", "work." + top, "-s", name, *overrides)
            if top=="tb_asrc":
                marker="ASRC_PASS seven rates"
            elif top=="tb_queue":
                marker=rf"QUEUE_PASS\s+{params[0]}\b"
            elif top=="tb_guard":
                marker="GUARD_PASS"
            elif top=="tb_envelope":
                marker="ENVELOPE_PASS pairs=10201"
            elif top=="tb_managed":
                marker=r"MANAGED_PASS\s+%d\s+%d\s+%d\b"%tuple(params)
            elif top=="tb_protected":
                marker=r"SAFE_PASS\s+%d\s+%d\s+%d\b"%tuple(params)
            elif params:
                rate, bits, slot = params
                marker = rf"PASS rate=\s*{rate} bits=\s*{bits} slot=\s*{slot} decoded="
            else:
                marker = "AXI_PASS" if top == "tb_axil" else "HELD_PASS"
            if not re.search(marker, log):
                raise RuntimeError(f"{name} did not pass: {log[-900:]}")
            print("XSIM_PASS", name, flush=True)


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--quick",action="store_true")
    parser.add_argument("--result",type=Path)
    args=parser.parse_args()
    if not args.quick:
        # Use the same executable as the Flow probe even under a reduced PATH.
        tools = json.loads(os.environ.get("FPGA_FLOW_TOOL_VERSIONS_JSON", "{}"))
        probe = tools.get("yosys", "").partition("\n")[0]
        yosys = shutil.which(probe if os.path.isabs(probe) else "yosys")
        if not yosys:
            raise SystemExit("Yosys missing for formal checks")
        run(yosys, "-V")
    simulate(args.quick)
    if not args.quick:
        run("gcc","-std=c11","-Wall","-Wextra","-Werror","-Isoftware","software/ssm2603.c","tests/codec.c","-o",out/"codec")
        run(out/"codec")
        run("gcc","-std=c11","-Wall","-Wextra","-Werror","-Isoftware","tests/jack.c","-o",out/"jack")
        run(out/"jack")
        run("python3","ip/adapters/ea_coefficients.py","--check")
        run("python3","tests/asrc_response.py")
        run("python3","tests/asrc_drift.py")
        run("gcc","-std=c11","-Wall","-Wextra","-Werror","-Isoftware","tests/driver.c","-o",out/"driver")
        run(out/"driver")
        run(yosys,"-q","-p","read_verilog -formal -sv ip/adapters/ea_evip_ref.sv; chparam -set HZ 48000 -set CLK_HZ 480000 ea_evip_ref; prep -top ea_evip_ref; async2sync; chformal -lower; opt; sat -verify -prove-asserts -set-assumes -seq 96")
        print("REF_BMC_PASS",flush=True)
        for depth in (16,32,64,128,256,512,1024):
            run(yosys,"-q","-p",f"read_verilog -formal -sv ip/hdl/ea_guard.sv; chparam -set DEPTH {depth} ea_guard; prep -top ea_guard; async2sync; chformal -lower; opt; sat -verify -prove-asserts -set-assumes -seq 12")
            print("GUARD_BMC_PASS",depth,flush=True)
        run(yosys,"-q","-p","read_verilog -formal -sv ip/hdl/ea_queue.sv; chparam -set DEPTH 4 ea_queue; prep -top ea_queue; memory_map; async2sync; chformal -lower; opt; sat -verify -prove-asserts -set-assumes -seq 12")
        for module in ("ea_output_ctrl","ea_envelope"):
            run(yosys,"-q","-p",f"read_verilog -formal -sv ip/hdl/{module}.sv; prep -top {module}; async2sync; chformal -lower; opt; sat -verify -set-assumes -prove-asserts -tempinduct -maxsteps 5")
            print("OUTPUT_INDUCTION_PASS",module,flush=True)
        print("EA_CHECK_OK")
        if args.result:
            args.result.parent.mkdir(parents=True,exist_ok=True)
            args.result.write_text("57 XSim cases including ASRC, C drivers, ASRC response and drift, reference BMC, FIFO and guard BMC, output and envelope induction passed\n")
