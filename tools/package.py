"""Deterministic runtime-only ZIP and installed schema checks."""
import hashlib,wave,zipfile
from pathlib import Path
from lxml import etree as E
base=Path(__file__).resolve().parents[1]
mod=base/'FS25_DM_RealisticFarmSecurity'
schemas=Path('C:/Program Files (x86)/Farming Simulator 2025/shared/xml/schema')
for f in sorted(mod.rglob('*.xml')):
    xml=E.parse(str(f))
    kind=xml.getroot().tag
    schema=E.XMLSchema(E.parse(str(schemas/(kind+'.xsd'))))
    schema.assertValid(xml)
    for ref in xml.xpath('//sourceFile/@filename|//specialization/@filename|//storeItem/@xmlFilename|//iconFilename/text()|//base/filename/text()|//storeData/image/text()'):
        assert (mod/ref).is_file(),ref
    print('XSD PASS',f.name)
for f in sorted(mod.rglob('*.i3d')):
    scene=E.parse(str(f))
    for ref in scene.xpath('//Files/File/@filename|//Shapes/@externalShapesFile'):
        assert (f.parent/ref).is_file(),ref
    if f.name=='ladderBody.i3d':
        body,=scene.xpath('/i3D/Scene/*')
        assert body.tag=='Shape' and body.get('name')=='ladderBody'
        assert body.get('static')=='true' and body.get('nonRenderable')=='true'
        assert int(body.get('collisionFilterGroup'),0)==1 and int(body.get('collisionFilterMask'),0)==1<<20
    else:
        assert scene.xpath('//Scene/TransformGroup/*/@name')==['graphics','handNode','firstPersonNode']
        assert not scene.xpath('//Scene//*[@static="true" or @dynamic="true" or @kinematic="true"]')
    if f.name=='lamp.i3d':
        beam,=scene.xpath('/i3D/Scene/TransformGroup/TransformGroup[@name="graphics"]/Light[@name="beam"]')
        assert beam.get('type')=='spot' and beam.get('visibility')=='false'
        assert beam.get('castShadowMap')=='true' and beam.get('depthMapResolution')=='512', 'PIR shadow map lost'
        for key,expected in {'depthMapBias':.001,'softShadowsLightSize':.05,'softShadowsLightDistance':15,
                             'softShadowsDepthBiasFactor':5,'softShadowsMaxPenumbraSize':.5}.items():
            assert float(beam.get(key,'nan'))==expected, 'PIR shadow setting changed: '+key
        assert beam.get('range')=='19' and beam.get('coneAngle')=='87' and beam.get('color')=='4 4 3.8'
        print('PASS PIR beam has a 512 px shadow map and starts off')
    if f.name=='meter.i3d':
        parts=scene.xpath('/i3D/Scene/TransformGroup/TransformGroup[@name="graphics"]/Shape')
        names={o.get('name') for o in parts}
        assert len(parts)==51 and names=={'pulse','enclosure'}|{f'seg{i}{j}' for i in range(1,8) for j in range(1,8)}
        assert all(o.get('visibility')=='false' for o in parts if o.get('name')!='enclosure')
        print('PASS electricity monitor has seven controllable digits and a status lamp')
assert (mod/'models/lamp.i3d').is_file()
assert (mod/'models/ladderBody.i3d').is_file()
assert (mod/'sounds/drill_install.ogg').read_bytes()[:4]==b'OggS'
assert (mod/'sounds/siren.ogg').read_bytes()[:4]==b'OggS'
for name in ['camera','alarm','padlock','remote']:
    assert (mod/f'items/{name}.xml').is_file()
    assert (mod/f'models/{name}.i3d.shapes').stat().st_size>100
assert E.parse(str(mod/'models/alarm.i3d')).xpath('//Shape[@name="ledOn" and @visibility="false"]')
with wave.open(str(base/'art/drill_install.wav')) as w:
    assert w.getparams()[:4]==(1,2,44100,185220),w.getparams()
dist=base/'dist'
dist.mkdir(exist_ok=True)
p=dist/(mod.name+'.zip')
with zipfile.ZipFile(p,'w') as z:
    for f in sorted(mod.rglob('*')):
        if not f.is_file():continue
        assert f.suffix in ('.lua','.xml','.ogg','.i3d','.shapes','.dds')
        item=zipfile.ZipInfo(f.relative_to(mod).as_posix(),(2026,12,28,0,0,0))
        z.writestr(item,f.read_bytes(),compress_type=zipfile.ZIP_DEFLATED,compresslevel=9)
with zipfile.ZipFile(p) as z:
    assert 'modDesc.xml' in z.namelist() and not z.testzip()
    print(p.name,len(z.namelist()),hashlib.sha256(p.read_bytes()).hexdigest())
