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
def drill():
    group('driverBody')
    box((0,.012,-.081),(.078,.111,.048),0,.008)
    box((0,.012,-.1),(.079,.108,.013),1,.003)
    box((0,.012,-.058),(.071,.095,.016),4,.004)
    box((0,.018,-.051),(.058,.062,.017),1,.005)
    box((0,-.043,-.067),(.04,.008,.013),5,.002)
    box((0,.002,.005),(.041,.052,.137),4,.012,-.17)
    box((0,.013,-.002),(.043,.038,.108),1,.009,-.17)
    for i in range(6):
        box((0,.014-i*.0018,-.033+i*.011),(.044,.033,.003),0,.001,-.17)
    box((0,-.03,.038),(.026,.02,.025),1,.005,-.24)
    box((0,-.02,.056),(.057,.012,.009),5,.002)
    axial(.066,-.039,.082,.038,4,28)
    axial(.073,.059,.082,.029,1,28,.039)
    axial(.074,.073,.082,.024,0)
    box((0,.007,.119),(.031,.042,.008),0,.003)
    box((0,.012,.124),(.021,.02,.005),5,.001)
    for q in (-1,1):
        box((q*.037,.001,.082),(.005,.051,.023),0,.002)
        for i in range(4):box((q*.036,.032+i*.007,.081),(.006,.003,.021),1,.001,-.22)
        for y in (-.03,.025):
            pin((q*.036,y,.083),(q*.041,y,.083),.003,2,8)
        box((q*.039,.016,-.081),(.002,.057,.016),2)
        for i in range(3):box((q*.041,-.004+i*.009,-.081),(.002,.005,.008),5)
    axial(-.038,-.052,.082,.036,2,24,.032)
    axial(-.052,-.078,.082,.032,1,24,.029)
    for i in range(18):
        a=i*pi/9
        pin((.031*cos(a),-.054,.082+.031*sin(a)),(.029*cos(a),-.075,.082+.029*sin(a)),.002,0,6)
    group('chuck')
    for a,b,r,t,k in [(-.078,-.084,.029,.029,5),(-.084,-.113,.027,.021,0),(-.113,-.125,.021,.011,2),(-.125,-.139,.009,.008,1),(-.139,-.18,.0034,.0034,3),(-.18,-.186,.0034,.0006,2)]:
        axial(a,b,.082,r,k,24 if r>.01 else 6,t)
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

def meter():
    group('enclosure')
    box((0,-.008,0),(.205,.016,.285),0,.006)
    box((0,-.038,0),(.224,.054,.303),3,.012)
    box((0,-.065,0),(.222,.005,.3),1,.002)
    box((0,-.078,.038),(.224,.022,.225),6,.009)
    box((0,-.078,-.113),(.224,.023,.073),3,.007)
    box((0,-.090,.038),(.186,.005,.158),0,.002)
    box((0,-.093,.097),(.183,.003,.034),4,.001)
    label("DERWEN",-.038,.095,.097,.085,.013,6)
    label("E  100",.057,.095,.097,.038,.008,6)
    box((0,-.093,.043),(.164,.004,.059),1,.001)
    box((0,-.095,.043),(.155,.002,.050),8)
    box((-.007,-.0968,.031),(.0028,.001,.0028),1)
    label('kWh',.060,.097,.036,.022,.008,1)
    label('MONTH',.058,.097,.056,.026,.0045,1)
    label('ELECTRICITY',-.046,.093,-.012,.068,.007,6)
    for x in (.034,.066):
        pin((x,-.091,-.013),(x,-.095,-.013),.010,1,16)
        pin((x,-.094,-.013),(x,-.097,-.013),.006,4 if x<.05 else 5,16)
    for x in (-.099,.099):
        for z in (.128,-.059,-.113):
            pin((x,-.088,z),(x,-.091,z),.0055,2,12)
            box((x,-.0915,z),(.007,.001,.0015),1)
        for z in (-.033,.006,.045,.084):
            box((x*1.13,-.04,z),(.003,.026,.006),2,.001)
    for x in (-.067,-.022,.022,.067):
        for z,h,r,k,n in [(-.151,.008,.017,0,6),(-.159,.009,.013,1,12),(-.168,.011,.016,0,8),(-.178,.004,.009,1,12)]:
            pin((x,-.042,z),(x,-.042,z-h),r,k,n)
    box((-.027,-.090,-.113),(.107,.002,.032),6,.0008)
    for i in range(32):
        box((-.073+i*.003,-.0915,-.109),(.0006+(i*17%7)*.00022,.001,.016),1)
    label('DM   E100   25001',-.027,.092,-.122,.081,.004,0)
    # Raised warning triangle and bolt, drawn with a pair of flat cutouts.
    def badge(name,vertices,y,k):
        m=bpy.data.meshes.new(name)
        m.from_pydata([(x,-y,z) for x,z in vertices],[],[list(range(len(vertices)))])
        m.update()
        ob=bpy.data.objects.new(name,m)
        s.collection.objects.link(ob)
        finish(ob,k,0)
        m.uv_layers.active.name=parts[0].data.uv_layers.active.name
    for size,k,y in [(.025,1,.090),(.021,7,.091)]:
        badge('warning',[(.058-size,-.118-size*.55),(.058+size,-.118-size*.55),(.058,-.118+size*1.18)],y,k)
    badge('bolt',[(.055,-.104),(.053,-.117),(.059,-.116),(.056,-.127),(.064,-.113),(.058,-.114),(.061,-.104)],.092,1)
    # Instanced segment sources, assembled at their real positions in export.py.
    group('horizontal')
    box((0,0,0),(.011,.001,.0022),1)
    group('vertical')
    box((0,0,0),(.0022,.001,.0108),1)
    group('pulse')
    pin((.034,-.097,-.013),(.034,-.098,-.013),.005,6,16)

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

