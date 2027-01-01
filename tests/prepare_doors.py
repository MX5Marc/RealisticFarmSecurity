"""Build a separate Hub fixture from a copy of the previous private Riverbend trial."""
from pathlib import Path
from xml.etree import ElementTree as E
import hashlib,json,zipfile,shutil
base=Path(__file__).resolve().parents[1]
root=base.parent
assert base.name=='Doors' and root.name=='FarmSecurity'
target=root/'door-trial'
fixture=target/'Fixture'
mods=target/'mods'
s='FS25_DM_RealisticFarmSecurity'
q='FS25_DM_SecurityTrial'
b='FS25_DM_NorthWalesSheepBarn'
source=root/'surveillance-trial/Fixture'
assert E.parse(source/'careerSavegame.xml').findtext('settings/savegameName')=='RFS surveillance isolated 18'
assert not any(f.is_symlink() or f.is_dir() for f in source.iterdir())
barn=root.parent/'NorthWalesSheepBarn-06'/(b+'.zip')
assert hashlib.sha256(barn.read_bytes()).hexdigest()=='30554ca299a326ba40373d5e6f2c31eab3556268b06bd3a4ad38c86be312fee6'
mods.mkdir(parents=True,exist_ok=True)
if not fixture.exists():
    shutil.copytree(source,fixture)
    xml=E.parse(fixture/'careerSavegame.xml')
    xml.find('settings/savegameName').text='RFS doors isolated 18'
    E.SubElement(xml.getroot(),'mod',modName=b,version='1.4.0.0',title='North Wales Sheep Barn',required='false')
    xml.write(fixture/'careerSavegame.xml',encoding='utf-8',xml_declaration=True)
    xml=E.parse(fixture/'placeables.xml')
    for item in list(xml.findall('placeable')):
        if item.get('filename','').endswith('/sheepBarnSmall.xml'):
            xml.getroot().remove(item)
    for i,(path,pos) in enumerate([
            ('data/placeables/brandless/toolSheds/toolShed01/toolShed01.xml','-925 42.99 187'),
            ('data/placeables/rudolfHormann/garageSmall/garageSmall.xml','-878 42.99 187'),
            ('data/placeables/groha/variko/variko.xml','-904 42.99 145'),
            ('$moddir$'+b+'/sheepFold.xml','-704 47.18 232')],1):
        E.SubElement(xml.getroot(),'placeable',filename=path,uniqueId='placeable4100000000000000000000000000000'+str(i),
                     position=pos,rotation='0 0 0',price='100',age='0',farmId='1')
    xml.write(fixture/'placeables.xml',encoding='utf-8',xml_declaration=True)
with zipfile.ZipFile(mods/(q+'.zip'),'w',zipfile.ZIP_DEFLATED) as z:
    z.write(base/'tests/trial.xml','modDesc.xml')
    z.write(base/'tests/DoorTrial.lua','Trial.lua')
    z.write(base/s/'icon_realisticFarmSecurity.dds','icon.dds')
shutil.copyfile(base/'dist'/(s+'.zip'),mods/(s+'.zip'))
shutil.copyfile(barn,mods/(b+'.zip'))
assert {p.stem for p in mods.iterdir()}=={s,q,b}
files={p.relative_to(target).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for d in (fixture,mods) for p in d.iterdir()}
(target/'inputs.json').write_text(json.dumps(files,indent=2))
for key,v in files.items():
    if key.startswith('mods/'):print(key,v)
