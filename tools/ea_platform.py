# Run with vitis -s tools/ea_platform.py
import vitis
import pathlib
import time
root=pathlib.Path.cwd()
ws=root/"build/vitis-final"
client=vitis.create_client()
try:
    client.set_workspace(str(ws))
    p=client.create_platform_component(name="ea_platform",hw_design=str(root/"build/zybo/audio.xsa"),
        os="standalone",cpu="ps7_cortexa9_0",domain_name="audio_bsp",generate_dtb=False)
    p.build()
    print("EA_PLATFORM_BUILT")
finally:
    vitis.dispose()
