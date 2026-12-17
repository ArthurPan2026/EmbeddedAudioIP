"""Host checks and standalone PDF production, independent of Vivado packaging."""
import json
import os
from pathlib import Path
import re
import shutil
import sys
import tomllib

from check_docs import check

ROOT = Path(__file__).resolve().parents[1]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def host():
    check()
    project = tomllib.loads(read("fpga-project.toml"))
    manifest = tomllib.loads(read("contracts/ip-manifest.toml"))
    product = project["project"]
    if (manifest["name"] != product["name"] or
            read("VERSION").strip() != product["version"] or
            manifest["version"] != product["version"] or
            manifest["expected_vlnv"].split(":")[2] != project["ip"]["top"]):
        raise ValueError("Project and IP identity differ")
    for role, field in (("vivado_ip", "ip_asset"), ("ps_driver", "ps_asset")):
        if Path(project["delivery"]["artifacts"][role]).name != manifest[field]:
            raise ValueError(f"Unexpected {role} release name")
    rates = json.loads(read("contracts/pcm-contract.json"))["sample_rates_hz"]
    if sorted(rates) != sorted(manifest["parameters"]["RATE"]):
        raise ValueError("PCM rates differ from installation options")
    offsets = json.loads(read("contracts/register-map.json"))["offsets"]
    rtl = read("ip/hdl/ea_regs.vh").splitlines()
    driver = read("software/ea_regs.h").splitlines()
    for name, value in offsets.items():
        if (f"`define EA_{name} 12'h{value:03x}" not in rtl or
                f"#define EA_{name} 0x{value:03x}u" not in driver):
            raise ValueError(f"Register offset mismatch for {name}")
    design = tomllib.loads(read(project["ip"]["contracts"]["design"]))
    clocks = {row["name"]: row["frequency_hz"] for row in design["clocks"]}
    defaults = {k: v[0] for k, v in manifest["parameters"].items()}
    xdc = read("ip/constraints/ea_cdc.xdc")
    divide = re.search(r"-name ea_bclk .*?-divide_by (\d+)", xdc)
    if (not divide or clocks["bitclk"] != defaults["RATE"] * defaults["SLOT"] * 2 or
            clocks["mclk"] != clocks["bitclk"] * int(divide[1])):
        raise ValueError("Reference BCLK does not match the PCM profile and XDC")
    return {"scope": "source_consistency", "version": product["version"],
            "rates_hz": rates, "register_offsets": len(offsets), "clocks_hz": clocks}


def main(action, out):
    sys.path.insert(0, os.environ["FPGA_FLOW_PYTHONPATH"])
    from fpga_flow.ip_docs import run_docs
    if action == "host":
        result = host()
        report = run_docs(ROOT / "fpga-project.toml", "check")
        if report["errors"]:
            raise ValueError(report["errors"])
        result["documents"] = report["inputs"]
        (out / "host.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
        print("EA_HOST_PASS")
    elif action == "manuals":
        report = run_docs(ROOT / "fpga-project.toml", "build", stage_dir=out)
        if report["errors"]:
            raise ValueError(report["errors"])
        dest = out / "manuals"
        dest.mkdir(exist_ok=True)
        for lang in ("en", "zh-CN"):
            path = Path(report["outputs"][lang])
            if not path.read_bytes().startswith(b"%PDF-"):
                raise ValueError(f"Invalid PDF for {lang}")
            shutil.copyfile(path, dest / path.name)
        print("EA_MANUALS_PASS")
    else:
        raise SystemExit("Expected host or manuals")


if __name__ == "__main__":
    main(sys.argv[1], Path(os.environ["FPGA_FLOW_OUTPUT_DIR"]).resolve(strict=True))
