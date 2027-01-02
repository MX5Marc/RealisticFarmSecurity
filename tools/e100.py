"""Build the lightweight E100 from the editable E100 study using Blender and GIANTS.
Bake only the stationary parts. Keep two reusable numeral strokes and the
completeness indicator independent of the housing for live electricity data.
"""
import os, math, struct, zlib
from pathlib import Path
from math import pi, sin, cos
import numpy as np
import bpy, addon_utils, bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

base = Path(__file__).resolve().parents[1]
art, out = base/'art', base/'build'
out.mkdir(exist_ok=True)
os.chdir(out)
bpy.ops.wm.open_mainfile(filepath=str(art/'e100Master.blend'),load_ui=False,use_scripts=False)
bpy.context.preferences.filepaths.save_version=0
s=bpy.context.scene
bpy.context.view_layer.update()

bpy.context.preferences.filepaths.file_preview_type='NONE'
parts=[o for c in s.collection.children if c.name[:2] in ('01','02','03','04','05','06','07','08')
       for o in c.objects if o.type=='MESH']
moving=[o for o in parts if o.animation_data is not None]
assert {o.name for o in moving}=={'pulse'}|{f'seg{i}{j}' for i in range(1,8) for j in range(1,8)}
mats=sorted({o.data.materials[0] for o in parts},key=lambda m:m.name)
ids={m.name[:3]:i for i,m in enumerate(mats)}
assert len(ids)==len(mats)<=49
parts=[o for o in parts if o not in moving and not o.name.startswith(('Seal • steel wire','Seal • spiral'))]
# High density at the front, smaller rear view and 7 x 7 finish patches.
N=1024
views=[(360,512,3.1,712,956),(876,232,1.23,284,404)]
def tile(i):
    return 752+40*(i%7),510+40*(i//7)
def raw_png(path,data):
    # Arrays use UV origin at bottom left. PNG scanlines run downwards.
    def chunk(t,p):
        return struct.pack('>I',len(p))+t+p+struct.pack('>I',zlib.crc32(t+p))
    h,w,c=data.shape
    assert c==3
    body=b''.join(b'\0'+line.tobytes() for line in data[::-1])
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(body,9))+chunk(b'IEND',b''))

