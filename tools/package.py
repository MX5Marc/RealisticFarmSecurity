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
    if f.name in ('drill.i3d','padlock.i3d'):
        lock=f.stem=='padlock'
        assert set(scene.xpath('//Shape/@name'))==({'lock','keeper'} if lock else {'driverBody','chuck'})
        if lock:
            assert scene.xpath('//Shape[@name="keeper"]/@visibility')==['false']
        assert len(scene.xpath('//Material'))==1
        assert scene.xpath('//Files/File/@filename')==[f.stem+'_'+kind+'.dds' for kind in ('diffuse','normal','specular')]
        for tag,side in [('diffuse',1024),('normal',512),('specular',512)]:
            header=(f.parent/(f.stem+'_'+tag+'.dds')).read_bytes()[:128]
            assert header[:4]==b'DDS ' and all(int.from_bytes(header[i:i+4],'little')==side for i in (12,16))
            assert int.from_bytes(header[28:32],'little')==(side//4).bit_length()
        if lock:
            assert scene.xpath('//TransformGroup[@name="firstPersonNode"]/@rotation')==['0 180 0']
        else:
            assert scene.xpath('//TransformGroup[@name="graphics"]/TransformGroup[@name="tip"]/@translation')==['0 0.082 0.186']
        print('PASS tool meshes and texture set',f.stem)
    if f.name=='remote.i3d':
        # HandToolUtil aligns the anchor to the pitch node using its inverse.
        # The labelled face of the controller is local +Z, and the camera
        # looks along pitch +Z. Check the resulting pose, including its side.
        from math import radians, cos, sin, isclose
        root=scene.xpath('/i3D/Scene/TransformGroup')[0]
        fp=root.find("TransformGroup[@name='firstPersonNode']")
        hand=root.find("TransformGroup[@name='handNode']")
        assert hand.get('translation')=='0.130 0.012 0.032' and hand.get('rotation')=='113.618 -30.647 2.157'
        assert scene.xpath('//Shape/@name')==['controller'] and len(scene.xpath('//Material'))==1
        assert scene.xpath('//Files/File/@filename')==['rc1_'+kind+'.dds' for kind in ('diffuse','normal','specular')]
        for tag,side in [('diffuse',1024),('normal',512),('specular',512)]:
            with (f.parent/('rc1_'+tag+'.dds')).open('rb') as dds:
                header=dds.read(128)
            assert header[:4]==b'DDS ' and all(int.from_bytes(header[i:i+4],'little')==side for i in (12,16))
            # GIANTS textureTool max stops at one 4 x 4 compression block.
            assert int.from_bytes(header[28:32],'little')==(side//4).bit_length(), 'RC-1 missing mipmaps'
        x,y,z=map(float,fp.get('translation').split())
        pitch,yaw,roll=map(radians,map(float,fp.get('rotation','0 0 0').split()))
        assert pitch==roll==0 and cos(yaw)<-0.99999 and z>0, 'controller face must point towards player'
        held=(-cos(yaw)*x+sin(yaw)*z,-y,-sin(yaw)*x-cos(yaw)*z)
        assert all(isclose(a,b,abs_tol=0.0001) for a,b in zip(held,(-0.17,-0.205,0.39))), 'controller moved'
        print('PASS controller faces player at the original first-person position')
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
        assert scene.xpath('//Files/File/@filename')==['e100_'+tag+'.dds' for tag in ('diffuse','normal','specular')]
        assert len(scene.xpath('//Material'))==1 and len({o.get('shapeId') for o in parts})==4
        strokes={o.get('name'):o for o in parts if o.get('name').startswith('seg')}
        for i,x in enumerate((-.066,-.050,-.034,-.018,.004,.020,.036),1):
            for j,(dx,y) in enumerate(((0,.057),(.006,.0505),(.006,.0375),(0,.031),(-.006,.0375),(-.006,.0505),(0,.044)),1):
                seg=strokes[f'seg{i}{j}']
                pos=list(map(float,seg.get('translation').split()))
                assert len(pos)==3 and all(abs(a-b)<1e-6 for a,b in zip(pos,(x+dx,y,.09565)))
                source='seg11' if j in (1,4,7) else 'seg12'
                assert seg.get('shapeId')==strokes[source].get('shapeId') and seg.get('clipDistance')=='14'
        for tag,side in [('diffuse',1024),('normal',512),('specular',512)]:
            with (f.parent/('e100_'+tag+'.dds')).open('rb') as dds:
                header=dds.read(128)
            assert header[:4]==b'DDS ' and all(int.from_bytes(header[i:i+4],'little')==side for i in (12,16))
            assert int.from_bytes(header[28:32],'little')==(side//4).bit_length(), 'E100 missing mipmaps'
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
