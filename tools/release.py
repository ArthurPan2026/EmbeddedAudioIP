"""Build an unpublished, reproducible pair of Vivado and C source archives."""
from pathlib import Path
import hashlib,json,subprocess,sys,tempfile,zipfile
from xml.etree import ElementTree as ET
import os
os.chdir(Path(__file__).resolve().parents[1])

out=Path(sys.argv[1]).resolve()
out.mkdir(parents=True,exist_ok=True)
version=Path("VERSION").read_text().strip()
vlnv="ArthurPanFPGA:audio:embedded_audio_ip:1.0"
def files(folder):
    return sorted(p for p in Path(folder).rglob("*") if p.is_file()
                  and not {"__pycache__", ".Xil"}.intersection(p.parts))
def sha(data):
    return hashlib.sha256(data).hexdigest()
source={p.as_posix():sha(p.read_bytes()) for folder in ("ip","software","contracts","LICENSES","tools","examples","tests")
        for p in files(folder)}
for guide in Path("docs").glob("asrc*.md"):
    source[str(guide)]=sha(guide.read_bytes())
source["VERSION"]=sha(Path("VERSION").read_bytes())
digest=sha(json.dumps(source,sort_keys=True).encode())
meta=dict(version=version,vlnv=vlnv,core_revision=5,vivado_version="2025.2.1",
          source_commit="tree-sha256:"+digest,canonical_source_sha256=digest)
sums=[]
def archive(name,prefix,items):
    def put(path,data):
        entry=zipfile.ZipInfo(prefix+"/"+path)
        entry.external_attr=0o100644<<16
        z.writestr(entry,data,compress_type=zipfile.ZIP_DEFLATED)
    with zipfile.ZipFile(out/name,"w") as z:
        put("RELEASE-METADATA.json",json.dumps(meta,indent=2).encode())
        put("VERSION",Path("VERSION").read_bytes())
        for f in files("LICENSES")+files("contracts"):
            put(str(f),f.read_bytes())
        for dest,src in items:
            put(dest,src.read_bytes())
    sums.append(sha((out/name).read_bytes())+"  "+name)
with tempfile.TemporaryDirectory(dir=out) as td:
    comp=Path(td)/"ip_repo/ArthurPanFPGA/embedded_audio_ip"
    subprocess.run(["vivado","-mode","batch","-notrace","-source","tools/package.tcl","-tclargs",str(comp)],check=True)
    xml=ET.parse(comp/"component.xml")
    assert ":".join(xml.findtext("{*}"+k) for k in ("vendor","library","name","version"))==vlnv
    assert xml.findtext(".//{*}coreRevision")=="5"
    for p in files("ip/hdl"):
        assert (comp/"src"/p.name).read_bytes()==p.read_bytes()
    guides = [Path("docs/asrc.md"), Path("docs/asrc.zh-CN.md")]
    archive(f"EmbeddedAudioIP-{version}-vivado-2025.2.1.zip","embedded-audio-ip",
            [(str(p.relative_to(td)),p) for p in files(comp)]+[(str(p),p) for p in files("ip/constraints")+files("ip/adapters")+guides])
archive(f"EmbeddedAudioIP-PS-Zynq7000-{version}.zip","embedded-audio-ip-ps-zynq7000",
        [("Audio/Lib/"+p.name,p) for p in files("software")])
(out/"SHA256SUMS").write_text("\n".join(sums)+"\n")
print("EA_RELEASE_OK")
