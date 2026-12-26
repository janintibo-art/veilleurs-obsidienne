"""Generate two original ancient stone sculptures for Les Veilleurs d'Obsidienne.
Blender Z-up / -Y forward; GLB conversion results in Godot Y-up / +Z forward.
blender -b -t 2 -P tools/generate_veilleurs.py -- assets/environment
Geometry only; the engine supplies its own triplanar stone/bronze textures.
"""
import bpy, math, sys
from pathlib import Path
from mathutils import Vector
from math import sin, cos, pi, tau
import random

def init():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials={}
    for name,color,rough in [('Stone',(0.49,0.44,0.34),.88),('Recess',(0.16,0.17,0.15),.95),('Bronze',(0.39,.26,.12),.55)]:
        m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
        p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough
        if name=='Bronze':p.inputs['Metallic'].default_value=.55
        materials[name]=m
    return materials

def make_mesh(name,verts,faces,mat,smooth=True):
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    ob=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(ob)
    ob.data.materials.append(M[mat])
    for f in mesh.polygons:f.use_smooth=smooth
    return ob

def loft(name,rings,mat,fold=0.0,segments=56):
    # z, center-x, center-y, ellipse rx, ry.
    v=[];f=[]
    for i,(z,x,y,rx,ry) in enumerate(rings):
        for j in range(segments):
            a=tau*j/segments
            s=1+fold*(.52*sin(9*a+z*.73)+.25*sin(15*a-z*1.1)+.18*cos(5*a+z*.61))
            v.append((x+rx*cos(a)*s,y+ry*sin(a)*s,z+.012*sin(7*a+z*2)))
    for i in range(len(rings)-1):
        for j in range(segments):
            n=(j+1)%segments;f.append((i*segments+j,i*segments+n,(i+1)*segments+n,(i+1)*segments+j))
    f.extend([tuple(reversed(range(segments))),tuple(range((len(rings)-1)*segments,len(rings)*segments))])
    return make_mesh(name,v,f,mat)

def sleeve(name,points,radii,mat,segments=24):
    v=[];f=[]
    for i,p in enumerate(points):
        p=Vector(p)
        d=Vector(points[min(i+1,len(points)-1)])-Vector(points[max(i-1,0)])
        d.normalize()
        u=d.cross(Vector((0,1,0))).normalized()
        if u.length<.05:u=d.cross(Vector((1,0,0))).normalized()
        w=d.cross(u).normalized()
        for j in range(segments):
            a=tau*j/segments;r=radii[i]*(1+.045*cos(a*7+i*.42))
            v.append(tuple(p+(cos(a)*u+sin(a)*w)*r))
    for i in range(len(points)-1):
        for j in range(segments):
            n=(j+1)%segments;f.append((i*segments+j,i*segments+n,(i+1)*segments+n,(i+1)*segments+j))
    f.extend([tuple(reversed(range(segments))),tuple(range((len(points)-1)*segments,len(points)*segments))])
    return make_mesh(name,v,f,mat)

def ellipsoid(name,loc,scale,mat,segments=32,rings=20):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,radius=1,location=loc)
    ob=bpy.context.object;ob.name=name;ob.scale=scale;ob.data.materials.append(M[mat])
    for p in ob.data.polygons:p.use_smooth=True
    return ob

