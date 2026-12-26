"""Original game character, generated in Blender. No external model or image.
Run: blender -b -t 2 -P tools/generate_ines.py -- assets/characters/ines.glb
The GLB contains real 3D meshes and a named articulated node hierarchy.
Blender coordinate convention: Z up, -Y forward; glTF converts to Y up.
"""
import bpy
import math
import sys
from pathlib import Path
from mathutils import Vector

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
skin_shadow=material('Warm skin shadow', '#b57e65',.76)
lip=material('Lips', '#985d50',.77)
hair=material('Dark brown hair', '#322521',.7)
hair_hi=material('Hair highlight', '#56392d',.71)
eye=material('Eye sclera', '#ede0d0',.41)
iris=material('Iris | hazel', '#685743',.45)
black=material('Pupil', '#151A1B',.36)
scarf=material('Woven neck scarf', '#936843',.88)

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
loft('Sculpted face',head,[(0,.041,.046,-.013),(.018,.058,.063,-.016),(.05,.074,.077,-.012),(.087,.084,.089,-.002),(.132,.082,.095,.002),(.17,.067,.077,.008),(.19,.035,.04,.008)],skin,28,1)
for side in [-1,1]:
    sphere('Ear '+str(side),head,(side*.079,.005,.083),(.017,.018,.032),skin,16,10)
    sphere('Ear relief '+str(side),head,(side*.084,-.006,.083),(.007,.009,.019),skin_shadow,12,8)
    sphere('Eye whites '+str(side),head,(side*.035,-.083,.112),(.022,.009,.010),eye,16,8)
    sphere('Hazel iris '+str(side),head,(side*.035,-.091,.111),(.009,.0045,.009),iris,12,8)
    sphere('Eye pupil '+str(side),head,(side*.035,-.095,.111),(.0045,.0025,.005),black,12,8)
    tube('Eyebrow '+str(side),head,[(side*.015,-.089,.132),(side*.035,-.095,.138),(side*.055,-.087,.135)],.0037,hair)
    tube('Upper eyelid '+str(side),head,[(side*.015,-.087,.115),(side*.035,-.095,.12),(side*.055,-.087,.115)],.0024,hair)
sphere('Nose bridge',head,(0,-.092,.092),(.013,.025,.030),skin,20,12)
sphere('Nose tip',head,(0,-.113,.081),(.017,.018,.013),skin,16,10)
tube('Mouth',head,[(-.020,-.087,.045),(0,-.094,.041),(.020,-.087,.045)],.004,lip)
# Hair follows the skull while leaving the face exposed.
loft('Hair crown',head,[(.112,.083,.086,.011),(.146,.093,.098,.009),(.184,.088,.086,.004),(.207,.053,.056,.002),(.214,.018,.020,.001)],hair,28,1)
sphere('Hair back',head,(0,.060,.103),(.077,.059,.095),hair,24,14)
for side in [-1,1]:
    sphere('Temple lock '+str(side),head,(side*.074,.018,.110),(.018,.048,.070),hair,16,10,(0,side*.14,0))
