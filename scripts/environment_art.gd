extends Node3D
## V10 visual-only art layer. No collision, progression or controls.
var game
var cavern
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var rock_variants: Array[ArrayMesh] = []
var stal_variants: Array[ArrayMesh] = []
var cave_details: Node3D
var temple_details: Node3D
var cave_shell: MeshInstance3D
var cave_ceiling: MeshInstance3D
var relief_mat: StandardMaterial3D

func setup(owner_game: Node3D, cave: Node3D) -> void:
	game = owner_game
	cavern = cave
	rng.seed = 102942
	noise.seed = 24576
	noise.frequency = 0.53
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.5
	relief_mat = game._stone_material(Color("#8c846b"),3.1)
	temple_details = Node3D.new()
	temple_details.name = "TempleFinishing"
	add_child(temple_details)
	cave_details = Node3D.new()
	cave_details.name = "CaveFinishing"
	add_child(cave_details)
	for i in range(4):
		rock_variants.append(_form_mesh(i*13.0,false))
		stal_variants.append(_form_mesh(i*19.0,true))
	_build_cave()
	_build_temple()

func _surface(st: SurfaceTool, p: Vector3, n: Vector3, uv: Vector2, c: Color) -> void:
	st.set_normal(n)
	st.set_uv(uv)
	st.set_color(c)
	st.add_vertex(p)

func _wall_z(x: float, y: float) -> float:
	var a := noise.get_noise_2d(x,y)
	var b := noise.get_noise_2d(x*0.52+9.1,y*0.75-14.2)
	return -6.2 + a*2.7 + b*1.1 + sin(y*1.37+x*0.22)*0.26 + sin(x*0.65+y*0.35)*0.24

func _ceiling_y(x: float,z: float) -> float:
	return 7.35+noise.get_noise_2d(x+41.0,z+26.0)*1.6+sin(x*0.68+z*0.7)*0.25

func _wall_vertex(st: SurfaceTool,x: float,y: float,ceiling: bool) -> void:
	var p: Vector3
	var n: Vector3
	if ceiling:
		p=Vector3(x,_ceiling_y(x,y),y)
		n=Vector3((_ceiling_y(x+0.03,y)-_ceiling_y(x-0.03,y))/0.06,-1.0,(_ceiling_y(x,y+0.03)-_ceiling_y(x,y-0.03))/0.06).normalized()
	else:
		p=Vector3(x,y,_wall_z(x,y))
		n=Vector3(-(_wall_z(x+0.03,y)-_wall_z(x-0.03,y))/0.06,-(_wall_z(x,y+0.03)-_wall_z(x,y-0.03))/0.06,1.0).normalized()
	var v := clampf(0.82+noise.get_noise_2d(x*0.8+9,y*0.8)*0.31,0.55,1.0)
	_surface(st,p,n,Vector2(x,y)*0.3,Color(v,v,v,1.0))

func _terrain(ceiling: bool) -> MeshInstance3D:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0:=69.5
	var y0:=-8.5 if ceiling else -4.8
	var width:=31.0
	var height:=6.0 if ceiling else 14.0
	var nx:=124
	var ny:=24 if ceiling else 56
	for i in range(nx):
		var x:=x0+width*i/nx
		var xx:=x0+width*(i+1)/nx
		for j in range(ny):
			var y:=y0+height*j/ny
			var yy:=y0+height*(j+1)/ny
			# Wall faces +Z; ceiling underside faces -Y.
			for p in [Vector2(x,y),Vector2(x,yy),Vector2(xx,y),Vector2(xx,y),Vector2(x,yy),Vector2(xx,yy)]:
				_wall_vertex(st,p.x,p.y,ceiling)
	st.index()
	var mi:=MeshInstance3D.new()
	mi.mesh=st.commit()
	mi.material_override=cavern.wet_rock
	add_child(mi)
	return mi

