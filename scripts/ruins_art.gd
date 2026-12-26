extends Node3D
## V13 original sculptures, architectural composition, greenery and waterfalls.
## Visual-only: all objects stay outside the playable lane and add NO bodies.
const GUARDIAN=preload("res://assets/environment/guardian.glb")
const SCRIBE=preload("res://assets/environment/scribe.glb")
const LEAF_SHADER=preload("res://shaders/foliage_v13.gdshader")
const FALL_SHADER=preload("res://shaders/waterfall_v13.gdshader")
const SPLASH_SHADER=preload("res://shaders/splash_v13.gdshader")
var game
var cavern
var rng:=RandomNumberGenerator.new()
var statues: Array[Node3D]=[]
var leaf_batches: Array[MultiMeshInstance3D]=[]
var stem_batches: Array[MeshInstance3D]=[]
var falls: Array[Node3D]=[]
var cave_falls: Array[Dictionary]=[]
var fall_mats: Array[ShaderMaterial]=[]
var foliage_mat: ShaderMaterial
var stone_mat: StandardMaterial3D
var recess_mat: StandardMaterial3D
var cave_statue_mat: StandardMaterial3D
var branch_mat: StandardMaterial3D
var leaf_mesh: ArrayMesh
var total_leaves:=0
var details: Node3D
var architecture: Node3D

func setup(owner_game: Node3D,cave: Node3D) -> void:
	game=owner_game
	cavern=cave
	rng.seed=173976
	architecture=Node3D.new()
	architecture.name="DistinctRuins"
	add_child(architecture)
	details=Node3D.new()
	details.name="SmallArchitecturalDetails"
	add_child(details)
	stone_mat=game._stone_material(Color("#b8aa89"),2.8)
	recess_mat=game._stone_material(Color("#4d5148"),3.1)
	cave_statue_mat=game._stone_material(Color("#8d9f92"),3.0)
	branch_mat=game._material(Color("#554a30"),0.95)
	foliage_mat=ShaderMaterial.new()
	foliage_mat.shader=LEAF_SHADER
	leaf_mesh=_make_leaf()
	_build_architecture()
	_build_greenery()
	_build_waterfalls()
	refresh_water()

func _sculpture(scene: PackedScene,loc: Vector3,scale_factor: float,angle: float,cold: bool=false) -> Node3D:
	var root:Node3D=scene.instantiate()
	root.name="Veilleur_%d" % statues.size()
	architecture.add_child(root)
	root.position=loc
	root.scale=Vector3.ONE*scale_factor
	root.rotation.y=angle
	for node in root.find_children("*","MeshInstance3D",true,false):
		var mi:=node as MeshInstance3D
		if "Recess" in mi.name:
			mi.material_override=recess_mat
		elif "Bronze" in mi.name:
			mi.material_override=game.brass
		else:
			mi.material_override=cave_statue_mat if cold else stone_mat
	statues.append(root)
	return root

func _niche(x: float,z: float,scene: PackedScene,scale_factor:=1.0,cold:=false) -> void:
	var mat:StandardMaterial3D=cave_statue_mat if cold else stone_mat
	var dark:StandardMaterial3D=cavern.dark_rock if cold else game.stone_dark
	var h:=4.58*scale_factor
	# Recessed back and a composed plinth; depth remains behind the game lane.
	game._box(architecture,Vector3(x,h*0.5+0.13,z-0.60),Vector3(2.40*scale_factor,h,0.24),dark)
	game._box(architecture,Vector3(x,0.17,z),Vector3(2.12*scale_factor,0.34,1.62*scale_factor),dark)
	game._box(architecture,Vector3(x,0.40,z),Vector3(1.95*scale_factor,0.17,1.51*scale_factor),mat)
	for side in [-1,1]:
		var px:float=x+side*1.30*scale_factor
		game._box(architecture,Vector3(px,h*0.48+0.22,z-0.39),Vector3(0.42*scale_factor,h*0.92,0.56),mat)
		game._box(architecture,Vector3(px,0.40,z-0.33),Vector3(0.65*scale_factor,0.38,0.80),dark)
		game._box(architecture,Vector3(px,h*0.94,z-0.33),Vector3(0.67*scale_factor,0.28,0.78),dark)
		# Two inset vertical ornament lines in the side borders.
		game._box(details,Vector3(px,h*0.54,z-0.095),Vector3(0.075,h*0.62,0.055),game.brass)
	game._box(architecture,Vector3(x,h+0.18,z-0.35),Vector3(3.12*scale_factor,0.27,0.88),mat)
	game._box(architecture,Vector3(x,h+0.37,z-0.35),Vector3(2.74*scale_factor,0.15,0.72),dark)
	# Original incised diamond band, no gameplay symbols or extra indicators.
	for i in range(7):
		var b:MeshInstance3D=game._box(details,Vector3(x+(i-3)*0.36*scale_factor,h+0.18,z+0.11),Vector3(0.15,0.15,0.055),game.brass)
		b.rotation.z=PI*0.25
	_sculpture(scene,Vector3(x,0.49,z),scale_factor,0.0,cold)