for i in range(5):
    x=-.059+i*.029
    tube('Hair ridge '+str(i),head,[(x,-.062,.172),(x*.95,-.074,.190),(x*.85,-.016,.208),(x*.9,.061,.17)],.006,hair_hi)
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
    loft('Upper cargo leg '+key,thigh,[(-.40,.058,.062,.007),(-.32,.071,.074,.006),(-.20,.080,.086,.007),(-.08,.085,.091,.002),(0,.082,.085,0)],pants,24,1)
    sphere('Hip joint '+key,thigh,(0,0,-.025),(.084,.085,.077),pants,16,10)
    box('Cargo leg pocket '+key,thigh,(side*.071,-.001,-.15),(.028,.117,.141),pants_hi,.012)
    box('Cargo leg pocket flap '+key,thigh,(side*.087,-.001,-.105),(.016,.123,.039),leather_dark,.005)
    tube('Outside trouser seam '+key,thigh,[(side*.072,-.018,-.015),(side*.082,-.016,-.15),(side*.062,-.017,-.36)],.003,pants_hi)
    shin=empty('Shin_'+key,(0,.004,-.39),thigh)
    sphere('Knee joint '+key,shin,(0,0,0),(.063,.064,.061),pants,16,10)
    loft('Calf cargo '+key,shin,[(-.355,.044,.042,.006),(-.26,.051,.056,.005),(-.145,.066,.071,.015),(-.045,.061,.064,.005),(0,.06,.060,0)],pants,24,1)
    box('Reinforced knee panel '+key,shin,(0,-.061,-.008),(.096,.026,.13),pants_hi,.016)
    ankle=empty('Ankle_'+key,(0,.006,-.351),shin)
    loft('Leather boot shaft '+key,ankle,[(-.06,.051,.060,.008),(.0,.053,.06,.01),(.12,.059,.061,.014),(.14,.060,.063,.01)],leather_dark,20,1)
    box('Boot toe '+key,ankle,(0,-.054,-.068),(.115,.227,.105),leather,.034)
    box('Boot outsole '+key,ankle,(0,-.048,-.119),(.122,.238,.027),sole,.009)
    box('Boot heel '+key,ankle,(0,.035,-.124),(.107,.067,.033),sole,.006)
    box('Boot cuff '+key,ankle,(0,.005,.114),(.115,.109,.035),leather,.012)
    for j in range(3):
        tube('Lacing '+key+str(j),ankle,[(-.031,-.102+j*.018,-.035+j*.022),(.031,-.102+j*.018,-.035+j*.022)],.003,shirt)
    # upper sleeve, forearm, rolled cuff and hand.
    shoulder=empty('Shoulder_'+key,(side*.184,.005,.401),torso)
    sphere('Shoulder sleeve '+key,shoulder,(side*.013,0,-.031),(.068,.073,.081),jacket,20,12)
    loft('Upper sleeve '+key,shoulder,[(-.265,.042,.045,.004),(-.215,.053,.052,.003),(-.10,.060,.066,0),(-.025,.064,.067,0),(0,.048,.051,0)],jacket,20,1)
    box('Shoulder fabric patch '+key,shoulder,(side*.054,0,-.07),(.02,.070,.089),jacket_hi,.008)
    elbow=empty('Elbow_'+key,(0,.002,-.258),shoulder)
    sphere('Elbow knit '+key,elbow,(0,0,0),(.046,.048,.046),jacket_dark,16,10)
    loft('Forearm sleeve '+key,elbow,[(-.196,.035,.037,0),(-.164,.041,.044,0),(-.069,.046,.048,.004),(-.025,.044,.046,0),(0,.041,.044,0)],jacket,20,1)
    loft('Rolled cuff '+key,elbow,[(-.207,.039,.040,0),(-.183,.044,.044,0),(-.158,.044,.044,0)],jacket_hi,20,1)
    loft('Wrist '+key,elbow,[(-.231,.027,.027,0),(-.207,.029,.029,0),(-.191,.030,.030,0)],skin,16,1)
    sphere('Gloved hand '+key,elbow,(0,-.003,-.263),(.032,.040,.056),leather_dark,16,10)
    sphere('Thumb '+key,elbow,(side*.021,-.021,-.254),(.015,.023,.032),leather_dark,12,8)
    for j in range(4):
        sphere('Finger '+key+str(j),elbow,(-.022+j*.014,-.006,-.305),(.009,.027,.028-abs(j-1.5)*.003),leather_dark,12,8)
    if key=='L':
        box('Field watch strap',elbow,(0,-.042,-.205),(.050,.012,.025),leather,.003)
        box('Field watch face',elbow,(0,-.051,-.205),(.032,.014,.031),steel,.004)

# Merge meshes that share the same articulation and material. This preserves
# every visible detail, but keeps draw calls reasonable on Android/VR.
groups={}
for obj in list(bpy.context.scene.objects):
    if obj.type!='MESH': continue
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True);bpy.context.view_layer.objects.active=obj
    for modifier in list(obj.modifiers):
        try: bpy.ops.object.modifier_apply(modifier=modifier.name)
        except RuntimeError as err: print('Modifier kept:',modifier.name,err)
    key=(obj.parent.name if obj.parent else '',obj.data.materials[0].name if len(obj.data.materials) else '')
    groups.setdefault(key,[]).append(obj)
for key,objects in groups.items():
    if len(objects)<2: continue
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects: obj.select_set(True)
    active=objects[0]
    bpy.context.view_layer.objects.active=active
    bpy.ops.object.join()
    active.name=key[0]+' | '+key[1]
print('Optimized mesh objects:',sum(o.type=='MESH' for o in bpy.context.scene.objects))

# Select and export whole character, with all hierarchy nodes and material data.
bpy.ops.object.select_all(action='SELECT')
out=Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv else Path('assets/characters/ines.glb')
out=out.resolve();out.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(out), export_format='GLB', export_apply=True, export_animations=False, export_yup=True)
print('INES_MODEL_SAVED',out)
