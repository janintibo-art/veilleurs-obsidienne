"""Original game character, generated in Blender. No external model or image.
Run: blender -b -t 2 -P tools/generate_ines.py -- assets/characters/ines.glb
The GLB contains one original weighted armature and PBR textile surfaces.
Blender coordinate convention: Z up, -Y forward; glTF converts to Y up.
"""
import bpy
import math
import sys
from pathlib import Path
from mathutils import Vector
import random
from array import array

bpy.ops.wm.read_factory_settings(use_empty=True)
def srgb(h):
    h=h.lstrip("#")
    values=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(v/12.92 if v<=0.04045 else ((v+0.055)/1.055)**2.4 for v in values)+(1,)
def material(name,color,rough=.7,metal=0):
    m=bpy.data.materials.new(name);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=srgb(color)
    p.inputs['Roughness'].default_value=rough
    p.inputs['Metallic'].default_value=metal
    m.diffuse_color=srgb(color)
    return m

jacket=material('Canvas | deep petrol', '#294a50',.76)
jacket_hi=material('Canvas | weathered seam', '#456971',.81)
jacket_dark=material('Canvas | shadow lining', '#192f34',.82)
shirt=material('Undershirt | sand', '#c4b391',.85)
pants=material('Cargo trousers | graphite olive', '#4b4d40',.91)
pants_hi=material('Cargo panels', '#686758',.84)
leather=material('Distressed leather | russet', '#66503d',.73)
leather_dark=material('Leather | dark', '#352a25',.79)
sole=material('Boot rubber', '#242729',.91)
metal=material('Brushed brass', '#b69b60',.4,.75)
steel=material('Oxidized steel', '#6b7b7b',.42,.65)
skin=material('Warm skin', '#d2a27e',.69)
skin_shadow=material('Warm skin shadow', '#b17a61',.80)
nostril_mat=material('Natural deep face accents','#755044',.84)
mouth_line_mat=material('Lip crease','#794c43',.80)
lip=material('Lips', '#b47c69',.78)
hair=material('Dark brown hair', '#322521',.7)
hair_hi=material('Hair highlight', '#423027',.82)
eye=material('Eye sclera', '#ede0d0',.41)
iris=material('Iris | hazel', '#685743',.45)
black=material('Pupil', '#151A1B',.36)
scarf=material('Woven neck scarf', '#936843',.88)

# Original texture microstructure: woven canvas, scuffed leather and skin.
# The images are embedded in GLB, keeping deployment self-contained.
def textile_texture(mat, color, kind, seed):
    n=256
    rnd=random.Random(seed)
    base=[int(color.lstrip("#")[i:i+2],16)/255 for i in (0,2,4)]
    field=[[rnd.random() for _ in range(8)] for _ in range(8)]
    def val(x,y):
        xx=x/n*8; yy=y/n*8; ix=int(xx); iy=int(yy); fx=xx-ix; fy=yy-iy
        return (field[iy%8][ix%8]*(1-fx)+field[iy%8][(ix+1)%8]*fx)*(1-fy)+(field[(iy+1)%8][ix%8]*(1-fx)+field[(iy+1)%8][(ix+1)%8]*fx)*fy
    rgba=array('f')
    for y in range(n):
        for x in range(n):
            stain=(val(x,y)-.5)
            if kind=="fabric":
                weave=math.sin(x*math.pi*.5)*math.sin(y*math.pi*.5)*.045
                v=1+weave+stain*.14+(rnd.random()-.5)*.04
            elif kind=="leather":
                v=1+stain*.26+(rnd.random()-.5)*.055+math.sin(x*.31+y*.12)*.018
            else:
                v=1+stain*.035+(rnd.random()-.5)*.022
            for b in base:
                c=max(0,min(1,b*v)); rgba.append(c)
            rgba.append(1)
    image=bpy.data.images.new(mat.name+" | original texture",width=n,height=n,alpha=False)
    image.colorspace_settings.name='sRGB'; image.pixels.foreach_set(rgba); image.pack()
    nodes=mat.node_tree.nodes; tex=nodes.new("ShaderNodeTexImage"); tex.image=image
    mat.node_tree.links.new(tex.outputs["Color"],nodes.get("Principled BSDF").inputs["Base Color"])