func _arch_band(x: float,z: float,radius: float,spring_y: float,mat: StandardMaterial3D) -> void:
	# Interrupted stone voussoirs are individually tapered via chamfered pieces.
	# Top lintel follows the arch; all of it is scenery.
	for i in range(15):
		if i==11 and radius>2.0: continue
		var a:=PI*(float(i)+0.5)/15.0
		var b:MeshInstance3D=game._box(architecture,Vector3(x+cos(a)*radius,spring_y+sin(a)*radius,z),Vector3(radius*PI/15.0*0.96,0.46,0.69),mat)
		b.rotation.z=a-PI*0.5
	for side in [-1,1]:
		var xx:float=x+side*radius
		game._box(architecture,Vector3(xx,spring_y*0.48,z),Vector3(0.60,spring_y*0.96,0.72),mat)
		game._box(architecture,Vector3(xx,0.16,z),Vector3(0.95,0.32,1.0),game.stone_dark)
		game._box(architecture,Vector3(xx,spring_y-0.12,z),Vector3(0.82,0.25,0.86),game.stone_dark)

func _build_architecture() -> void:
	# Entry and rune gallery have very different focal sculptures.
	_niche(-4.05,-4.05,GUARDIAN,1.02)
	_niche(18.05,-4.02,SCRIBE,0.97)
	# Another weathered guardian at the ruined trap gallery, slightly turned.
	game._box(architecture,Vector3(33.05,0.31,-4.0),Vector3(2.15,0.62,1.53),game.stone_dark)
	game._box(architecture,Vector3(33.05,0.68,-4.0),Vector3(1.81,0.16,1.4),stone_mat)
	_sculpture(GUARDIAN,Vector3(33.05,0.77,-4.0),0.83,-0.17)
	# A broken aqueduct across the chasm, behind rather than over the bridge.
	_arch_band(24.50,-5.20,2.25,2.85,game.stone_dark)
	game._box(architecture,Vector3(24.50,5.60,-4.66),Vector3(3.18,0.42,1.25),stone_mat)
	game._box(architecture,Vector3(24.50,5.42,-4.10),Vector3(1.66,0.35,0.50),game.stone_dark)
	game._box(architecture,Vector3(24.50,5.32,-3.82),Vector3(1.25,0.16,0.36),game.brass)
	for i in range(6):
		var r:MeshInstance3D=game._box(details,Vector3(21.3+i*1.15,4.85+cos(i*1.2)*0.19,-5.3),Vector3(1.04,0.38,0.81),game.stone_dark)
		r.rotation.z=sin(i*1.3)*0.12
	# A cool, astronomical lintel in the laboratory: high above the actual board.
	for i in range(11):
		var x:=51.7+i
		game._box(architecture,Vector3(x,6.12,-4.24),Vector3(0.91,0.37,0.72),game.stone_dark)
		game._torus(details,Vector3(x,6.12,-3.83),0.125,0.025,game.brass)
	for x in [50.2,63.15]:
		game._box(architecture,Vector3(x,3.38,-4.12),Vector3(0.56,6.65,0.75),game.stone_dark)
		game._box(architecture,Vector3(x,6.75,-4.12),Vector3(1.08,0.26,0.99),stone_mat)
	# Smaller scribe guarding the route towards the memory core.
	_niche(69.0,-4.5,SCRIBE,0.74,true)
	# Cistern: ancient masonry catches the two streams of water.
	_arch_band(85.1,-4.48,1.88,3.15,cavern.rock)
	game._box(architecture,Vector3(85.1,5.36,-4.28),Vector3(3.6,0.31,1.1),cavern.rock)
	game._box(architecture,Vector3(84.5,5.19,-3.79),Vector3(1.69,0.28,0.72),cavern.dark_rock)
	game._box(architecture,Vector3(84.5,5.05,-3.39),Vector3(1.47,0.14,0.34),game.brass)
	for i in range(4):
		var b:MeshInstance3D=game._box(details,Vector3(88.1+i*0.4,6.05+0.1*sin(i),-4.1),Vector3(0.45,0.34,0.92),cavern.wet_rock)
		b.rotation.z=0.12*sin(i*1.9)
	_niche(91.9,-4.0,GUARDIAN,0.83,true)
	# The archive has a deliberately low stone plinth with staggered reliefs.
	for i in range(5):
		game._box(details,Vector3(94.4+i*0.65,0.38,-3.5),Vector3(0.58,0.70,0.42),cavern.rock)
		var inset:MeshInstance3D=game._box(details,Vector3(94.4+i*0.65,0.49,-3.25),Vector3(0.23,0.23,0.08),game.brass)
		inset.rotation.z=PI*0.25