def block(name,loc,scale,mat,bevel=.035,angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    ob=bpy.context.object;ob.name=name;ob.scale=scale;ob.rotation_euler.y=angle
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.data.materials.append(M[mat])
    mod=ob.modifiers.new("Weathered edges","BEVEL");mod.width=bevel;mod.segments=2
    bpy.ops.object.modifier_apply(modifier=mod.name)
    mod=ob.modifiers.new("Weighted stone normals","WEIGHTED_NORMAL");mod.keep_sharp=True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return ob

def curve(name,pts,radius,mat,closed=False):
    data=bpy.data.curves.new(name,'CURVE');data.dimensions='3D';data.resolution_u=1;data.bevel_depth=radius;data.bevel_resolution=2
    spl=data.splines.new('POLY');spl.points.add(len(pts)-1);spl.use_cyclic_u=closed
    for p,co in zip(spl.points,pts):p.co=(*co,1)
    ob=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(ob);ob.data.materials.append(M[mat])
    bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob;bpy.ops.object.convert(target='MESH')
    return bpy.context.object

def disc(name,x,y,z,r,depth,mat):
    bpy.ops.mesh.primitive_cylinder_add(vertices=48,radius=r,depth=depth,location=(x,y,z),rotation=(pi/2,0,0))
    ob=bpy.context.object;ob.name=name;ob.data.materials.append(M[mat])
    mod=ob.modifiers.new("soft edge","BEVEL");mod.width=.025;mod.segments=2;bpy.ops.object.modifier_apply(modifier=mod.name)
    return ob

def hood(z,kind):
    # Hood has a real recessed opening. Its front rim loops around the mask,
    # then widens over the shoulders, wraps the back and closes.
    v=[];f=[];n=56
    rings=[(-.38,.35,.47),(-.32,.427,.58),(-.15,.49,.63),(.12,.49,.63),(.33,.37,.49),(.41,.19,.28),(.44,.015,.02)]
    for i,(y,rx,rz) in enumerate(rings):
        for j in range(n):
            a=tau*j/n
            zz=rz*sin(a)+(.065*max(0,sin(a))**4 if kind=='guardian' else .14*max(0,sin(a))**5)
            v.append((rx*cos(a)*(1+.025*sin(9*a+i)),y+.012*cos(7*a),z+zz))
    for i in range(len(rings)-1):
        for j in range(n):
            k=(j+1)%n;f.append((i*n+j,(i+1)*n+j,(i+1)*n+k,i*n+k))
    f.append(tuple(range((len(rings)-1)*n,len(rings)*n)))
    make_mesh("Carved hood",v,f,'Stone')
    # Rim and dark cavity are distinct geometry, not an image pasted on.
    curve("Hood rolled edge",[(.357*cos(a),-.395,z+.475*sin(a)+.045*max(0,sin(a))**3) for a in [tau*i/64 for i in range(64)]],.045,'Stone',True)
    ellipsoid("Dark hood cavity",(0,-.335,z),(.346,.105,.472),'Recess')
    # A quiet, highly stylized stone mask with carved cheeks and brow.
    loft("Mask",[(z-.31,0,-.424,.125,.065),(z-.24,0,-.439,.205,.083),(z-.08,0,-.459,.249,.090),(z+.13,0,-.448,.252,.093),(z+.27,0,-.429,.204,.080),(z+.32,0,-.411,.12,.050)],'Stone',.012,40)
    ellipsoid("Wedge of nose",(0,-.565,z-.025),(.062,.065,.132),'Stone',18,12)
    for sign in (-1,1):
        curve("Incised eye",[(sign*x,-.547+(.006 if x>.17 else -.002),z+.083-.015*sin((x-.052)*pi/.14)) for x in [.052,.083,.12,.16,.193]],.013,'Recess')
        curve("Carved brow",[(sign*x,-.548,z+.115+.018*sin((x-.052)*pi/.14)) for x in [.05,.10,.15,.20]],.023,'Stone')
    curve("Incised mouth",[(-.076,-.528,z-.166),(0,-.544,z-.174),(.076,-.528,z-.166)],.009,'Recess')
    if kind=='scribe':
        for s in [-1,1]:
            curve("Crown groove",[(s*.30,-.31,z+.19),(s*.22,-.31,z+.39),(s*.10,-.27,z+.57)],.014,'Recess')

def build(kind,out):
    global M
    M=init()
    is_guardian=kind=='guardian'
    # Continuous varying profile; geometric folds remain legible at distance.
    loft("Heavy robe",[(.035,0,.03,.77,.48),(.10,0,.03,.78,.49),(.35,.02,.02,.74,.46),(.65,.015,.04,.65,.42),(1.00,-.025,.04,.60,.38),(1.38,-.045,.04,.57,.35),(1.70,-.025,.025,.55,.35),(2.0,0,0,.52,.33),(2.30,0,.01,.58,.35),(2.58,0,.045,.72,.37),(2.78,0,.055,.69,.34),(2.93,0,.04,.43,.28),(3.00,0,.026,.29,.23)],'Stone',.115)
    loft("Layered mantle",[(2.15,0,.015,.59,.38),(2.30,0,.03,.68,.39),(2.48,0,.06,.77,.41),(2.68,0,.055,.77,.40),(2.83,0,.02,.56,.34),(3.04,0,.01,.31,.25)],'Stone',.085)
    loft("Belt",[(1.55,0,.015,.57,.36),(1.60,0,.015,.59,.37),(1.72,0,.016,.59,.37),(1.76,0,.015,.57,.36)],'Recess',.01)
    block("Belt clasp",(0,-.368,1.66),(.24,.09,.18),'Bronze',.026)
    hood(3.24,kind)
    # Shoulder mantle ribbing and lengthwise cloak seams.
    for side in (-1,1):
        curve("Mantle border",[(side*.30,-.24,3.0),(side*.46,-.35,2.77),(side*.48,-.41,2.46),(side*.36,-.39,2.20),(side*.30,-.38,1.88)],.037,'Stone')
        curve("Lower seam",[(side*.29,-.36,1.51),(side*.34,-.39,1.15),(side*.40,-.43,.67),(side*.50,-.45,.15)],.020,'Recess')
        if is_guardian:
            pts=[(side*.59,-.02,2.68),(side*.80,-.08,2.49),(side*.88,-.23,2.21),(side*.78,-.46,2.00),(side*.60,-.60,1.94),(side*.42,-.64,1.98)]
            rs=[.24,.235,.22,.20,.16,.115]
        else:
            pts=[(side*.59,-.015,2.65),(side*.78,-.09,2.38),(side*.79,-.26,2.04),(side*.71,-.47,1.80),(side*.56,-.52,1.69),(side*.40,-.52,1.68)]
            rs=[.235,.22,.205,.19,.16,.105]
        sleeve("Folded sleeve",pts,rs,'Stone')
        end=pts[-1]
        ellipsoid("Stone hand",(end[0],end[1]-.015,end[2]),(.17,.135,.14),'Stone',24,16)
        # Three sculpted finger incisions visible at the front of the hand.
        for j in range(3):
            xx=end[0]+side*(-.035+j*.043)
            curve("Finger incision",[(xx,end[1]-.136,end[2]-.055),(xx+side*.012,end[1]-.149,end[2]+.025)],.007,'Recess')
    if is_guardian:
        disc("Signal medallion",0,-.61,2.09,.43,.16,'Recess')
        curve("Bronze medallion rim",[(.40*cos(a),-.71,2.09+.40*sin(a)) for a in [tau*i/64 for i in range(64)]],.035,'Bronze',True)
        curve("Original signal glyph",[(0,-.724,2.36),(.23,-.724,2.05),(0,-.724,1.84),(-.23,-.724,2.05)],.034,'Stone',True)
        curve("Signal center",[(0,-.736,1.88),(0,-.736,2.29)],.019,'Bronze')
    else:
        block("Tablet slab",(0,-.55,1.99),(.91,.18,.91),'Stone',.06,angle=.055)
        block("Inscription field",(0,-.651,1.99),(.73,.042,.70),'Recess',.027,angle=.055)
        for row in range(4):
            for col in range(3):
                x=-.23+col*.22;z=2.23-row*.14
                curve("Tablet signs",[(x-.065,-.682,z-.035),(x,-.682,z+.045),(x+.065,-.682,z-.035)],.014,'Bronze')
    # Mild irregular chipped edges on plinth; authored geometry, no physics.
    block("Statue plinth",(0,.01,.045),(1.67,1.12,.13),'Stone',.047)
    # Merge by material for 3 draw surfaces. Apply transforms first.
    for name in ['Stone','Recess','Bronze']:
        group=[o for o in bpy.context.scene.objects if o.type=='MESH' and o.data.materials and o.data.materials[0]==M[name]]
        if not group:continue
        bpy.ops.object.select_all(action='DESELECT')
        for o in group:o.select_set(True)
        bpy.context.view_layer.objects.active=group[0];bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
        bpy.ops.object.join();o=bpy.context.object;o.name=kind.title()+"_"+name;o.data.name=o.name+"_mesh"
        # Recalculate to guarantee all manually-constructed surfaces face outward.
        bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.export_scene.gltf(filepath=str(out), export_format='GLB',export_yup=True,export_animations=False)
    print("STATUE_OK",kind, sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type=='MESH'))

outdir=Path(sys.argv[sys.argv.index('--')+1]);outdir.mkdir(parents=True,exist_ok=True)
for kind in ['guardian','scribe']:build(kind,outdir/(kind+'.glb'))