func _form_vertex(seed: float, a: float, v: float, stal: bool) -> Vector3:
	var t:=v*PI
	var radius:=sin(t)*0.5
	var yy:=cos(t)*0.5
	if stal:
		# Rounded, irregular tapered dripstone attached to the ceiling.
		radius=pow(maxf(0.01,1.0-v),0.72)*0.5
		yy=0.5-v
	var wobble:=1.0+noise.get_noise_3d(cos(a)*4.0+seed,sin(a)*4.0+seed,v*6.0)*0.65
	var ridges:=1.0+sin(a*5.0+v*5.3+seed)*0.10
	return Vector3(cos(a)*radius*wobble*ridges+sin(v*3.0+seed)*v*0.08,yy,sin(a)*radius*wobble*ridges)

func _form_mesh(seed: float,stal: bool) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols:=14
	var rows:=10
	for j in range(rows):
		for i in range(cols):
			var a:=TAU*i/cols
			var b:=TAU*(i+1)/cols
			var v:=float(j)/rows
			var w:=float(j+1)/rows
			for uv in [Vector2(a,v),Vector2(a,w),Vector2(b,v),Vector2(b,v),Vector2(a,w),Vector2(b,w)]:
				var p:=_form_vertex(seed,uv.x,uv.y,stal)
				var n:=Vector3(cos(uv.x),0.25 if stal else cos(uv.y*PI),sin(uv.x)).normalized()
				if not stal: n=p.normalized()
				st.set_normal(n)
				st.set_uv(Vector2(uv.x/TAU,uv.y))
				st.add_vertex(p)
	st.index()
	return st.commit()

func _object(parent: Node3D,mesh: Mesh,loc: Vector3,scale: Vector3,mat: Material,rot:=Vector3.ZERO) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=mat
	parent.add_child(node)
	node.position=loc
	node.scale=scale
	node.rotation=rot
	return node

func _build_cave() -> void:
	cave_shell=_terrain(false)
	cave_ceiling=_terrain(true)
	# Connected rock ledges and clusters rather than evenly spaced spheres.
	for i in range(33):
		var x:=70.0+i*0.91+rng.randf_range(-0.4,0.4)
		var y:=rng.randf_range(-2.2,1.4)
		var z:=_wall_z(x,y)+rng.randf_range(0.25,0.9)
		var h:=rng.randf_range(1.0,3.8)
		_object(cave_details,rock_variants[i%4],Vector3(x,y,z),Vector3(rng.randf_range(1.2,3.0),h,rng.randf_range(1.3,2.4)),cavern.wet_rock,Vector3(rng.randf_range(-0.25,0.25),rng.randf_range(-PI,PI),rng.randf_range(-0.35,0.35)))
	for i in range(23):
		var x:=70.6+i*1.26+rng.randf_range(-0.4,0.4)
		var z:=rng.randf_range(-6.7,-3.3)
		var length:=rng.randf_range(0.8,3.0)
		var y:=_ceiling_y(x,z)-length*0.5+0.15
		_object(cave_details,stal_variants[i%4],Vector3(x,y,z),Vector3(rng.randf_range(0.55,1.25),length,rng.randf_range(0.55,1.2)),cavern.rock,Vector3(0,0,rng.randf_range(-0.10,0.10)))
	# Mineral growth in the lower wall and side of the water. Not in the walk plane.
	for i in range(8):
		var x: float = [71.1,73.6,79.8,82.6,86.9,90.8,94.0,97.3][i]
		var y: float = -0.5 if x>81 and x<89.2 else 0.0
		var z: float = -3.1 if x>81 and x<89.2 else -1.88
		_object(cave_details,rock_variants[i%4],Vector3(x,y+0.08,z),Vector3(0.95,0.33,0.64),cavern.rock)
		for j in range(5):
			var height:=rng.randf_range(0.12,0.52)
			var shard: MeshInstance3D=game._cylinder(cave_details,Vector3(x+(j-2)*0.12,y+height*0.5,z+rng.randf_range(-0.15,0.12)),0.011,rng.randf_range(0.045,0.10),height,cavern.crystal_mat,6)
			shard.rotation.z=rng.randf_range(-0.42,0.42)
	# Two ancient arches framing the waterworks and distant archive.
	for x in [71.4,93.8,97.5]:
		for z in [-3.6]:
			game._column(x,z,5.6,cave_details)
		game._box(cave_details,Vector3(x,5.82,-3.5),Vector3(1.95,0.27,0.82),cavern.rock)
	# A broken stair-like masonry ruin on the back of the chasm, behind water.
	for i in range(7):
		var x:=82.0+i*0.88
		game._box(cave_details,Vector3(x,-1.1+sin(i*0.73)*0.30,-3.7),Vector3(0.83,0.8,0.72),cavern.rock)
	# Actual bronze pipework, coupled with textured flanges; behind station faces.
	for x in [74.18,79.72]:
		game._cylinder(cave_details,Vector3(x,2.55,-2.62),0.11,0.11,4.35,game.brass,16)
		for y in [0.7,1.75,3.1,4.45]:
			game._cylinder(cave_details,Vector3(x,y,-2.62),0.18,0.18,0.13,game.brass,16)
	# Light from the recesses gives the rock relief depth without costly fog volumes.
	for x in [72.5,82.2,87.7,95.3]:
		var light:=OmniLight3D.new()
		light.position=Vector3(x,2.9,-4.0)
		light.omni_range=7.6
		light.light_color=Color("#72b5c7") if x<90 else Color("#ffb75a")
		light.light_energy=1.1
		cave_details.add_child(light)