func _make_leaf() -> ArrayMesh:
	# Tapered real geometry, central ridge and gently cupped surface.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(9):
		var t:=float(row)/9.0
		var u:=float(row+1)/9.0
		for side in [-1.0,1.0]:
			var a:=_leaf_point(t,0.0)
			var b:=_leaf_point(t,side)
			var c:=_leaf_point(u,0.0)
			var d:=_leaf_point(u,side)
			var x:float=0.5+side*0.5
			var vertices: Array=[ [a,Vector2(0.5,t)],[c,Vector2(0.5,u)],[b,Vector2(x,t)],[b,Vector2(x,t)],[c,Vector2(0.5,u)],[d,Vector2(x,u)] ]
			if side<0.0:vertices.reverse()
			for p in vertices:
				st.set_uv(p[1]);st.add_vertex(p[0])
	st.index()
	st.generate_normals()
	return st.commit()

func _leaf_point(t: float,side: float) -> Vector3:
	var w:=maxf(0.006,pow(maxf(0.0,sin(PI*t)),0.80)*0.225*(0.94+0.06*cos(t*PI*8.0)))
	return Vector3(side*w,t,0.09*sin(PI*t)*(1.0-absf(side))+0.12*t*t)

func _leaf(out: Array[Transform3D],base: Vector3,dir: Vector3,length: float,twist: float) -> void:
	var aim:=Quaternion(Vector3.UP,dir.normalized())
	var basis:=Basis(aim)*Basis(Vector3.UP,twist)
	out.append(Transform3D(basis.scaled(Vector3.ONE*length),base))

func _branch(st: SurfaceTool,a: Vector3,b: Vector3,r: float) -> void:
	var axis:=(b-a).normalized()
	var side:=axis.cross(Vector3.FORWARD).normalized()
	if side.length()<0.01:side=axis.cross(Vector3.UP).normalized()
	var normal:=axis.cross(side).normalized()
	for i in range(5):
		var t:=TAU*i/5.0
		var u:=TAU*(i+1)/5.0
		var n:=side*cos(t)+normal*sin(t)
		var m:=side*cos(u)+normal*sin(u)
		for p in [[a+n*r,n],[b+n*r*0.78,n],[a+m*r,m],[a+m*r,m],[b+n*r*0.78,n],[b+m*r*0.78,m]]:
			st.set_normal(p[1]);st.add_vertex(p[0])