for i,(mat,col,kind) in enumerate([(jacket,"#34565a","fabric"),(jacket_hi,"#4c6c6d","fabric"),(jacket_dark,"#293e40","fabric"),(pants,"#56584d","fabric"),(pants_hi,"#666b5c","fabric"),(leather,"#715747","leather"),(leather_dark,"#47352d","leather"),(scarf,"#9f7753","fabric"),(skin,"#d2a27e","skin")]):
    textile_texture(mat,col,kind,1200+i)

def empty(name, loc=(0,0,0), parent=None):
    ob=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(ob)
    ob.parent=parent;ob.location=loc
    ob.empty_display_size=.06
    return ob

def attach(ob,parent,loc,mat):
    ob.parent=parent;ob.location=loc
    if mat: ob.data.materials.append(mat)
    return ob

def smooth(ob):
    if ob.type=='MESH':
        for p in ob.data.polygons:p.use_smooth=True

def sphere(name,parent,loc,rad,mat,segments=20,rings=12,rot=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,radius=1)
    o=bpy.context.object;o.name=name
    attach(o,parent,loc,mat);o.scale=rad
    if rot:o.rotation_euler=rot
    smooth(o)
    return o

def box(name,parent,loc,dims,mat,bevel=.012,rot=None):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o=bpy.context.object;o.name=name
    o.dimensions=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    attach(o,parent,loc,mat)
    if rot:o.rotation_euler=rot
    if bevel:
        mod=o.modifiers.new('Soft worn edges','BEVEL');mod.width=bevel;mod.segments=2
        mod=o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
    return o

def loft(name,parent,positions,mat,segments=20,subdiv=0,loc=(0,0,0)):
    # ring tuple: z, lateral radius, front-back radius, y offset
    verts=[]
    for z,rx,ry,cy in positions:
        for i in range(segments):
            a=2*math.pi*i/segments
            verts.append((math.cos(a)*rx,math.sin(a)*ry+cy,z))
    faces=[tuple(range(segments-1,-1,-1))]
    for j in range(len(positions)-1):
        for i in range(segments):
            k=(i+1)%segments;faces.append((j*segments+i,j*segments+k,(j+1)*segments+k,(j+1)*segments+i))
    faces.append(tuple((len(positions)-1)*segments+i for i in range(segments)))
    me=bpy.data.meshes.new(name+' mesh');me.from_pydata(verts,[],faces);me.update()
    uv=me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi=me.loops[li].vertex_index
            row=vi//segments; col=vi%segments
            u=col/segments
            if col==0 and any(me.loops[k].vertex_index%segments==segments-1 for k in poly.loop_indices): u=1.0
            uv.data[li].uv=(u,row/max(1,len(positions)-1))
    ob=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(ob);attach(ob,parent,loc,mat)
    smooth(ob)
    if subdiv:
        mod=ob.modifiers.new('Sculpt smoothing','SUBSURF');mod.levels=subdiv;mod.render_levels=subdiv
    return ob

def tube(name,parent,points,radius,mat,closed=False,res=1):
    curve=bpy.data.curves.new(name+' curve','CURVE');curve.dimensions='3D'
    curve.bevel_depth=radius;curve.bevel_resolution=res;curve.resolution_u=1
    spline=curve.splines.new('POLY');spline.points.add(len(points)-1)
    for p,v in zip(spline.points,points):p.co=(*v,1)
    spline.use_cyclic_u=closed
    o=bpy.data.objects.new(name,curve);bpy.context.collection.objects.link(o);o.parent=parent
    o.data.materials.append(mat)
    bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
    bpy.ops.object.convert(target='MESH');o=bpy.context.object
    smooth(o);return o

root=empty('InesCalder')
# Irregular but coherent fitted cargo trousers and a tapered cloth torso.
loft('Pelvis cargo',root,[(.80,.12,.095,.006),(.86,.153,.102,.008),(.96,.155,.106,.007),(1.01,.124,.092,0)],pants,24,1)
loft('Leather waist belt',root,[(.955,.160,.110,0),(.968,.160,.110,0),(1.015,.147,.101,0),(1.02,.147,.101,0)],leather_dark,24)
box('Belt buckle',root,(0,-.111,.988),(.063,.018,.042),metal,.005)
box('Buckle inset',root,(0,-.123,.988),(.039,.008,.024),leather_dark,.003)
for side in [-1,1]:
    box('Belt loop '+str(side),root,(side*.10,-.087,.987),(.019,.024,.064),pants_hi,.004)

