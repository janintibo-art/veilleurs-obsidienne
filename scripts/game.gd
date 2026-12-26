extends Node3D
## Vertical slice: real 3D environment with plane-constrained controls.

const FLOOR_Y := 0.0
const START := Vector3(-2, 0.08, 0)
const MID := Vector3(15, 0.08, 0)
const END := Vector3(34, 0.08, 0)
const WALK_SPEED := 4.8
const JUMP_SPEED := 9.0
const GRAVITY := 22.0
const GRIP_OFFSET := 0.37
const GRIP_HEIGHT := 1.79
const CLIMB_DURATION := 0.72
const WEIGHT_START := 37.55
const WEIGHT_TARGET := 39.50
const WEIGHT_MIN := 37.15
const WEIGHT_Z := -1.12
const GATE_CONSOLE_X := 40.0
const SYMBOLS := ["LUNE", "OEIL", "SOLEIL"]
const SOLUTION := [2, 0, 1]
const SETTINGS_FILE := "user://settings.cfg"
const VR_STAGE = preload("res://scripts/vr_stage.gd")
const CHARACTER_VISUAL = preload("res://scripts/character_visual.gd")
const OPTICS = preload("res://scripts/optics_puzzle.gd")
const CAVERN = preload("res://scripts/reservoir_puzzle.gd")
const ART = preload("res://scripts/environment_art.gd")
const CINEMA = preload("res://scripts/cinema_lighting.gd")
const RUINS = preload("res://scripts/ruins_art.gd")
const PROGRESS = preload("res://scripts/progress_store.gd")
const AMBIENCE = preload("res://scripts/ambience_audio.gd")
const FLAME_SHADER = preload("res://shaders/flame_v14.gdshader")
const STONE_ALBEDO = preload("res://assets/materials/limestone_albedo.png")
const STONE_NORMAL = preload("res://assets/materials/limestone_normal.png")
const STONE_ROUGHNESS = preload("res://assets/materials/limestone_roughness.png")

# Traversal state is separate from the menu/progression state.
var ledges: Array[Vector3] = [] # x = edge, y = top, z = inward direction
var traversal := "free"
var grip_edge := Vector3.ZERO
var grip_cooldown := 0.0
var climb_elapsed := 0.0
var climb_start := Vector3.ZERO
var climb_high := Vector3.ZERO
var climb_end := Vector3.ZERO
var coyote_time := 0.0
var jump_buffer := 0.0
var counterweight: Node3D
var weight_wheels: Array[Node3D] = []
var pressure_plate: Node3D
var pressure_glyph: MeshInstance3D
var weight_attached := false
var weight_locked := false
var weight_pull_offset := 0.0
var optics: OPTICS
var cavern: CAVERN
var memory_taken := false
var water_clue_read := false
var ravine_reached := false
var save_store: PROGRESS
var save_enabled := false
var restoring := false
var save_data: Dictionary = {}
var save_origin := "empty"
var save_status := ""
var save_status_label: Label
var restart_btn: Button
var restart_return := "menu"
var observatory_heard := false
var inscription_read := false
var journal_entries: Array[Dictionary] = []
var journal_index := 0
var journal_panel: ColorRect
var journal_title: Label
var journal_text: Label
var journal_count: Label
var journal_prev: Button
var journal_next: Button
var chapter_label: Label
var player: CharacterBody3D
var figure: Node3D
var character_visual: CHARACTER_VISUAL
var camera: Camera3D
var environment: WorldEnvironment
var sun: DirectionalLight3D
var key_light: OmniLight3D
var bridge: Node3D
var bridge_body: StaticBody3D
var gate: Node3D
var gate_body: StaticBody3D
var crystal: MeshInstance3D
var rune_lights: Array[MeshInstance3D] = []
var press_positions: Array[Vector3] = []
var torch_lights: Array[OmniLight3D] = []
var hazards: Array[Node3D] = []
var checkpoint := START
var crystal_found := false
var echo_seen := false
var bridge_open := false
var door_open := false
var completed := false
var sequence: Array[int] = []
var state := "menu"
var quality := 2
var sound_level := 2
var sound_btn: Button
var ambience: AMBIENCE
var flame_mesh: ArrayMesh
var touch_enabled := false
var touch_held := {"left":false, "right":false}
var touch_jump := false
var touch_action := false
var touch_echo := false
var elapsed := 0.0
var time_alive := 0.0
var facing := 1.0
var last_facing := 1.0
var respawns := 0
var hint_time := 0.0
var hud: Control
var overlay: ColorRect
var touch_layer: Control
var mission_label: Label
var context_label: Label
var story_label: Label
var mode_label: Label
var echo_panel: PanelContainer
var echo_label: Label
var menu_box: VBoxContainer
var title_label: Label
var subtitle_label: Label
var continue_btn: Button
var quality_btn: Button
var touch_btn: Button
var fullscreen_btn: Button
var shine: StandardMaterial3D
var glyph_active: StandardMaterial3D
var stone: StandardMaterial3D
var stone_dark: StandardMaterial3D
var sand: StandardMaterial3D
var chamfer_mesh: ArrayMesh
var torch_flames: Array[MeshInstance3D] = []
var fine_decor: Node3D
var brass: StandardMaterial3D
var obsidian: StandardMaterial3D
var teal: StandardMaterial3D
var wood: StandardMaterial3D
var rng := RandomNumberGenerator.new()
var vr_stage: VR_STAGE
var art: ART
var cinema: CINEMA
var ruins: RUINS
var floor_variants: Array[StandardMaterial3D] = []
var pbr_materials: Array[StandardMaterial3D] = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	save_enabled = not ("--self-test" in args or "--vr-self-test" in args or "--save-self-test" in args or "--capture-screenshots" in args or "--capture-vr-preview" in args or "--bake-water-reflection" in args)
	save_store = PROGRESS.new()
	if save_enabled:
		var loaded := save_store.load_progress()
		save_data = loaded["data"]
		save_origin = str(loaded["origin"])
		if save_origin=="backup": save_status = "Copie de secours disponible"
		elif save_origin=="invalid": save_status = "Sauvegarde illisible — nouvelle partie possible"
	rng.seed = 10942
	_setup_input()
	_load_settings()
	_make_materials()
	_make_environment()
	_make_level()
	_make_player()
	_make_camera()
	ambience = AMBIENCE.new()
	ambience.name = "SoundscapeV14"
	add_child(ambience)
	ambience.setup(self,save_enabled and DisplayServer.get_name()!="headless")
	_make_ui()
	_apply_quality()
	_reset_game()
	_show_menu("menu")
	if "--save-self-test" in args:
		call_deferred("_run_save_self_test")
	elif "--self-test" in args:
		call_deferred("_run_self_test")
	elif "--vr-self-test" in args:
		call_deferred("_run_vr_self_test")
	elif "--bake-water-reflection" in args:
		call_deferred("_bake_water_reflection")
	elif "--capture-screenshots" in args:
		call_deferred("_capture_screenshots")
	elif "--capture-vr-preview" in args:
		call_deferred("_capture_vr_preview")
	elif OS.has_feature("pcvr") or "--pcvr" in args:
		_start_pcvr(false)

func _start_pcvr(preview: bool = false) -> bool:
	vr_stage = VR_STAGE.new()
	vr_stage.name = "PCVR"
	add_child(vr_stage)
	if not vr_stage.setup(self, preview):
		vr_stage.queue_free()
		vr_stage = null
		subtitle_label.text = "OpenXR indisponible. Connecte le casque puis relance cet EXE.\nTu peux jouer sur écran avec ce mode de secours."
		return false
	# Canvas controls remain the game's state source, but VR has its own
	# world-space menu/HUD. The flat and Android builds remain unchanged.
	hud.hide()
	touch_layer.hide()
	if is_instance_valid(cinema): cinema.quality_changed(quality,true)
	if is_instance_valid(ruins): ruins.quality_changed(quality,true)
	if is_instance_valid(ambience): ambience.set_xr(true)
	return true

func _setup_input() -> void:
	_bind("move_left", [KEY_A, KEY_Q, KEY_LEFT], JOY_BUTTON_DPAD_LEFT)
	_bind("move_right", [KEY_D, KEY_RIGHT], JOY_BUTTON_DPAD_RIGHT)
	_bind("jump", [KEY_SPACE, KEY_UP, KEY_Z, KEY_W], JOY_BUTTON_A)
	_bind("interact", [KEY_E, KEY_ENTER], JOY_BUTTON_X)
	_bind("echo", [KEY_R], JOY_BUTTON_Y)
	_bind("journal", [KEY_J], JOY_BUTTON_LEFT_STICK)
	_bind("pause_game", [KEY_ESCAPE], JOY_BUTTON_START)
	for pair in [["move_left", -1.0], ["move_right", 1.0]]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = JOY_AXIS_LEFT_X
		ev.axis_value = pair[1]
		InputMap.action_add_event(pair[0], ev)

func _bind(action: StringName, keys: Array, joy: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	var j := InputEventJoypadButton.new()
	j.button_index = joy
	InputMap.action_add_event(action, j)

func _material(color: Color, rough := 0.75, metal := 0.0, emission := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m

func _stone_material(base: Color, detail: float) -> StandardMaterial3D:
	# Original offline-authored PBR maps. Triplanar world-space projection
	# gives stone consistent grain on each face, at PC and phone resolutions.
	var material := StandardMaterial3D.new()
	material.albedo_color = base
	material.albedo_texture = STONE_ALBEDO
	material.roughness = 1.0
	material.roughness_texture = STONE_ROUGHNESS
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.ao_enabled = true
	material.ao_texture = STONE_ROUGHNESS
	material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	material.ao_light_affect = 0.12
	material.normal_enabled = true
	material.normal_texture = STONE_NORMAL
	material.normal_scale = 0.92
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_triplanar_sharpness = 4.0
	material.uv1_scale = Vector3.ONE * (detail*0.30)
	pbr_materials.append(material)
	return material

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	# Godot's front face is clockwise. Explicit normals give crisp chamfers.
	var points: Array[Vector3] = [a,b,c]
	if (b-a).cross(c-a).dot(normal) > 0.0:
		points = [a,c,b]
	for v in points:
		st.set_normal(normal)
		var av := normal.abs()
		if av.x >= av.y and av.x >= av.z:
			st.set_uv(Vector2(v.z+0.5,v.y+0.5))
		elif av.y >= av.z:
			st.set_uv(Vector2(v.x+0.5,v.z+0.5))
		else:
			st.set_uv(Vector2(v.x+0.5,v.y+0.5))
		st.add_vertex(v)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	_tri(st,a,b,c,normal)
	_tri(st,a,c,d,normal)

func _chamfered_block() -> ArrayMesh:
	# One shared mesh for small/medium blocks: 6 faces, 12 bevels and 8 corners.
	# Scale it per instance while the simple collision boxes stay unchanged.
	const OUT := 0.5
	const IN := 0.46
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in range(3):
		var b_axis := (axis+1)%3
		var c_axis := (axis+2)%3
		for sign_value in [-1.0,1.0]:
			var n := Vector3.ZERO
			n[axis] = sign_value
			var a := Vector3.ZERO
			a[axis]=sign_value*OUT
			a[b_axis]=-IN
			a[c_axis]=-IN
			var b := a
			b[b_axis]=IN
			var c := b
			c[c_axis]=IN
			var d := a
			d[c_axis]=IN
			_quad(st,a,b,c,d,n)
	for ax in range(3):
		for bx in range(ax+1,3):
			var cx := 3-ax-bx
			for sa in [-1.0,1.0]:
				for sb in [-1.0,1.0]:
					var normal := Vector3.ZERO
					normal[ax]=sa
					normal[bx]=sb
					var a := Vector3.ZERO
					a[ax]=sa*OUT
					a[bx]=sb*IN
					a[cx]=-IN
					var b := a
					b[ax]=sa*IN
					b[bx]=sb*OUT
					var c := b
					c[cx]=IN
					var d := a
					d[cx]=IN
					_quad(st,a,b,c,d,normal.normalized())
	for sx in [-1.0,1.0]:
		for sy in [-1.0,1.0]:
			for sz in [-1.0,1.0]:
				var normal := Vector3(sx,sy,sz).normalized()
				_tri(st,Vector3(sx*OUT,sy*IN,sz*IN),Vector3(sx*IN,sy*OUT,sz*IN),Vector3(sx*IN,sy*IN,sz*OUT),normal)
	st.generate_tangents()
	st.index()
	return st.commit()

func _make_materials() -> void:
	stone = _stone_material(Color("#a3977f"), 2.8)
	for tint in ["#a3977f","#8e8978","#ac9f85","#938877","#999582"]:
		floor_variants.append(_stone_material(Color(tint),2.8))
	stone_dark = _stone_material(Color("#59665d"), 3.7)
	sand = _stone_material(Color("#bdab88"), 5.2)
	chamfer_mesh = _chamfered_block()
	flame_mesh = _make_flame_mesh()
	brass = _material(Color("#b69658"), 0.48, 0.70)
	_textured_material(brass,"bronze",1.65,0.70)
	obsidian = _material(Color("#243138"), 0.25, 0.45)
	teal = _material(Color("#226d72"), 0.4, 0.44)
	wood = _material(Color("#80603d"), 0.82)
	_textured_material(wood,"wood",1.3,0.68)
	shine = _material(Color("#e49431"), 0.4, 0.06, Color("#ff991f"), 0.85)
	glyph_active = _material(Color("#8bf4d1"), 0.28, 0.3, Color("#5affc7"), 1.25)

func _textured_material(m: StandardMaterial3D, kind: String, tiling: float, bump: float) -> void:
	m.albedo_texture=load("res://assets/materials/"+kind+"_albedo.png")
	m.normal_texture=load("res://assets/materials/"+kind+"_normal.png")
	m.roughness_texture=load("res://assets/materials/"+kind+"_roughness.png")
	m.roughness=1.0
	m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.ao_enabled=true
	m.ao_texture=m.roughness_texture
	m.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.ao_light_affect=0.12
	m.normal_enabled=true
	m.normal_scale=bump
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.uv1_scale=Vector3.ONE*tiling
	if not pbr_materials.has(m): pbr_materials.append(m)

func _make_environment() -> void:
	environment = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#111c23")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a6bac9")
	env.ambient_light_energy = 0.43
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.fog_enabled = true
	env.fog_light_color = Color("#324752")
	env.fog_density = 0.021
	environment.environment = env
	add_child(environment)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47, -38, -7)
	sun.light_color = Color("#ffdeae")
	sun.light_energy = 0.53
	sun.shadow_enabled = true
	sun.shadow_blur = 2.0
	sun.directional_shadow_max_distance = 36.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 155, 15)
	fill.light_color = Color("#76c9ce")
	fill.light_energy = 0.32
	add_child(fill)