func _ivy(out: Array[Transform3D],st: SurfaceTool,start: Vector3,span: float,phase: float) -> void:
	var p:=start
	var steps:=maxi(6,roundi(span/0.18))
	for i in range(steps):
		var q:=start+Vector3(sin(i*0.64+phase)*0.20+sin(i*0.21+phase)*0.18,-span*float(i+1)/steps,sin(i*0.43+phase)*0.06+0.03)
		_branch(st,p,q,0.015)
		for s in [-1.0,1.0]:
			var d:=Vector3(s*rng.randf_range(0.65,1.0),rng.randf_range(-0.9,-0.24),rng.randf_range(0.05,0.4))
			_leaf(out,q,d,rng.randf_range(0.20,0.36),rng.randf_range(-0.55,0.55))
		if i%4==0 and i>1:
			var end:=q+Vector3(rng.randf_range(-0.4,0.4),-0.34,0.10)
			_branch(st,q,end,0.009)
			_leaf(out,end,Vector3(0.4,-1.0,0.2),0.23,-0.2)
		p=q

func _fern(out: Array[Transform3D],st: SurfaceTool,base: Vector3,size: float,fronds: int=7) -> void:
	for i in range(fronds):
		var a:=TAU*i/fronds+rng.randf_range(-0.22,0.22)
		var d:=Vector3(cos(a),0,sin(a))
		var side:=Vector3(-d.z,0,d.x)
		var p:=base
		for j in range(1,7):
			var t:=float(j)/6.0
			var q:=base+d*size*t*0.70+Vector3.UP*size*(sin(t*PI*0.84)*0.67+t*0.22)
			_branch(st,p,q,0.009*size)
			for s in [-1.0,1.0]:
				_leaf(out,q,side*s*0.75+d*0.44+Vector3.UP*0.12,size*(0.27*(1.0-t)+0.12),rng.randf_range(-0.48,0.48))
			p=q

func _batch_greenery(positions: Array[Transform3D],st: SurfaceTool,name_: String) -> void:
	if positions.is_empty():return
	# Deterministic shuffle distributes reduced-detail leaves across every plant.
	for i in range(positions.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var temp:=positions[i];positions[i]=positions[j];positions[j]=temp
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=leaf_mesh
	mm.instance_count=positions.size()
	for i in range(positions.size()):
		mm.set_instance_transform(i,positions[i])
		mm.set_instance_custom_data(i,Color(rng.randf(),0,0,1))
	var batch:=MultiMeshInstance3D.new()
	batch.name=name_
	batch.multimesh=mm
	batch.material_override=foliage_mat
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	leaf_batches.append(batch)
	total_leaves+=positions.size()
	st.index()
	var stems:=MeshInstance3D.new()
	stems.mesh=st.commit()
	stems.material_override=branch_mat
	stems.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stems)
	stem_batches.append(stems)

func _build_greenery() -> void:
	# Plant groups intentionally follow architecture rather than uniform scatter.
	var groups: Array=[
		[[-6.0,4.8,-3.12,3.05],[-2.65,4.92,-3.62,2.35],[-0.8,5.6,-2.62,3.3],[6.65,4.4,-4.83,2.15]],
		[[11.1,4.65,-4.2,2.1],[16.65,4.81,-3.65,2.45],[19.4,4.84,-3.63,2.75],[31.0,4.62,-3.2,2.6],[34.0,4.95,-3.84,2.45],[43.9,5.15,-3.85,2.4]],
		[[71.2,5.22,-3.28,2.75],[81.3,5.75,-3.78,1.95],[89.7,5.95,-3.51,2.4],[93.05,4.60,-3.16,1.8]]
	]
	var ground: Array=[
		[[-7.6,-1.91,0.75],[-5.65,-1.98,0.83],[-3.0,-1.98,0.62],[-1.85,-1.95,0.68],[3.75,-1.98,0.70],[7.1,-1.99,0.52]],
		[[10.9,-1.98,0.56],[13.2,-1.99,0.44],[17.7,-1.98,0.76],[19.9,-1.96,0.75],[30.4,-1.99,0.70],[34.7,-1.98,0.62],[42.8,-1.92,0.55],[47.1,-1.98,0.72]],
		[[71.15,-1.97,0.60],[73.65,-1.98,0.58],[79.85,-1.99,0.53],[90.8,-1.96,0.65],[93.35,-1.98,0.58],[97.55,-1.98,0.73]]
	]
	for k in range(groups.size()):
		var positions:Array[Transform3D]=[]
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for g in groups[k]:
			_ivy(positions,st,Vector3(g[0],g[1],g[2]),g[3],rng.randf()*TAU)
		for p in ground[k]:
			_fern(positions,st,Vector3(p[0],0.045,p[1]),p[2])
		_batch_greenery(positions,st,"Greenery_%d"%k)