def bake():
    vertices,faces,materials=[],[],[]
    for obj in parts:
        data=obj.data
        off=len(vertices)
        vertices.extend([tuple((obj.matrix_world@v.co)*1000) for v in data.vertices])
        faces.extend([tuple(off+k for k in t.vertices) for t in data.loop_triangles])
        materials.extend([ids[obj.data.materials[0].name[:3]]]*len(data.loop_triangles))
    tree=BVHTree.FromPolygons(vertices,faces,all_triangles=True)
    # Diffuse base colour in sRGB. Specular uses gloss, occlusion and metalness.
    swatches=[]
    for m in mats:
        p=m.node_tree.nodes.get('Principled BSDF')
        rgb=np.array(m.diffuse_color)[:3]
        rgb=np.where(rgb<.0031308,12.92*rgb,1.055*rgb**(1/2.4)-.055)
        metal=p.inputs['Metallic'].default_value
        gloss=200-265*p.inputs['Roughness'].default_value
        if m.name.startswith(('E01','F11','F13')):gloss,metal=106,0
        swatches.append([*np.maximum(rgb*255,9),gloss,255,metal*247])
    colors=np.array(swatches,dtype=np.float32)
    pixels=np.zeros((N,N,6),dtype=np.float32)
    pixels[:]=colors[ids['A04']]
    for i in range(len(mats)):
        x,y=tile(i)
        pixels[y-20:y+20,x-20:x+20]=colors[i]
    relief=np.zeros((N,N),dtype=np.float32)
    scale=np.ones((N,N),dtype=np.float32)
    for side,(cx,cy,ppm,width,height) in enumerate(views):
        sign=1-2*side
        print('E100 baking',('front','rear')[side],flush=True)
        cast=tree.ray_cast
        direction=(0,sign,0)
        # 2x2 samples per texel retain the fine lettering and grille.

        x0,y0=cx-width//2,cy-height//2
        sample=np.empty((height*2,width*2),dtype=np.uint8)
        depth=np.empty(sample.shape,dtype=np.float32)
        for iy in range(height*2):
            z=(iy+.5-height)/(2*ppm)
            for ix in range(width*2):
                x=sign*(ix+.5-width)/(2*ppm)
                point,_,idx,_=cast((x,-140*sign,z),direction)
                sample[iy,ix]=materials[idx] if idx is not None else ids['A04']
                depth[iy,ix]=-point.y*sign if point is not None else 0
        scale[y0:y0+height,x0:x0+width]=ppm
        pixels[y0:y0+height,x0:x0+width]=colors[sample].reshape(height,2,width,2,6).mean(axis=(1,3))
        relief[y0:y0+height,x0:x0+width]=depth.reshape(height,2,width,2).mean(axis=(1,3))
    # Local gradients retain pressed details. Limit the slope where the geometry
    # itself already models deep changes such as the window lip and raised keys.
    rng=np.random.default_rng(31)
    grain=rng.normal(size=(N,N)).astype(np.float32)
    tilt=relief+.007*grain
    dy,dx=np.gradient(tilt)
    n=np.stack([-dx*scale,-dy*scale,np.ones_like(dx)],axis=2)
    n[:,:,:2]=np.clip(n[:,:,:2],-.65,.65)
    n/=np.linalg.norm(n,axis=2,keepdims=True)
    # Contact darkening for shallow recesses. Avoid directional baked lighting.
    shade=np.zeros_like(relief)
    for axis in (0,1):
        for d in (-3,-1,1,3):
            shade+=np.clip((np.roll(relief,d,axis=axis)-relief)/abs(d),0,.42)
    pixels[:,:,4]=255-np.minimum(shade*35,74)
    pixels[:,:,:3]*=1-np.minimum(shade[:,:,None]*.083,.18)
    pixels[:,:,:3]+=grain[:,:,None]*1.55
    pixels[:,:,3]+=grain*2.1
    # Keep the two linear maps at the same resolution for GIANTS roughness correction.
    n=n.reshape(N//2,2,N//2,2,3).mean(axis=(1,3))
    n/=np.linalg.norm(n,axis=2,keepdims=True)
    spec=pixels[:,:,3:].reshape(N//2,2,N//2,2,3).mean(axis=(1,3))
    for name,tex in [('diffuse',pixels[:,:,:3]),('normal',127.5*(n+1)),('specular',spec)]:
        raw_png(art/('e100_'+name+'.png'),np.uint8(np.clip(np.rint(tex),0,255)))

bake()
# Only the optimised model is present in the game scene.
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
bpy.context.preferences.filepaths.file_preview_type='NONE'
s=bpy.context.scene
vertices,polygons,settings,bounds=[],[],[],[]
def add(face,finish,project=None,smooth=False):
    polygons.append(face)
    settings.append((finish,project,smooth))

def profile(rows,section,finish,side='F',centre=(0,0),project=False,cap=True,reverse=False):
    """Loft from inside to outside. Each row is (depth, section parameter)."""
    first=len(vertices)
    last=None
    for i,(d,param) in enumerate(rows):
        a,b=centre
        ring=[]
        for u,v in section(param):
            x,z=u+a,v+b
            co={'F':(x,-d,z),'B':(-x,d,z),'U':(x,-z,-d),'R':(d,x,z),'L':(-d,-x,z)}[side]
            ring.append(len(vertices))
            vertices.append(tuple(k*.001 for k in co))
        if last is not None:
            assert len(last)==len(ring)
            for j in range(len(ring)):
                k=(j+1)%len(ring)
                face=(last[j],last[k],ring[k],ring[j])
                add(face[::-1] if reverse else face, finish if isinstance(finish,str) else finish[i-1],None,True)
        last=ring
    if cap:add(tuple(last[::-1] if reverse else last),finish if isinstance(finish,str) else finish[-1],side if project else None)
    # Adjacent faces sharing the same finish, projection and normals can share
    # exported vertices too. Use a common scale per component, not per polygon.
    limits=[(min(a),max(a)) for a in zip(*vertices[first:])]
    bounds.extend([limits]*(len(vertices)-first))

def rounded(w,h,r,n=3,waist=0):
    def shape(inset):
        a,b=w/2-inset,h/2-inset
        rad=max(.04,r-inset)
        for q in range(4):
            x=(1 if q in (0,3) else -1)*(a-rad)
            y=(1 if q<2 else -1)*(b-rad)
            for i in range(n+1):
                t=(q+i/n)*pi/2
                yield x+rad*cos(t),y+rad*sin(t)
            if waist and q in (1,3):
                keys=[(12,0),(5,.26),(-7,.94),(-12,1),(-45,1),(-51,.91),(-59,.25)]
                for z,f in (keys if q==1 else reversed(keys)):
                    yield (1 if q==3 else -1)*(a-waist*f),z
    return shape
def panel(x,z,w,h,r,rows,material,side='F',project=False,n=3,waist=0,cap=True):
    profile(rows,rounded(w,h,r,n,waist),material,side,(x,z),project,cap)
def turn(x,z,rows,mat,n=24,side='F',project=False,cap=True):
    def circle(r):
        return ((r*cos(i*2*pi/n),r*sin(i*2*pi/n)) for i in range(n))
    profile(rows,circle,mat,side,(x,z),project,cap)

# Millimetres from the rear contact plane. The same front projection is shared
# by the main cap and the raised panel. The static LCD has only ghost marks.
panel(0,0,206.5,284.6,13.5,[(-14,0),(-4,0),(0,2)],'A03','B',True,4)
panel(0,0,208.74,285,10,[(-8,0)],'F03','B',n=5)
panel(0,0,226.74,303,19.5,[(8,9),(10,5),(16,2.3),(55,.85),(58,2),(58.7,.85),
                             (60.65,.85),(61,1.13),(62,0),(67,0),(69,1.5),(75,2.2)],
      ['F03','F03','F03','F03','A07','B01','A07','F01','F01','F01','F03'],n=5)
# Both covers have rounded returns. The black break is kept below the top lid.
panel(0,-75,220,5.5,2.55,[(74,0),(83,0),(84,.7)],'A04',n=2)
panel(0,38,225.9,225.8,19,[(66,0),(79,.6),(84,2),(87.2,5),(88.7,10.6)],'F01',project=True,n=5)
panel(0,-113.5,225.8,75.8,14,[(66,0),(80,.85),(86,3),(88.6,6),(89.46,10)],'F02',project=True,n=4)
panel(0,38,188.9,162.8,13.6,[(88,0),(89.5,0),(90.6,1.15),(91.9,2.75),(92.3,3.7)],
      ['F02','F02','A02','F05'],project=True,n=4)
# Rolled lip and inner light trap. Live strokes sit 0.715 mm above the polariser.
panel(0,44,173.4,64,7.7,[(92,0),(97,0),(98.5,1.4),(98.5,3.6),(97.4,5.3),(94.935,6.6)],
      ['A03','A03','A02','A03','A07'],project=True,n=4)
turn(34,-13,[(92,8.6),(94.1,8.2),(94.1,6.3),(93.88,5.35)],['A03','A02','A04'],16,project=True)
turn(66,-13,[(92,15),(94.8,13.65),(95.22,12.1),(94.9,10.8)],['A03','C01','C02'],24,project=True)
# Raised seal using the projected serial and wire marks on the service cover.
for x in (-77.5,77.5):
    for z in (-68,-81.8):
        panel(x,z,10.3,7.1,2.5,[(82,0),(91.4,.3)],'F03',project=True,n=1)
# Two short wire runs remain visible as they cross the curved edges of the covers.
for path in [[(-78.7,-68,91),(-84,-79,94.5),(-84,-89,94.2),(-81,-97.9,94.4)],
             [(-76.4,-81.8,91),(-74,-85,94.6),(-73,-91,94.2),(-74.7,-97.5,94.4)]]:
    start=len(vertices)
    for i,(x,z,d) in enumerate(path):
        for j in range(5):
            a=2*j*pi/5
            vertices.append(((x+.67*cos(a))*.001,(-d-.67*sin(a))*.001,z*.001))
            if i:
                u=start+(i-1)*5+j
                v=start+(i-1)*5+(j+1)%5
                add((u,v,v+5,u+5),'C01',smooth=True)
    limits=[(min(a),max(a)) for a in zip(*vertices[start:])]
    bounds.extend([limits]*(len(vertices)-start))
panel(-77.4,-111.5,15.35,29.8,2.85,[(89,0),(94.44,.38)],'F17',project=True,n=2)
panel(-77.4,-99.3,17.5,9.24,2.95,[(89,0),(96.9,0),(98,1.28)],'B04',project=True,n=2)
for side,sign in [('R',1),('L',-1)]:
    for z in (-111,-88,-16,-4,8,20,32,101,113):
        panel(-sign*35,z,34,4.2,2,[(110,0),(113.37,.62)],'F03',side,n=1)
# Blank gland ends, hex flats, threaded necks and fluted compression nuts.
for x in (-67,-22,22,67):
    y=41.95
    turn(x,y,[(148,19.2),(152.7,19.2),(154,17.8)],['F03','A04'],16,'U',cap=False)
    turn(x,y,[(153.4,18.68),(159.25,18.68),(160.6,16.1)],'A03',6,'U')
    turn(x,y,[(160,13),(162.5,13.2),(163.6,13.75),(165.6,13.2)],'A04',12,'U',cap=False)
    def knurl(radius):
        return [((radius+.60*(j%2))*cos(j*pi/16),(radius+.60*(j%2))*sin(j*pi/16)) for j in range(32)]
    profile([(165,14.4),(166.8,15.48),(175.8,15.48),(178.5,12.08)],knurl,
            ['A03','A06','A03'],'U',(x,y))
    turn(x,y,[(178,10.7),(180.9,10.6),(182,8.46),(181.8,6.87)],['A04','A05','A07'],16,'U')

material=bpy.data.materials.new("E100")
def assemble(name):
    data=bpy.data.meshes.new(name)
    data.from_pydata(vertices,[],polygons)
    data.update()
    obj=bpy.data.objects.new(name,data)
    s.collection.objects.link(obj)
    data.materials.append(material)
    uv=data.uv_layers.new(name='e100')
    for face,(finish,proj,smooth) in zip(data.polygons,settings):
        face.use_smooth=smooth
        extents=bounds[face.vertices[0]]
        axis=max(range(3),key=lambda i:abs(face.normal[i]))
        other=[k for k in range(3) if k!=axis]
        if face.normal[axis]*(-1 if axis==1 else 1)<0:other.reverse()
        for loop in face.loop_indices:
            x,y,z=vertices[data.loops[loop].vertex_index]
            if proj:
                assert proj in ('F','B')
                cx,cy,ppm,_,_=views[proj=='B']
                u=cx+(1 if proj=='F' else -1)*x*1000*ppm
                v=cy+z*1000*ppm
            else:
                tx,ty=tile(ids[finish])
                def at(axis):
                    lo,hi=extents[axis]
                    span=hi-lo
                    return 20*((vertices[data.loops[loop].vertex_index][axis]-lo)/span-.5)
                u,v=tx+at(other[0]),ty+at(other[1])
            uv.data[loop].uv=(u/N,v/N)
    bm=bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bm.to_mesh(data)
    bm.free()
    data.update()
    assert not data.validate(verbose=True)
    assert len(data.polygons)<6000
    for p in data.polygons:
        assert p.area>1.e-12
        a,b,c=[data.uv_layers.active.data[i].uv.to_3d() for i in p.loop_indices]
        assert (b-a).cross(c-a).z>1e-11,(p.index,p.area,p.normal)
    print('E100',name,len(data.vertices),'vertices',len(data.polygons),'triangles',flush=True)
    vertices.clear()
    settings.clear()
    polygons.clear()
    bounds.clear()
    return obj

obj=assemble('enclosure')
# Stroke coordinates and orientation match the seven named positions per digit.
def stroke(horizontal):
    a,b=(5.94 if horizontal else 6.44),1.56
    outline=[(-a+.11,0),(-a+b,-b+.06),(a-b,-b+.06),(a-.11,0),(a-b,b-.06),(-a+b,b-.06)]
    def shape(_):
        return [(x,z) if horizontal else (-z,x) for x,z in outline]
    profile([(0,0)],shape,'F12')
    return assemble('horizontal' if horizontal else 'vertical')
horizontal=stroke(True)
vertical=stroke(False)
turn(34,-13,[(94.28,5.08),(94.96,4.64)],'F15',16)
pulse=assemble('pulse')
bpy.context.view_layer.objects.active=obj
obj.select_set(True)
bpy.context.view_layer.update()
addon_utils.enable('io_export_i3d_10_0_2',default_set=False)
from io_export_i3d_10_0_2 import i3d_export
i3d_export.dcc.UIShowError=print
i3d_export.dcc.UIAddMessage=print
cfg=s.I3D_UIexportSettings
cfg.i3D_exportUseSoftwareFileName=False
cfg.i3D_exportFileLocation=str(out/'meter.i3d')
cfg.i3D_binaryFiles=False
with bpy.context.temp_override(area=next(a for a in bpy.context.screen.areas if a.type=='VIEW_3D')):
    i3d_export.I3DExportAll()
# Render the actual game mesh for the store, using only the new texture set.
if not material.use_nodes:material.use_nodes=True
nt=material.node_tree
bsdf=nt.nodes.get('Principled BSDF')
def image(name,pos):
    t=nt.nodes.new('ShaderNodeTexImage')
    t.image=bpy.data.images.load(str(art/('e100_'+name+'.png')))
    t.location=pos
    if name!='diffuse':t.image.colorspace_settings.name='Non-Color'
    return t.outputs[0]
nt.links.new(image('diffuse',(-660,400)),bsdf.inputs['Base Color'])
normal=nt.nodes.new('ShaderNodeNormalMap')
normal.location=(-270,-220)
nt.links.new(image('normal',(-660,-180)),normal.inputs['Color'])
nt.links.new(normal.outputs[0],bsdf.inputs['Normal'])
sep=nt.nodes.new('ShaderNodeSeparateColor')
sep.location=(-300,150)
nt.links.new(image('specular',(-660,100)),sep.inputs[0])
nt.links.new(sep.outputs[2],bsdf.inputs['Metallic'])
bsdf.inputs['Roughness'].default_value=.42
s.world=bpy.data.worlds.new('Studio')
s.world.color=(.39,.44,.46)
# Display a sample only in the shop and the editable low-poly scene.
horizontal.hide_render=vertical.hide_render=True
horizontal.hide_set(True)
vertical.hide_set(True)
masks=['123456','23','12457','12347','2367','13467','134567','123','1234567','123467']
def display(digits):
    for i,c in enumerate(digits):
        for j,(u,v) in enumerate([(0,13),(6,6.5),(6,-6.5),(0,-13),(-6,-6.5),(-6,6.5),(0,0)],1):
            if str(j) not in masks[int(c)]:continue
            o=(horizontal if j in (1,4,7) else vertical).copy()
            s.collection.objects.link(o)
            o.hide_render=False
            o.hide_set(False)
            o.location=((-66+i*16+(6 if i>=4 else 0)+u)*.001,-.09565,(44+v)*.001)
display("0128436")
centre=Vector((0,-.049,-.015))
bpy.ops.object.camera_add()
cam=s.camera=bpy.context.object
cam.data.type='ORTHO'
cam.data.ortho_scale=.416
cam.data.clip_start=.001
def aim(o,rel):
    o.location=centre+Vector(rel)
    o.rotation_euler=(centre-o.location).to_track_quat('-Z','Y').to_euler()
lights=[]
for pos,energy,size in [((-.36,-.38,.43),8,.33),((.42,-.18,.17),3.4,.22),((.22,.22,.33),9,.23)]:
    bpy.ops.object.light_add(type='AREA')
    o=bpy.context.object
    lights.append((o,pos))
    o.data.energy=energy
    o.data.size=size
s.render.engine='CYCLES'
s.cycles.samples=14
s.cycles.use_denoising=True
s.render.resolution_percentage=100
s.render.film_transparent=True
s.view_settings.look='AgX - Medium High Contrast'
s.render.image_settings.file_format='PNG'
s.render.image_settings.color_mode='RGBA'
s.render.resolution_x=s.render.resolution_y=512
def shot(name,sign):
    aim(cam,(.47,-sign,.22))
    for o,(x,y,z) in lights:aim(o,(sign*x,sign*y,z))
    s.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)

s.render.resolution_x=s.render.resolution_y=1024
shot('e100Back',-1)
shot('e100Front',1)
s.render.resolution_x=s.render.resolution_y=512
shot('meter',1)
s.render.filepath='//../build/meter.png'
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(art/'meter.blend'),compress=True)
print('E100 complete')