torso=empty('TorsoPivot',(0,0,.99),root)
loft('Tailored expedition jacket',torso,[(0,.134,.095,0),(.045,.15,.105,0),(.11,.132,.096,.008),(.19,.142,.118,.004),(.28,.164,.124,.002),(.37,.187,.109,.002),(.44,.180,.084,.008),(.465,.112,.060,.009)],jacket,28,1)
loft('Jacket hem',torso,[(.008,.143,.099,0),(.026,.151,.105,0),(.047,.149,.106,0)],jacket_dark,24)
# Neck, inner shirt and rugged seams.
loft('Neck',torso,[(.43,.057,.055,0),(.53,.052,.054,-.009),(.56,.054,.052,-.015)],skin,20,1)
box('Inner sand shirt',torso,(0,-.104,.335),(.081,.022,.16),shirt,.012)
for side in [-1,1]:
    # Broad collar folded into the canvas jacket.
    box('Collar flap '+str(side),torso,(side*.069,-.101,.408),(.075,.025,.13),jacket_hi,.009,(0,side*.26,side*.15))
    box('Breast cargo pocket '+str(side),torso,(side*.09,-.116,.267),(.104,.032,.10),jacket_hi,.009,(0,0,side*.06))
    box('Pocket flap '+str(side),torso,(side*.09,-.137,.306),(.11,.017,.032),jacket_dark,.006)
    box('Pocket button '+str(side),torso,(side*.09,-.146,.297),(.015,.006,.014),metal,.003)
    # Shoulder seams and harness laid over front and back.
    tube('Canvas shoulder seam '+str(side),torso,[(side*.034,-.077,.45),(side*.105,-.077,.443),(side*.169,-.052,.423),(side*.185,.018,.404)],.004,jacket_hi)
    tube('Harness strap '+str(side),torso,[(side*.123,.124,.41),(side*.145,.01,.46),(side*.123,-.097,.414),(side*.107,-.132,.29),(side*.13,-.111,.10)],.015,leather)
    box('Harness clasp '+str(side),torso,(side*.115,-.141,.208),(.035,.015,.045),metal,.004)
tube('Jacket zipper',torso,[(0,-.105,.035),(0,-.120,.15),(0,-.139,.25),(0,-.124,.35)],.0045,steel)
box('Zipper pull',torso,(0,-.143,.235),(.014,.012,.034),metal,.002)
# Neck wrap.
loft('Neck scarf',torso,[(.445,.065,.057,-.002),(.46,.076,.067,-.002),(.50,.065,.058,-.003),(.515,.056,.055,-.003)],scarf,20,1)
tube('Scarf drape',torso,[(.01,-.065,.47),(.036,-.104,.406),(.047,-.125,.34)],.021,scarf,False,2)
# Backpack has volume and recognizable straps, not a featureless sphere.
box('Expedition pack',torso,(0,.151,.25),(.257,.165,.33),leather_dark,.036)
box('Pack lid',torso,(0,.177,.408),(.269,.173,.077),leather,.022)
box('Pack top flap',torso,(0,.244,.326),(.207,.045,.112),leather,.017)
for sx in [-1,1]:
    box('Pack side pocket '+str(sx),torso,(sx*.131,.15,.18),(.073,.135,.16),jacket_dark,.018)
    box('Pack strap '+str(sx),torso,(sx*.071,.246,.243),(.032,.024,.254),leather,.006)
    box('Pack buckle '+str(sx),torso,(sx*.071,.261,.294),(.045,.014,.026),metal,.004)
