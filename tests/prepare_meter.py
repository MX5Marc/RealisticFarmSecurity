"""Build an isolated 60x, 23:50 month-end copy of the old test fixture."""
from pathlib import Path
from xml.etree import ElementTree as E
import hashlib, json, shutil, zipfile

base=Path(__file__).resolve().parents[1]
hub=base.parents[1]/'Hub' if base.parent.name=='Repositories' else base.parents[2]
home=hub/'TestResults/FarmSecurity'
target=home/'meter-trial'
original=home/'trial/20261228T171026481/savegame18'
fixture=target/'Fixture'
mods=target/'mods'
runtime='FS25_DM_RealisticFarmSecurity'
observer='FS25_DM_SecurityTrial'
assert E.parse(original/'careerSavegame.xml').findtext('settings/savegameName')=='RFS isolated 18'
assert not any(p.is_dir() or p.is_symlink() for p in original.iterdir())
mods.mkdir(parents=True,exist_ok=True)
if not fixture.exists():
    shutil.copytree(original,fixture)
    for filename,changes in [
        ('careerSavegame',{'settings/savegameName':'RFS meter isolated 18','settings/timeScale':'60'}),
        ('environment',{'dayTime':'1430','currentDay':'30'})]:
        path=fixture/(filename+'.xml')
        xml=E.parse(path)
        for key,value in changes.items():
            xml.find(key).text=value
        xml.write(path,encoding='utf-8',xml_declaration=True)
with zipfile.ZipFile(mods/(observer+'.zip'),'w',zipfile.ZIP_DEFLATED) as z:
    z.write(base/'tests/trial.xml','modDesc.xml')
    z.write(base/'tests/MeterTrial.lua','Trial.lua')
    z.write(base/runtime/'icon_realisticFarmSecurity.dds','icon.dds')
shutil.copyfile(base/'dist'/(runtime+'.zip'),mods/(runtime+'.zip'))
assert {p.stem for p in mods.iterdir()}=={runtime,observer}
files={p.relative_to(target).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for d in (fixture,mods) for p in d.iterdir()}
(target/'inputs.json').write_text(json.dumps(files,indent=2))
for k,v in files.items():
    if k.startswith('mods/'):print(k,v)
