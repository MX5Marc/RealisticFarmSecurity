"""Create the two-ZIP isolated observer fixture outside all playable profiles."""
from pathlib import Path
import zipfile, shutil, hashlib, json, sys
import xml.etree.ElementTree as E
base=Path(__file__).resolve().parents[1]
hub=base.parents[1]/'Hub' if base.parent.name=='Repositories' else base.parents[2]
assert (hub/'TestResults/FarmSecurity/Trial.ps1').is_file(), 'Requires the local FarmSecurity harness'
target=hub/'TestResults/FarmSecurity/trial'
target.mkdir(exist_ok=True)
mods=target/'mods'
mods.mkdir(exist_ok=True)
name='FS25_DM_RealisticFarmSecurity'
observer='FS25_DM_SecurityTrial'
shutil.copyfile(base/'dist'/(name+'.zip'),mods/(name+'.zip'))
with zipfile.ZipFile(mods/(observer+'.zip'),'w',zipfile.ZIP_DEFLATED) as z:
    z.write(base/'tests/trial.xml','modDesc.xml')
    z.write(base/'tests'/('LadderTrial.lua' if '--ladder' in sys.argv else 'Trial.lua'),'Trial.lua')
    z.write(base/name/'icon_realisticFarmSecurity.dds','icon.dds')
fixture=target/'Fixture'
if not fixture.exists():
    origin=hub/'TestResults/DLH/run001/Fixture'
    fixture.mkdir()
    for f in origin.iterdir():
        if f.is_file() and not f.name.startswith('DLH_'):shutil.copyfile(f,fixture/f.name)
    xml=E.parse(fixture/'careerSavegame.xml')
    r=xml.getroot()
    assert r.findtext('settings/mapId')=='MapUS' and r.findtext('settings/savegameName')=='DLH trial 001'
    r.find('settings/savegameName').text='RFS isolated 18'
    for item in r.findall('mod'):r.remove(item)
    for f in sorted(mods.glob('*.zip')):
        with zipfile.ZipFile(f) as z:desc=E.fromstring(z.read('modDesc.xml'))
        E.SubElement(r,'mod',modName=f.stem,title=desc.findtext('title/en'),version=desc.findtext('version'),required='false')
    E.indent(xml)
    xml.write(fixture/'careerSavegame.xml',encoding='utf-8',xml_declaration=True)
assert {p.stem for p in mods.iterdir()}=={name,observer}
files={p.relative_to(target).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for d in (fixture,mods) for p in d.iterdir()}
(target/'inputs.json').write_text(json.dumps(files,indent=2))