func _fall_mesh(width: float) -> ArrayMesh:
	# Normalized Y-down ribbon. Its top stays anchored when the basin rises.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(32):
		var t:=float(row)/32.0;var u:=float(row+1)/32.0
		for col in range(10):
			var s:=float(col)/10.0;var v:=float(col+1)/10.0
			for uv in [Vector2(s,t),Vector2(v,t),Vector2(s,u),Vector2(s,u),Vector2(v,t),Vector2(v,u)]:
				var spread:float=1.0+0.24*uv.y*uv.y
				var x:float=(uv.x-0.5)*width*spread+sin(uv.y*18.0)*0.022
				var z:float=sin(uv.x*PI)*0.10+sin(uv.x*22.0+uv.y*13)*0.033+uv.y*uv.y*0.24
				st.set_uv(uv);st.add_vertex(Vector3(x,-uv.y,z))
	st.index();st.generate_normals()
	return st.commit()

func _make_fall(x: float,top: float,z: float,width: float,bottom: float,in_cave: bool,speed: float) -> void:
	var holder:=Node3D.new()
	holder.name="Cascade_%d"%falls.size()
	add_child(holder)
	holder.position=Vector3(x,top,z)
	var mat:=ShaderMaterial.new()
	mat.shader=FALL_SHADER
	mat.set_shader_parameter("flow_speed",speed)
	if not in_cave:
		mat.set_shader_parameter("water_color",Color("#307e89"))
		mat.set_shader_parameter("foam_color",Color("#d3e6db"))
	var ribbon:=MeshInstance3D.new()
	ribbon.mesh=_fall_mesh(width)
	ribbon.material_override=mat
	ribbon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ribbon)
	holder.scale.y=top-bottom
	falls.append(holder);fall_mats.append(mat)
	var surface:=MeshInstance3D.new()
	var plane:=PlaneMesh.new();plane.size=Vector2(width*2.1,width*1.36)
	surface.mesh=plane
	var splash:=ShaderMaterial.new();splash.shader=SPLASH_SHADER
	surface.material_override=splash
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	surface.position=Vector3(x,bottom+0.105,z+0.30)
	if in_cave:
		cave_falls.append({"holder":holder,"splash":surface,"top":top,"x":x,"z":z})
	else:
		var puddle_mat:StandardMaterial3D=game._material(Color("#19424a"),0.22,0.12)
		game._box(architecture,Vector3(x,-4.43,z),Vector3(width*3.7,0.16,4.0),puddle_mat)

func _build_waterfalls() -> void:
	_make_fall(24.50,5.29,-3.80,1.15,-4.24,false,0.9)
	_make_fall(84.50,5.03,-3.37,1.27,-0.48,true,1.0)
	_make_fall(88.66,5.99,-3.60,0.52,-0.48,true,1.22)

func refresh_water() -> void:
	# Visual downstream contact moves with the real puzzle's water surface.
	if not is_instance_valid(cavern.water_surface):return
	var bottom:float=cavern.water_surface.position.y
	for spec in cave_falls:
		var holder:Node3D=spec["holder"]
		holder.scale.y=maxf(0.1,float(spec["top"])-bottom)
		var splash:MeshInstance3D=spec["splash"]
		splash.position.y=bottom+0.105

func quality_changed(level: int,vr: bool=false) -> void:
	details.visible=level>0
	var fraction:float=[0.35,0.70,1.0][level]
	if vr:fraction=minf(fraction,0.70)
	for batch in leaf_batches:
		batch.multimesh.visible_instance_count=maxi(1,roundi(batch.multimesh.instance_count*fraction))
	for mat in fall_mats:
		mat.set_shader_parameter("detail",1.0 if level==2 and not vr else 0.0)
	foliage_mat.set_shader_parameter("wind_strength",0.027 if level==0 or vr else 0.055)
