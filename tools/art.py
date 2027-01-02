"""Build the original editable models, export through GIANTS and render catalogue views."""
import bpy, addon_utils, bmesh, math, sys, os
from pathlib import Path
from mathutils import Vector as V
from math import pi, sin, cos
base=Path(__file__).resolve().parents[1]
out=base/'build'
out.mkdir(exist_ok=True)
os.chdir(out)
bpy.context.preferences.filepaths.save_version=0
bpy.context.preferences.edit.use_global_undo=False
bpy.context.preferences.filepaths.file_preview_type='NONE'
addon_utils.enable('io_export_i3d_10_0_2',default_set=False)
from io_export_i3d_10_0_2 import i3d_export
i3d_export.dcc.UIShowError=print
i3d_export.dcc.UIAddMessage=print
s=bpy.context.scene
def group(name):
    global parts
    parts=[]
    groups[name]=parts

# Dimensions in metres. Blender -Y is the installed light's outward direction.
def finish(o,k,bevel):
    if bevel:
        bm=bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.bevel(bm,geom=list(bm.edges),offset=bevel,segments=2,affect='EDGES',clamp_overlap=True)
        bm.to_mesh(o.data)
        bm.free()
    o.data.materials.append(material)
    m=o.data
    m.update()
    uv=m.uv_layers.active or m.uv_layers.new(name='kit')
    for f in m.polygons:
        a,b=sorted(range(3),key=lambda j:abs(f.normal[j]))[:2]
        vs=[m.vertices[m.loops[l].vertex_index].co for l in f.loop_indices]
        def tex(p,j):
            lo=min(v[j] for v in vs)
            return .08+.84*(p[j]-lo)/max(.00001,max(v[j] for v in vs)-lo)
        for l,p in zip(f.loop_indices,vs):
            uv.data[l].uv=((k%4+tex(p,a))/4,1-(k//4+tex(p,b))/4)
    parts.append(o)
    return o
def box(loc,d,k,r=0,tilt=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    o=bpy.context.object
    o.dimensions=d
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.rotation_euler.x=tilt
    return finish(o,k,r)
def pin(a,b,r,k,n=16,r2=None):
    a,b=V(a),V(b)
    bpy.ops.mesh.primitive_cone_add(vertices=n,radius1=r,radius2=r if r2 is None else r2,depth=(b-a).length,location=(a+b)/2)
    o=bpy.context.object
    o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    return finish(o,k,0)
def axial(y1,y2,z,r,k,n=20,r2=None):
    pin((0,y1,z),(0,y2,z),r,k,n,r2)
def lamp():
    group('bracket')
    box((0,-.004,0),(.177,.008,.033),2,.002)
    for q in (-1,1):
        box((q*.106,-.004,.024),(.048,.008,.081),2,.002)
        box((q*.128,-.044,.046),(.006,.081,.029),2,.002)
        pin((q*.118,-.078,.046),(q*.136,-.078,.046),.011,3,8)
        for z in (-.007,.05):
            pin((q*.098,-.007,z),(q*.098,-.012,z),.005,1,10)
            pin((q*.098,-.012,z),(q*.098,-.013,z),.0035,3,6)
    group('housing')
    box((0,-.074,.046),(.241,.052,.145),0,.011)
    for i in range(19):
        box((-.099+.011*i,-.046,.046),(.004,.017,.108),0,.001)
    box((0,-.098,.046),(.236,.012,.14),1,.004)
    box((0,-.105,.046),(.214,.005,.119),3,.002)
    box((0,-.108,.046),(.195,.002,.101),6)
    for i in range(8):
        for j in range(4):
            box((-.079+.0226*i,-.1095,.013+.022*j),(.014,.002,.012),7)
    for q in (-1,1):
        for z in (-.013,.105):pin((q*.11,-.104,z),(q*.11,-.106,z),.003,2,8)
    box((0,-.078,-.036),(.032,.03,.03),1,.004)
    box((0,-.08,-.065),(.077,.053,.049),0,.009)
    axial(-.102,-.11,-.065,.022,1,24)
    axial(-.11,-.121,-.065,.019,6,24,.014)
    for i in range(5):
        box((0,-.1215,-.075+.005*i),(.02,.001,.001),8)
    group('ledOn')
    box((0,-.111,.046),(.197,.001,.102),6)
def label(text,x,y,z,width,height,k):
    bpy.ops.object.text_add(location=(x,-y,z),rotation=(pi/2,0,0))
    o=bpy.context.object
    o.data.body=text
    o.data.align_x='CENTER'
    o.data.align_y='CENTER'
    o.data.resolution_u=2
    o.data.space_character=1.12
    bpy.ops.object.convert(target='MESH')
    o=bpy.context.object
    bpy.context.view_layer.update()
    o.scale.x=width/o.dimensions.x
    o.scale.y=height/o.dimensions.y
    finish(o,k,0)

def ladder():
    group('rails')
    for q in (-1,1):
        x=q*.219
        box((x,0,1.7),(.031,.069,3.36),3,.003)
        for y in (-.026,.026):
            box((x+q*.016,y,1.7),(.003,.004,3.33),2)
        box((x,0,.034),(.044,.085,.068),1,.005)
        box((x,0,3.37),(.04,.079,.06),1,.005)
        box((x,.05,3.35),(.047,.058,.066),0,.003)
        box((x,.082,3.35),(.046,.012,.061),1,.002)
        for z in (.08,3.32):box((x,0,z),(.034,.072,.021),5,.002)
    group('treads')
    for i in range(12):
        z=.16+.28*i
        box((0,0,z),(.422,.04,.028),3,.003)
        for y in (-.014,-.007,0,.007,.014):box((0,y,z+.014),(.404,.002,.002),2)
        for q in (-1,1):pin((q*.233,0,z),(q*.237,0,z),.012,2,10)
    group('climbVolume')
    box((0,0,0),(.66,.94,3.22),0)

def camera():
    group('bullet')
    axial(0,-.012,-.022,.055,0,32)
    axial(-.012,-.028,-.022,.053,6,32,.049)
    for x in [-.031,.031]:
        for z in [-.049,.005]:pin((x,-.028,z),(x,-.031,z),.004,2,8)
    pin((0,-.025,-.022),(0,-.09,.024),.019,3)
    pin((-.035,-.09,.024),(.035,-.09,.024),.022,0)
    pin((-.038,-.09,.024),(.038,-.09,.024),.012,2,8)
    # Aim the optic down the same 16 degrees as the live view.
    a=math.radians(16)
    def pos(t,x=0,h=0):
        return x,-.09-t*cos(a)-h*sin(a),.024-t*sin(a)+h*cos(a)
    def ring(t,end,r,k):pin(pos(t),pos(end),r,k,36)
    ring(.01,.151,.049,6)
    ring(.026,.03,.05,2)
    ring(.127,.136,.05,4)
    ring(.15,.158,.048,1)
    ring(.158,.16,.042,0)
    ring(.16,.166,.026,2)
    ring(.166,.168,.023,1)
    ring(.168,.17,.017,4)
    ring(.17,.171,.015,1)
    pin(pos(.171,.006,.007),pos(.172,.006,.007),.003,8)
    for i in range(12):
        x,h=.034*cos(i*pi/6),.034*sin(i*pi/6)
        pin(pos(.159,x,h),pos(.161,x,h),.004,8)
    box(pos(.102,0,.049),(.104,.176,.009),6,.004,a)
    for x in [-.048,.048]:box(pos(.104,x,.039),(.007,.17,.02),6,.003,a)
    for i in range(5):
        box(pos(.045+i*.009,.048,0),(.004,.004,.026),2,.001,a)

def alarm():
    group('bellBox')
    box((0,-.012,0),(.19,.024,.261),0,.01)
    box((0,-.052,0),(.204,.074,.269),6,.016)
    box((0,-.089,.054),(.175,.009,.113),0,.004)
    label('DERWEN',0,.094,.091,.106,.014,6)
    for j in range(6):
        for x in [-.039,.039]:box((x,-.094,.015+.011*j),(.07,.004,.005),1,.001)
    box((0,-.09,-.035),(.088,.009,.051),2,.004)
    axial(-.093,-.11,-.035,.021,8,24,.016)
    for x in [-.075,.075]:pin((x,-.089,-.035),(x,-.092,-.035),.005,2,8)
    box((0,-.07,-.092),(.193,.053,.048),5,.01)
    for j in range(4):box((0,-.096,-.108+j*.01),(.173,.004,.003),7,.001)
    group('ledOn')
    box((0,-.098,-.092),(.171,.004,.031),6,.002)

def build(name):
    global groups,material
    for o in list(s.objects):bpy.data.objects.remove(o,do_unlink=True)
    bpy.ops.object.delete()
    groups={}
    material=bpy.data.materials.new('Trade finish')
    dict(lamp=lamp,ladder=ladder,camera=camera,alarm=alarm)[name]()
    objects={}
    for key,parts in groups.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in parts:o.select_set(True)
        bpy.context.view_layer.objects.active=parts[0]
        if len(parts)>1:bpy.ops.object.join()
        obj=parts[0]
        bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
        obj.name=key
        obj.data.name=key
        objects[key]=obj
        print(key, sum(len(f.vertices)-2 for f in obj.data.polygons),'triangles')
    cfg=s.I3D_UIexportSettings
    cfg.i3D_exportUseSoftwareFileName=False
    cfg.i3D_exportFileLocation=str(out/(name+'.i3d'))
    cfg.i3D_binaryFiles=False
    bpy.context.view_layer.update()
    with bpy.context.temp_override(area=next(a for a in bpy.context.screen.areas if a.type=='VIEW_3D')):
        i3d_export.I3DExportAll()
    for k,o in objects.items():
        if k in ('climbVolume','ledOn'):o.hide_render=True;o.hide_set(True)
    material.use_nodes=True
    nodes=material.node_tree
    p=nodes.nodes.get('Principled BSDF')
    t=nodes.nodes.new('ShaderNodeTexImage')
    t.image=bpy.data.images.load(str(base/'art/kit_diffuse.png'),check_existing=True)
    t.location=(-460,220)
    nodes.links.new(t.outputs[0],p.inputs['Base Color'])
    p.inputs['Roughness'].default_value=.39
    p.inputs['Metallic'].default_value=.37
    centre,view,width={'camera':((0,-.138,0),(1,-.94,.15),.314),
        'alarm':((0,-.05,0),(.47,-1,.25),.363),
        'lamp':((0,-.056,.012),(.53,-1,.38),.365),'ladder':((0,0,1.7),(.6,-1,.96),2.91)}[name]
    centre=V(centre)
    bpy.ops.object.camera_add(location=centre+V(view)*3)
    cam=s.camera=bpy.context.object
    cam.data.type='ORTHO'
    cam.data.ortho_scale=width
    cam.rotation_euler=(centre-cam.location).to_track_quat('-Z','Y').to_euler()
    if name=='ladder':cam.rotation_euler.rotate_axis('Z',-.61)
    for pos,energy in [((-2,-2,3),270),((2,-1,1),110),((0,2,2),350)]:
        bpy.ops.object.light_add(type='AREA',location=centre+V(pos))
        l=bpy.context.object
        l.rotation_euler=(-V(pos)).to_track_quat('-Z','Y').to_euler()
        l.data.energy=energy
        l.data.size=2
    s.render.engine='CYCLES'
    s.cycles.samples=12
    s.render.resolution_percentage=100
    s.render.resolution_x=s.render.resolution_y=512
    s.render.film_transparent=True
    s.render.image_settings.file_format='PNG'
    s.render.image_settings.color_mode='RGBA'
    s.render.filepath=str(out/(name+'.png'))
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(base/'art'/(name+'.blend')))
    bpy.ops.render.render(write_still=True)
names=sys.argv[sys.argv.index('--')+1:]
for name in names:
    if name not in ('meter','remote','drill','padlock'):build(name)
if 'meter' in names:
    import runpy
    runpy.run_path(str(base/'tools'/'e100.py'),run_name='__main__')
if 'remote' in names:
    import runpy
    runpy.run_path(str(base/'tools'/'rc1.py'),run_name='__main__')

for name in ('padlock','drill'):
    if name in names:
        import runpy
        runpy.run_path(str(base/'tools'/'hardware.py'),init_globals={'item':name},run_name='__main__')
