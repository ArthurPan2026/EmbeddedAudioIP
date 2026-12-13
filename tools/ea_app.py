import pathlib
import vitis
root=pathlib.Path.cwd()
ws=root/"build/vitis-final"
client=vitis.create_client()
try:
    client.set_workspace(str(ws))
    platform=ws/"ea_platform/export/ea_platform/ea_platform.xpfm"
    assert platform.is_file()
    app=client.create_app_component(name="audio_demo",platform=str(platform),domain="audio_bsp",template="empty_application")
    app.import_files(from_loc=str(root/"software"),files=["ssm2603.c","ssm2603.h","ea_zynq.h","ea.h","ea_regs.h"],dest_dir_in_cmp="src")
    app.import_files(from_loc=str(root/"examples/zybo"),files=["main.c"],dest_dir_in_cmp="src")
    app.build()
    assert (ws/"audio_demo/build/audio_demo.elf").is_file()
    print("EA_APPLICATION_BUILT")
finally:
    vitis.dispose()
