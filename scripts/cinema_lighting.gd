extends Node3D
## V12: lighting-only layer. Portable world-space haze, local spots and dust.
## No collision, game logic, screen-space distortion or XR camera motion.
const SHAFT = preload("res://shaders/shaft_v12.gdshader")
const DUST = preload("res://shaders/dust_v12.gdshader")
var game
var shafts: Node3D
var dust: Node3D
var spots: Array[SpotLight3D] = []
var dust_batches: Array[MultiMeshInstance3D] = []
var profile := 2
var xr_active := false
var zone_mix := Vector2.ZERO
var rng := RandomNumberGenerator.new()

func setup(owner_game: Node3D) -> void:
	game=owner_game
	rng.seed=123041
	shafts=Node3D.new()
	shafts.name="LightShafts"
	add_child(shafts)
	dust=Node3D.new()
	dust.name="FloatingDust"
	add_child(dust)
	# Composed sources in the background, not over the interaction plane.
	for x in [-4.6, 8.0, 18.7, 32.5, 43.9]:
		var source:=Vector3(x,7.5,-5.0)
		var dest:=Vector3(x-1.75,0.65,-2.55)
		_shaft(source,dest,0.44,2.0,Color("#ffc276"),0.095)
		_spot(source,dest,Color("#ffcd8e"),2.05,29.0,10.0)
	for x in [51.0,61.0]:
		var source:=Vector3(x,6.7,-4.9)
		var dest:=Vector3(x+1.4,0.6,-2.9)
		_shaft(source,dest,0.35,1.65,Color("#92e7ed"),0.075)
		_spot(source,dest,Color("#91d8ec"),1.8,29.0,8.9)
	for spec in [[82.0, -3.2, 1.5], [87.6,-4.25,-1.3], [95.3,-4.0,-1.7]]:
		var source:=Vector3(spec[0],6.9,spec[1])
		var dest:=Vector3(spec[0]+spec[2],-0.8,-1.5)
		_shaft(source,dest,0.30,1.9,Color("#7be0e6"),0.096)
		_spot(source,dest,Color("#8de4e4"),2.1,32.0,10.5)
	# A gentle directional fill on the bridge / banks, keeps Inès legible.
	_spot(Vector3(85.1,5.1,3.8),Vector3(85.1,0.2,0.0),Color("#afcad9"),1.50,37.0,11.0)
	_spot(Vector3(76.5,4.9,2.8),Vector3(76.5,1.1,-1.1),Color("#e6bc89"),1.10,38.0,8.0)
	_spot(Vector3(95.9,4.9,2.3),Vector3(96.2,0.3,-1.0),Color("#ffbc79"),1.45,34.0,8.0)
	for region in [[-6.0,48.0,Color("#ecc28a")],[49.0,69.0,Color("#c1e6e5")],[71.0,98.0,Color("#84e0e0")]]:
		_dust_field(region[0],region[1],region[2])
	refresh_zone(0.0,true)

func _shaft(source: Vector3,dest: Vector3,width_top: float,width_bottom: float,color: Color,opacity: float) -> void:
	var direction: Vector3=(dest-source).normalized()
	var side:=direction.cross(Vector3.FORWARD).normalized()
	if side.length()<0.01: side=Vector3.RIGHT
	var other:=direction.cross(side).normalized()
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Three fixed ribbons approximate scattering, viewed from either eye.
	for i in range(3):
		var angle:=PI*i/3.0
		var axis:=side*cos(angle)+other*sin(angle)
		var a:=source-axis*width_top*0.5
		var b:=source+axis*width_top*0.5
		var c:=dest-axis*width_bottom*0.5
		var d:=dest+axis*width_bottom*0.5
		for point in [[a,Vector2(0,0)],[b,Vector2(1,0)],[c,Vector2(0,1)],[c,Vector2(0,1)],[b,Vector2(1,0)],[d,Vector2(1,1)]]:
			st.set_uv(point[1])
			st.add_vertex(point[0])
	var mi:=MeshInstance3D.new()
	mi.mesh=st.commit()
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=SHAFT
	mat.set_shader_parameter("tint",color)
	mat.set_shader_parameter("opacity",opacity)
	mi.material_override=mat
	shafts.add_child(mi)

func _spot(source: Vector3,dest: Vector3,color: Color,energy: float,angle: float,reach: float) -> void:
	var light:=SpotLight3D.new()
	add_child(light)
	light.position=source
	light.look_at(dest)
	light.light_color=color
	light.light_energy=energy
	light.spot_range=reach
	light.spot_angle=angle
	light.spot_attenuation=1.3
	light.spot_angle_attenuation=1.7
	# Keep the extra sources shadowless. The existing directional light
	# continues to provide dynamic shadows on higher presets.
	light.shadow_enabled=false
	light.light_specular=0.45
	spots.append(light)

func _dust_field(a: float,b: float,tint: Color) -> void:
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	var quad:=QuadMesh.new()
	quad.size=Vector2(0.028,0.028)
	mm.mesh=quad
	mm.instance_count=roundi((b-a)*6.0)
	for i in range(mm.instance_count):
		var t:=Transform3D(Basis.IDENTITY,Vector3(rng.randf_range(a,b),rng.randf_range(0.4,6.3),rng.randf_range(-4.3,1.1)))
		t.basis=t.basis.rotated(Vector3.UP,rng.randf_range(-0.25,0.25))
		mm.set_instance_transform(i,t)
		mm.set_instance_custom_data(i,Color(rng.randf(),0,0,1))
	var batch:=MultiMeshInstance3D.new()
	batch.multimesh=mm
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=DUST
	mat.set_shader_parameter("tint",tint)
	batch.material_override=mat
	dust.add_child(batch)
	dust_batches.append(batch)

func quality_changed(level: int,vr: bool=false) -> void:
	profile=level
	xr_active=vr
	shafts.visible=level>0
	dust.visible=level==2 and not vr
	for light in spots: light.visible=level>0
	var env:Environment=game.environment.environment
	var renderer:=RenderingServer.get_current_rendering_method()
	# SSR only on Forward+ desktop. The baked room reflection is portable.
	env.ssr_enabled=level==2 and renderer=="forward_plus" and not vr
	env.ssr_max_steps=48
	env.ssr_depth_tolerance=0.25
	env.volumetric_fog_enabled=false
	if vr:
		env.glow_enabled=false
		env.ssao_enabled=false
		env.ssil_enabled=false

func refresh_zone(delta: float,immediate: bool=false) -> void:
	if not is_instance_valid(game.environment): return
	var x:float=game.player.position.x if is_instance_valid(game.player) else 0.0
	var desired:=Vector2(smoothstep(47.0,52.0,x),smoothstep(68.0,73.0,x))
	zone_mix=desired if immediate else zone_mix.lerp(desired,1.0-exp(-delta*2.0))
	var t:=zone_mix.x
	var c:=zone_mix.y
	var env:Environment=game.environment.environment
	env.ambient_light_color=Color("#b9bbc9").lerp(Color("#9bc4db"),t).lerp(Color("#8cb6cb"),c)
	env.ambient_light_energy=lerpf(lerpf(0.34,0.35,t),0.30,c)
	env.fog_light_color=Color("#394044").lerp(Color("#314858"),t).lerp(Color("#203b45"),c)
	env.fog_density=lerpf(lerpf(0.016,0.019,t),0.020,c)
	env.tonemap_exposure=0.96
	game.sun.light_color=Color("#ffdcac").lerp(Color("#c6d9e8"),t).lerp(Color("#94b6c4"),c)
	game.sun.light_energy=lerpf(lerpf(0.58,0.47,t),0.29,c)
