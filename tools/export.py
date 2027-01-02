"""Export the mod icon and assemble hand-tool nodes around GIANTS Blender geometry."""
import itertools, os, sys, subprocess, shutil
from pathlib import Path
import xml.etree.ElementTree as E
base=Path(__file__).resolve().parents[1]
mod=base/'FS25_DM_RealisticFarmSecurity'
src=base/'build'
game=Path('C:/Program Files (x86)/Farming Simulator 2025')
texture='C:/Program Files/GIANTS Software/GIANTS_Editor_10.0.14/tools/textureTool.exe'
conv=Path(os.environ['APPDATA'])/'Blender Foundation/Blender/5.3/scripts/addons/io_export_i3d_10_0_2/util/i3dConverter.exe'
def compress(source,dest,fmt,mips='0',space='srgb'):
    subprocess.run([texture,'-disableCacheServer','-silent','-ignoreTimestamp','-ignoreHash','-arch','dds','-format',fmt,'-numMipmaps',mips,'-colorSpace',space,'-sourceFiles',str(source),'-targetFile',str(dest)],check=True)
    assert dest.read_bytes()[:4]==b'DDS '
requested=sys.argv[1:] or ['drill','lamp','ladder','meter','camera','alarm','padlock','remote']
if 'lamp' in requested or requested == ['--icon-only']:
    compress(base/'art'/'icon_realisticFarmSecurity.png',mod/'icon_realisticFarmSecurity.dds','bc1')
    if requested == ['--icon-only']:
        sys.exit(0)
if 'lamp' in requested:
    for tag,fmt in [('diffuse','bc1'),('normal','bc5'),('specular','bc1')]:
        stem='kit_'+tag
        compress(base/'art'/(stem+'.png'),src/(stem+'.dds'),fmt,'max','srgb' if tag=='diffuse' else 'linear')
        shutil.copy2(src/(stem+'.dds'),mod/'models')
else:
    for dds in (mod/'models').glob('kit_*.dds'):
        shutil.copy2(dds,src/dds.name)
for item,prefix in [('remote','rc1'),('meter','e100'),('drill','drill'),('padlock','padlock')]:
    if item not in requested:continue
    for tag,fmt in [('diffuse','bc1'),('normal','bc5'),('specular','bc1')]:
        stem=prefix+'_'+tag
        compress(base/'art'/(stem+'.png'),src/(stem+'.dds'),fmt,'max','srgb' if tag=='diffuse' else 'linear')
        shutil.copy2(src/(stem+'.dds'),mod/'models')
