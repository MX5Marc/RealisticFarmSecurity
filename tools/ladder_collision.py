"""Build a player-only static body from the original ladder's guide box.
Run after exporting ladder.i3d from Blender. No carried tool is regenerated.
"""
from pathlib import Path
import os, subprocess
from xml.etree import ElementTree as E

base=Path(__file__).resolve().parents[1]
work=base/'build'
mesh=E.parse(work/'ladder.i3d').find("./Shapes/IndexedTriangleSet[@name='climbVolume']")
assert mesh is not None and len(mesh.findall('Triangles/t'))==12
mesh.set('shapeId','1')
mesh.set('name','railEnvelope')
# Bake the guide to rail size in metres. Origin at foot centre, no node scaling.
for vertex in mesh.findall('Vertices/v'):
    x,y,z=map(float,vertex.get('p').split())
    vertex.set('p',' '.join(str(v) for v in ((.24 if x>0 else -.24),(3.39 if y>0 else .01),(.035 if z>0 else -.035))))
scene=E.Element('i3D',name='ladderBody',version='1.6')
E.SubElement(E.SubElement(scene,'Asset'),'Export',program='Derwen',version='1')
E.SubElement(scene,'Files')
E.SubElement(E.SubElement(scene,'Materials'),'Material',name='collision',materialId='1')
E.SubElement(scene,'Shapes').append(mesh)
E.SubElement(E.SubElement(scene,'Scene'),'Shape',name='ladderBody',shapeId='1',nodeId='1',
    static='true',nonRenderable='true',castsShadows='false',receiveShadows='false',
    materialIds='1',collisionFilterGroup='0x1',collisionFilterMask='0x100000')
source=work/'ladderBodySource.i3d'
E.indent(scene)
E.ElementTree(scene).write(source,encoding='iso-8859-1',xml_declaration=True)
conv=Path(os.environ['APPDATA'])/'Blender Foundation/Blender/5.3/scripts/addons/io_export_i3d_10_0_2/util/i3dConverter.exe'
dest=base/'FS25_DM_RealisticFarmSecurity/models/ladderBody.i3d'
run=subprocess.run([str(conv),'-in',str(source),'-out',str(dest)],
    cwd='C:/Program Files (x86)/Farming Simulator 2025',capture_output=True)
log=run.stdout+run.stderr
(work/'ladderBodyConverter.log').write_bytes(log)
assert not run.returncode and b'Error:' not in log and Path(str(dest)+'.shapes').exists(),log
print('Converted',dest.name)
