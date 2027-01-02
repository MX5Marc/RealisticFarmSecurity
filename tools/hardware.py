"""Build the optimised padlock or drill. Bake high detail onto the low-poly profiles."""
tool=item
lock=tool=='padlock'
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
bpy.ops.wm.open_mainfile(filepath=str(art/(tool+'Master.blend')),load_ui=False,use_scripts=False)
bpy.context.preferences.filepaths.save_version=0
s=bpy.context.scene
bpy.context.view_layer.update()

bpy.context.preferences.filepaths.file_preview_type='NONE'
parts=[o for c in s.collection.children if c.name[:2] in ('01','02','03','04','05','06','07','08')
       for o in c.objects if o.type=='MESH']
mats=sorted({o.data.materials[0] for o in parts},key=lambda m:m.name)
ids={m.name[:3]:i for i,m in enumerate(mats)}
assert len(ids)==len(mats)<=49
# View centre in atlas pixels, samples/mm, crop in pixels, plane origin in mm.
N=1024
if lock:
    views={'F':(320,340,6.4,624,592,0,-23),'B':(835,208,3.75,368,344,0,-23),
           'E':(790,609,8,156,390,-29,37)}
else:
    views={'R':(258,430,3.55,502,850,9,10),'L':(761,379,3.05,450,742,-9,10),
           'B':(600,918,2.6,180,184,0,82),'F':(820,940,2.7,180,120,0,-79),
           'T':(963,939,2.75,108,152,0,3),'C':(756,810,1,468,74,0,0)}
