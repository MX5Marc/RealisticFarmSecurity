"""Assemble a private observer and a copy of the Riverbend lighting fixture in Hub only."""
from pathlib import Path
from xml.etree import ElementTree as E
import hashlib,json,zipfile,shutil
base=Path(__file__).resolve().parents[1]
root=base.parent
assert base.name=='Surveillance' and root.name=='FarmSecurity'
target=root/'surveillance-trial'
fixture=target/'Fixture'
mods=target/'mods'
s='FS25_DM_RealisticFarmSecurity'
q='FS25_DM_SecurityTrial'
source=root/'readout-trial/Fixture'
assert E.parse(source/'careerSavegame.xml').findtext('settings/savegameName')=='RFS readout isolated 18'
assert not any(f.is_symlink() or f.is_dir() for f in source.iterdir())
mods.mkdir(parents=True,exist_ok=True)
if not fixture.exists():
    shutil.copytree(source,fixture)
    xml=E.parse(fixture/'careerSavegame.xml')
    xml.find('settings/savegameName').text='RFS surveillance isolated 18'
    xml.write(fixture/'careerSavegame.xml',encoding='utf-8',xml_declaration=True)
    xml=E.parse(fixture/'placeables.xml')
    fence=E.SubElement(xml.getroot(),'placeable',filename='data/placeables/brandless/fences/US/fence01/fence01.xml',
        uniqueId='placeable834830ebe2764be6822509272728eda3',position='0 0 0',rotation='0 0 0',price='150',age='0',farmId='0')
    group=E.SubElement(fence,'newFence')
    for z in (113,119):
        gate=E.SubElement(group,'segment',id='GATE_2m',start=f'-724.000 0 {z}.000',end=f'-724.000 0 {z+2.22:.3f}')
        E.SubElement(gate,'animatedObject',id='door02',time='0',direction='0')
    xml.write(fixture/'placeables.xml',encoding='utf-8',xml_declaration=True)
with zipfile.ZipFile(mods/(q+'.zip'),'w',zipfile.ZIP_DEFLATED) as z:
    z.write(base/'tests/trial.xml','modDesc.xml')
    z.write(base/'tests/SurveillanceTrial.lua','Trial.lua')
    z.write(base/s/'icon_realisticFarmSecurity.dds','icon.dds')
shutil.copyfile(base/'dist'/(s+'.zip'),mods/(s+'.zip'))
assert {p.stem for p in mods.iterdir()}=={s,q}
files={p.relative_to(target).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for d in (fixture,mods) for p in d.iterdir()}
(target/'inputs.json').write_text(json.dumps(files,indent=2))
for key,v in files.items():
    if key.startswith('mods/'):print(key,v)