# Compact pouch and field instrument on waist.
box('Utility pouch',root,(-.166,.021,.926),(.090,.127,.139),leather,.015)
box('Pouch lid',root,(-.168,-.032,.973),(.095,.038,.044),leather_dark,.008)
box('Field scanner',root,(.162,-.010,.967),(.063,.10,.138),jacket_dark,.012)
box('Scanner inset',root,(.174,-.067,.987),(.035,.01,.067),steel,.005)
# Head with shaped jaw, cheekbones, ears, articulated ponytail.
head=empty('HeadPivot',(0,-.010,.542),torso)
# Sculpt one continuous head: nasal bridge, cheeks, chin and eye sockets
# are displacement of the same mesh, not disconnected primitive spheres.
profile=[(0,.038,.047,-.009),(.012,.050,.058,-.014),(.027,.064,.071,-.011),(.047,.074,.080,-.006),(.069,.080,.086,-.002),(.09,.083,.090,.002),(.112,.084,.093,.003),(.134,.083,.092,.006),(.159,.075,.084,.009),(.181,.059,.070,.008),(.198,.035,.038,.007),(.205,.008,.009,.006)]
def interp_ring(z):
    # Cubic Hermite interpolation with neighbouring ring tangents: no
    # abrupt slope changes at the forehead, cheeks or jaw.
    for i,(a,rx,ry,cy) in enumerate(profile[:-1]):
        b,*nxt=profile[i+1]
        if z<=b:
            t=max(0,min(1,(z-a)/(b-a)))
            prev=profile[max(0,i-1)]; after=profile[min(len(profile)-1,i+2)]
            first=(rx,ry,cy)
            result=[]
            for j in range(3):
                m0=(nxt[j]-prev[j+1])/(b-prev[0])*(b-a)
                m1=(after[j+1]-first[j])/(after[0]-a)*(b-a)
                result.append((2*t**3-3*t*t+1)*first[j]+(t**3-2*t*t+t)*m0+(-2*t**3+3*t*t)*nxt[j]+(t**3-t*t)*m1)
            return tuple(result)
    return profile[-1][1:]
def gaussian(x,z,cx,cz,sx,sz):
    return math.exp(-((x-cx)/sx)**2-((z-cz)/sz)**2)
def relief(x,z):
    # Positive = outward from the front of the face.
    d=.014*gaussian(x,z,0,.108,.019,.042)
    d+=.020*gaussian(x,z,0,.081,.021,.018)
    d+=.006*gaussian(x,z,0,.054,.035,.013)
    d+=.008*gaussian(x,z,0,.019,.037,.020)
    for side in (-1,1):
        d+=.010*gaussian(x,z,side*.048,.077,.027,.025)
        d+=.006*gaussian(x,z,side*.034,.135,.031,.013)
        d-=.010*gaussian(x,z,side*.035,.113,.025,.014)
    return d
def face_y(x,z):
    rx,ry,cy=interp_ring(z)
    return cy-ry*math.sqrt(max(.0,1-(x/rx)**2))-relief(x,z)
verts=[]; faces=[]; n=64; rows=64
for j in range(rows+1):
    z=.205*j/rows; rx,ry,cy=interp_ring(z)
    for i in range(n):
        a=2*math.pi*i/n; x=math.cos(a)*rx; sy=math.sin(a)
        y=cy+sy*ry
        if sy<0: y-=relief(x,z)*min(1,-sy*2.7)
        verts.append((x,y,z))
for j in range(rows):
    for i in range(n):
        k=(i+1)%n; faces.append((j*n+i,j*n+k,(j+1)*n+k,(j+1)*n+i))