def tile(i):
    return 20+40*(i%12),911+40*(i//12)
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
        swatches.append([*np.maximum(rgb*255,9),gloss,255,metal*247])
    colors=np.array(swatches,dtype=np.float32)
    pixels=np.zeros((N,N,6),dtype=np.float32)
    pixels[:]=colors[ids['A04']]
    for i in range(len(mats)):
        x,y=tile(i)
        pixels[y-20:y+20,x-20:x+20]=colors[i]
    relief=np.zeros((N,N),dtype=np.float32)
    scale=np.ones((N,N),dtype=np.float32)
    for side,(cx,cy,ppm,width,height,horiz,vert) in views.items():
        print(tool,'baking',side,flush=True)
        cast=tree.ray_cast
        x0,y0=cx-width//2,cy-height//2
        sample=np.empty((height*2,width*2),dtype=np.uint8)
        depth=np.empty(sample.shape,dtype=np.float32)
        for iy in range(height*2):
            v=vert+(iy+.5-height)/(2*ppm)
            for ix in range(width*2):
                u=horiz+(ix+.5-width)/(2*ppm)
                if side=='R':origin,ray=(95,u,v),(-1,0,0)
                elif side=='L':origin,ray=(-95,-u,v),(1,0,0)
                elif side=='B':origin,ray=(-u,140,v),(0,-1,0)
                elif side=='T':origin,ray=(u,v,180),(0,0,-1)
                elif side=='C':
                    a=-(ix+.5-width)/896*2*pi
                    origin,ray=(46*sin(a),-55-v/5,82+46*cos(a)),(-sin(a),0,-cos(a))
                else:origin,ray=(u,-230,v),(0,1,0)
                pt,_,idx,dist=cast(origin,ray)
                sample[iy,ix]=materials[idx] if idx is not None else ids['A04']
                depth[iy,ix]=42-dist if pt is not None else -200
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
    # Side views already sit on curved shells. Suppress broad gradients.
    if not lock:
        n[:855,:,:2]*=.28
    else:
        n[416:806,711:871,:2]*=.08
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
        raw_png(art/(tool+'_'+name+'.png'),np.uint8(np.clip(np.rint(tex),0,255)))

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

def profile(rows,section,finish,side='F',centre=(0,0),project=False,cap=True,reverse=False,close=False,skin=None):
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
        if i==0 and close:
            add(tuple(reversed(ring)),finish if isinstance(finish,str) else finish[0],close if isinstance(close,str) else None)
        if last is not None:
            assert len(last)==len(ring)
            for j in range(len(ring)):
                k=(j+1)%len(ring)
                face=(last[j],last[k],ring[k],ring[j])
                add(face[::-1] if reverse else face, finish if isinstance(finish,str) else finish[i-1],skin(i,j) if skin else None,True)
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

material=bpy.data.materials.new(tool)
def assemble(name):
    data=bpy.data.meshes.new(name)
    data.from_pydata(vertices,[],polygons)
    data.update()
    obj=bpy.data.objects.new(name,data)
    s.collection.objects.link(obj)
    data.materials.append(material)
    uv=data.uv_layers.new(name=tool)
    for face,(finish,proj,smooth) in zip(data.polygons,settings):
        face.use_smooth=smooth
        extents=bounds[face.vertices[0]]
        axis=max(range(3),key=lambda i:abs(face.normal[i]))
        other=[k for k in range(3) if k!=axis]
        if face.normal[axis]*(-1 if axis==1 else 1)<0:other.reverse()
        for loop in face.loop_indices:
            x,y,z=vertices[data.loops[loop].vertex_index]
            if proj:
                cx,cy,ppm,_,_,hx,hz=views[proj]
                if proj=='C':
                    # Unwrap the cylinder across the back, duplicating seam UVs.
                    angle=math.atan2(x,z-.082)
                    if abs(angle)>pi-.001:angle=math.copysign(pi,face.center.x)
                    u,v=cx-448*angle/(2*pi),cy+(-1000*y-55)*5
                else:
                    h,k={'R':(y,z),'L':(-y,z),'F':(x,z),'E':(x,z),'B':(-x,z),'T':(x,y)}[proj]
                    u,v=cx+(1000*h-hx)*ppm,cy+(1000*k-hz)*ppm
                assert 0<u<N and 0<v<N,(proj,u,v)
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
    assert len(data.polygons)<8500
    for p in data.polygons:
        assert p.area>1.e-12
        a,b,c=[data.uv_layers.active.data[i].uv.to_3d() for i in p.loop_indices]
        assert (b-a).cross(c-a).z>1e-11,(p.index,p.area,p.normal,a,b,c)
    print(tool,name,len(data.vertices),'vertices',len(data.polygons),'triangles',flush=True)
    vertices.clear()
    settings.clear()
    polygons.clear()
    bounds.clear()
    return obj

def wrap(rows,sections,finish,n,choose):
    # Closed horizontal sections, with baked details on outward panels.
    def skin(i,j):
        a,b=sections(rows[i][1])[j],sections(rows[i][1])[(j+1)%n]
        return choose(i,j,a,b)
    profile(rows,sections,finish,'T',close=True,skin=skin)

def jacket(rows,w,h,r,finish,y=0,faces=False):
    n=4
    def section(a):return [(u,v+y) for u,v in rounded(w,h,r,n)(a)]
    def choose(i,j,a,b):
        if faces and j in (4,14):return 'B' if j==4 else 'F'
        if not lock and j in (9,19):return 'L' if j==9 else 'R'
    wrap(rows,section,finish,20,choose)

if lock:
    # The jacket is split at the weather strip and impact band.
    jacket([(-64,4.5),(-62.8,1.5),(-60,0),(-57,0)],88,46,11.6,'B06')
    jacket([(-58,2),(-57,0),(-45,0),(-43.8,2)],92,50,12.5,'A05',faces=True)
    jacket([(-44.7,1),(-41,0),(6.4,0),(10.37,1.64),(12,5.6)],91.4,47.8,12.7,'B06',faces=True)
    jacket([(11,0),(13.3,0)],85,42,10.8,'A04')
    jacket([(13,0),(14,.9)],82.6,39.6,10,'C05')
    # Corresponding front and rear finishes are carried by the flat jacket.
    turn(0,-16.2,[(23,16),(24.8,15.68),(25.62,13.7),(26.13,13.6),(28.5,11.7),(28.5,10.6),(27.02,9.62)],
         ['A04','A03','C01','C01','C01','C01'],28,project=True)
    panel(0,-16.5,53,24,4.6,[(23,0),(24.77,.52)],'A03','B',True)
    for sign in (-1,1):
        turn(sign*29,0,[(13.5,14),(14.8,13.9),(15.75,13.12),(17.45,12.5),(17.45,11.27),(19,10.92)],'A04',16,'T')
        # Slightly proud ribs on the ends of the moulding.
        for h in range(-32,0,5):
            panel(0,h,18.6,2.5,1.2,[(45.5,0),(46,.42)],'B06','L' if sign<0 else 'R',n=1)
    # Continuous 20 mm bar following a 29 mm centreline radius.
    rows=[(0,17)]+[(a,55+29*sin(a)) for a in [i*pi/16 for i in range(17)]]+[(pi,17)]
    n=16
    start=len(vertices)
    for i,(a,z) in enumerate(rows):
        for j in range(n):
            b=j*2*pi/n
            vertices.append(((29+10*cos(b))*cos(a)*.001,.01*sin(b),(z+10*cos(b)*sin(a))*.001))
            if i:
                baseIndex=start+(i-1)*n
                k=(j+1)%n
                add((baseIndex+j,baseIndex+k,baseIndex+k+n,baseIndex+j+n),'C04',
                    'E' if i==len(rows)-1 and j in (10,11,12,13) else None,True)
    bounds.extend([[(-.039,.039),(-.01,.01),(.017,.094)]]*(len(vertices)-start))
    obj=assemble('lock')
    # Fixed eye. The underside of the shackle rests across its lower rail.
    profile([(-6,1),(-5,0),(5,0),(6,1),(6,8.5),(5,9.5),(-5,9.5),(-6,8.5),(-6,1)],
            rounded(75,45,13,4),'C01','R',(16,86.5),cap=False)
    panel(0,86.5,48,52,6,[(-42,1),(-24,0),(-22,2)],'C02')
    for sign in (-1,1):
        turn(sign*15,86.5,[(-22.5,4.4),(-20,3.6)],'C04',8)
    keeper=assemble('keeper')
else:
    # Battery including the projection of the markings and release.
    jacket([(-106.5,4),(-105,1),(-102,0),(-95,0)],81,111,14,'A04',12)
    jacket([(-98,1),(-95,0),(-71,0),(-69,1)],79.6,111,13.4,'A03',12)
    jacket([(-70.8,1),(-69.1,0),(-63,0),(-60.68,2.6)],80.7,111.8,13,'A01',12)
    jacket([(-61,0),(-58,0)],72,100,12,'A07',12)
    jacket([(-59,2),(-56.8,0),(-50,0),(-48,2)],71,98,10,'B05',12)
    jacket([(-49,0),(-44.42,3)],64,89,13,'B05',8)
    panel(0,-68.3,40,15,4,[(43.3,0),(46,0),(49.29,2.45)],['A07','B04'],'F',True)
    panel(0,-86.1,46.6,12.44,5,[(43,0),(44.63,.45)],'A04','F',True)
    for side,sign in [('R',1),('L',-1)]:
        panel(sign*12,-83,79,24,5.8,[(37,0),(40.75,0),(42,1.4)],'A04',side,True)
        panel(sign*12,-56,79,4.67,2,[(34,0),(36,.62)],'B03',side)
    # Swept handle. Bake the fine ridges. Retain the thumb saddle and heel.
    stations=[(-46,30,41,6),(-41,25,33,0),(-34,22,28,-3.5),(-19,21,26,-1.3),(0,20.48,24.7,2),
              (18,20,23.8,5),(26,20.4,23.6,6.5),(37,22.5,25.9,9.4),(45,26.4,33,11),(53,29.9,39,10.6),(63,30,39,9)]
    def grip(row):
        r,t,y=row
        def oval(q):return math.copysign(abs(q)**.8,q)
        return [((r+.81)*oval(cos(i*pi/10)),y+(t+.81)*oval(sin(i*pi/10))) for i in range(20)]
    def facing(i,j,a,b):
        if j in (19,0,1,2,3,16,17,18):return 'R'
        if j in range(6,14):return 'L'
    wrap([(z,(r,t,y)) for z,r,t,y in stations],grip,'A05',20,facing)
    profile([(-13,2),(-11,0),(11,0),(13,2)],rounded(25,27,5),'A03','R',(-26,34),True,close='L')
    # Cylindrical motor with projected vent openings and separate rubber roll.
    motor=[(-60,36),(-54,37.4),(-46,38),(-32,38.4),(16,38.32),(34,37.5),(38.9,35.4)]
    def circle(n):return lambda r:[(r*cos(i*2*pi/n),r*sin(i*2*pi/n)) for i in range(n)]
    def motorPaint(i,j):
        if j in (0,1,2,3,28,29,30,31):return 'R'
        if j in range(12,20):return 'L'
    profile(motor,circle(32),'B05','F',(0,82),skin=motorPaint,close=True)
    turn(0,82,[(57,36.7),(59,37.3),(62,37.2),(69.5,32.15),(71.4,29.2),(74,27.64)],'A05',32,'B',True)
    for side,sign in [('R',1),('L',-1)]:
        panel(-5.5*sign,82,51.4,23.42,8,[(34,0),(39.1,.5),(40.63,2)],'A05',side,True)
        panel(-16*sign,54,23,11.2,3.2,[(21,0),(29.8,0),(30.4,1.2)],'A04',side,True)
        for h in (61,103):
            panel(-2*sign,h,50,6.12,3,[(28,0),(33.68,1.15)],'A05',side,True,n=2)
    panel(0,3,31,48,9,[(113,0),(121,0),(123.4,2.5)],'A03','T',True)
    panel(0,8,22,22,5,[(122.6,0),(125,0),(126.5,1.5)],'B04','T',True)
    turn(0,82,[(36,36.57),(39.7,36.57),(41.3,36.75),(43.7,36.4),(48.2,33.7),(49.4,32.5)],
         ['A04','C05','C04','C05','C05'],32)
    profile([(48.96,33.13),(49.54,33.46),(60.27,33.46),(61,32.95)],circle(40),'A03','F',(0,82),skin=lambda i,j:'C' if i==2 else None)
    def fluted(n):
        def outline(pair):
            r,h=pair
            return [((r+h*(j%4 in (1,2)))*cos(j*pi/(2*n)),(r+h*(j%4 in (1,2)))*sin(j*pi/(2*n))) for j in range(4*n)]
        return outline
    profile([(60.2,(32.5,0)),(62,(33,1.9)),(72,(32,1.9)),(76,(30.7,.4))],fluted(20),'A05','F',(0,82))
    turn(0,82,[(75.5,30.71),(78,30.65)],'C02',32)
    obj=assemble('driverBody')
    # The chuck and bit share a separate shape and the original axial origin.
    profile([(78,28),(79.5,29),(83.48,29),(84.2,26.2)],circle(32),['A04','B04','B04'],'F',(0,82),close=True)
    profile([(84,(26.48,0)),(86,(26.93,1.44)),(107,(23.2,1.52)),(111.36,(21.43,.28))],fluted(40),'A05','F',(0,82))
    turn(0,82,[(110,21.25),(112,22),(114.66,21.32),(115.68,19.9),(117,19.7),(124.72,12.68),(124.72,9.8),(122,9.8)],
         ['A03','A03','A03','C01','C01','C04','A07'],32)
    for j in range(3):
        a=j*2*pi/3
        def jaw(scale):
            return [(u*scale*cos(a)-v*scale*sin(a),u*scale*sin(a)+v*scale*cos(a)) for u,v in [(-2.7,3.18),(2.7,3.18),(4.21,7.2),(2.6,9),(-2.6,9),(-4.21,7.2)]]
        profile([(121.8,1),(127.2,1),(129.43,.84)],jaw,'C02','F',(0,82))
    turn(0,82,[(122,3.648),(136,3.648),(137,3.12),(139,3.12),(140,3.64),(151,3.64)],'C05',6)
    turn(0,82,[(150.5,3.18),(152,3.26),(154,3.26),(155.45,2.72),(164.74,2.72),(166,3.19),(177.68,3.19)],
         ['C02','B04','C02','C02','C02','C02'],12)
    def point(pair):
        r,k=pair
        return [((r-k*(j%4==2))*cos(j*pi/8),(r-k*(j%4==2))*sin(j*pi/8)) for j in range(16)]
    profile([(177.52,(3.19,0)),(181,(2.9,1.61)),(184.72,(1.99,1.24)),(186,(.61,.11))],point,'C02','F',(0,82))
    assemble('chuck')

bpy.context.view_layer.objects.active=obj
obj.select_set(True)
bpy.context.view_layer.update()
addon_utils.enable('io_export_i3d_10_0_2',default_set=False)
from io_export_i3d_10_0_2 import i3d_export
i3d_export.dcc.UIShowError=print
i3d_export.dcc.UIAddMessage=print
cfg=s.I3D_UIexportSettings
cfg.i3D_exportUseSoftwareFileName=False
cfg.i3D_exportFileLocation=str(out/(tool+'.i3d'))
cfg.i3D_binaryFiles=False
with bpy.context.temp_override(area=next(a for a in bpy.context.screen.areas if a.type=='VIEW_3D')):
    i3d_export.I3DExportAll()
# Render the actual game mesh for the store, using only the new texture set.
if not material.use_nodes:material.use_nodes=True
nt=material.node_tree
bsdf=nt.nodes.get('Principled BSDF')
def image(name,pos):
    t=nt.nodes.new('ShaderNodeTexImage')
    t.image=bpy.data.images.load(str(art/(tool+'_'+name+'.png')))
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
if lock:
    keeper.hide_render=True
    keeper.hide_set(True)
centre=Vector((0,0,.015) if lock else (0,-.045,.01))
bpy.ops.object.camera_add()
cam=s.camera=bpy.context.object
cam.data.type='ORTHO'
cam.data.ortho_scale=.192 if lock else .349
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
    aim(cam,(.47,-sign,.22) if lock else (sign,-.52*sign,.31))
    for o,(x,y,z) in lights:aim(o,(sign*x,sign*y,z))
    s.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)

s.render.resolution_x=s.render.resolution_y=960
shot(tool+'Back',-1)
shot(tool+'Front',1)
s.render.resolution_x=s.render.resolution_y=512
shot(tool,1)
s.render.filepath='//../build/'+tool+'.png'
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(art/(tool+'.blend')),compress=True)