for name in requested:
    compress(src/(name+'.png'),mod/'icons'/('store_'+name+'.dds'),'bc7')
    r=E.parse(src/(name+'.i3d')).getroot()
    assert r.find('Asset/Export').get('program')=='blender'
    r.set('name',name+'.i3d')
    files=E.Element('Files')
    r.insert(1,files)
    mats=r.find('Materials')
    if name=='remote':
        mesh,=r.findall('Shapes/IndexedTriangleSet')
        assert mesh.get('name')=='controller' and mesh.find('Vertices').get('uv0')=='true'
        assert [m.get('name') for m in mats.findall('Material')]==['RC1'], 'Rebuild the RC-1 with tools/rc1.py'
        axes=zip(*(map(float,v.get('p').split()) for v in mesh.findall('Vertices/v')))
        limits=[(min(values),max(values)) for values in axes]
        expected=[(-.038,.038),(-.0765,.105),(-.0145,.027)]
        assert len(limits)==3 and all(abs(a-b)<.0001 for pair,ref in zip(limits,expected) for a,b in zip(pair,ref)), 'RC-1 grip envelope moved'
    if name=='meter':
        meshes={m.get('name'):m for m in r.findall('Shapes/IndexedTriangleSet')}
        assert set(meshes)=={'enclosure','pulse','horizontal','vertical'}
        assert [m.get('name') for m in mats.findall('Material')]==['E100'], 'Rebuild the E100 with tools/e100.py'
        assert all(m.find('Vertices').get('uv0')=='true' for m in meshes.values())
        axes=zip(*(map(float,v.get('p').split()) for v in meshes['enclosure'].findall('Vertices/v')))
        limits=[(min(values),max(values)) for values in axes]
        expected=[(-.11337,.11337),(-.182,.1515),(0,.0985)]
        assert len(limits)==3 and all(abs(a-b)<.00005 for pair,ref in zip(limits,expected) for a,b in zip(pair,ref)), 'E100 wall plane or envelope moved'
    if name in ('drill','padlock'):
        parts={o.get('name'):o for o in r.findall('Shapes/IndexedTriangleSet')}
        assert set(parts)==({'lock','keeper'} if name=='padlock' else {'driverBody','chuck'})
        assert [m.get('name') for m in mats.findall('Material')]==[name]
        assert all(o.find('Vertices').get('uv0')=='true' for o in parts.values())
        axes=zip(*(map(float,v.get('p').split()) for k,o in parts.items() if k!='keeper' for v in o.findall('Vertices/v')))
        limits=[(min(values),max(values)) for values in axes]
        expected=[(-.046,.046),(-.064,.094),(-.025,.0285)] if name=='padlock' else [(-.042,.042),(-.1065,.1265),(-.074,.186)]
        assert len(limits)==3 and all(abs(a-b)<.00005 for pair,ref in zip(limits,expected) for a,b in zip(pair,ref)),limits
        if name=='drill':
            bit=[tuple(map(float,v.get('p').split())) for v in parts['chuck'].findall('Vertices/v')]
            end=[p for p in bit if abs(p[2]-.186)<.00001]
            assert end and all(abs((min(ax)+max(ax))/2-q)<1e-5 for ax,q in zip(zip(*end),(0,.082,.186)))
    prefix={'remote':'rc1','meter':'e100','drill':'drill','padlock':'padlock'}.get(name,'kit')
    mats.clear()
    kit=E.SubElement(mats,'Material',name=prefix+'Finish' if prefix!='kit' else 'tradeFinish',materialId='1')
    for i,(tag,kind) in enumerate([('Texture','diffuse'),('Normalmap','normal'),('Glossmap','specular')],1):
        E.SubElement(files,'File',fileId=str(i),filename=prefix+'_'+kind+'.dds')
        E.SubElement(kit,tag,fileId=str(i))
    ids=itertools.count(1)
    scene=r.find('Scene')
    scene.clear()
    def node(p,n,tag='TransformGroup',**kw):
        return E.SubElement(p,tag,name=n,nodeId=str(next(ids)),**kw)
    root=node(scene,name)
    graphics=node(root,'graphics')
    offsets={'meter':'0.245 0.279 -0.585','lamp':'0.245 0.279 -0.585','drill':'0.218 0.253 -0.459','ladder':'0.42 1.62 -0.59'}
    offsets.update(camera='0.23 0.29 -0.64',alarm='0.24 0.28 -0.57',padlock='0.18 0.19 -0.38')
    if name=='remote':
        # HandToolUtil inverts both anchors. The RC-1 sits on the fingers
        # in the relaxed right hand. Preserve the camera offset.
        node(root,'handNode',translation='0.130 0.012 0.032',rotation='113.618 -30.647 2.157')
        node(root,'firstPersonNode',translation='-0.17 0.205 0.39',rotation='0 180 0')
    elif name=='padlock':
        node(root,'handNode',translation='-0.013 0.200 0.030',rotation='-90 0 90')
        node(root,'firstPersonNode',translation='-0.157 0.157 0.39',rotation='0 180 0')
    elif name=='drill':
        node(root,'handNode',translation='-0.039 -0.004 -0.117',rotation='90 90 0')
        node(root,'firstPersonNode',translation='0.204 0.211 -0.459')
    else:
        node(root,'handNode',translation='0 1.62 0' if name=='ladder' else '-0.045 0.045 -0.065',rotation='-135.81 74.229 109.995')
        node(root,'firstPersonNode',translation=offsets[name])
    shapes=r.find('Shapes')
    for mesh in list(shapes):
        ident=mesh.get('name')
        if ident=='climbVolume':
            shapes.remove(mesh)
            continue
        kw=dict(materialIds='1',castsShadows='true',receiveShadows='true',clipDistance='95')
        if ident=='keeper':
            kw.update(visibility='false')
        if name=='meter' and ident in ('horizontal','vertical'):
            for i in range(7):
                for j,(u,v) in enumerate([(0,.013),(.006,.0065),(.006,-.0065),(0,-.013),(-.006,-.0065),(-.006,.0065),(0,0)]):
                    if (ident=='horizontal') != (j in (0,3,6)):continue
                    x=-.066+i*.016+(.006 if i>=4 else 0)+u
                    node(graphics,f'seg{i+1}{j+1}','Shape',shapeId=mesh.get('shapeId'),materialIds='1',
                         translation=f'{x:.5f} {.044+v:.5f} 0.09565',visibility='false',clipDistance='14',castsShadows='false')
            continue
        if name=='meter' and ident=='pulse':
            kw.update(visibility='false',castsShadows='false',clipDistance='14')
        if ident=='ledOn':
            E.SubElement(mats,'Material',name='litGlass',materialId='2',diffuseColor='1 1 1 1',emissiveColor='3 3 2.8 1')
            kw.update(materialIds='2',visibility='false',castsShadows='false')
        node(graphics,ident,'Shape',shapeId=mesh.get('shapeId'),**kw)
    if name=='lamp':
        node(graphics,'pir',translation='0 -0.065 0.123')
        node(graphics,'mount',translation='0 0 0')
        node(graphics,'beam','Light',translation='0 0.046 0.12',rotation='-24 180 0',type='spot',color='4 4 3.8',coneAngle='87',dropOff='2',range='19',emitDiffuse='true',emitSpecular='true',castShadowMap='true',depthMapBias='0.001',depthMapResolution='512',softShadowsLightSize='0.05',softShadowsLightDistance='15',softShadowsDepthBiasFactor='5',softShadowsMaxPenumbraSize='0.5',visibility='false')
    if name=='drill':node(graphics,'tip',translation='0 0.082 0.186')
    if name=='ladder':
        node(graphics,'foot',translation='0 0 0.45')
        node(graphics,'head',translation='0 3.35 -0.088')
        for i in range(12):node(graphics,'rung%02d'%(i+1),translation=f'0 {0.16+i*.28:.3f} 0')
    E.indent(r)
    xml=src/(name+'Scene.i3d')
    E.ElementTree(r).write(xml,encoding='iso-8859-1',xml_declaration=True)
    dest=mod/'models'/(name+'.i3d')
    job=subprocess.run([str(conv),'-in',str(xml),'-out',str(dest)],cwd=game,capture_output=True)
    log=job.stdout+job.stderr
    (src/(name+'Converter.log')).write_bytes(log)
    assert job.returncode==0 and b'Error:' not in log and Path(str(dest)+'.shapes').exists(),log
    print(name,'converted')

