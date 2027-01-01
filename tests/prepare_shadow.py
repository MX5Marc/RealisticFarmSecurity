"""Private test observer and local-only fixture. Never package saves or game data."""
from pathlib import Path
from xml.etree import ElementTree as E
import copy, hashlib, json, os, shutil, subprocess, zipfile
base=Path(__file__).resolve().parents[1]
hub=base.parents[1]/'Hub' if base.parent.name=='Repositories' else base.parents[2]
home=hub/'TestResults/FarmSecurity'
root=home/'shadow/trial'
out=root/'mods'
out.mkdir(parents=True,exist_ok=True)
runtime='FS25_DM_RealisticFarmSecurity'
observer='FS25_DM_SecurityTrial'
original=home/'trial/20261228T171026481/savegame18'
assert E.parse(original/'careerSavegame.xml').findtext('settings/savegameName')=='RFS isolated 18'
assert not any(f.is_dir() for f in original.iterdir())
if not (root/'Fixture').exists():shutil.copytree(original,root/'Fixture')
src=base/'build/ladder.i3d'
if not src.exists():src=home/'RealisticFarmSecurity/build/ladder.i3d'
cube=E.parse(src).find("./Shapes/IndexedTriangleSet[@name='climbVolume']")
assert cube is not None and len(cube.findall("Triangles/t"))==12
scene=E.Element('i3D',name='target',version='1.6')
E.SubElement(E.SubElement(scene,'Asset'),'Export',program='Derwen',version='1')
E.SubElement(scene,'Files')
mats=E.SubElement(scene,'Materials')
shapes=E.SubElement(scene,'Shapes')
nodes=E.SubElement(scene,'Scene')
for i,(name,dimensions,position,color) in enumerate([
    ('receiver',(6.6,.06,5.8),'0 -0.03 1.1','0.72 0.72 0.72 1'),
    ('partition',(.98,1.38,.17),'0 0.69 0','0.64 0.34 0.17 1')],1):
    n=str(i)
    mesh=copy.deepcopy(cube)
    mesh.set('shapeId',n)
    mesh.set('name',name)
    for v in mesh.findall('Vertices/v'):
        point=[float(x) for x in v.get('p').split()]
        v.set('p',' '.join(str((.5 if el>0 else -.5)*length) for el,length in zip(point,dimensions)))
    shapes.append(mesh)
    E.SubElement(mats,'Material',name=name,materialId=n,diffuseColor=color)
    E.SubElement(nodes,'Shape',nodeId=n,shapeId=n,name=name,translation=position,materialIds=n,castsShadows='true',receiveShadows='true')
p=root/'diagnostic.i3d'
E.ElementTree(scene).write(p,encoding='iso-8859-1',xml_declaration=True)
converter=Path(os.environ['APPDATA'])/'Blender Foundation/Blender/5.3/scripts/addons/io_export_i3d_10_0_2/util/i3dConverter.exe'
run=subprocess.run([str(converter),'-in',str(p),'-out',str(root/'target.i3d')],cwd='C:/Program Files (x86)/Farming Simulator 2025',capture_output=True)
assert run.returncode==0 and b'Error:' not in run.stdout+run.stderr
with zipfile.ZipFile(out/(observer+'.zip'),'w',zipfile.ZIP_DEFLATED) as z:
    z.write(base/'tests/trial.xml','modDesc.xml')
    z.write(base/'tests/ShadowTrial.lua','Trial.lua')
    z.write(base/runtime/'icon_realisticFarmSecurity.dds','icon.dds')
    for n in ['target.i3d','target.i3d.shapes']:z.write(root/n,n)
shutil.copyfile(base/'dist'/(runtime+'.zip'),out/(runtime+'.zip'))
assert {p.stem for p in out.iterdir()}=={runtime,observer}
files={p.relative_to(root).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for d in (root/'Fixture',out) for p in d.iterdir()}
(root/'inputs.json').write_text(json.dumps(files,indent=2))
for k,v in files.items():
    if k.startswith('mods/'):print(k,v)