func _build_temple() -> void:
	# Sunk masonry, broken niches, carved friezes and alternating relief blocks.
	for i in range(15):
		var x:=-7.6+i*3.85
		var h:=rng.randf_range(0.65,1.25)
		game._box(temple_details,Vector3(x,h*0.5,-4.55),Vector3(1.50,h,0.62),game.stone_dark)
		game._box(temple_details,Vector3(x,h+0.11,-4.55),Vector3(1.62,0.20,0.8),relief_mat)
		for j in range(3):
			var plate: MeshInstance3D=game._box(temple_details,Vector3(x+(j-1)*0.41,h*0.63,-4.19),Vector3(0.22,0.33,0.08),game.brass)
			plate.rotation.z=PI*0.25
	# Chipped stone and gravel in generously spaced clusters off the gameplay plane.
	for i in range(36):
		var x:=rng.randf_range(-8,47.0)
		if (x>8 and x<10.2) or (x>21 and x<28): continue
		var s:=rng.randf_range(0.10,0.35)
		_object(temple_details,rock_variants[i%4],Vector3(x,s*0.28,-1.9+rng.randf_range(-0.15,0.12)),Vector3(s*1.5,s,s*1.3),relief_mat,Vector3(0,rng.randf_range(-PI,PI),0.2))
	# Observatory background relief: concentric discs, dial markings and lamps.
	game._box(temple_details,Vector3(45.1,2.9,-4.45),Vector3(5.1,5.4,0.45),game.stone_dark)
	for r in [1.73,2.12]:
		game._torus(temple_details,Vector3(45.1,2.9,-4.14),r,0.036,game.brass)
	for i in range(24):
		var a:=i*TAU/24
		var dial: MeshInstance3D=game._box(temple_details,Vector3(45.1+cos(a)*2.12,2.9+sin(a)*2.12,-4.08),Vector3(0.20,0.045,0.04),game.brass)
		dial.rotation.z=a
	# Extra depth sconces cast warm light on architectural recesses.
	for x in [-4.0,7.0,18.0,32.0,43.0]:
		var l:=OmniLight3D.new()
		l.position=Vector3(x,2.7,-4.4)
		l.omni_range=7.0
		l.light_color=Color("#ffb86d")
		l.light_energy=1.15
		temple_details.add_child(l)

func quality_changed(level: int) -> void:
	temple_details.visible=level>0
	cave_details.visible=level>0
	# Visibility alone doesn't disable lights on all rendering backends.
	for parent in [temple_details,cave_details]:
		for child in parent.get_children():
			if child is OmniLight3D: child.visible=level>0
	relief_mat.normal_enabled=level>0