def padlock():
    group('lock')
    box((0,0,-.025),(.091,.049,.078),5,.006)
    box((0,0,-.05),(.092,.05,.014),0,.003)
    label('DERWEN',0,.0256,-.05,.061,.007,6)
    for x in [-.029,.029]:
        pin((x,0,0),(x,0,.019),.014,0)
        pin((x,0,.019),(x,0,.055),.01,2)
    def arc(a):return .029*cos(a),0,.055+.029*sin(a)
    for j in range(12):pin(arc(j*pi/12),arc((j+1)*pi/12),.01,2)
    axial(-.024,-.027,-.016,.017,7)
    axial(-.027,-.028,-.012,.005,1)
    box((0,-.028,-.02),(.006,.001,.013),1)

def remote():
    group('controller')
    box((0,0,0),(.076,.029,.153),0,.009)
    box((0,-.012,0),(.07,.01,.144),4,.005)
    box((0,-.016,0),(.065,.009,.139),1,.004)
    label('DERWEN',0,.021,.06,.044,.006,6)
    box((0,-.021,.028),(.057,.002,.044),8)
    label('CCTV',0,.0225,.032,.039,.01,0)
    for j in range(4):box((-.022+.004*j,-.022,.014+.001*j),(.002,.002,.003+.002*j),4)
    axial(-.02,-.026,-.018,.017,4)
    label('OK',0,.0265,-.018,.017,.007,6)
    box((0,-.023,-.05),(.045,.007,.016),2,.002)
    label('NEXT',0,.027,-.05,.032,.006,1)
    pin((.022,0,.072),(.022,0,.105),.005,0)

def build(name):
    global groups,material
    for o in list(s.objects):bpy.data.objects.remove(o,do_unlink=True)
    bpy.ops.object.delete()
    groups={}
    material=bpy.data.materials.new('Trade finish')
    dict(drill=drill,lamp=lamp,ladder=ladder,meter=meter,camera=camera,alarm=alarm,padlock=padlock,remote=remote)[name]()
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
    if name=='meter':
        for i,num in enumerate('0000000'):
            for j,(u,v) in enumerate([(0,.013),(.006,.0065),(.006,-.0065),(0,-.013),(-.006,-.0065),(-.006,.0065),(0,0)]):
                if j==6:continue
                sample=objects['horizontal' if j in (0,3,6) else 'vertical'].copy()
                s.collection.objects.link(sample)
                sample.location=(-.066+i*.016+(.006 if i>=4 else 0)+u,-.097,.044+v)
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
        'alarm':((0,-.05,0),(.47,-1,.25),.363),'padlock':((0,0,.014),(.48,-1,.23),.193),
        'remote':((0,0,.008),(.41,-1,.27),.215),
        'meter':((0,-.05,-.014),(.46,-1,.27),.414),'lamp':((0,-.056,.012),(.53,-1,.38),.365),'drill':((0,-.047,0),(1,-.58,.33),.36),'ladder':((0,0,1.7),(.6,-1,.96),2.91)}[name]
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
for name in sys.argv[sys.argv.index('--')+1:]:build(name)

