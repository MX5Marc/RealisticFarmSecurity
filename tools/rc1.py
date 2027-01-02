"""Regenerate the RC-1 game mesh, maps and catalogue render from the Blender master.

Blender 5.3 with GIANTS 10.0.2. The master never gets saved by this tool.
Two orthographic bakes share one UV set with small repeating finish patches.
Model the view-changing features, bake the printed and shallow details.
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
bpy.ops.wm.open_mainfile(filepath=str(art/'rc1Master.blend'),load_ui=False,use_scripts=False)
bpy.context.preferences.filepaths.save_version=0
s=bpy.context.scene
bpy.context.view_layer.update()
parts=[o for c in s.collection.children if c.name[:2] in ('01','02','03','04','05','06') for o in c.objects]
mats=sorted({o.data.materials[0] for o in parts},key=lambda m:m.name)
ids={m.name[:3]:i for i,m in enumerate(mats)}
assert len(ids)==len(mats)<=32
N=1024
ppm=6.0
centres=(224,672)
def tile(index):
    return 928+64*(index%2),32+64*(index//2)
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
        if m.name.startswith(('E01','E02')):gloss,metal=106,0
        swatches.append([*np.maximum(rgb*255,9),gloss,255,metal*247])
    colors=np.array(swatches,dtype=np.float32)
    pixels=np.zeros((N,N,6),dtype=np.float32)
    pixels[:]=colors[ids['A04']]
    for i in range(len(mats)):
        x,y=tile(i)
        pixels[y-32:y+32,x-32:x+32]=colors[i]
    relief=np.zeros((N,N),dtype=np.float32)
    for side,cx in enumerate(centres):
        sign=1-2*side
        print('RC1 baking',('front','rear')[side],flush=True)
        cast=tree.ray_cast
        direction=(0,sign,0)
        # 2x2 samples per texel retain the fine lettering and grille.
        width,height=444,936
        x0,y0=cx-width//2,512-height//2
        sample=np.empty((height*2,width*2),dtype=np.uint8)
        depth=np.empty(sample.shape,dtype=np.float32)
        for iy in range(height*2):
            z=(iy+.5-height)/(2*ppm)
            for ix in range(width*2):
                x=sign*(ix+.5-width)/(2*ppm)
                point,_,idx,_=cast((x,-40*sign,z),direction)
                sample[iy,ix]=materials[idx] if idx is not None else ids['A04']
                depth[iy,ix]=-point.y*sign if point is not None else 0
        pixels[y0:y0+height,x0:x0+width]=colors[sample].reshape(height,2,width,2,6).mean(axis=(1,3))
        relief[y0:y0+height,x0:x0+width]=depth.reshape(height,2,width,2).mean(axis=(1,3))
    # Local gradients retain pressed details. Limit the slope where the geometry
    # itself already models deep changes such as the window lip and raised keys.
    rng=np.random.default_rng(31)
    grain=rng.normal(size=(N,N)).astype(np.float32)
    tilt=relief+.007*grain
    dy,dx=np.gradient(tilt)
    n=np.stack([-dx*ppm,-dy*ppm,np.ones_like(dx)],axis=2)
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
        raw_png(art/('rc1_'+name+'.png'),np.uint8(np.clip(np.rint(tex),0,255)))

bake()
# Only the optimised model is present in the game scene.
bpy.ops.wm.read_factory_settings(use_empty=True)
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
            co={'F':(x,-d,z),'B':(-x,d,z),'T':(x,z,d),'R':(d,x,z),'L':(-d,-x,z)}[side]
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

# Split shell and seal. Keep the middle narrow for the palm.
profile([(-11.15,5.4),(-11.15,3.7),(-10.13,1),(-7.45,0),(.27,0),(1.85,1.48),
         (2.16,.08),(3.30,.08),(3.64,1.48),(5.1,0),(13.8,0),(16.42,1.10),(17.42,3.62),(17.42,5.4)],
        rounded(74.85,152.28,11.1,4,2.7),
        ['A04','A04','A04','A04','A04','A07','B01','A07','A04','A04','A04','A04','A04'],centre=(0,-.36),cap=False)
panel(0,0,69.3,146.62,9.14,[(15.7,0),(17.54,0),(18.60,.50),(18.86,1.30)],'A01',project=True,n=4,waist=2.35)
panel(0,0,68.94,146.30,9.05,[(9.5,0),(11.2,0),(12.38,1.19)],'A03','B',True,4,2.35)
# Window returns to an inset, continuous glass face.
panel(0,32.08,64.4,51.1,6.1,[(18.45,0),(21.56,0),(22.33,.78),(22.33,2.02),(21.47,3.14)],
      ['A03','A04','A04','A02'],project=True,n=4)
turn(0,-15.93,[(18.55,17.25),(21.45,16.9),(22.48,16.1),(22.48,13.72),(21.12,12.69),
                (21.12,12.01),(24.26,12.06),(25.81,11.50),(26.64,10.24),(27,8.28)],
     ['A03','A04','A04','A04','A07','B03','B02','B02','B02'],32,project=True)
panel(0,-43.72,40.3,15.52,6.16,[(18.42,0),(21.25,0),(22.06,.82),(22.06,1.7),(21.30,2.8),
                                   (21.30,3.17),(23.32,3.17),(24.655,4.36)],
      ['A03','A04','A04','A04','A07','A05','A05'],project=True,n=4)
panel(0,-21.82,49.14,80.85,6.81,[(12.04,0),(13.10,.68),(13.10,1.66),(14.135,2.56)],
      ['A04','A07','A01'],'B',True)
panel(0,18.79,26.27,14.46,4.67,[(12.22,0),(14.19,.88),(14.5,1.62)],'A04','B',True)
for sign in (-1,1):
    panel(sign*27.3,-27.5,6.85,44,3.4,[(18.55,0),(19.63,0),(20.29,.64)],'A04','F',True)
    panel(sign*28.25,-24,5.80,53.2,2.86,[(12.03,0),(13.55,.40)],'A04','B',True)
    side='L' if sign<0 else 'R'
    # Leave the seam visible between the two halves of the side grips.
    for y,w in [(-9.34,7.7),(3.22,8.75)]:
        panel(sign*y,-28,w,40,3.3,[(33.3,0),(35.78,.54)],'A05',side,n=2)
        for i in range(7):
            panel(sign*y,-44.25+i*5.35,w-2,2, .93,[(35.52,0),(36.32,.27)],'A04',side,n=1)
        for z in (24,54):
            panel(sign*y,z,w,19.7,3,[(36.4,0),(38,.65)],'A05',side,n=2)
panel(-12.11,-10.5,22,6.75,3.1,[(75.2,0),(76.48,.37)],'A05','T',n=2)
# Stub antenna. Real relief at the collar, with a narrow safety stripe.
stem=[(73.5,8.89),(76.85,8.89),(76.85,7.6),(79.15,7.6),(79.15,7.24),(80.18,7.24),(80.18,6.86)]
finishes=['A07','A04','C02','C02','B04','B04']
for i in range(4):
    stem.extend([(81.33+i*1.67,6.48-i*.16),(82.20+i*1.67,6.97-i*.16)])
    finishes.extend(['A04','A05'])
stem.extend([(88.05,6.05),(101.78,5.18),(103.72,4.7),(105,2.19)])
turn(22,0,stem,finishes+['A04']*4,16,'T')

data=bpy.data.meshes.new('controller')
data.from_pydata(vertices,[],polygons)
data.update()
obj=bpy.data.objects.new('controller',data)
s.collection.objects.link(obj)
material=bpy.data.materials.new('RC1')
data.materials.append(material)
uv=data.uv_layers.new(name='rc1')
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
            u=centres[proj=='B']+(1 if proj=='F' else -1)*x*1000*ppm
            v=512+z*1000*ppm
        else:
            tx,ty=tile(ids[finish])
            def at(axis):
                lo,hi=extents[axis]
                span=hi-lo
                return 36*((vertices[data.loops[loop].vertex_index][axis]-lo)/span-.5)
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
print('RC1',len(data.vertices),'vertices',len(data.polygons),'triangles',flush=True)
bpy.context.view_layer.objects.active=obj
obj.select_set(True)
bpy.context.view_layer.update()
addon_utils.enable('io_export_i3d_10_0_2',default_set=False)
from io_export_i3d_10_0_2 import i3d_export
i3d_export.dcc.UIShowError=print
i3d_export.dcc.UIAddMessage=print
cfg=s.I3D_UIexportSettings
cfg.i3D_exportUseSoftwareFileName=False
cfg.i3D_exportFileLocation=str(out/'remote.i3d')
cfg.i3D_binaryFiles=False
with bpy.context.temp_override(area=next(a for a in bpy.context.screen.areas if a.type=='VIEW_3D')):
    i3d_export.I3DExportAll()
# Render the actual game mesh for the store, using only the new texture set.
if not material.use_nodes:material.use_nodes=True
nt=material.node_tree
bsdf=nt.nodes.get('Principled BSDF')
def image(name,pos):
    t=nt.nodes.new('ShaderNodeTexImage')
    t.image=bpy.data.images.load(str(art/('rc1_'+name+'.png')))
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
centre=Vector((0,-.004,.012))
bpy.ops.object.camera_add()
cam=s.camera=bpy.context.object
cam.data.type='ORTHO'
cam.data.ortho_scale=.208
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
    aim(cam,(.42,-sign,.26))
    for o,(x,y,z) in lights:aim(o,(sign*x,sign*y,z))
    s.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
shot('rc1Back',-1)
shot('remote',1)
s.render.filepath='//../build/remote.png'
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(art/'remote.blend'),compress=True)
print('RC1 complete')