faces.append(tuple(range(n-1,-1,-1)));faces.append(tuple(rows*n+i for i in range(n)))
me=bpy.data.meshes.new("Continuous sculpt face");me.from_pydata(verts,[],faces);me.update()
uv=me.uv_layers.new(name="UVMap")
for poly in me.polygons:
    for li in poly.loop_indices:
        vi=me.loops[li].vertex_index; uv.data[li].uv=(vi%n/n,vi//n/rows)
ob=bpy.data.objects.new("Anatomical head",me);bpy.context.collection.objects.link(ob);attach(ob,head,(0,0,0),skin);smooth(ob)
# Recessed almond eyes: small sclera, iris and lids following the face.
for side in [-1,1]:
    cx=side*.035; z=.113
    sphere('Ear '+str(side),head,(side*.080,.006,.087),(.013,.016,.027),skin,24,16)
    sphere('Ear relief '+str(side),head,(side*.086,-.004,.087),(.005,.007,.015),skin_shadow,16,10)
    # Thin almond surface, not a protruding eyeball.
    ev=[(cx,face_y(cx,z)-.009,z)]; ef=[]
    outline=[]
    for i in range(32):
        a=2*math.pi*i/32
        x=cx+math.cos(a)*.017
        zz=z+math.sin(a)*(.0067 if math.sin(a)>0 else .0053)+side*(x-cx)*.10
        outline.append((x,face_y(x,zz)-.0025,zz))
    ev+=outline
    for i in range(32): ef.append((0,1+i,1+(i+1)%32))
    em=bpy.data.meshes.new("Almond eye");em.from_pydata(ev,[],ef);em.update()
    eo=bpy.data.objects.new('Eye '+str(side),em);bpy.context.collection.objects.link(eo);attach(eo,head,(0,0,0),eye);smooth(eo)
    sphere('Hazel iris '+str(side),head,(cx,face_y(cx,z)-.0096,z),(.008,.0022,.0075),iris,20,12)
    sphere('Eye pupil '+str(side),head,(cx,face_y(cx,z)-.0117,z),(.0038,.0012,.0042),black,16,10)
    tube('Lid edge '+str(side),head,outline,.0017,skin_shadow,True,2)
    brows=[]
    for j in range(9):
        x=cx-.020+j*.005
        zz=.135+.005*math.sin(math.pi*j/8)+side*(x-cx)*.07
        brows.append((x,face_y(x,zz)-.002,zz))
    tube('Brow '+str(side),head,brows,.0026,hair,False,2)
    # nostril shading is recessed into sculpted nose; no nose primitives.
    sphere('Nostril '+str(side),head,(side*.010,face_y(side*.010,.069)-.0007,.069),(.0036,.0012,.0017),nostril_mat,16,10)
# Surface-following upper and lower lip patches with a narrow mouth crease.
for upper in (True,False):
    verts=[]; faces=[]; n=24
    for i in range(n+1):
        q=i/n; x=-.022+q*.044
        middle=.043+.0018*math.cos(x/.022*math.pi)+.001*math.sin(x/.022*math.pi*2)
        fullness=max(0,math.sin(math.pi*q))
        outer=middle+(.0047 if upper else -.0064)*fullness
        for j in range(3):
            t=j/2; z=middle+(outer-middle)*t
            verts.append((x,face_y(x,z)-.0007-.0013*math.sin(math.pi*t)*fullness,z))
    for i in range(n):
        for j in range(2): faces.append((i*3+j,(i+1)*3+j,(i+1)*3+j+1,i*3+j+1))
    me=bpy.data.meshes.new("Lip surface");me.from_pydata(verts,[],faces);me.update()
    ob=bpy.data.objects.new("Upper lip" if upper else "Lower lip",me);bpy.context.collection.objects.link(ob);attach(ob,head,(0,0,0),lip);smooth(ob)
lipline=[]
for i in range(17):
    x=-.022+i*.044/16
    z=.043+.0018*math.cos(x/.022*math.pi)+.001*math.sin(x/.022*math.pi*2)
    lipline.append((x,face_y(x,z)-.0018,z))
tube('Mouth crease',head,lipline,.0009,mouth_line_mat,False,2)
# Hair follows the skull while leaving the face exposed.
crown=loft('Hair crown',head,[(.143,.085,.090,.010),(.162,.091,.094,.009),(.185,.085,.082,.004),(.209,.053,.056,.002),(.216,.009,.012,.001)],hair,48,1)
for vert in crown.data.vertices:
    if vert.co.z<.163:
        a=math.atan2(vert.co.y,vert.co.x); vert.co.z+=.009*math.sin(a*2.5+.7)*max(0,(.163-vert.co.z)/.020)
sphere('Hair back',head,(0,.060,.103),(.077,.059,.095),hair,24,14)
for side in [-1,1]:
    sphere('Temple lock '+str(side),head,(side*.074,.018,.110),(.018,.048,.070),hair,16,10,(0,side*.14,0))
for i in range(12):
    q=i/11; x=-.067+q*.134
    points=[(x,-.056,.153+.015*math.sin(q*math.pi)),(x*.88-.008,-.071,.177+.012*math.sin(q*math.pi)),(x*.62-.015,-.034,.200),(x*.54,.020,.210),(x*.73,.058,.176)]
    tube('Combed hair strand '+str(i),head,points,.0017,hair_hi if i%4==0 else hair,False,2)
# Braid, tied at the back, with sculpted sections and small band.
braid=empty('HairPivot',(0,.107,.099),head)
sphere('Hair tie',braid,(0,.013,-.009),(.028,.026,.022),leather_dark,16,10)
for j in range(6):
    x=(-1 if j%2 else 1)*.008
    sphere('Braid knot '+str(j),braid,(x,.022+j*.007,-.032-j*.032),(.031-j*.002,.031-j*.001,.028),hair_hi if j%2 else hair,16,10)
sphere('Braid tip',braid,(0,.063,-.216),(.019,.021,.029),hair,12,8)
# Independent hip, knee, ankle, shoulder, elbow pivots enable running,
# jumping and resting poses. Overlapped shapes preserve joint continuity.
for side,key in [(-1,'L'),(1,'R')]:
    thigh=empty('Thigh_'+key,(side*.083,0,.885),root)
    shin=empty('Shin_'+key,(0,.004,-.39),thigh)
    # Continuous garment from hip to boot; knee deformation weighted across two bones.
    leg=loft('Continuous cargo leg '+key,thigh,[(-.745,.042,.044,.006),(-.70,.049,.048,.009),(-.62,.056,.061,.008),(-.54,.065,.067,.012),(-.465,.059,.064,.006),(-.42,.057,.061,.002),(-.39,.063,.065,.003),(-.355,.067,.069,.004),(-.30,.073,.077,.006),(-.20,.080,.085,.006),(-.10,.084,.085,.002),(-.025,.084,.086,0),(.04,.081,.082,.0)],pants,32,1)
    leg["blend_kind"]="leg";leg["blend_side"]=key
    box('Cargo leg pocket '+key,thigh,(side*.068,-.002,-.155),(.027,.107,.120),pants_hi,.016)
    box('Cargo leg pocket flap '+key,thigh,(side*.081,-.002,-.104),(.016,.111,.030),leather_dark,.007)
    tube('Outside trouser seam '+key,thigh,[(side*.073,-.015,-.04),(side*.078,-.013,-.15),(side*.063,-.012,-.30)],.0024,pants_hi,False,2)
    box('Reinforced knee panel '+key,shin,(0,-.057,-.028),(.092,.020,.098),pants_hi,.019)
    ankle=empty('Ankle_'+key,(0,.006,-.351),shin)
    loft('Leather boot shaft '+key,ankle,[(-.06,.051,.060,.008),(.0,.053,.06,.01),(.12,.059,.061,.014),(.14,.060,.063,.01)],leather_dark,20,1)
    box('Boot toe '+key,ankle,(0,-.054,-.068),(.108,.204,.085),leather,.039)
    box('Boot outsole '+key,ankle,(0,-.048,-.119),(.115,.213,.023),sole,.009)
    box('Boot heel '+key,ankle,(0,.035,-.124),(.107,.067,.033),sole,.006)
    box('Boot cuff '+key,ankle,(0,.005,.114),(.115,.109,.035),leather,.012)
    for j in range(3):
        tube('Lacing '+key+str(j),ankle,[(-.031,-.102+j*.018,-.035+j*.022),(.031,-.102+j*.018,-.035+j*.022)],.003,shirt)
    # upper sleeve, forearm, rolled cuff and hand.
    shoulder=empty('Shoulder_'+key,(side*.184,.005,.401),torso)
    elbow=empty('Elbow_'+key,(0,.002,-.258),shoulder)
    sleeve=loft('Continuous jacket sleeve '+key,shoulder,[(-.456,.034,.036,.002),(-.40,.040,.043,.004),(-.34,.045,.047,.003),(-.29,.043,.046,.001),(-.258,.044,.047,.001),(-.22,.050,.051,.003),(-.12,.059,.063,.0),(-.045,.066,.065,0),(.012,.059,.053,0),(.035,.045,.039,.0)],jacket,32,1)
    sleeve["blend_kind"]="arm";sleeve["blend_side"]=key
    box('Shoulder fabric patch '+key,shoulder,(side*.053,0,-.075),(.017,.065,.072),jacket_hi,.009)
    loft('Rolled cuff '+key,elbow,[(-.207,.039,.040,0),(-.183,.044,.044,0),(-.158,.044,.044,0)],jacket_hi,20,1)
    loft('Wrist '+key,elbow,[(-.231,.027,.027,0),(-.207,.029,.029,0),(-.191,.030,.030,0)],skin,16,1)
    wrist=empty('Wrist_'+key,(0,-.003,-.231),elbow)
    loft('Glove palm '+key,wrist,[(-.068,.026,.014,-.001),(-.047,.031,.019,0),(-.018,.029,.022,0),(.0,.026,.024,0)],leather_dark,24,1)
    sphere('Thumb '+key,wrist,(side*.025,-.012,-.037),(.012,.014,.026),leather_dark,16,10,(0,side*.25,0))
    for j in range(4):
        x=-.019+j*.013; length=.038-abs(j-1.5)*.006
        tube('Curved glove finger '+key+str(j),wrist,[(x,0,-.055),(x,-.004,-.055-length*.7),(x,-.014,-.055-length)],.0078,leather_dark,False,2)
    for j in range(3):
        box('Glove knuckle '+key+str(j),wrist,(-.013+j*.013,.016,-.052),(.011,.005,.014),leather,.004)
    if key=='L':
        box('Field watch strap',elbow,(0,-.042,-.205),(.050,.012,.025),leather,.003)
        box('Field watch face',elbow,(0,-.051,-.205),(.032,.014,.031),steel,.004)

# Build a real deforming armature with the named joint layout. All bones have
# the same rest axes (+Z in Blender), which makes Godot's procedural rotation
# conversion deterministic. Skin weights overlap around elbows and knees.
bpy.context.view_layer.update()
pivots=[o for o in bpy.context.scene.objects if o.type=='EMPTY']
positions={o.name:o.matrix_world.translation.copy() for o in pivots}
parents={o.name:o.parent.name if o.parent else None for o in pivots}
arm_data=bpy.data.armatures.new("Ines weighted rig"); arm=bpy.data.objects.new("InesSkeleton",arm_data)
bpy.context.collection.objects.link(arm)
bpy.ops.object.select_all(action='DESELECT');arm.select_set(True);bpy.context.view_layer.objects.active=arm
bpy.ops.object.mode_set(mode='EDIT')
for name,pos in positions.items():
    bone=arm_data.edit_bones.new(name);bone.head=pos;bone.tail=pos+Vector((0,0,.10));bone.roll=0
for name,parent in parents.items():
    if parent: arm_data.edit_bones[name].parent=arm_data.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
def smoothstep(t):
    t=max(0,min(1,t));return t*t*(3-2*t)
meshes=[o for o in list(bpy.context.scene.objects) if o.type=='MESH']
for obj in meshes:
    parent=obj.parent.name if obj.parent else root.name
    blend=obj.get("blend_kind","");key=obj.get("blend_side","")
    bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);bpy.context.view_layer.objects.active=obj
    for mod in list(obj.modifiers):
        try: bpy.ops.object.modifier_apply(modifier=mod.name)
        except RuntimeError as err: print("Modifier kept:",modifier.name,err)
    # Bake object coordinates into armature space before applying weights.
    mat=obj.matrix_world.copy();obj.parent=None;obj.matrix_world=mat
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    obj.parent=arm
    if blend:
        if blend=="leg": proximal="Thigh_"+key; distal="Shin_"+key; upper=root.name; width=.085
        else: proximal="Shoulder_"+key; distal="Elbow_"+key; upper="TorsoPivot"; width=.060
        vgs={b:obj.vertex_groups.new(name=b) for b in (proximal,distal,upper)}
        joint=positions[distal].z; top=positions[proximal].z
        for vert in obj.data.vertices:
            z=vert.co.z
            wdist=smoothstep((joint+width-z)/(2*width))
            wupper=smoothstep((z-top+.035)/.085)*(1-wdist)
            wprox=1-wdist-wupper
            for b,w in ((proximal,wprox),(distal,wdist),(upper,wupper)):
                if w>0.0001:vgs[b].add([vert.index],w,'REPLACE')
    else:
        vg=obj.vertex_groups.new(name=parent);vg.add(list(range(len(obj.data.vertices))),1.0,'REPLACE')
    # No modifier until the join: applied only once to combined material meshes.
for ob in pivots:
    bpy.data.objects.remove(ob,do_unlink=True)
groups={}
for obj in meshes:
    key=obj.data.materials[0].name if len(obj.data.materials) else "none"
    groups.setdefault(key,[]).append(obj)
for key,objects in groups.items():
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects: obj.select_set(True)
    active=objects[0];bpy.context.view_layer.objects.active=active
    if len(objects)>1:bpy.ops.object.join()
    active.name="Ines | "+key
    mod=active.modifiers.new("Ines weighted articulation","ARMATURE");mod.object=arm;mod.use_vertex_groups=True
print("Skinned surface groups:",len(groups),"bones:",len(positions))
bpy.ops.object.select_all(action='SELECT')
out=Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv else Path('assets/characters/ines.glb')
out=out.resolve();out.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(out), export_format='GLB', export_apply=False, export_animations=False, export_yup=True,export_skins=True)
print('INES_MODEL_SAVED',out)