func _box(parent: Node3D, loc: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	# Bevel only medium-sized objects: large wall panels keep flat seams
	# and very thin inlays don't need extra geometry.
	var use_chamfer := is_instance_valid(chamfer_mesh) and minf(size.x,minf(size.y,size.z)) >= 0.075 and maxf(size.x,maxf(size.y,size.z)) <= 9.0
	if use_chamfer:
		mi.mesh = chamfer_mesh
		mi.scale = size
	else:
		var mesh := BoxMesh.new()
		mesh.size = size
		mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = loc
	return mi

func _cylinder(parent: Node3D, loc: Vector3, top: float, bottom: float, h: float, mat: Material, sides := 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = h
	mesh.radial_segments = sides
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = loc
	return mi

func _sphere(parent: Node3D, loc: Vector3, dims: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 20
	mesh.rings = 10
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = loc
	mi.scale = dims
	return mi

func _torus(parent: Node3D, loc: Vector3, radius: float, thickness: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	mesh.rings = 36
	mesh.ring_segments = 12
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = loc
	mi.rotation_degrees.x = 90
	return mi

func _body_box(parent: Node3D, loc: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	b.add_child(col)
	parent.add_child(b)
	b.position = loc
	return b

func _platform(x1: float, x2: float, top: float = 0.0, depth: float = 4.4) -> void:
	var center := (x1+x2)*0.5
	var width := x2-x1
	_body_box(self, Vector3(center, top-0.45, 0), Vector3(width, 0.9, depth))
	_box(self, Vector3(center, top-0.8, 0), Vector3(width, 1.4, depth), stone_dark)
	var count := int(ceil(width/1.35))
	for i in range(count):
		var tile_width := width / count
		var x := x1 + (i+0.5)*tile_width
		var tile_depth := depth/2.0
		for row in range(2):
			var z := -depth/2.0+(float(row)+0.5)*tile_depth
			_box(self, Vector3(x,top-0.09,z),Vector3(tile_width-0.025,0.18,tile_depth-0.025),floor_variants[posmod(i*7+row*3+int(x1),floor_variants.size())])
		_box(self, Vector3(x, top-0.35, depth/2.0+0.02), Vector3(tile_width-0.06, 0.19, 0.15), brass)
	for i in range(int(width/1.8)):
		var x := x1+0.8+i*1.8
		_box(self, Vector3(x, top-1.6, 2.28), Vector3(1.0, 1.4, 0.55), stone)
		_box(self, Vector3(x, top-2.36, 2.28), Vector3(1.2, 0.18, 0.75), stone_dark)

func _column(x: float, z: float, h: float, parent: Node3D = self) -> void:
	_box(parent, Vector3(x,0.13,z), Vector3(1.38,0.26,1.4), stone_dark)
	_box(parent, Vector3(x,0.38,z), Vector3(1.14,0.24,1.12), stone)
	_cylinder(parent, Vector3(x,h*0.5,z), 0.38, 0.49, h-0.76, stone, 12)
	for k in range(10):
		var a := TAU*k/10.0
		_cylinder(parent, Vector3(x+cos(a)*0.43,h*0.5,z+sin(a)*0.43), 0.049,0.055,h-1.02,stone_dark,6)
	_cylinder(parent, Vector3(x,h-0.48,z),0.67,0.46,0.32,brass,16)
	_box(parent, Vector3(x,h-0.19,z),Vector3(1.31,0.24,1.34),stone)

func _make_flame_mesh() -> ArrayMesh:
	# Three fixed intersecting ribbons, not screen-facing sprites: stable in both eyes.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for angle_idx in range(3):
		var angle:=PI*float(angle_idx)/3.0
		var axis:=Vector3(cos(angle),0,sin(angle))
		for uv in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(0,1),Vector2(1,0),Vector2(1,1)]:
			st.set_uv(uv)
			st.add_vertex(axis*(uv.x-0.5)+Vector3.UP*(0.5-uv.y))
	return st.commit()

func _torch(x: float, z: float, height: float) -> void:
	_box(self,Vector3(x,height-0.45,z),Vector3(0.16,0.9,0.17),brass)
	_cylinder(self,Vector3(x,height,z),0.24,0.11,0.32,obsidian,10)
	var flame:=MeshInstance3D.new()
	flame.mesh=flame_mesh
	flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flame_mat:=ShaderMaterial.new()
	flame_mat.shader=FLAME_SHADER
	flame_mat.set_shader_parameter("phase",float(torch_flames.size())*4.137)
	flame.material_override=flame_mat
	add_child(flame)
	flame.position=Vector3(x,height+0.29,z)
	flame.scale=Vector3(0.48,0.75,0.48)
	torch_flames.append(flame)
	_cylinder(self,Vector3(x,height-0.18,z),0.17,0.15,0.09,brass,18)
	var l := OmniLight3D.new()
	l.position = Vector3(x,height+0.35,z+0.3)
	l.light_color = Color("#ffbb65")
	l.light_energy = 1.2
	l.omni_range = 5.8
	add_child(l)
	torch_lights.append(l)

func _arch(x: float, z: float, radius: float, height: float) -> void:
	_column(x-radius, z, height)
	_column(x+radius, z, height)
	for i in range(13):
		var a := PI*i/12.0
		var part := _box(self,Vector3(x+cos(a)*radius,height+sin(a)*radius,z),Vector3(0.81,0.76,1.04),stone)
		part.rotation.z = a-PI/2
		var band := _box(self,Vector3(x+cos(a)*(radius+0.43),height+sin(a)*(radius+0.43),z+0.03),Vector3(0.29,0.74,0.95),stone_dark)
		band.rotation.z = a-PI/2

func _label3d(content: String, loc: Vector3, tint := Color("#e6d5aa"), size := 66) -> Label3D:
	var l := Label3D.new()
	l.text = content
	l.font_size = size
	l.pixel_size = 0.009
	l.modulate = tint
	l.outline_size = 8
	l.no_depth_test = false
	add_child(l)
	l.position = loc
	return l

func _rune(parent: Node3D, loc: Vector3, number: int, mat: Material, radius: float = 0.4) -> MeshInstance3D:
	var root := _torus(parent,loc,radius,0.032,mat)
	if number == 0:
		var inner := _torus(parent,loc+Vector3(0.11,0.03,0.02),radius*0.58,0.028,mat)
		inner.rotation_degrees.z = -20
	elif number == 1:
		_sphere(parent,loc+Vector3(0,0,0.03),Vector3(radius*0.65,radius*0.65,0.1),mat)
		for s in [-1,1]:
			var bar := _box(parent,loc+Vector3(0,s*radius*0.33,0.07),Vector3(radius*1.15,0.045,0.04),mat)
			bar.rotation.z = s*0.18
	else:
		for i in range(8):
			var a := i*TAU/8.0
			var bar := _box(parent,loc+Vector3(cos(a)*radius*0.71,sin(a)*radius*0.71,0.03),Vector3(radius*0.44,0.045,0.055),mat)
			bar.rotation.z = a
	return root

func _make_level() -> void:
	# Three traversable floors plus a retractable causeway.
	_platform(-9, 8)
	_platform(10.2, 21)
	_platform(28, 48)
	# A broken raised gallery needs a jump and a ledge mantle.
	_make_climb_gallery()
	# Recover a short jump by catching either lip of the first ravine.
	_register_ledge(8.0,0.0,-1.0)
	_register_ledge(10.2,0.0,1.0)
	# Deep canyon and far masonry layers.
	# A deep continuous rock backdrop closes accidental gaps between blocks,
	# without changing playable collisions.
	_box(self,Vector3(20,1.9,-12.1),Vector3(73,14,1.2),stone_dark)
	_box(self,Vector3(20,-4.8,-7),Vector3(65,0.3,22),stone_dark)
	for i in range(24):
		var x := -12.0+i*3.1
		var h := rng.randf_range(3.2,10.0)
		_box(self,Vector3(x,h/2-1,-10.7),Vector3(2.8,h,2.4),stone_dark)
		for j in range(3):
			_box(self,Vector3(x,h-0.9-j*1.2,-9.4),Vector3(2.62,0.13,0.1),stone)
	for x in [-4.0, 7.0, 18.0, 32.0, 43.0]:
		_arch(x,-5.7,2.8,4.0)
		_box(self,Vector3(x,6.6,-5.7),Vector3(6.7,0.27,1.45),stone_dark)
	for x in [-7.0, 1.0, 11.6, 17.5, 29.8, 38.5, 46.0]:
		_torch(x,-2.0,2.5)
	for x in [-8.0, -0.5, 13.0, 19.2, 30.5, 46.6]:
		_column(x,-3.0,6.1)
	# Back wall and metal architectural bands.
	for i in range(24):
		var x := -8.0+i*2.45
		for row in range(3):
			_box(self,Vector3(x+float(row%2)*0.6,row*1.25+0.35,-7.3),Vector3(2.36,1.14,0.45),stone_dark)
		_box(self,Vector3(x,4.1,-7),Vector3(2.4,0.17,0.35),brass)
	# Rubble and gravel are decoration only.
	for i in range(78):
		var x := rng.randf_range(-8,47)
		if (x > 8 and x < 10.2) or (x > 21 and x < 28):
			continue
		var s := rng.randf_range(0.035,0.19)
		var pebble := _sphere(self,Vector3(x,s*0.4,rng.randf_range(-2.05,-1.3)),Vector3(s*1.6,s,s*1.8),stone)
		pebble.rotation.y = rng.randf_range(0,TAU)
	# Story altar and collectible prism.
	_box(self,Vector3(2.5,0.23,-1.45),Vector3(1.55,0.46,1.1),stone_dark)
	_box(self,Vector3(2.5,0.69,-1.45),Vector3(0.92,0.59,0.82),stone)
	_box(self,Vector3(2.5,1.05,-1.45),Vector3(1.22,0.12,1.06),brass)
	var crystal_mat := _material(Color("#176d79"),0.17,0.34,Color("#4de9c6"),0.65)
	crystal = _cylinder(self,Vector3(2.5,1.57,-1.45),0.02,0.21,0.44,crystal_mat,6)
	_cylinder(crystal,Vector3(0,-0.33,0),0.21,0.012,0.22,crystal_mat,6)
	_torus(self,Vector3(2.5,1.46,-1.45),0.62,0.026,brass)
	_torus(self,Vector3(2.5,1.46,-1.47),0.68,0.018,stone)
	for i in range(8):
		var angle := TAU*i/8.0
		_sphere(self,Vector3(2.5+cos(angle)*0.63,1.46+sin(angle)*0.63,-1.40),Vector3(0.08,0.08,0.06),brass)
	_label3d("RELIQUE",Vector3(2.5,2.33,-1.40),Color("#8bf4d1"),36)
	# Three individual pressure-rune stations.
	for i in range(3):
		var x := 12.1 + i*2.35
		press_positions.append(Vector3(x,0,0))
		_box(self,Vector3(x,0.2,-1.5),Vector3(1.53,0.4,1.25),stone_dark)
		_box(self,Vector3(x,0.94,-1.5),Vector3(1.13,1.12,0.85),obsidian)
		_box(self,Vector3(x,1.49,-1.5),Vector3(1.35,0.15,0.96),brass)
		rune_lights.append(_rune(self,Vector3(x,1.03,-1.035),i,brass,0.36))
		_label3d(SYMBOLS[i],Vector3(x,1.93,-1.04),Color("#f6d29a"),35)
	# Causeway over the broad ravine.
	bridge = Node3D.new()
	add_child(bridge)
	bridge.position = Vector3(24.5,-1.0,0)
	bridge_body = _body_box(bridge,Vector3(0,-0.13,0),Vector3(7.05,0.26,3.8))
	for i in range(8):
		var x := -3.08+i*0.88
		_box(bridge,Vector3(x,-0.08,0),Vector3(0.85,0.2,3.8),obsidian)
		_box(bridge,Vector3(x,0.035,-1.75),Vector3(0.8,0.055,0.075),glyph_active)
		_box(bridge,Vector3(x,0.035,1.75),Vector3(0.8,0.055,0.075),glyph_active)
	bridge.visible = false
	bridge_body.collision_layer = 0
	# Mechanical traps: readable columns of stone teeth.
	for x in [32.0, 36.0]:
		var root := Node3D.new()
		add_child(root)
		root.position = Vector3(x,0.04,0)
		_box(root,Vector3(0,-0.035,0),Vector3(1.44,0.1,3.9),obsidian)
		for j in range(5):
			_cylinder(root,Vector3(0,0.38,-1.45+j*0.72),0.015,0.18,0.77,brass,6)
		hazards.append(root)
	# Observatory gate.
	gate = Node3D.new()
	add_child(gate)
	gate.position = Vector3(41,0,0)
	_column(0,-1.8,4.8,gate)
	_column(0,1.8,4.8,gate)
	gate_body = _body_box(gate,Vector3(0,1.9,0),Vector3(0.33,3.8,3.5))
	for j in range(7):
		_box(gate,Vector3(0,0.25+j*0.5,0),Vector3(0.32,0.43,3.22),obsidian)
		_box(gate,Vector3(0.19,0.25+j*0.5,0),Vector3(0.07,0.1,3.18),brass)
	_label3d("OBSERVATOIRE",Vector3(45.1,4.18,0.65),Color("#f6d29a"),38)
	_make_counterweight()
	_box(self,Vector3(GATE_CONSOLE_X,0.6,-1.93),Vector3(0.65,1.2,0.64),stone_dark)
	_rune(self,Vector3(GATE_CONSOLE_X,1.01,-1.57),2,shine,0.25)
	# Central observatory sculpture beyond gate.
	_cylinder(self,Vector3(45.1,0.25,-0.5),1.3,1.6,0.5,stone,22)
	_torus(self,Vector3(45.1,2.15,-0.55),1.55,0.13,brass)
	_torus(self,Vector3(45.1,2.15,-0.50),1.17,0.045,glyph_active)
	_sphere(self,Vector3(45.1,2.15,-0.47),Vector3(0.86,0.86,0.86),teal)
	_add_masonry_detail()
	optics = OPTICS.new()
	optics.name = "ChambreDesResonances"
	add_child(optics)
	optics.setup(self)
	cavern = CAVERN.new()
	cavern.name = "CiterneDesVeilleurs"
	add_child(cavern)
	cavern.setup(self)
	art = ART.new()
	art.name = "EnvironmentArtV10"
	add_child(art)
	art.setup(self,cavern)
	cinema=CINEMA.new()
	cinema.name="CinemaLightingV12"
	add_child(cinema)
	cinema.setup(self)
	ruins=RUINS.new()
	ruins.name="RuinsArtV13"
	add_child(ruins)
	ruins.setup(self,cavern)

func _register_ledge(x: float, y: float, inward: float) -> void:
	ledges.append(Vector3(x,y,inward))

func _make_climb_gallery() -> void:
	var left := 5.2
	var right := 7.72
	var top := 2.42
	var middle := (left+right)*0.5
	# Collision is solid from ground to the cap, not a floating platform.
	_body_box(self,Vector3(middle,(top-0.12)*0.5,0),Vector3(right-left,top+0.12,3.8))
	_box(self,Vector3(middle,(top-0.20)*0.5,0),Vector3(right-left,top-0.20,3.8),stone_dark)
	for i in range(2):
		for z in [-0.95,0.95]:
			_box(self,Vector3(left+(i+0.5)*(right-left)*0.5,top-0.09,z),
				Vector3((right-left)*0.5-0.022,0.18,1.88),stone)
	for row in range(3):
		for col in range(3):
			_box(self,Vector3(left+(col+0.5)*(right-left)/3.0,0.37+row*0.67,1.93),
				Vector3((right-left)/3.0-0.035,0.61,0.10),stone)
	_box(self,Vector3(middle,0.15,1.99),Vector3(right-left+0.08,0.19,0.18),stone_dark)
	_box(self,Vector3(middle,top-0.25,1.97),Vector3(right-left-0.10,0.12,0.12),brass)
	_box(self,Vector3(middle,1.25,2.03),Vector3(0.94,1.0,0.13),obsidian)
	_rune(self,Vector3(middle,1.25,2.125),0,brass,0.34)
	# Bright stone handholds and copper marks are in the environment.
	for edge in [left,right]:
		var inward := 1.0 if edge == left else -1.0
		_box(self,Vector3(edge+inward*0.055,top-0.07,0),Vector3(0.11,0.14,3.84),sand)
		for z in [-0.38,0.38]:
			_box(self,Vector3(edge+inward*0.035,top-0.17,z),Vector3(0.10,0.09,0.27),brass)
		_register_ledge(edge,top,inward)
	# A subtle training marker replaces a screen-filling tutorial.
	_label3d("GALERIE EFFONDRÉE",Vector3(middle,3.16,-0.75),Color("#e7d0a6"),28)

func _make_counterweight() -> void:
	# A real moving cart on a rail, behind the player's walk plane.
	# Its state depends on reaching the marked receiver, not an interact flag.
	var rail_center := (WEIGHT_MIN+WEIGHT_TARGET)*0.5
	var rail_length := WEIGHT_TARGET-WEIGHT_MIN+1.05
	_box(self,Vector3(rail_center,0.085,WEIGHT_Z),Vector3(rail_length,0.17,0.85),obsidian)
	for z in [WEIGHT_Z-0.27,WEIGHT_Z+0.27]:
		_box(self,Vector3(rail_center,0.21,z),Vector3(rail_length,0.08,0.075),brass)
	for i in range(9):
		_box(self,Vector3(WEIGHT_MIN-0.39+i*0.36,0.17,WEIGHT_Z),Vector3(0.08,0.09,0.74),stone)
	pressure_plate = Node3D.new()
	add_child(pressure_plate)
	pressure_plate.position = Vector3(WEIGHT_TARGET,0.155,WEIGHT_Z)
	_box(pressure_plate,Vector3.ZERO,Vector3(0.88,0.13,0.92),teal)
	pressure_glyph = _box(pressure_plate,Vector3(0,0.12,0.46),Vector3(0.75,0.105,0.06),shine)
	# Frame with exposed mechanism above and behind the counterweight.
	_box(self,Vector3(WEIGHT_TARGET,0.82,-2.14),Vector3(1.05,1.64,0.27),stone_dark)
	_box(self,Vector3(WEIGHT_TARGET,1.66,-2.13),Vector3(1.18,0.16,0.42),brass)
	_torus(self,Vector3(WEIGHT_TARGET,1.31,-1.96),0.29,0.063,brass)
	_cylinder(self,Vector3(WEIGHT_TARGET,1.31,-1.95),0.10,0.10,0.12,obsidian,12).rotation.x = PI/2.0
	_box(self,Vector3(WEIGHT_TARGET+0.30,0.76,-1.94),Vector3(0.055,1.12,0.055),wood)
	_label3d("CONTREPOIDS",Vector3(37.95,2.68,-0.78),Color("#e6d5aa"),30)
	_label3d("SOCLE",Vector3(WEIGHT_TARGET,1.97,-1.70),Color("#97f4d0"),25)
	counterweight = Node3D.new()
	counterweight.name = "Counterweight"
	add_child(counterweight)
	counterweight.position = Vector3(WEIGHT_START,0.0,WEIGHT_Z)
	_box(counterweight,Vector3(0,0.37,0),Vector3(0.92,0.20,0.86),obsidian)
	_box(counterweight,Vector3(0,0.80,0),Vector3(0.76,0.76,0.74),stone)
	_box(counterweight,Vector3(0,1.18,0),Vector3(0.86,0.14,0.82),brass)
	_rune(counterweight,Vector3(0,0.84,0.39),2,brass,0.22)
	for side in [-1,1]:
		_box(counterweight,Vector3(side*0.48,0.81,0.32),Vector3(0.12,0.20,0.20),brass)
		for z in [-0.33,0.33]:
			var wheel := Node3D.new()
			counterweight.add_child(wheel)
			wheel.position = Vector3(side*0.29,0.27,z)
			_cylinder(wheel,Vector3.ZERO,0.17,0.17,0.09,obsidian,16).rotation.x = PI/2.0
			_cylinder(wheel,Vector3(0,0,0.055 if z>0 else -0.055),0.084,0.084,0.025,brass,12).rotation.x = PI/2.0
			_box(wheel,Vector3(0,0,0.071 if z>0 else -0.071),Vector3(0.035,0.24,0.02),brass)
			weight_wheels.append(wheel)

func _add_masonry_detail() -> void:
	fine_decor = Node3D.new()
	fine_decor.name = "TempleDetail"
	add_child(fine_decor)
	# Historic-looking original relief panels and alternating geometric inlays.
	# Every one is behind the playable plane and has no collision.
	for i in range(5):
		var x: float = [-4.0,7.0,18.0,32.0,43.0][i]
		_box(self,Vector3(x,2.65,-6.91),Vector3(1.92,1.94,0.20),stone)
		_box(self,Vector3(x,2.65,-6.78),Vector3(1.67,1.68,0.12),obsidian)
		_torus(self,Vector3(x,2.66,-6.70),0.70,0.025,brass)
		_torus(self,Vector3(x,2.66,-6.67),0.52,0.02,stone)
		_rune(self,Vector3(x,2.66,-6.62),i%3,brass,0.31)
		for j in range(8):
			var a := TAU*j/8.0
			var stud := _box(self,Vector3(x+cos(a)*0.61,2.66+sin(a)*0.61,-6.61),Vector3(0.07,0.07,0.045),brass)
			stud.rotation.z=a+PI/4
		for h in [1.73,3.55]:
			_box(self,Vector3(x,h,-6.77),Vector3(2.08,0.14,0.29),stone_dark)
	for i in range(13):
		var x := -7.0+4.45*i
		_box(self,Vector3(x,3.85,-6.79),Vector3(0.70,0.13,0.22),stone)
		var ornament := _box(self,Vector3(x,3.66,-6.74),Vector3(0.24,0.24,0.17),brass)
		ornament.rotation.z = PI/4
	# Chipped blocks and clusters beside—not on—the playable center line.
	var local_rng := RandomNumberGenerator.new()
	local_rng.seed=60912
	for i in range(29):
		var x := local_rng.randf_range(-7.6,47.0)
		if (x > 7.7 and x < 10.5) or (x > 20.6 and x < 28.5): continue
		var sz := local_rng.randf_range(0.13,0.33)
		var rubble := MeshInstance3D.new()
		var rock := SphereMesh.new()
		rock.radial_segments=7
		rock.rings=4
		rock.radius=0.5
		rock.height=1.0
		rubble.mesh=rock
		rubble.material_override=stone if i%3==0 else stone_dark
		fine_decor.add_child(rubble)
		rubble.position=Vector3(x,sz*0.24,-1.8-local_rng.randf_range(0.0,0.2))
		rubble.scale=Vector3(sz*1.6,sz*0.75,sz*1.1)
		rubble.rotation=Vector3(local_rng.randf_range(-0.2,0.2),local_rng.randf_range(-PI,PI),local_rng.randf_range(-0.3,0.3))
	# A compact instanced set of roots/leaves adds age and colour.
	var leaf_mat := _material(Color("#46634b"),0.90)
	var stem_mat := _material(Color("#4b4132"),0.92)
	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radial_segments=6
	leaf_mesh.rings=4
	leaf_mesh.radius=0.5
	leaf_mesh.height=1.0
	var leaves := MultiMesh.new()
	leaves.transform_format=MultiMesh.TRANSFORM_3D
	leaves.mesh=leaf_mesh
	leaves.instance_count=48
	var leaf_batch := MultiMeshInstance3D.new()
	leaf_batch.multimesh=leaves
	leaf_batch.material_override=leaf_mat
	leaf_batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fine_decor.add_child(leaf_batch)
	var idx:=0
	for i in range(4):
		var x: float = [-5.7,9.3,30.2,45.9][i]
		var point:=Vector3(x,4.95,-5.1)
		for j in range(6):
			var next_point:=point+Vector3(sin(float(j)*1.7+float(i))*0.16,-0.35,0.015)
			var direction:=next_point-point
			var rod:=_cylinder(fine_decor,(point+next_point)*0.5,0.026,0.034,direction.length(),stem_mat,6)
			rod.quaternion=Quaternion(Vector3.UP,direction.normalized())
			for side in [-1,1]:
				var leaf_pos:=next_point+Vector3(side*0.10,-0.02,0.07)
				var basis:=Basis.from_euler(Vector3(0.5,0.3*side,side*0.6)).scaled(Vector3(0.10,0.22,0.035))
				leaves.set_instance_transform(idx,Transform3D(basis,leaf_pos))
				idx+=1
			point=next_point

func _make_player() -> void:
	player = CharacterBody3D.new()
	player.floor_snap_length = 0.17
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.31
	shape.height = 1.68
	col.shape = shape
	col.position.y = 0.89
	player.add_child(col)
	add_child(player)
	figure = Node3D.new()
	player.add_child(figure)
	character_visual = CHARACTER_VISUAL.new()
	character_visual.name = "InesVisual"
	figure.add_child(character_visual)
	key_light = OmniLight3D.new()
	key_light.position = Vector3(0,2.5,2.0)
	key_light.light_color = Color("#ffdfb4")
	key_light.omni_range = 4.8
	key_light.light_energy = 0.7
	player.add_child(key_light)
	figure.rotation.y = PI*0.40

func _make_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 34.0
	camera.position = Vector3(0,3.7,13.3)
	camera.rotation_degrees = Vector3(-7,0,0)
	camera.current = true
	add_child(camera)

func _panel_style(bg: Color, border_color: Color = Color("#566b64")) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border_color
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.content_margin_left = 20
	st.content_margin_right = 20
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	return st

func _make_label(txt: String, font_size: int, color: Color = Color("#f0e2c6")) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	l.add_theme_color_override("font_outline_color",Color("#111b1b"))
	l.add_theme_constant_override("outline_size",5)
	return l

func _button(txt: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0,64)
	b.add_theme_font_size_override("font_size",24)
	b.add_theme_color_override("font_color",Color("#f4ebd6"))
	b.add_theme_stylebox_override("normal",_panel_style(Color("#233b3d"),Color("#7f9a8b")))
	b.add_theme_stylebox_override("hover",_panel_style(Color("#355456"),Color("#d6bf83")))
	b.add_theme_stylebox_override("pressed",_panel_style(Color("#42645b"),Color("#f6d29a")))
	b.pressed.connect(callback)
	return b

func _make_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(hud)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel",_panel_style(Color(0.025,0.058,0.062,0.91)))
	top.position = Vector2(32,26)
	top.custom_minimum_size.x = 660
	hud.add_child(top)
	var box := VBoxContainer.new()
	top.add_child(box)
	chapter_label = _make_label("LES VEILLEURS D’OBSIDIENNE  /  PROLOGUE",20,Color("#d4ad6c"))
	box.add_child(chapter_label)
	mission_label = _make_label("",27)
	box.add_child(mission_label)
	mode_label = _make_label("",19,Color("#a8d1c5"))
	box.add_child(mode_label)
	save_status_label = _make_label("",17,Color("#c8b77c"))
	box.add_child(save_status_label)
	var pause_btn := _button("Ⅱ  Pause",func(): _show_menu("pause"))
	hud.add_child(pause_btn)
	pause_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.offset_left = -192
	pause_btn.offset_right = -28
	pause_btn.offset_top = 28
	pause_btn.offset_bottom = 90
	var journal_btn := _button("Journal  J",_toggle_journal)
	hud.add_child(journal_btn)
	journal_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	journal_btn.offset_left = -401
	journal_btn.offset_right = -206
	journal_btn.offset_top = 28
	journal_btn.offset_bottom = 90
	context_label = _make_label("",29,Color("#bdfce5"))
	hud.add_child(context_label)
	context_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	context_label.offset_left = -650
	context_label.offset_right = 650
	context_label.offset_top = -245
	context_label.offset_bottom = -205
	context_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story_label = _make_label("",24)
	hud.add_child(story_label)
	story_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	story_label.offset_left = -720
	story_label.offset_right = 720
	story_label.offset_top = -193
	story_label.offset_bottom = -130
	story_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	echo_panel = PanelContainer.new()
	echo_panel.add_theme_stylebox_override("panel",_panel_style(Color(0.025,0.12,0.13,0.95),Color("#7fdfbd")))
	hud.add_child(echo_panel)
	echo_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	echo_panel.offset_left = -560
	echo_panel.offset_right = -30
	echo_panel.offset_top = 116
	echo_panel.offset_bottom = 222
	echo_label = _make_label("",27,Color("#97f9da"))
	echo_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	echo_panel.add_child(echo_label)
	echo_panel.hide()
	touch_layer = Control.new()
	hud.add_child(touch_layer)
	touch_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# TouchScreenButton supports genuine simultaneous presses on mobile.
	_touch_button(Vector2(28, -146),"◀","left",false)
	_touch_button(Vector2(174,-146),"▶","right",false)
	_touch_button(Vector2(-451,-146),"ÉCHO","echo",true)
	_touch_button(Vector2(-305,-146),"AGIR","interact",true)
	_touch_button(Vector2(-159,-146),"SAUT","jump",true)
	overlay = ColorRect.new()
	overlay.color = Color(0.014,0.032,0.037,0.87)
	hud.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	menu_box = VBoxContainer.new()
	menu_box.custom_minimum_size.x = 690
	menu_box.add_theme_constant_override("separation",11)
	center.add_child(menu_box)
	var eyebrow := _make_label("UNE AVENTURE DE MYSTÈRE  •  JANINTIBO-ART",20,Color("#a4cdb9"))
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_box.add_child(eyebrow)
	title_label = _make_label("LES VEILLEURS\nD’OBSIDIENNE",64,Color("#f1cd8d"))
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_box.add_child(title_label)
	subtitle_label = _make_label("Une voix du futur murmure sous la pierre.",25)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_box.add_child(subtitle_label)
	continue_btn = _button("Jouer au prologue",_continue_game)
	menu_box.add_child(continue_btn)
	restart_btn = _button("Nouvelle partie",_request_restart)
	menu_box.add_child(restart_btn)
	quality_btn = _button("",_cycle_quality)
	menu_box.add_child(quality_btn)
	sound_btn = _button("",_cycle_sound)
	menu_box.add_child(sound_btn)
	touch_btn = _button("",func(): touch_enabled = not touch_enabled; _save_settings(); _refresh_settings())
	menu_box.add_child(touch_btn)
	fullscreen_btn = _button("Plein écran / Fenêtre",_toggle_fullscreen)
	menu_box.add_child(fullscreen_btn)
	fullscreen_btn.visible = not OS.has_feature("mobile")
	var help := _make_label("PC : Q/D ou flèches · Espace : saut · E : agir · R : écho · J : journal\nManette : stick · A : saut · X : agir · Y : écho · clic stick G : journal",18,Color("#b4c6bd"))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_box.add_child(help)
	_make_journal_ui()
	_refresh_settings()

func _make_journal_ui() -> void:
	journal_panel = ColorRect.new()
	journal_panel.color = Color(0.012,0.030,0.037,0.89)
	hud.add_child(journal_panel)
	journal_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	journal_panel.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1080,575)
	card.add_theme_stylebox_override("panel",_panel_style(Color("#15262a"),Color("#bd9c64")))
	center.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",22)
	card.add_child(content)
	var top := HBoxContainer.new()
	content.add_child(top)
	var heading := _make_label("CARNET D’INÈS  /  NOTES DE TERRAIN",25,Color("#d7b575"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	journal_count = _make_label("",24,Color("#a8d1c5"))
	top.add_child(journal_count)
	content.add_child(HSeparator.new())
	journal_title = _make_label("",45,Color("#f0d7a4"))
	journal_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(journal_title)
	journal_text = _make_label("",31,Color("#f1e5d1"))
	journal_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	journal_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	journal_text.custom_minimum_size.y = 220
	content.add_child(journal_text)
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation",14)
	content.add_child(navigation)
	journal_prev = _button("◀  Précédent",func(): _journal_page(-1))
	navigation.add_child(journal_prev)
	journal_next = _button("Suivant  ▶",func(): _journal_page(1))
	navigation.add_child(journal_next)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.add_child(spacer)
	navigation.add_child(_button("Fermer  J",_toggle_journal))
	var help := _make_label("Flèches : feuilleter   ·   J ou Échap : fermer",20,Color("#a7c7bd"))
	content.add_child(help)
	journal_panel.hide()

func _add_note(id: String, title: String, body: String) -> void:
	for note in journal_entries:
		if note["id"] == id: return
	journal_entries.append({"id":id,"title":title,"body":body})
	journal_index = journal_entries.size()-1
	_refresh_journal()

func _refresh_journal() -> void:
	if not is_instance_valid(journal_panel) or journal_entries.is_empty(): return
	journal_index = clampi(journal_index,0,journal_entries.size()-1)
	var note: Dictionary = journal_entries[journal_index]
	journal_title.text = str(note["title"])
	journal_text.text = str(note["body"])
	journal_count.text = "%02d / %02d" % [journal_index+1,journal_entries.size()]
	journal_prev.disabled = journal_index==0
	journal_next.disabled = journal_index==journal_entries.size()-1

func _journal_page(change: int) -> void:
	if journal_entries.is_empty(): return
	journal_index = clampi(journal_index+change,0,journal_entries.size()-1)
	_refresh_journal()

func _toggle_journal() -> void:
	if state == "journal":
		journal_panel.hide()
		_start_game()
	elif state == "playing":
		state = "journal"
		overlay.hide()
		touch_layer.hide()
		touch_held["left"] = false
		touch_held["right"] = false
		touch_jump = false
		touch_action = false
		touch_echo = false
		_refresh_journal()
		journal_panel.show()


func _touch_button(offset: Vector2, txt: String, action: String, right: bool) -> void:
	var anchor := Control.new()
	touch_layer.add_child(anchor)
	anchor.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT if right else Control.PRESET_BOTTOM_LEFT)
	anchor.position += offset
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := Panel.new()
	bg.size = Vector2(126,120)
	bg.add_theme_stylebox_override("panel",_panel_style(Color(0.06,0.14,0.15,0.8),Color("#86ab9e")))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(bg)
	var l := _make_label(txt,28)
	l.size = bg.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(l)
	var touch := TouchScreenButton.new()
	touch.position = Vector2(63,60)
	var sh := RectangleShape2D.new()
	sh.size = bg.size
	touch.shape = sh
	touch.shape_centered = true
	touch.passby_press = true
	anchor.add_child(touch)
	touch.pressed.connect(func(): _touch_press(action,true))
	touch.released.connect(func(): _touch_press(action,false))

func _touch_press(action: String, active: bool) -> void:
	if action == "left" or action == "right":
		touch_held[action] = active
	elif active:
		if action == "jump": touch_jump = true
		if action == "interact": touch_action = true
		if action == "echo": touch_echo = true

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	touch_enabled = OS.has_feature("mobile")
	quality = 0 if OS.has_feature("mobile") else 2
	if cfg.load(SETTINGS_FILE) == OK:
		quality = clampi(int(cfg.get_value("display","quality",quality)),0,2)
		touch_enabled = bool(cfg.get_value("input","touch",touch_enabled))
		sound_level = clampi(int(cfg.get_value("audio","level",sound_level)),0,3)

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display","quality",quality)
	cfg.set_value("input","touch",touch_enabled)
	cfg.set_value("audio","level",sound_level)
	cfg.save(SETTINGS_FILE)

func _apply_quality() -> void:
	for material in pbr_materials:
		material.normal_enabled = quality>0 and material.normal_texture!=null
		material.ao_enabled = quality>0 and material.ao_texture!=null
	for flame in torch_flames:
		(flame.material_override as ShaderMaterial).set_shader_parameter("detail",1.0 if quality>0 else 0.0)
	# All material maps stay assigned so switching back to Ultra is lossless.
	if is_instance_valid(fine_decor):
		fine_decor.visible = quality > 0
	if is_instance_valid(art):
		art.quality_changed(quality)
	if is_instance_valid(cavern):
		cavern.water_mat.set_shader_parameter("detail",1.0 if quality>0 else 0.0)
	if OS.has_feature("mobile"):
		get_viewport().scaling_3d_scale = [0.7,0.85,1.0][quality]
	else:
		get_viewport().scaling_3d_scale = [0.7,0.85,1.0][quality]
	var renderer := RenderingServer.get_current_rendering_method()
	if renderer != "gl_compatibility":
		get_viewport().msaa_3d = Viewport.MSAA_4X if quality == 2 else (Viewport.MSAA_2X if quality == 1 else Viewport.MSAA_DISABLED)
		environment.environment.glow_enabled = quality > 0
		environment.environment.ssao_enabled = quality == 2 and renderer == "forward_plus"
		environment.environment.ssil_enabled = quality == 2 and renderer == "forward_plus"
		environment.environment.ssao_radius = 1.2
		environment.environment.ssao_intensity = 1.4
		environment.environment.glow_intensity = 0.48
	sun.shadow_enabled = quality > 0
	if is_instance_valid(cinema): cinema.quality_changed(quality,is_instance_valid(vr_stage))
	if is_instance_valid(ruins): ruins.quality_changed(quality,is_instance_valid(vr_stage))
	if is_instance_valid(quality_btn):
		_refresh_settings()

func _refresh_settings() -> void:
	if not is_instance_valid(quality_btn): return
	quality_btn.text = "Graphismes : " + ["Performance","Équilibré","Ultra"][quality]
	if is_instance_valid(sound_btn): sound_btn.text = "Son : " + ["coupé","35 %","70 %","100 %"][sound_level]
	touch_btn.text = "Commandes tactiles : " + ("activées" if touch_enabled else "désactivées")
	touch_layer.visible = touch_enabled and state == "playing"

func _cycle_sound() -> void:
	sound_level=(sound_level+1)%4
	if is_instance_valid(ambience): ambience.level_changed(sound_level)
	_refresh_settings()
	_save_settings()

func _cycle_quality() -> void:
	quality = (quality+1)%3
	_apply_quality()
	_save_settings()

func _toggle_fullscreen() -> void:
	if OS.has_feature("mobile"): return
	var mode := DisplayServer.window_get_mode()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _reset_game() -> void:
	_clear_traversal()
	observatory_heard = false
	inscription_read = false
	memory_taken = false
	water_clue_read = false
	ravine_reached = false
	optics.reset()
	cavern.reset()
	journal_entries.clear()
	journal_index = 0
	_add_note("start","Le signal","Je suis arrivée au temple pour identifier un signal radio impossible. La fréquence change chaque fois que je m’approche d’une gravure. Quelque chose semble attendre ma réponse.")
	journal_panel.hide()
	weight_attached = false
	weight_locked = false
	weight_pull_offset = 0.0
	counterweight.position.x = WEIGHT_START
	for wheel in weight_wheels: wheel.rotation.z = 0.0
	pressure_plate.position.y = 0.155
	pressure_glyph.material_override = shine
	crystal_found = false
	echo_seen = false
	bridge_open = false
	door_open = false
	completed = false
	sequence.clear()
	respawns = 0
	time_alive = 0
	checkpoint = START
	crystal.show()
	bridge.hide()
	bridge.position.y = -1
	bridge_body.collision_layer = 0
	gate.position.y = 0
	gate_body.collision_layer = 1
	for r in rune_lights: r.material_override = brass
	player.position = START
	player.velocity = Vector3.ZERO
	if is_instance_valid(ambience): ambience.reset_motion()
	camera.position.x = START.x+2.0
	echo_panel.hide()
	story_label.text = ""
	context_label.text = ""
	hint_time = 0
	_update_hud()

func _show_menu(which: String) -> void:
	state = which
	journal_panel.hide()
	overlay.show()
	touch_held["left"] = false
	touch_held["right"] = false
	touch_jump = false
	touch_action = false
	touch_echo = false
	touch_layer.hide()
	restart_btn.text = "Nouvelle partie"
	if which == "restart_confirm":
		title_label.text = "NOUVELLE PARTIE"
		subtitle_label.text = "La progression actuelle sera remplacée.\nUne copie de secours de la dernière sauvegarde valide est conservée."
		continue_btn.text = "Confirmer le nouveau départ"
		restart_btn.text = "Annuler"
	elif which == "pause":
		title_label.text = "PAUSE"
		subtitle_label.text = "Dernier repère : " + save_store.stage_label(int(save_data.get("stage",_progress_stage())))
		continue_btn.text = "Reprendre"
	elif which == "complete":
		title_label.text = "L’ARCHIVE DU SILLAGE"
		subtitle_label.text = "Chapitre II terminé  •  %d s  •  %d reprises\nLa carte indique une route au-delà des eaux." % [int(time_alive),respawns]
		continue_btn.text = "Rejouer"
	else:
		title_label.text = "LES VEILLEURS\nD’OBSIDIENNE"
		subtitle_label.text = "Une voix du futur murmure sous la pierre."
		continue_btn.text = "Jouer"
		if not save_data.is_empty() and int(save_data["stage"])>0:
			subtitle_label.text = "Dernier repère : " + save_store.stage_label(int(save_data["stage"]))
			if save_origin=="backup": subtitle_label.text += "\nCopie de secours retrouvée"
			continue_btn.text = "Continuer"
		elif save_origin=="invalid":
			subtitle_label.text = "Sauvegarde illisible. Une nouvelle partie reste possible."

func _request_restart() -> void:
	if state == "restart_confirm":
		_show_menu(restart_return)
	elif state in ["menu","pause","complete"]:
		restart_return = state
		_show_menu("restart_confirm")

func _continue_game() -> void:
	if state == "restart_confirm":
		_reset_game()
		_save_if_progress(true)
		_start_game()
	elif state == "complete":
		_request_restart()
	elif state == "menu" and not save_data.is_empty() and int(save_data["stage"])>0:
		_restore_progress(save_data)
	else:
		_start_game()

func _progress_stage() -> int:
	if completed: return 10
	if cavern.solved: return 9
	if memory_taken: return 8
	if optics.solved: return 7
	if observatory_heard: return 6
	if door_open: return 5
	if weight_locked: return 4
	if bridge_open: return 3
	if crystal_found and ravine_reached: return 2
	return 1 if crystal_found else 0

func _progress_data() -> Dictionary:
	return {"schema":PROGRESS.SCHEMA,"stage":_progress_stage(),"optical_clue":inscription_read,
		"water_clue":water_clue_read,"seconds":int(time_alive),"respawns":respawns}

func _save_if_progress(force: bool = false) -> void:
	if not save_enabled or restoring: return
	var data := _progress_data()
	if not force and not save_data.is_empty():
		# Never erase a later saved milestone on a backtrack; elapsed time
		# is sampled only when a new checkpoint or clue is committed.
		if int(data["stage"])<int(save_data["stage"]): return
		if data["stage"]==save_data["stage"] and data["optical_clue"]==save_data["optical_clue"] and data["water_clue"]==save_data["water_clue"]: return
	if not force and int(data["stage"])==0: return
	if save_store.write_progress(data):
		save_data = data
		save_origin = "primary"
		save_status = "Enregistré : " + save_store.stage_label(int(data["stage"]))
	else:
		save_status = "Sauvegarde non écrite — ancien repère conservé"
	_update_save_label()

func _update_save_label() -> void:
	if not is_instance_valid(save_status_label): return
	save_status_label.visible = save_enabled and not save_status.is_empty()
	save_status_label.text = save_status

func _restore_progress(data: Dictionary) -> void:
	var verified := save_store.validate(data)
	if verified.is_empty(): return
	restoring = true
	_reset_game()
	var stage := int(verified["stage"])
	if stage>=1: _collect_relic()
	if stage>=2: ravine_reached = true
	if stage>=3:
		for symbol in SOLUTION: _activate_rune(symbol)
		bridge.position.y = 0.0
	if stage>=4:
		_lock_weight()
		pressure_plate.position.y = 0.075
	if stage>=5:
		door_open = true
		gate.position.y = 4.7
		gate_body.collision_layer = 0
	if stage>=6:
		_hear_observatory()
		optics.tick(3.0)
	if bool(verified["optical_clue"]): _read_optical_clue()
	if stage>=7:
		optics.restore_solved()
		_record_light()
	if stage>=8:
		_take_memory()
		cavern.tick(3.0)
	if bool(verified["water_clue"]): _read_water_clue()
	if stage>=9:
		cavern.restore_solved()
		_record_balanced()
	if stage>=10: _record_archive()
	# Only predefined safe ground locations are accepted. No arbitrary
	# coordinates from disk, no spawn inside a gate, trap, water or wall.
	var safe_x := [-2.0,3.0,15.0,19.5,39.6,43.2,49.2,66.0,72.0,79.2,95.3]
	checkpoint = Vector3(safe_x[stage],0.08,0)
	player.position = checkpoint
	player.velocity = Vector3.ZERO
	if is_instance_valid(ambience): ambience.reset_motion()
	camera.position = Vector3(clampf(checkpoint.x+1.9,-3.3,96.0),3.7,13.3)
	camera.fov = 34.0
	time_alive = float(verified["seconds"])
	respawns = int(verified["respawns"])
	restoring = false
	_update_hud()
	if completed: _show_menu("complete")
	else:
		_start_game()
		_message("Reprise au repère : "+save_store.stage_label(stage),4.0)
	if is_instance_valid(vr_stage): vr_stage._request_snap(vr_stage._center_for(checkpoint.x))

func _start_game() -> void:
	state = "playing"
	journal_panel.hide()
	overlay.hide()
	_refresh_settings()
	if not crystal_found:
		_message("Inès : Le signal venait d’ici. Quelque chose m’appelle sous ces ruines.",5.5)

func _message(txt: String, duration := 4.0) -> void:
	story_label.text = txt
	hint_time = duration

func _update_hud() -> void:
	if not is_instance_valid(mission_label): return
	chapter_label.text = "LES VEILLEURS D’OBSIDIENNE  /  " + ("CHAPITRE II" if memory_taken else ("CHAPITRE I" if observatory_heard else "PROLOGUE"))
	if completed:
		mission_label.text = "Chapitre II terminé"
	elif not crystal_found:
		mission_label.text = "Examiner la relique"
	elif not bridge_open:
		mission_label.text = "Décoder l’écho et éveiller les trois stèles"
	elif not weight_locked:
		mission_label.text = "Au-delà des pièges : aligner le contrepoids"
	elif not door_open:
		mission_label.text = "Ouvrir l’observatoire"
	elif not observatory_heard:
		mission_label.text = "Écouter le cœur de l’observatoire"
	elif not optics.solved:
		mission_label.text = "Aligner les miroirs de la chambre"
	elif not memory_taken:
		mission_label.text = "Examiner le cœur de mémoire"
	elif not cavern.solved:
		mission_label.text = "Équilibrer les deux bassins"
	else:
		mission_label.text = "Traverser la citerne et examiner l’archive"
	mode_label.text = "Relique : %s  ·  Stèles : %d/3  ·  Reprises : %d" % ["trouvée" if crystal_found else "à trouver",sequence.size(),respawns]
	if bridge_open: mode_label.text += "  ·  Socle : " + ("activé" if weight_locked else "libre")
	if observatory_heard:
		mode_label.text = "Récepteur : %s  ·  Carnet : %d notes  ·  Reprises : %d" % ["alimenté" if optics.solved else "inactif",journal_entries.size(),respawns]
	if memory_taken:
		mode_label.text = "Bassin A : %d/6  ·  B : %d/6  ·  Carnet : %d notes" % [cavern.amount_a,cavern.amount_b(),journal_entries.size()]
	_update_save_label()

func _nearest_rune() -> int:
	for i in range(press_positions.size()):
		if absf(player.position.x-press_positions[i].x) < 0.95 and player.position.y < 1.35:
			return i
	return -1

func _context() -> void:
	if traversal == "hang":
		context_label.text = "SAUT — Se hisser  •  AGIR / E — Lâcher"
	elif traversal == "climb":
		context_label.text = "Escalade…"
	elif weight_attached:
		context_label.text = "◀ ▶ — Déplacer le contrepoids  •  AGIR / E — Relâcher"
	elif not weight_locked and bridge_open and absf(player.position.x-counterweight.position.x)<0.98 and player.position.y<0.24:
		context_label.text = "AGIR / E — Saisir le contrepoids"
	elif not crystal_found and absf(player.position.x-2.5) < 1.45:
		context_label.text = "AGIR / E — Examiner la relique"
	elif _nearest_rune() >= 0 and not bridge_open:
		context_label.text = "AGIR / E — Activer : " + SYMBOLS[_nearest_rune()]
	elif absf(player.position.x-GATE_CONSOLE_X) < 0.88 and not door_open:
		context_label.text = "AGIR / E — Ouvrir le mécanisme" if weight_locked else "Le socle du contrepoids doit être activé"
	elif player.position.x>3.0 and player.position.x<5.05 and player.position.y<0.3:
		context_label.text = "SAUT vers le rebord clair, puis SAUT pour se hisser"
	elif door_open and not observatory_heard and absf(player.position.x-45.1) < 1.6:
		context_label.text = "AGIR / E — Écouter l’observatoire"
	elif observatory_heard and absf(player.position.x-OPTICS.CLUE_X)<0.92 and player.position.y<0.7:
		context_label.text = "AGIR / E — Lire l’inscription"
	elif observatory_heard and not optics.solved and optics.nearest_control(player.position.x,player.position.y)>=0:
		var mirror: int = optics.nearest_control(player.position.x,player.position.y)
		context_label.text = "AGIR / E — Orienter miroir " + OPTICS.MIRROR_NAMES[mirror]
	elif optics.solved and not memory_taken and absf(player.position.x-OPTICS.FINAL_X)<1.1 and player.position.y<0.7:
		context_label.text = "AGIR / E — Extraire la mémoire"
	elif memory_taken and absf(player.position.x-CAVERN.CLUE_X)<0.92 and player.position.y<0.7:
		context_label.text = "AGIR / E — Lire l’inscription des bassins"
	elif memory_taken and not cavern.solved and cavern.nearest_valve(player.position.x,player.position.y)>=0:
		var valve := cavern.nearest_valve(player.position.x,player.position.y)
		context_label.text = "AGIR / E — Transférer 2 unités A → B" if valve==0 else "AGIR / E — Transférer 3 unités B → A"
	elif cavern.solved and absf(player.position.x-CAVERN.FINAL_X)<1.15 and player.position.y<0.7:
		context_label.text = "AGIR / E — Consulter l’archive"
	else:
		context_label.text = "" if not crystal_found else ("ÉCHO / R — Interroger la relique" if not bridge_open else "")

func _interact() -> void:
	if state=="playing" and traversal=="free" and player.is_on_floor(): character_visual.gesture()
	if weight_attached:
		weight_attached = false
	elif not weight_locked and bridge_open and absf(player.position.x-counterweight.position.x) < 0.98 and player.is_on_floor() and player.position.y<0.24:
		weight_attached = true
		weight_pull_offset = counterweight.position.x-player.position.x
		_message("Inès : Je dois aligner ce poids avec le socle gravé.")
	elif not crystal_found and absf(player.position.x-2.5) < 1.45:
		_collect_relic()
	elif _nearest_rune() >= 0 and not bridge_open:
		if not crystal_found:
			_message("Il manque une source d’énergie. Retourne à l’autel.")
		else:
			_activate_rune(_nearest_rune())
	elif absf(player.position.x-GATE_CONSOLE_X) < 0.88 and not door_open:
		if bridge_open and weight_locked:
			door_open = true
			gate_body.collision_layer = 0
			_message("Le contrepoids libère l’engrenage. La porte s’ouvre !")
		else:
			_message("Le mécanisme attend la pression du contrepoids.")
	elif door_open and not observatory_heard and absf(player.position.x-45.1) < 1.6:
		_hear_observatory()
	elif observatory_heard and absf(player.position.x-OPTICS.CLUE_X)<0.92 and player.position.y<0.7:
		_read_optical_clue()
	elif observatory_heard and not optics.solved and optics.nearest_control(player.position.x,player.position.y)>=0:
		var mirror: int = optics.nearest_control(player.position.x,player.position.y)
		if optics.turn(mirror):
			_record_light()
		else:
			_message("Miroir " + OPTICS.MIRROR_NAMES[mirror] + " : " + OPTICS.ANGLE_NAMES[optics.settings[mirror]],2.5)
	elif optics.solved and not memory_taken and absf(player.position.x-OPTICS.FINAL_X)<1.1 and player.position.y<0.7:
		_take_memory()
	elif memory_taken and absf(player.position.x-CAVERN.CLUE_X)<0.92 and player.position.y<0.7:
		_read_water_clue()
	elif memory_taken and not cavern.solved and cavern.nearest_valve(player.position.x,player.position.y)>=0:
		var valve := cavern.nearest_valve(player.position.x,player.position.y)
		if cavern.operate(valve):
			if cavern.solved: _record_balanced()
			else: _message("Niveaux : bassin A %d, bassin B %d." % [cavern.amount_a,cavern.amount_b()])
		else:
			_message("Impossible : la vanne nécessite davantage d’eau dans le bassin de départ.")
	elif cavern.solved and not completed and absf(player.position.x-CAVERN.FINAL_X)<1.15 and player.position.y<0.7:
		_record_archive()
		_update_hud()
		_show_menu("complete")
	_update_hud()
	_save_if_progress()

func _collect_relic() -> void:
	crystal_found = true
	crystal.hide()
	_add_note("relic","L'inscription de la relique","« Ce qui fut soleil devient lune, puis regard. » La relique réveille une mémoire : Soleil, Lune, Œil. Les trois stèles semblent réagir à cette séquence.")
	_message("Une inscription apparaît : « Ce qui fut soleil devient lune, puis regard. »",5)

func _hear_observatory() -> void:
	observatory_heard = true
	optics.activate()
	echo_panel.hide()
	_add_note("observatory","Une voix impossible","L’observatoire a diffusé ma propre voix : « Inès, ne suis pas les ombres. Fais parvenir la lumière au cœur de mémoire. » Le passage de droite s’est ouvert. Comment une machine oubliée peut-elle connaître mon nom ?")
	_message("Une voix identique à la sienne : « Inès… fais parvenir la lumière au cœur de mémoire. »",7.0)

func _read_optical_clue() -> void:
	inscription_read = true
	_add_note("optical_clue","La lumière des Veilleurs","Inscription : « La lumière s’élève, traverse la voûte, puis redescend dans le cœur. » Les cadrans I, II et III commandent chacun un miroir. Le récepteur n’accepte que la lumière venant du haut.")
	_message("Inscription recopiée dans le carnet. Le rayon doit monter, traverser, puis redescendre.",6.0)

func _record_light() -> void:
	_add_note("light","Le cœur alimenté","Les trois miroirs ont guidé le rayon jusqu’au récepteur. La lumière a libéré la dernière porte ; la mémoire est accessible.")
	echo_panel.hide()
	_message("Le récepteur s’allume. La dernière porte se soulève !",5.5)

func _take_memory() -> void:
	memory_taken = true
	cavern.activate()
	echo_panel.hide()
	_add_note("memory","Le nom gravé dans les étoiles","Le cristal révèle une carte et un nom inscrit depuis des siècles : Inès Calder. Une autre lumière clignote, au-delà du temple. Ce signal n’était pas un appel au secours. C’était un rendez-vous.")
	_message("Sous la carte, une phrase : « Là où l’eau retrouve l’équilibre, la route apparaît. »",7.0)

func _read_water_clue() -> void:
	water_clue_read = true
	_add_note("water_clue","Les deux bassins","« Deux bassins, une seule eau. Aucun ne doit dominer l’autre. » Le réseau contient six unités. La première vanne transfère deux unités de A vers B ; la seconde en renvoie trois de B vers A. Il faut équilibrer les niveaux.")
	_message("Inscription recopiée. Les deux bassins doivent avoir la même quantité d’eau.",6.0)

func _record_balanced() -> void:
	_add_note("balance","L’eau retrouve l’équilibre","Les deux bassins sont à égalité. Le ponton s’aligne avec les rives et le passage s’ouvre. Deux sauts doivent suffire pour traverser.")
	echo_panel.hide()
	_message("Équilibre atteint ! Attends que le ponton s’aligne, puis traverse le gouffre.",6.0)

func _record_archive() -> void:
	completed = true
	_add_note("archive","L’archive du Sillage","L’archive contient un fragment de voix : je reconnais un souffle, puis un nom que je n’ai jamais entendu. Le prochain repère se trouve de l’autre côté d’un lac souterrain. Pourquoi les Veilleurs ont-ils attendu mon arrivée ?")

func _activate_rune(index: int) -> void:
	if sequence.size() >= 3 or bridge_open: return
	if index != SOLUTION[sequence.size()]:
		sequence.clear()
		for r in rune_lights: r.material_override = brass
		_message("Les stèles se désaccordent. Relis l’écho et réessaie.")
		return
	sequence.append(index)
	rune_lights[index].material_override = glyph_active
	if sequence.size() == 3:
		bridge_open = true
		bridge.show()
		bridge_body.collision_layer = 1
		_add_note("bridge","La passerelle des trois stèles","Les stèles ont résonné dans le bon ordre et une passerelle s’est élevée du gouffre. Les Veilleurs utilisaient le souvenir pour agir sur la matière.")
		echo_panel.hide()
		_message("Les stèles résonnent : la passerelle émerge !")
	else:
		_message("La stèle s’allume. Continue la séquence.")

func _echo() -> void:
	if not crystal_found:
		_message("La mémoire est inaccessible sans relique.")
		return
	echo_seen = true
	echo_panel.visible = not echo_panel.visible
	echo_label.text = "ÉCHO DE LA PIERRE\nSoleil → Lune → Œil"
	if memory_taken:
		echo_label.text = "Six unités d’eau au total. L’équilibre des bassins révèle le passage." if not cavern.solved else "Le ponton est prêt. L’archive se trouve sur l’autre rive."
	elif observatory_heard:
		echo_label.text = "Le récepteur attend la lumière venue du haut. Cherche l’inscription." if not inscription_read else "Lumière : monter, traverser, redescendre."
		if optics.solved: echo_label.text = "La mémoire est accessible."
	elif bridge_open:
		echo_label.text = "Mémoire du mécanisme : le socle doit porter le contrepoids." if not weight_locked else "Écho stabilisé. L’observatoire est proche."

func _respawn() -> void:
	_clear_traversal()
	weight_attached = false
	respawns += 1
	player.position = checkpoint
	player.velocity = Vector3.ZERO
	_message("Inès reprend son souffle au dernier repère.",2.5)
	_update_hud()

func _clear_traversal() -> void:
	traversal = "free"
	grip_cooldown = 0.0
	coyote_time = 0.0
	jump_buffer = 0.0
	climb_elapsed = 0.0
	if is_instance_valid(character_visual): character_visual.capture_pose(false)

func _try_grip(move: float) -> bool:
	if grip_cooldown>0.0 or player.is_on_floor() or absf(move)<0.15 or weight_attached:
		return false
	for edge in ledges:
		var inward := edge.z
		var distance := (edge.x-player.position.x)*inward
		var reach := edge.y-player.position.y
		# Must actually approach this particular face while airborne.
		if move*inward<=0.15 or distance<0.27 or distance>0.52 or reach<1.10 or reach>GRIP_HEIGHT+0.10:
			continue
		var anchor := Vector3(edge.x-inward*GRIP_OFFSET,edge.y-GRIP_HEIGHT,0)
		var offset := anchor-player.position
		# Respect capsule clearance; do not snap through adjacent collision.
		if player.test_move(player.global_transform,offset):
			continue
		_begin_hang(edge)
		return true
	return false

func _begin_hang(edge: Vector3) -> void:
	grip_edge = edge
	facing = edge.z
	traversal = "hang"
	weight_attached = false
	jump_buffer = 0.0
	coyote_time = 0.0
	player.position = Vector3(edge.x-facing*GRIP_OFFSET,edge.y-GRIP_HEIGHT,0)
	player.velocity = Vector3.ZERO
	figure.rotation.y = PI*0.5*facing
	character_visual.hang_pose(0.0)

func _release_grip() -> void:
	traversal = "free"
	grip_cooldown = 0.42
	jump_buffer = 0.0
	coyote_time = 0.0
	player.velocity = Vector3(-grip_edge.z*1.35,-0.8,0)

func _start_mantle() -> bool:
	climb_start = player.position
	climb_high = Vector3(climb_start.x,grip_edge.y+0.09,0)
	climb_end = Vector3(grip_edge.x+grip_edge.z*0.50,climb_high.y,0)
	# Two swept capsule segments: up outside the face, then across the lip.
	if player.test_move(player.global_transform,climb_high-climb_start):
		return false
	var high_transform := player.global_transform
	high_transform.origin += climb_high-climb_start
	if player.test_move(high_transform,climb_end-climb_high):
		return false
	traversal = "climb"
	climb_elapsed = 0.0
	player.velocity = Vector3.ZERO
	return true

func _update_traversal(delta: float, move: float, jump: bool, act: bool) -> void:
	if traversal == "hang":
		player.velocity = Vector3.ZERO
		character_visual.hang_pose(0.0)
		if act or move*grip_edge.z < -0.45:
			_release_grip()
		elif jump and not _start_mantle():
			_message("Pas assez de place pour se hisser.")
		return
	climb_elapsed = minf(CLIMB_DURATION,climb_elapsed+delta)
	var progress := climb_elapsed/CLIMB_DURATION
	var desired: Vector3
	if progress < 0.68:
		desired = climb_start.lerp(climb_high,smoothstep(0.0,0.68,progress))
	else:
		desired = climb_high.lerp(climb_end,smoothstep(0.68,1.0,progress))
	var motion := desired-player.position
	if motion.length_squared()>0.0000001 and player.move_and_collide(motion) != null:
		_release_grip()
		return
	character_visual.hang_pose(progress)
	if progress>=1.0:
		traversal = "free"
		player.velocity = Vector3.ZERO
		grip_cooldown = 0.28
		character_visual.capture_pose(false)

func _set_weight_x(x: float) -> void:
	var old := counterweight.position.x
	counterweight.position.x = clampf(x,WEIGHT_MIN,WEIGHT_TARGET)
	for wheel in weight_wheels: wheel.rotation.z -= (counterweight.position.x-old)/0.17

func _lock_weight() -> void:
	_set_weight_x(WEIGHT_TARGET)
	weight_locked = true
	weight_attached = false
	pressure_glyph.material_override = glyph_active
	_add_note("weight","Le poids des ruines","Le contrepoids placé sur le socle a libéré le mécanisme de la porte. La lumière et la matière semblent être liées dans ce temple.")
	_message("Le socle s’enfonce et l’engrenage se déverrouille !",5.0)
	_update_hud()
	_save_if_progress()

func _update_weight(delta: float) -> void:
	if weight_attached:
		if not player.is_on_floor() or player.position.y>0.24:
			weight_attached = false
		else:
			_set_weight_x(player.position.x+weight_pull_offset)
			if absf(counterweight.position.x-WEIGHT_TARGET)<0.085:
				_lock_weight()
			elif absf(player.position.x-counterweight.position.x)>1.05:
				# Rail limit: release rather than magnetically stretching the arms.
				weight_attached = false
	pressure_plate.position.y = move_toward(pressure_plate.position.y,0.075 if weight_locked else 0.155,delta*0.35)

func _physics_process(delta: float) -> void:
	elapsed += delta
	if is_instance_valid(cinema): cinema.refresh_zone(delta)
	if is_instance_valid(ambience): ambience.tick(delta)
	if is_instance_valid(crystal):
		crystal.position.y = 1.57+sin(elapsed*2.2)*0.075
		crystal.rotation.y += delta*0.42
	for i in range(torch_lights.size()):
		var flutter:=sin(elapsed*4.3+i*1.4)*0.12+sin(elapsed*13.7+i*2.7)*0.07
		torch_lights[i].light_energy = 1.32+flutter
		if i < torch_flames.size():
			torch_flames[i].scale.y = 0.75+flutter*0.25
			torch_flames[i].rotation.z = sin(elapsed*5.2+i)*0.04
	var xr_input := {"move":0.0, "jump":false, "interact":false, "echo":false, "pause":false, "journal":false}
	if is_instance_valid(vr_stage):
		xr_input = vr_stage.poll_input()
	if is_instance_valid(vr_stage) and state in ["menu","pause","complete"] and xr_input["echo"]:
		_cycle_sound()
	if state == "journal":
		if Input.is_action_just_pressed("journal") or Input.is_action_just_pressed("pause_game") or xr_input["journal"] or xr_input["pause"]:
			_toggle_journal()
		elif Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("interact") or xr_input["interact"]:
			_journal_page(-1)
		elif Input.is_action_just_pressed("move_right") or Input.is_action_just_pressed("jump") or xr_input["jump"]:
			_journal_page(1)
		return
	if state == "playing" and (Input.is_action_just_pressed("journal") or xr_input["journal"]):
		_toggle_journal()
		return
	if state == "pause" and (Input.is_action_just_pressed("pause_game") or xr_input["pause"] or xr_input["jump"]):
		_start_game()
		return
	if state != "playing":
		if traversal == "hang": character_visual.hang_pose(0.0)
		elif traversal == "climb": character_visual.hang_pose(climb_elapsed/CLIMB_DURATION)
		else: character_visual.animate(0.0,0.0,true,delta)
		if state=="restart_confirm" and (Input.is_action_just_pressed("pause_game") or xr_input["pause"]):
			_request_restart()
		elif Input.is_action_just_pressed("jump") or xr_input["jump"]:
			_continue_game()
		elif xr_input["interact"] and state in ["menu","pause","complete","restart_confirm"]:
			_request_restart()
		return
	time_alive += delta
	if Input.is_action_just_pressed("pause_game") or xr_input["pause"]:
		_show_menu("pause")
		return
	var move := Input.get_axis("move_left","move_right") + float(xr_input["move"])
	if touch_held["left"]: move -= 1.0
	if touch_held["right"]: move += 1.0
	move = clampf(move,-1,1)
	var jump := Input.is_action_just_pressed("jump") or touch_jump or bool(xr_input["jump"])
	var act := Input.is_action_just_pressed("interact") or touch_action or bool(xr_input["interact"])
	var echo := Input.is_action_just_pressed("echo") or touch_echo or bool(xr_input["echo"])
	touch_jump = false
	touch_action = false
	touch_echo = false
	grip_cooldown = maxf(0.0,grip_cooldown-delta)
	if traversal != "free":
		_update_traversal(delta,move,jump,act)
		act = false
	else:
		if jump:
			jump_buffer = 0.12
			weight_attached = false
		else: jump_buffer = maxf(0.0,jump_buffer-delta)
		if player.is_on_floor(): coyote_time = 0.10
		else: coyote_time = maxf(0.0,coyote_time-delta)
		player.velocity.x = move_toward(player.velocity.x,move*(2.15 if weight_attached else WALK_SPEED),delta*25.0)
		player.velocity.z = 0
		if not player.is_on_floor(): player.velocity.y -= GRAVITY*delta
		if jump_buffer>0.0 and coyote_time>0.0:
			player.velocity.y = JUMP_SPEED
			jump_buffer = 0.0
			coyote_time = 0.0
		player.move_and_slide()
		player.position.z = 0.0
		player.position.x = maxf(player.position.x,-8.25)
		if player.position.y < -3.4:
			_respawn()
		_try_grip(move)
		if traversal == "free":
			if absf(move)>0.05: facing = signf(move)
			figure.rotation.y = lerp_angle(figure.rotation.y,PI*0.40*facing,delta*13.0)
			character_visual.animate(player.velocity.x,player.velocity.y,player.is_on_floor(),delta)
			if weight_attached:
				var handle_side := signf(counterweight.position.x-player.position.x)
				if absf(handle_side)<0.1: handle_side = facing
				figure.rotation.y = lerp_angle(figure.rotation.y,PI*0.73*handle_side,delta*13.0)
				character_visual.push_pose()
	if traversal == "free":
		if player.position.x > 10.8 and player.position.x < 20.7 and player.is_on_floor():
			checkpoint = MID
			if crystal_found and not ravine_reached:
				ravine_reached = true
				_save_if_progress()
		if player.position.x > 28.7 and player.position.x < 30.6 and player.is_on_floor():
			checkpoint = Vector3(29.5,0.08,0)
		if player.position.x > 37.2 and player.position.x < 39.9 and player.is_on_floor():
			checkpoint = Vector3(37.5,0.08,0)
		if observatory_heard and player.position.x>49.0 and player.position.x<63.0 and player.is_on_floor():
			checkpoint = Vector3(49.2,0.08,0)
		if optics.solved and player.position.x>65.4 and player.position.x<70.0 and player.is_on_floor():
			checkpoint = Vector3(66.0,0.08,0)
		if memory_taken and player.position.x>71.0 and player.position.x<80.0 and player.is_on_floor():
			checkpoint = Vector3(72.0,0.08,0)
		if cavern.solved and player.position.x>89.8 and player.is_on_floor():
			checkpoint = Vector3(90.5,0.08,0)
	_update_weight(delta)
	optics.tick(delta)
	cavern.tick(delta)
	ruins.refresh_water()
	if bridge_open: bridge.position.y = move_toward(bridge.position.y,0.0,delta*2.2)
	if door_open: gate.position.y = move_toward(gate.position.y,4.7,delta*2.8)
	for i in range(hazards.size()):
		var h := hazards[i]
		var phase := fposmod(time_alive+i*1.65,3.7)
		var active := phase > 1.15 and phase < 2.65
		h.position.y = lerpf(h.position.y,0.03 if active else -0.68,delta*18.0)
		if active and h.position.y > -0.35 and absf(player.position.x-h.position.x)<0.55 and player.position.y<0.7:
			_respawn()
			break
	var optical_view := observatory_heard and player.position.x>48.8 and player.position.x<63.1
	var water_view := memory_taken and player.position.x>71.0 and player.position.x<79.8
	var puzzle_view := optical_view or water_view
	var camera_x := (76.25 if water_view else 56.65) if puzzle_view else clampf(player.position.x+facing*1.9,-3.3,96.0)
	camera.position.x = lerpf(camera.position.x,camera_x,minf(1.0,delta*3.2))
	camera.position.y = lerpf(camera.position.y,3.85 if puzzle_view else 3.65+maxf(player.position.y,0)*0.25,minf(1.0,delta*3.5))
	camera.position.z = lerpf(camera.position.z,14.4 if puzzle_view else 13.3,minf(1.0,delta*3.0))
	camera.fov = lerpf(camera.fov,38.0 if puzzle_view else 34.0,minf(1.0,delta*3.0))
	if hint_time > 0:
		hint_time -= delta
		if hint_time <= 0: story_label.text = ""
	_context()
	if act and traversal == "free": _interact()
	if echo: _echo()

func _run_self_test() -> void:
	assert(STONE_ALBEDO.get_width()==2048 and STONE_NORMAL.get_width()==2048)
	assert(stone.ao_texture==stone.roughness_texture and stone.ao_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN)
	assert(cavern.wet_rock.albedo_texture.get_width()==2048 and wood.albedo_texture.get_width()==1024)
	assert(torch_flames.size()==torch_lights.size() and torch_flames.size()>=7)
	for flame in torch_flames:
		assert((flame.material_override as ShaderMaterial).shader==FLAME_SHADER)
	assert(ambience.cascades.size()==ruins.falls.size() and ambience.floor_listener.is_current())
	assert((ambience.bed.stream as AudioStreamOggVorbis).loop)
	assert((ambience.cascades[0].stream as AudioStreamOggVorbis).loop)
	assert(not (ambience.footsteps.stream as AudioStreamOggVorbis).loop)
	assert(ambience.bed.stream.get_length()>25.0 and ambience.cascades[0].stream.get_length()>10.0)
	var audio_before:=sound_level
	ambience.level_changed(0)
	assert(AudioServer.is_bus_mute(AudioServer.get_bus_index(ambience.BUS)))
	ambience.level_changed(3)
	assert(not AudioServer.is_bus_mute(AudioServer.get_bus_index(ambience.BUS)))
	ambience.level_changed(audio_before)
	ambience.update_emitters()
	for i in range(ambience.cascades.size()):
		assert(is_equal_approx(ambience.cascades[i].global_position.x,ruins.falls[i].global_position.x))
	# Also start/stop the imported streams on CI's dummy audio driver.
	ambience.bed.play()
	for emitter in ambience.cascades: emitter.play()
	ambience.footsteps.play()
	await get_tree().process_frame
	assert(ambience.bed.playing and ambience.footsteps.playing)
	for emitter in ambience.cascades: assert(emitter.playing)
	ambience.bed.stop()
	ambience.footsteps.stop()
	for emitter in ambience.cascades: emitter.stop()
	print("SOUND_SELF_TEST_OK: décodage/lecture, boucle temple, cascades 3D, pas, volume, écouteur")
	print("MATERIAL_SELF_TEST_OK: 2K, occlusion, rugosité, torches animées")
	# Validate visual resource availability and quality changes without touching save.
	assert(is_instance_valid(art.cave_shell) and art.cave_shell.mesh.get_surface_count()==1)
	assert(cavern.wet_rock.normal_texture!=null and brass.roughness_texture!=null and wood.albedo_texture!=null)
	assert(ruins.statues.size()==5 and ruins.falls.size()==3 and ruins.cave_falls.size()==2)
	assert(ruins.total_leaves>1000 and ruins.leaf_batches.size()==3)
	assert(ruins.find_children("*","CollisionObject3D",true,false).is_empty())
	for statue in ruins.statues:
		assert(statue.find_children("*","MeshInstance3D",true,false).size()==3)
	var previous_quality:=quality
	quality=0
	_apply_quality()
	assert(not art.cave_details.visible and not art.temple_details.visible and not cavern.wet_rock.normal_enabled and not stone.ao_enabled)
	assert(not cinema.shafts.visible and not cinema.dust.visible and not environment.environment.ssr_enabled)
	for spot in cinema.spots: assert(not spot.visible)
	assert(not ruins.details.visible)
	for batch in ruins.leaf_batches:
		assert(batch.multimesh.visible_instance_count < batch.multimesh.instance_count)
	quality=2
	_apply_quality()
	assert(art.cave_details.visible and art.temple_details.visible and cavern.wet_rock.normal_enabled and stone.ao_enabled)
	assert(cinema.shafts.visible and cinema.dust.visible)
	assert(ruins.details.visible)
	for batch in ruins.leaf_batches:
		assert(batch.multimesh.visible_instance_count==batch.multimesh.instance_count)
	ruins.quality_changed(2,true)
	for batch in ruins.leaf_batches:
		assert(batch.multimesh.visible_instance_count < batch.multimesh.instance_count)
	ruins.quality_changed(2,false)
	# Exercise the exact visual waterfall height at two valid water levels.
	var old_amount:=cavern.amount_a
	cavern.amount_a=3
	cavern._update_levels(true)
	ruins.refresh_water()
	for spec in ruins.cave_falls:
		assert(is_equal_approx(float(spec["top"])-spec["holder"].scale.y,cavern.water_surface.position.y))
		assert(is_equal_approx(spec["splash"].position.y,cavern.water_surface.position.y+0.105))
	cavern.amount_a=old_amount
	cavern._update_levels(true)
	ruins.refresh_water()
	for spec in ruins.cave_falls:
		assert(is_equal_approx(float(spec["top"])-spec["holder"].scale.y,cavern.water_surface.position.y))
	print("RUINS_SELF_TEST_OK: %d statues, %d feuilles, %d cascades, profils, aucun corps physique" % [ruins.statues.size(),ruins.total_leaves,ruins.falls.size()])
	assert(cavern.water_mat.get_shader_parameter("baked_reflection")==true)
	assert(cavern.lake_volume.position.y+cavern.lake_volume.scale.y*0.5 < cavern.water_surface.position.y-0.082)
	var atlas: Texture2D=cavern.water_mat.get_shader_parameter("reflection_atlas")
	assert(atlas!=null and atlas.get_width()==1152 and atlas.get_height()==768)
	cinema.quality_changed(2,true)
	assert(not cinema.dust.visible and not environment.environment.ssr_enabled)
	cinema.quality_changed(2,false)
	player.position.x=85.0
	cinema.refresh_zone(0.0,true)
	assert(cinema.zone_mix.y>0.99 and sun.light_energy<0.35)
	player.position.x=START.x
	cinema.refresh_zone(0.0,true)
	assert(cinema.zone_mix.y==0.0 and sun.light_energy>0.5)
	print("CINEMA_SELF_TEST_OK: profils, lumière par zone, atlas, protections VR")
	assert(cavern.wet_rock.roughness_texture!=null)
	quality=previous_quality
	_apply_quality()
	print("ART_SELF_TEST_OK: matériaux, relief, profils de qualité et coque de grotte")
	# Runs after scene initialization in CI. A real device test is still required.
	_start_game()
	assert(state == "playing")
	assert(character_visual.valid_rig)
	var rig := character_visual.skeleton
	assert(rig.get_bone_count()>=16)
	var weighted_meshes := 0
	for node in character_visual.model.find_children("*","MeshInstance3D",true,false):
		if node.skin!=null: weighted_meshes+=1
	assert(weighted_meshes>=12)
	var original_bone := rig.get_bone_pose_rotation(rig.find_bone("Shin_L"))
	var planted := character_visual._solve_leg(0.23,0.179,-0.028)
	assert(planted.y>0.0 and planted.y<PI)
	assert(is_finite(planted.x) and is_finite(planted.z))
	character_visual.hang_pose(0.0)
	assert(rig.get_bone_pose_rotation(rig.find_bone("Shoulder_L")).angle_to(Quaternion.IDENTITY)>1.5)
	character_visual.capture_pose(false)
	assert(rig.get_bone_pose_rotation(rig.find_bone("Shin_L")).angle_to(original_bone)<0.2)
	print("INES_RIG_OK: %d os, %d surfaces pondérées, cinématique de jambe et poses réelles" % [rig.get_bone_count(),weighted_meshes])
	# Let the capsule settle, verify floor, movement, and a real physics jump.
	for frame in range(12): await get_tree().physics_frame
	assert(player.is_on_floor())
	var initial_x := player.position.x
	Input.action_press("move_right")
	for frame in range(18): await get_tree().physics_frame
	Input.action_release("move_right")
	assert(player.position.x > initial_x + 0.6)
	assert(character_visual.locomotion > 0.1 and character_visual.phase > 0.0)
	# Exercise the exact touch jump path, not only the keyboard mapping.
	_touch_press("jump",true)
	for frame in range(13): await get_tree().physics_frame
	assert(player.position.y > 0.6)
	player.position = Vector3(2.5,0.1,0)
	player.velocity = Vector3.ZERO
	_interact()
	assert(crystal_found and not crystal.visible)
	_echo()
	assert(echo_seen and echo_panel.visible)
	# Exercise the new high wall using the normal move and touch jump inputs.
	player.position = Vector3(3.75,0.08,0)
	player.velocity = Vector3.ZERO
	for frame in range(10): await get_tree().physics_frame
	_touch_press("right",true)
	_touch_press("jump",true)
	for frame in range(85):
		await get_tree().physics_frame
		if traversal == "hang": break
	_touch_press("right",false)
	print("GRIP: ",traversal," @ ",player.position)
	assert(traversal == "hang" and is_equal_approx(grip_edge.y,2.42))
	assert(character_visual.shoulder[0].rotation.x < -2.0)
	var held_position := player.position
	for frame in range(8): await get_tree().physics_frame
	assert(player.position.distance_to(held_position)<0.01)
	# Drop using the exact touchscreen action, then recover with another jump.
	_touch_press("interact",true)
	for frame in range(8): await get_tree().physics_frame
	assert(traversal == "free" and player.position.y < held_position.y)
	player.position = Vector3(3.75,0.08,0)
	player.velocity = Vector3.ZERO
	for frame in range(32): await get_tree().physics_frame
	_touch_press("right",true)
	_touch_press("jump",true)
	for frame in range(85):
		await get_tree().physics_frame
		if traversal == "hang": break
	_touch_press("right",false)
	assert(traversal == "hang")
	_touch_press("jump",true)
	for frame in range(58): await get_tree().physics_frame
	print("MANTLE: ",traversal," @ ",player.position)
	assert(traversal == "free" and player.is_on_floor())
	assert(player.position.y > 2.34 and player.position.x>5.55)
	# Reach the other side of the original ravine with a jump from the cap.
	_touch_press("right",true)
	for frame in range(14): await get_tree().physics_frame
	_touch_press("jump",true)
	for frame in range(64):
		await get_tree().physics_frame
		if traversal == "hang":
			_touch_press("jump",true)
			break
	_touch_press("right",false)
	for frame in range(65): await get_tree().physics_frame
	print("RAVINE: ",traversal," @ ",player.position)
	assert(player.position.x>10.2 and player.position.y>-0.1 and player.is_on_floor())
	# A short jump can be rescued by catching the actual far lip from below.
	player.position = Vector3(9.55,-0.65,0)
	player.velocity = Vector3(2.0,-0.5,0)
	_touch_press("right",true)
	for frame in range(22):
		await get_tree().physics_frame
		if traversal == "hang": break
	_touch_press("right",false)
	assert(traversal == "hang" and is_equal_approx(grip_edge.x,10.2))
	_show_menu("pause")
	for frame in range(5): await get_tree().physics_frame
	assert(traversal == "hang")
	_start_game()
	_touch_press("jump",true)
	for frame in range(60): await get_tree().physics_frame
	assert(traversal == "free" and player.is_on_floor() and player.position.x>10.5)
	_activate_rune(0)
	assert(sequence.is_empty())
	for i in SOLUTION: _activate_rune(i)
	assert(bridge_open and bridge_body.collision_layer == 1)
	for frame in range(36): await get_tree().physics_frame
	player.position = Vector3(24.5,0.3,0)
	player.velocity = Vector3.ZERO
	for frame in range(20): await get_tree().physics_frame
	assert(player.is_on_floor() and player.position.y > -0.5)
	# The gate cannot be opened before the cart really reaches the receiver.
	player.position = Vector3(GATE_CONSOLE_X,0.08,0)
	player.velocity = Vector3.ZERO
	for frame in range(10): await get_tree().physics_frame
	_interact()
	assert(not door_open and gate_body.collision_layer == 1)
	player.position = Vector3(37.0,0.08,0)
	player.velocity = Vector3.ZERO
	for frame in range(12): await get_tree().physics_frame
	_touch_press("interact",true)
	for frame in range(3): await get_tree().physics_frame
	assert(weight_attached and not weight_locked)
	_touch_press("right",true)
	for frame in range(20): await get_tree().physics_frame
	_touch_press("right",false)
	_touch_press("interact",true)
	for frame in range(4): await get_tree().physics_frame
	assert(not weight_attached and not weight_locked and counterweight.position.x>WEIGHT_START)
	_touch_press("interact",true)
	for frame in range(4): await get_tree().physics_frame
	assert(weight_attached)
	_touch_press("right",true)
	for frame in range(95):
		await get_tree().physics_frame
		if weight_locked: break
	_touch_press("right",false)
	print("COUNTERWEIGHT: ",counterweight.position.x," locked=",weight_locked)
	assert(weight_locked and not weight_attached and is_equal_approx(counterweight.position.x,WEIGHT_TARGET))
	assert(pressure_glyph.material_override == glyph_active)
	player.position = Vector3(GATE_CONSOLE_X,0.08,0)
	player.velocity = Vector3.ZERO
	for frame in range(10): await get_tree().physics_frame
	_interact()
	assert(door_open and gate_body.collision_layer == 0)
	# The observatory is now a story transition, not the end of the game.
	assert(optics.entry_body.collision_layer == 1 and not optics.enabled)
	player.position = Vector3(45.1,0.1,0)
	_interact()
	assert(observatory_heard and optics.enabled and not completed and state == "playing")
	for frame in range(105): await get_tree().physics_frame
	assert(optics.entry_body.collision_layer == 0)
	assert(optics.exit_body.collision_layer == 1 and not optics.solved)
	# Count the valid solutions exhaustively, including the direct shortcut.
	var valid := 0
	for a in range(4):
		for b in range(4):
			for c in range(4):
				var angles: Array[int] = [a,b,c]
				var traced: Dictionary = optics.compute_trace(angles)
				assert(traced["segments"].size()<=12)
				if traced["received"]: valid += 1
	print("OPTICS_SOLUTIONS: ",valid)
	assert(valid==1 and not optics.compute_trace([0,1,3])["received"])
	# Read the clue through the same interaction used by Android/PCVR.
	player.position = Vector3(OPTICS.CLUE_X,0.08,0)
	player.velocity = Vector3.ZERO
	for frame in range(6): await get_tree().physics_frame
	_touch_press("interact",true)
	for frame in range(3): await get_tree().physics_frame
	print("CLUE: ",inscription_read," ",journal_entries.size()," player=",player.position)
	assert(inscription_read and journal_entries[journal_index]["id"]=="optical_clue")
	var note_count := journal_entries.size()
	_interact()
	assert(journal_entries.size()==note_count)
	_toggle_journal()
	assert(state=="journal" and journal_panel.visible and journal_title.text.contains("lumière"))
	_journal_page(-1)
	assert(journal_index==note_count-2)
	var journal_position := player.position
	Input.action_press("move_right")
	for frame in range(12): await get_tree().physics_frame
	Input.action_release("move_right")
	assert(player.position.distance_to(journal_position)<0.001)
	_toggle_journal()
	assert(state=="playing" and not journal_panel.visible)
	print("JOURNAL_OK: ",journal_entries.size()," notes")
	# Turn each physical control through normal input, beginning with an
	# incorrect setting. The receiver's real beam trace gates progression.
	for i in range(3):
		player.position = Vector3(OPTICS.CONTROLS[i],0.08,0)
		player.velocity = Vector3.ZERO
		for frame in range(5): await get_tree().physics_frame
		for attempt in range(4):
			if optics.settings[i] == OPTICS.SOLUTION[i]: break
			_touch_press("interact",true)
			for frame in range(3): await get_tree().physics_frame
		print("MIRROR ",i,": ",optics.settings," solved=",optics.solved," player=",player.position)
		assert(optics.settings[i]==OPTICS.SOLUTION[i])
		if i<2: assert(not optics.solved and optics.exit_body.collision_layer==1)
	assert(optics.solved and optics.trace["received"] and optics.trace["segments"].size()==4)
	for frame in range(105): await get_tree().physics_frame
	assert(optics.exit_body.collision_layer==0)
	player.position = Vector3(OPTICS.FINAL_X,0.1,0)
	_interact()
	assert(memory_taken and cavern.enabled and not completed and state=="playing")
	assert(journal_entries[journal_index]["id"]=="memory")
	for frame in range(105): await get_tree().physics_frame
	assert(cavern.entry_body.collision_layer==0)
	player.position = Vector3(CAVERN.CLUE_X,0.08,0)
	player.velocity = Vector3.ZERO
	for frame in range(5): await get_tree().physics_frame
	_touch_press("interact",true)
	for frame in range(3): await get_tree().physics_frame
	assert(water_clue_read)
	for initial in range(7):
		for valve in range(2):
			var result := cavern.transfer_value(initial,valve)
			assert(result>=0 and result<=6)
			assert(result==initial or result==initial+(-2 if valve==0 else 3))
	for valve in [1,0,0,1,0]:
		player.position = Vector3(CAVERN.VALVE_A_X if valve==0 else CAVERN.VALVE_B_X,0.08,0)
		player.velocity = Vector3.ZERO
		for frame in range(5): await get_tree().physics_frame
		_touch_press("interact",true)
		for frame in range(3): await get_tree().physics_frame
	assert(cavern.solved and cavern.amount_a==3 and cavern.amount_b()==3)
	assert(cavern.crossing_body.collision_layer==1)
	for frame in range(180): await get_tree().physics_frame
	assert(cavern.crossing_body.collision_layer==0 and absf(cavern.float_deck.position.y)<0.05)
	# Cross the real collidable floating platform with two ordinary jumps.
	player.position=Vector3(80.1,0.08,0)
	player.velocity=Vector3.ZERO
	for frame in range(10): await get_tree().physics_frame
	_touch_press("right",true)
	for frame in range(4): await get_tree().physics_frame
	_touch_press("jump",true)
	for frame in range(85):
		await get_tree().physics_frame
		if frame>20 and player.is_on_floor(): break
	print("CAVERN_JUMP_1: ",player.position)
	assert(player.is_on_floor() and player.position.x>83.2 and player.position.x<86.9)
	for frame in range(45):
		if player.position.x>=85.9: break
		await get_tree().physics_frame
	assert(player.is_on_floor())
	_touch_press("jump",true)
	for frame in range(85):
		await get_tree().physics_frame
		if frame>20 and player.is_on_floor(): break
	_touch_press("right",false)
	print("CAVERN_JUMP_2: ",player.position)
	assert(player.is_on_floor() and player.position.x>89.0)
	player.position = Vector3(CAVERN.FINAL_X,0.08,0)
	_interact()
	assert(completed and state=="complete" and journal_entries[journal_index]["id"]=="archive")
	_reset_game()
	assert(not completed and not bridge_open and not crystal_found and not weight_locked and traversal == "free")
	assert(not observatory_heard and not optics.solved and journal_entries.size()==1)
	assert(not memory_taken and not cavern.enabled and not cavern.solved and cavern.amount_a==6)
	assert(optics.entry_body.collision_layer==1 and optics.exit_body.collision_layer==1)
	assert(is_equal_approx(counterweight.position.x,WEIGHT_START))
	print("SELF_TEST_OK: sol, mouvement, saut tactile, prise de rebord, lâcher, escalade, ravin, relique, echo, séquence, passerelle, contrepoids, porte verrouillée, chapitre I, carnet, vraie réflexion, citerne, vannes, ponton physique, archive, reset")
	get_tree().quit()

# Capture the actual render from the viewport, at representative points in the
# normal level. This is a staged screenshot tour, not simulated art or a
# prerecorded overlay. No resources or gameplay rules are changed.
func _capture_screenshots() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("CAPTURE_ERROR: un moteur graphique est requis")
		get_tree().quit(1)
		return
	var output := ProjectSettings.globalize_path("user://captures")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			output = arg.trim_prefix("--capture-dir=")
	var mkdir_result := DirAccess.make_dir_recursive_absolute(output)
	if mkdir_result != OK:
		push_error("CAPTURE_ERROR: dossier inaccessible: " + output)
		get_tree().quit(1)
		return
	set_physics_process(false)
	touch_enabled = false
	quality = 2
	_apply_quality()
	_refresh_settings()
	var count := 0
	if "--character-only" in OS.get_cmdline_user_args():
		_start_game()
		count = await _capture_character_images(output)
		print("CHARACTER_CAPTURES_SAVED: %d/5" % count)
		get_tree().quit(0 if count==5 else 1)
		return
	if await _capture_frame(output, "01_menu.png"): count += 1
	_start_game()
	_capture_position(-3.85)
	camera.position=Vector3(-3.75,3.05,9.9)
	camera.rotation_degrees=Vector3(-4,0,0)
	camera.fov=43.0
	_context()
	if await _capture_frame(output,"29_gardiens.png"): count += 1
	# Genuine close-up of the torch, worn masonry and guardian relief.
	camera.position=Vector3(-6.25,2.85,4.0)
	camera.fov=49.0
	camera.rotation_degrees=Vector3(-8,-8,0)
	if await _capture_frame(output,"34_pierre_et_torche.png"): count += 1
	camera.position.z=13.3
	camera.rotation_degrees=Vector3(-7,0,0)
	camera.fov=34.0
	_capture_position(1.6)
	_context()
	if await _capture_frame(output, "02_autel.png"): count += 1
	_capture_position(2.5)
	_interact()
	# Show the same hang state used by the normal movement logic.
	_begin_hang(ledges[0])
	camera.position = Vector3(5.4,3.0,8.7)
	camera.rotation_degrees = Vector3(-6,0,0)
	camera.fov = 38.0
	_context()
	if await _capture_frame(output,"11_accrochage.png"): count += 1
	_clear_traversal()
	camera.position.z = 13.3
	camera.fov = 34.0
	camera.rotation_degrees = Vector3(-7,0,0)
	_capture_position(14.45)
	_echo()
	_context()
	if await _capture_frame(output, "03_steles_et_echo.png"): count += 1
	_capture_position(17.1)
	camera.position=Vector3(17.5,3.25,10.6)
	camera.fov=40.0
	_context()
	if await _capture_frame(output,"30_scribe.png"): count += 1
	camera.position.z=13.3
	camera.fov=34.0
	for symbol in SOLUTION:
		_activate_rune(symbol)
	bridge.position.y = 0.0
	_update_hud()
	_capture_position(23.3)
	character_visual.capture_pose(true)
	_context()
	if await _capture_frame(output, "04_passerelle.png"): count += 1
	camera.position=Vector3(24.4,3.7,15.2)
	camera.rotation_degrees=Vector3(-8,0,0)
	camera.fov=44.0
	if await _capture_frame(output,"31_cascade_ravin.png"): count += 1
	camera.position.z=13.3
	camera.rotation_degrees=Vector3(-7,0,0)
	camera.fov=34.0
	_capture_position(30.7)
	for hazard in hazards:
		hazard.position.y = 0.03
	_context()
	if await _capture_frame(output, "05_pieges.png"): count += 1
	_capture_position(38.1)
	_set_weight_x(38.68)
	weight_attached = true
	figure.rotation.y = PI*0.73
	character_visual.push_pose()
	_message("Inès : Je dois aligner ce poids avec le socle gravé.")
	camera.position = Vector3(38.8,3.12,9.7)
	camera.fov = 38.0
	_context()
	if await _capture_frame(output,"12_contrepoids.png"): count += 1
	_lock_weight()
	camera.position.z = 13.3
	camera.fov = 34.0
	_capture_position(GATE_CONSOLE_X)
	_interact()
	gate.position.y = 4.7
	_capture_position(43.2)
	_context()
	if await _capture_frame(output, "06_observatoire.png"): count += 1
	_capture_position(45.1)
	_interact()
	optics.tick(2.0)
	_capture_position(OPTICS.CLUE_X)
	_interact()
	_capture_position(56.35)
	camera.position = Vector3(56.45,3.8,14.4)
	camera.fov = 40.0
	_context()
	if await _capture_frame(output,"14_chambre_resonances.png"): count += 1
	_toggle_journal()
	if await _capture_frame(output,"15_carnet.png"): count += 1
	_toggle_journal()
	for i in range(3):
		_capture_position(OPTICS.CONTROLS[i])
		for attempt in range(4):
			if optics.settings[i]==OPTICS.SOLUTION[i]: break
			_interact()
		if optics.settings[i]!=OPTICS.SOLUTION[i]:
			push_error("CAPTURE_ERROR: miroir non aligné")
			get_tree().quit(1)
			return
	optics.tick(2.0)
	_capture_position(59.3)
	camera.position = Vector3(56.7,3.85,14.5)
	camera.fov = 40.0
	_context()
	if await _capture_frame(output,"16_rayon_aligne.png"): count += 1
	_capture_position(OPTICS.FINAL_X)
	_interact()
	cavern.tick(3.0)
	_capture_position(CAVERN.CLUE_X)
	_interact()
	_capture_position(76.8)
	camera.position=Vector3(76.5,4.0,13.4)
	camera.fov=38.0
	_context()
	if await _capture_frame(output,"19_citerne.png"): count += 1
	for valve in [0,0,1,0]:
		_capture_position(CAVERN.VALVE_A_X if valve==0 else CAVERN.VALVE_B_X)
		_interact()
	cavern.tick(3.0)
	_capture_position(85.1)
	camera.position=Vector3(85.1,3.8,14.4)
	camera.fov=39.0
	_context()
	if await _capture_frame(output,"20_ponton.png"): count += 1
	# Lower oblique view shows the real surface and its changing reflections.
	camera.position=Vector3(84.0,2.4,9.0)
	camera.rotation_degrees=Vector3(-10,-6,0)
	camera.fov=43.0
	if await _capture_frame(output,"27_reflets_citerne.png"): count += 1
	camera.rotation_degrees=Vector3(-7,0,0)
	_capture_position(95.7)
	camera.position=Vector3(95.0,3.7,12.0)
	camera.fov=39.0
	_context()
	if await _capture_frame(output,"21_archive.png"): count += 1
	_capture_position(92.0)
	camera.position=Vector3(91.9,3.0,10.4)
	camera.fov=41.0
	_context()
	if await _capture_frame(output,"32_gardien_citerne.png"): count += 1
	count += await _capture_character_images(output)
	print("SCREENSHOTS_SAVED: %d/25" % count)
	get_tree().quit(0 if count == 25 else 1)

func _capture_character_images(output: String) -> int:
	# Render the actual skinned GLB and pose controller, not concept art.
	var count := 0
	_capture_position(0.8,-0.049)
	hud.hide()
	figure.rotation.y=0.64
	character_visual.capture_pose(false)
	camera.position=Vector3(1.2,1.18,3.55)
	camera.rotation_degrees=Vector3(-3.0,0,0)
	camera.fov=36.0
	crystal.show()
	for child in get_children():
		if child is Label3D and child.text=="RELIQUE": child.hide()
	if await _capture_frame(output,"10_ines_detail.png"): count+=1
	# Face and fabric detail, same level lighting.
	camera.position=Vector3(0.94,1.60,1.35)
	camera.rotation_degrees=Vector3(-2,0,0)
	camera.fov=35.0
	figure.rotation.y=0.33
	if await _capture_frame(output,"23_ines_visage.png"): count+=1
	_capture_position(0.9,-0.049)
	figure.rotation.y=PI*0.39
	character_visual.capture_pose(true)
	camera.position=Vector3(1.0,1.13,3.3)
	camera.rotation_degrees=Vector3(-2.0,0,0)
	camera.fov=40.0
	if await _capture_frame(output,"24_ines_course.png"): count+=1
	_capture_position(0.9,0.82)
	figure.rotation.y=PI*0.39
	for frame in range(8): character_visual.animate(4.0,6.1,false,1.0/60.0)
	camera.position=Vector3(1.1,1.93,3.4)
	camera.fov=41.0
	if await _capture_frame(output,"25_ines_saut.png"): count+=1
	_begin_hang(ledges[0])
	camera.position=Vector3(4.91,1.65,4.0)
	camera.rotation_degrees=Vector3(-2.0,0,0)
	camera.fov=41.0
	if await _capture_frame(output,"26_ines_accrochage.png"): count+=1
	_clear_traversal()
	return count

func _capture_position(x: float, y: float = 0.08) -> void:
	player.position = Vector3(x,y,0)
	player.velocity = Vector3.ZERO
	figure.rotation.y = PI*0.40
	if is_instance_valid(character_visual): character_visual.capture_pose(false)
	camera.position.x = clampf(x+1.9,-3.3,96.0)
	camera.position.y = 3.65 + maxf(y,0)*0.25

func _capture_frame(folder: String, filename: String) -> bool:
	# Two completed frames ensure transform and CanvasLayer changes are drawn.
	if is_instance_valid(cinema): cinema.refresh_zone(0.0,true)
	if is_instance_valid(ruins): ruins.refresh_water()
	for frame in range(2):
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	var rendered := get_viewport().get_texture().get_image()
	if rendered.is_empty():
		push_error("CAPTURE_ERROR: image vide")
		return false
	var path := folder.path_join(filename)
	var result := rendered.save_png(path)
	if result != OK:
		push_error("CAPTURE_ERROR: " + path)
		return false
	print("CAPTURE_OK: %s (%dx%d)" % [path,rendered.get_width(),rendered.get_height()])
	return true

# No OpenXR hardware is available in CI. Verify the shared logic of the
# PCVR mode and the official Touch action map without claiming a headset test.
func _run_vr_self_test() -> void:
	assert(_start_pcvr(true))
	assert(is_instance_valid(vr_stage) and vr_stage.preview)
	assert(vr_stage.view_camera.current and not hud.visible)
	assert(not ambience.floor_listener.is_current())
	assert(vr_stage.board_mission.text.contains("signal"))
	var map := load("res://openxr_action_map.tres") as OpenXRActionMap
	assert(map != null)
	var set_with_actions := map.find_action_set("godot")
	assert(set_with_actions != null)
	var names: Array[String] = []
	for a in set_with_actions.actions:
		names.append(a.resource_name)
	for n in ["primary","ax_button","by_button","trigger","grip_pose","primary_click"]:
		assert(n in names)
	var touch_found := false
	for profile in map.interaction_profiles:
		if profile.interaction_profile_path == "/interaction_profiles/oculus/touch_controller":
			var paths: Array[String] = []
			for binding in profile.bindings:
				paths.append(binding.binding_path)
			assert("/user/hand/left/input/thumbstick" in paths)
			assert("/user/hand/right/input/a/click" in paths)
			assert("/user/hand/left/input/x/click" in paths)
			assert("/user/hand/left/input/y/click" in paths)
			assert("/user/hand/right/input/b/click" in paths)
			touch_found = true
	assert(touch_found)
	# Exercise the fade/snap calculation without moving a real headset.
	var before := vr_stage.origin.position.x
	vr_stage._request_snap(before+5.0)
	vr_stage._advance_snap(0.10)
	assert(is_equal_approx(vr_stage.origin.position.x,before))
	vr_stage._advance_snap(0.10)
	assert(is_equal_approx(vr_stage.origin.position.x,before+5.0))
	vr_stage._advance_snap(0.20)
	assert(not vr_stage.fade_mesh.visible and vr_stage.snap_elapsed < 0.0)
	_start_game()
	vr_stage._update_board()
	assert(vr_stage.board_mission.text.contains("relique"))
	_begin_hang(ledges[0])
	_context()
	vr_stage._update_board()
	assert(vr_stage.board_context.text.contains("A — Se hisser") and vr_stage.board_context.text.contains("X / GÂCHETTE"))
	_clear_traversal()
	weight_attached = true
	_context()
	vr_stage._update_board()
	assert(vr_stage.board_context.text.contains("Stick G") and vr_stage.board_context.text.contains("Relâcher"))
	weight_attached = false
	_toggle_journal()
	vr_stage._update_board()
	assert(vr_stage.board_title.text.contains("CARNET") and vr_stage.board_help.text.contains("clic stick G"))
	assert(vr_stage.board_context.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART)
	_toggle_journal()
	assert(vr_stage._center_for(66.0)>65.0)
	_show_menu("pause")
	vr_stage._update_board()
	assert(vr_stage.board_mission.text == "PAUSE")
	print("VR_SELF_TEST_OK: aperçu, actions OpenXR Touch, HUD, pause et recentrage par fondu. Casque non testé.")
	get_tree().quit()

func _capture_vr_preview() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("CAPTURE_ERROR: aperçu VR exige un moteur graphique")
		get_tree().quit(1)
		return
	var output := ProjectSettings.globalize_path("user://captures")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			output = arg.trim_prefix("--capture-dir=")
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		get_tree().quit(1)
		return
	set_physics_process(false)
	quality=2
	_apply_quality()
	if not _start_pcvr(true):
		get_tree().quit(1)
		return
	var count := 0
	_start_game()
	_capture_position(-3.85)
	_context()
	vr_stage.place_preview(-3.85)
	if await _capture_frame(output,"33_pcvr_gardiens_apercu.png"): count += 1
	_capture_position(1.6)
	_context()
	vr_stage.place_preview(1.6)
	if await _capture_frame(output, "07_pcvr_autel_apercu.png"): count += 1
	_capture_position(2.5)
	_interact()
	_capture_position(14.45)
	_echo()
	_context()
	vr_stage.place_preview(14.45)
	if await _capture_frame(output, "08_pcvr_steles_apercu.png"): count += 1
	for symbol in SOLUTION:
		_activate_rune(symbol)
	bridge.position.y = 0.0
	_update_hud()
	_capture_position(38.1)
	_set_weight_x(38.68)
	weight_attached = true
	figure.rotation.y = PI*0.73
	character_visual.push_pose()
	_message("Inès : Je dois aligner ce poids avec le socle gravé.")
	_context()
	vr_stage.place_preview(38.1)
	if await _capture_frame(output,"13_pcvr_contrepoids_apercu.png"): count += 1
	_lock_weight()
	_capture_position(GATE_CONSOLE_X)
	_interact()
	gate.position.y = 4.7
	_capture_position(43.2)
	_context()
	vr_stage.place_preview(43.2)
	if await _capture_frame(output, "09_pcvr_observatoire_apercu.png"): count += 1
	_capture_position(45.1)
	_interact()
	optics.tick(2.0)
	_capture_position(OPTICS.CLUE_X)
	_interact()
	for i in range(3):
		_capture_position(OPTICS.CONTROLS[i])
		for attempt in range(4):
			if optics.settings[i]==OPTICS.SOLUTION[i]: break
			_interact()
		if optics.settings[i]!=OPTICS.SOLUTION[i]:
			push_error("CAPTURE_ERROR: miroir non aligné")
			get_tree().quit(1)
			return
	optics.tick(2.0)
	_capture_position(56.5)
	_context()
	vr_stage.place_preview(56.5)
	if await _capture_frame(output,"17_pcvr_resonances_apercu.png"): count += 1
	# The real in-world journal board, not the flat UI.
	journal_index = 0
	_toggle_journal()
	vr_stage._update_board()
	if await _capture_frame(output,"18_pcvr_carnet_apercu.png"): count += 1
	_toggle_journal()
	_capture_position(OPTICS.FINAL_X)
	_interact()
	cavern.tick(3.0)
	_capture_position(CAVERN.CLUE_X)
	_interact()
	_capture_position(76.8)
	_context()
	vr_stage.place_preview(76.8)
	if await _capture_frame(output,"22_pcvr_citerne_apercu.png"): count += 1
	for valve in [0,0,1,0]:
		_capture_position(CAVERN.VALVE_A_X if valve==0 else CAVERN.VALVE_B_X)
		_interact()
	cavern.tick(3.0)
	_capture_position(85.1)
	_context()
	vr_stage.place_preview(85.1)
	if await _capture_frame(output,"28_pcvr_reflets_apercu.png"): count += 1
	print("VR_PREVIEWS_SAVED: %d/9" % count)
	get_tree().quit(0 if count == 9 else 1)

func _run_save_self_test() -> void:
	# A unique isolated file; never touches progress_v1.json used by players.
	var test_path := "user://progress_test_"+str(Time.get_ticks_usec())+".json"
	save_store = PROGRESS.new(test_path)
	save_enabled = true
	save_data = {}
	save_origin = "empty"
	_start_game()
	_capture_position(2.5)
	_interact()
	var first := save_store.load_progress()
	assert(first["origin"]=="primary" and first["data"]["stage"]==1)
	# Exercise the exact checkpoint restore, including all earlier gates,
	# notes and collision layers using a second validated generation.
	var advanced := {"schema":1,"stage":9,"optical_clue":true,"water_clue":true,"seconds":582,"respawns":4}
	assert(save_store.write_progress(advanced))
	var loaded := save_store.load_progress()
	assert(loaded["origin"]=="primary" and loaded["data"]==advanced)
	save_data = loaded["data"]
	_restore_progress(save_data)
	assert(crystal_found and bridge_open and weight_locked and door_open and observatory_heard and optics.solved)
	assert(memory_taken and cavern.solved and cavern.amount_a==3 and cavern.amount_b()==3)
	assert(cavern.entry_body.collision_layer==0 and cavern.crossing_body.collision_layer==0)
	assert(player.position.x==79.2 or absf(player.position.x-79.2)<0.001)
	assert(journal_entries.size()==10 and inscription_read and water_clue_read)
	assert(int(time_alive)==582 and respawns==4 and not completed)
	# Confirmation must not destroy the currently saved state.
	_show_menu("pause")
	_request_restart()
	assert(state=="restart_confirm")
	_request_restart()
	assert(state=="pause" and save_store.load_progress()["data"]["stage"]==9)
	# Corrupt the current generation; the previous known-good one survives.
	var bad := FileAccess.open(test_path,FileAccess.WRITE)
	assert(bad!=null)
	bad.store_string("truncated")
	bad.close()
	var recovery := save_store.load_progress()
	assert(recovery["origin"]=="backup" and recovery["data"]["stage"]==1)
	save_data = recovery["data"]
	_restore_progress(save_data)
	assert(crystal_found and not bridge_open and not cavern.enabled and player.position.x==3.0)
	# Unsupported or logically inconsistent save fields are rejected.
	var invalid := advanced.duplicate()
	invalid["stage"] = 0
	assert(not save_store.write_progress(invalid))
	assert(save_store.load_progress()["origin"]=="backup")
	assert(save_store.write_progress(advanced))
	assert(save_store.load_progress()["data"]["stage"]==9)
	for suffix in ["",".bak",".tmp",".bak.tmp"]:
		var path := ProjectSettings.globalize_path(test_path+suffix)
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	save_enabled = false
	print("SAVE_SELF_TEST_OK: sauvegarde vérifiée, reprise cohérente, copie de secours, refus du format invalide, confirmation, récupération")
	get_tree().quit()

# Offline six-face capture of the actual in-game cavern. Not a generated concept.
# This is a developer-only path, never writes game progress or launches XR.
func _bake_water_reflection() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("BAKE_ERROR: un rendu graphique est requis")
		get_tree().quit(1)
		return
	set_physics_process(false)
	quality=2
	_apply_quality()
	player.position=Vector3(85.1,0.08,0)
	cinema.refresh_zone(0.0,true)
	cinema.dust.hide()
	player.hide()
	cavern.water_surface.hide()
	cavern.lake_volume.hide()
	cavern.float_deck.hide()
	# Open both gates so the scene sees the real chamber around it.
	cavern.restore_solved()
	ruins.refresh_water()
	# Avoid suspended lake contact decals in the static room probe.
	for spec in ruins.cave_falls: spec["splash"].hide()
	var target_path:=ProjectSettings.globalize_path("res://assets/materials/cistern_reflection_atlas.png")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bake-output="): target_path=arg.trim_prefix("--bake-output=")
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(384,384)
	viewport.world_3d=get_viewport().world_3d
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var cam:=Camera3D.new()
	cam.fov=90.0
	cam.near=0.05
	cam.far=40.0
	viewport.add_child(cam)
	cam.current=true
	cam.position=Vector3(85.1,0.65,0.0)
	var directions: Array[Vector3]=[Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]
	var ups: Array[Vector3]=[Vector3.UP,Vector3.UP,Vector3.BACK,Vector3.FORWARD,Vector3.UP,Vector3.UP]
	var atlas:=Image.create_empty(1152,768,false,Image.FORMAT_RGBA8)
	for i in range(6):
		cam.look_at(cam.position+directions[i],ups[i])
		for frame in range(3):
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
		var face:=viewport.get_texture().get_image()
		if face.is_empty() or face.get_size()!=Vector2i(384,384):
			push_error("BAKE_ERROR: face invalide")
			get_tree().quit(1)
			return
		face.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(face,Rect2i(0,0,384,384),Vector2i(i%3,i/3)*384)
		print("REFLECTION_FACE_OK: ",i)
	var result:=atlas.save_png(target_path)
	print("REFLECTION_BAKE: ",target_path," / ",result)
	get_tree().quit(0 if result==OK else 1)
