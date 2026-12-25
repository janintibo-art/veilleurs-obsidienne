extends Node3D
## Vertical slice: real 3D environment with plane-constrained controls.

const FLOOR_Y := 0.0
const START := Vector3(-2, 0.08, 0)
const MID := Vector3(15, 0.08, 0)
const END := Vector3(34, 0.08, 0)
const WALK_SPEED := 4.8
const JUMP_SPEED := 9.0
const GRAVITY := 22.0
const SYMBOLS := ["LUNE", "OEIL", "SOLEIL"]
const SOLUTION := [2, 0, 1]
const SETTINGS_FILE := "user://settings.cfg"
const VR_STAGE = preload("res://scripts/vr_stage.gd")

var player: CharacterBody3D
var figure: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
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
var stone: ShaderMaterial
var stone_dark: ShaderMaterial
var sand: ShaderMaterial
var brass: StandardMaterial3D
var obsidian: StandardMaterial3D
var teal: StandardMaterial3D
var wood: StandardMaterial3D
var rng := RandomNumberGenerator.new()
var vr_stage: VR_STAGE

func _ready() -> void:
	rng.seed = 10942
	_setup_input()
	_load_settings()
	_make_materials()
	_make_environment()
	_make_level()
	_make_player()
	_make_camera()
	_make_ui()
	_apply_quality()
	_reset_game()
	_show_menu("menu")
	var args := OS.get_cmdline_user_args()
	if "--self-test" in args:
		call_deferred("_run_self_test")
	elif "--vr-self-test" in args:
		call_deferred("_run_vr_self_test")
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
	return true

func _setup_input() -> void:
	_bind("move_left", [KEY_A, KEY_Q, KEY_LEFT], JOY_BUTTON_DPAD_LEFT)
	_bind("move_right", [KEY_D, KEY_RIGHT], JOY_BUTTON_DPAD_RIGHT)
	_bind("jump", [KEY_SPACE, KEY_UP, KEY_Z, KEY_W], JOY_BUTTON_A)
	_bind("interact", [KEY_E, KEY_ENTER], JOY_BUTTON_X)
	_bind("echo", [KEY_R], JOY_BUTTON_Y)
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

func _stone_material(base: Color, scale: float) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode diffuse_burley;
uniform vec4 base_color : source_color;
uniform float detail_scale = 3.0;
varying vec3 world_pos;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1,311.7,74.7)))*43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 p = world_pos * detail_scale;
	float n = noise(p)*0.43 + noise(p*3.1)*0.29 + noise(p*12.7)*0.18 + noise(p*35.8)*0.10;
	float vein = smoothstep(0.66, 0.76, noise(p*0.8+vec3(noise(p*2.0)*2.1)));
	ALBEDO = base_color.rgb * (0.53 + n*0.85) + vec3(0.045,0.041,0.029)*vein;
	ROUGHNESS = 0.72 + n*0.25;
}
"""
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("detail_scale", scale)
	return m

func _make_materials() -> void:
	stone = _stone_material(Color("#827766"), 2.8)
	stone_dark = _stone_material(Color("#34433f"), 3.7)
	sand = _stone_material(Color("#ad9473"), 5.2)
	brass = _material(Color("#a78242"), 0.38, 0.74)
	obsidian = _material(Color("#243138"), 0.25, 0.45)
	teal = _material(Color("#226d72"), 0.4, 0.44)
	wood = _material(Color("#503d2c"), 0.86)
	shine = _material(Color("#f4bc67"), 0.3, 0.2, Color("#f9a943"), 1.25)
	glyph_active = _material(Color("#8bf4d1"), 0.28, 0.3, Color("#5affc7"), 1.25)

func _make_environment() -> void:
	environment = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#111c23")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a3b2bb")
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.fog_enabled = true
	env.fog_light_color = Color("#344551")
	env.fog_density = 0.008
	environment.environment = env
	add_child(environment)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -34, -12)
	sun.light_color = Color("#ffdeae")
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 155, 15)
	fill.light_color = Color("#76c9ce")
	fill.light_energy = 0.28
	add_child(fill)

func _box(parent: Node3D, loc: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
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
		_box(self, Vector3(x, top-0.09, 0), Vector3(tile_width-0.022, 0.18, depth-0.03), stone)
		_box(self, Vector3(x, top-0.35, 2.22), Vector3(tile_width-0.06, 0.19, 0.15), brass)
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

func _torch(x: float, z: float, height: float) -> void:
	_box(self,Vector3(x,height-0.45,z),Vector3(0.16,0.9,0.17),brass)
	_cylinder(self,Vector3(x,height,z),0.24,0.11,0.32,obsidian,10)
	_sphere(self,Vector3(x,height+0.26,z),Vector3(0.28,0.64,0.29),shine)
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
	_platform(5.2, 7.7, 0.95, 2.9)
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
	crystal = _sphere(self,Vector3(2.5,1.57,-1.45),Vector3(0.42,0.75,0.42),glyph_active)
	_torus(self,Vector3(2.5,1.46,-1.45),0.62,0.026,brass)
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
	_box(self,Vector3(39.1,0.6,-1.5),Vector3(0.98,1.2,0.9),stone_dark)
	_rune(self,Vector3(39.1,1.01,-1.01),2,shine,0.35)
	# Central observatory sculpture beyond gate.
	_cylinder(self,Vector3(45.1,0.25,-0.5),1.3,1.6,0.5,stone,22)
	_torus(self,Vector3(45.1,2.15,-0.55),1.55,0.13,brass)
	_torus(self,Vector3(45.1,2.15,-0.50),1.17,0.045,glyph_active)
	_sphere(self,Vector3(45.1,2.15,-0.47),Vector3(0.86,0.86,0.86),teal)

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
	var jacket := _material(Color("#36545b"),0.84)
	var trousers := _material(Color("#393d38"),0.9)
	var leather := _material(Color("#543a25"),0.8)
	var skin := _material(Color("#d4a681"),0.68)
	var hair := _material(Color("#38281f"),0.78)
	_sphere(figure,Vector3(0,1.13,0),Vector3(0.5,0.63,0.35),jacket)
	_box(figure,Vector3(0,0.83,0),Vector3(0.38,0.16,0.31),leather)
	_sphere(figure,Vector3(0,1.64,0),Vector3(0.3,0.36,0.29),skin)
	_sphere(figure,Vector3(-0.02,1.75,-0.025),Vector3(0.32,0.23,0.32),hair)
	_sphere(figure,Vector3(-0.14,1.52,-0.07),Vector3(0.16,0.4,0.17),hair)
	_sphere(figure,Vector3(-0.11,1.17,-0.26),Vector3(0.42,0.61,0.22),leather)
	_box(figure,Vector3(0,1.18,0.19),Vector3(0.14,0.18,0.07),brass)
	for s in [-1,1]:
		var leg := Node3D.new()
		figure.add_child(leg)
		leg.position = Vector3(s*0.13,0.87,0)
		_cylinder(leg,Vector3(0,-0.29,0),0.106,0.089,0.57,trousers,10)
		_box(leg,Vector3(0,-0.68,0.05),Vector3(0.2,0.25,0.32),leather)
		legs.append(leg)
		var arm := Node3D.new()
		figure.add_child(arm)
		arm.position = Vector3(s*0.27,1.38,0)
		_cylinder(arm,Vector3(0,-0.23,0),0.086,0.066,0.44,jacket,10)
		_sphere(arm,Vector3(0,-0.49,0),Vector3(0.13,0.18,0.14),skin)
		arms.append(arm)
	key_light = OmniLight3D.new()
	key_light.position = Vector3(0,2.5,2.0)
	key_light.light_color = Color("#ffdfb4")
	key_light.omni_range = 4.8
	key_light.light_energy = 0.7
	player.add_child(key_light)
	figure.rotation.y = PI/2

func _make_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 7.8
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
	var chapter := _make_label("LES VEILLEURS D’OBSIDIENNE  /  PROLOGUE",20,Color("#d4ad6c"))
	box.add_child(chapter)
	mission_label = _make_label("",27)
	box.add_child(mission_label)
	mode_label = _make_label("",19,Color("#a8d1c5"))
	box.add_child(mode_label)
	var pause_btn := _button("Ⅱ  Pause",func(): _show_menu("pause"))
	hud.add_child(pause_btn)
	pause_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.offset_left = -192
	pause_btn.offset_right = -28
	pause_btn.offset_top = 28
	pause_btn.offset_bottom = 90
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
	menu_box.add_child(_button("Recommencer",func(): _reset_game(); _start_game()))
	quality_btn = _button("",_cycle_quality)
	menu_box.add_child(quality_btn)
	touch_btn = _button("",func(): touch_enabled = not touch_enabled; _save_settings(); _refresh_settings())
	menu_box.add_child(touch_btn)
	fullscreen_btn = _button("Plein écran / Fenêtre",_toggle_fullscreen)
	menu_box.add_child(fullscreen_btn)
	fullscreen_btn.visible = not OS.has_feature("mobile")
	var help := _make_label("PC : Q/D ou flèches · Espace : saut · E : agir · R : écho\nManette : stick · A : saut · X : agir · Y : écho",18,Color("#b4c6bd"))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_box.add_child(help)
	_refresh_settings()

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

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display","quality",quality)
	cfg.set_value("input","touch",touch_enabled)
	cfg.save(SETTINGS_FILE)

func _apply_quality() -> void:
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
	sun.shadow_enabled = quality > 0
	if is_instance_valid(quality_btn):
		_refresh_settings()

func _refresh_settings() -> void:
	if not is_instance_valid(quality_btn): return
	quality_btn.text = "Graphismes : " + ["Performance","Équilibré","Ultra"][quality]
	touch_btn.text = "Commandes tactiles : " + ("activées" if touch_enabled else "désactivées")
	touch_layer.visible = touch_enabled and state == "playing"

func _cycle_quality() -> void:
	quality = (quality+1)%3
	_apply_quality()
	_save_settings()

func _toggle_fullscreen() -> void:
	if OS.has_feature("mobile"): return
	var mode := DisplayServer.window_get_mode()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _reset_game() -> void:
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
	camera.position.x = START.x+2.0
	echo_panel.hide()
	story_label.text = ""
	context_label.text = ""
	hint_time = 0
	_update_hud()

func _show_menu(which: String) -> void:
	if state == "complete" and which != "menu": return
	state = which
	overlay.show()
	touch_held["left"] = false
	touch_held["right"] = false
	touch_jump = false
	touch_action = false
	touch_echo = false
	touch_layer.hide()
	if which == "pause":
		title_label.text = "PAUSE"
		subtitle_label.text = "Le temple attend."
		continue_btn.text = "Reprendre"
	elif which == "complete":
		title_label.text = "LE SIGNAL S’EST ÉVEILLÉ"
		subtitle_label.text = "Prologue terminé  •  %d s  •  %d reprises\nUn message portant ta propre voix vient de l’observatoire." % [int(time_alive),respawns]
		continue_btn.text = "Rejouer"
	else:
		title_label.text = "LES VEILLEURS\nD’OBSIDIENNE"
		subtitle_label.text = "Une voix du futur murmure sous la pierre."
		continue_btn.text = "Jouer au prologue"

func _continue_game() -> void:
	if state == "complete": _reset_game()
	_start_game()

func _start_game() -> void:
	state = "playing"
	overlay.hide()
	_refresh_settings()
	if not crystal_found:
		_message("Inès : Le signal venait d’ici. Quelque chose m’appelle sous ces ruines.",5.5)

func _message(txt: String, duration := 4.0) -> void:
	story_label.text = txt
	hint_time = duration

func _update_hud() -> void:
	if not is_instance_valid(mission_label): return
	if completed:
		mission_label.text = "Prologue terminé"
	elif not crystal_found:
		mission_label.text = "Examiner la relique"
	elif not bridge_open:
		mission_label.text = "Décoder l’écho et éveiller les trois stèles"
	elif not door_open:
		mission_label.text = "Traverser les pièges et ouvrir l’observatoire"
	else:
		mission_label.text = "Rejoindre le cœur de l’observatoire"
	mode_label.text = "Relique : %s  ·  Stèles : %d / 3  ·  Reprises : %d" % ["trouvée" if crystal_found else "à trouver",sequence.size(),respawns]

func _nearest_rune() -> int:
	for i in range(press_positions.size()):
		if absf(player.position.x-press_positions[i].x) < 0.95 and player.position.y < 1.35:
			return i
	return -1

func _context() -> void:
	if not crystal_found and absf(player.position.x-2.5) < 1.45:
		context_label.text = "AGIR / E — Examiner la relique"
	elif _nearest_rune() >= 0 and not bridge_open:
		context_label.text = "AGIR / E — Activer : " + SYMBOLS[_nearest_rune()]
	elif absf(player.position.x-39.1) < 1.5 and not door_open:
		context_label.text = "AGIR / E — Ouvrir le mécanisme"
	elif door_open and absf(player.position.x-45.1) < 1.6:
		context_label.text = "AGIR / E — Écouter l’observatoire"
	else:
		context_label.text = "" if not crystal_found else ("ÉCHO / R — Interroger la relique" if not bridge_open else "")

func _interact() -> void:
	if not crystal_found and absf(player.position.x-2.5) < 1.45:
		crystal_found = true
		crystal.hide()
		_message("Une inscription apparaît : « Ce qui fut soleil devient lune, puis regard. »",5)
	elif _nearest_rune() >= 0 and not bridge_open:
		if not crystal_found:
			_message("Il manque une source d’énergie. Retourne à l’autel.")
		else:
			_activate_rune(_nearest_rune())
	elif absf(player.position.x-39.1) < 1.5 and not door_open:
		if bridge_open:
			door_open = true
			gate_body.collision_layer = 0
			_message("Le mécanisme se déverrouille.")
	elif door_open and absf(player.position.x-45.1) < 1.6:
		completed = true
		_update_hud()
		_show_menu("complete")
	_update_hud()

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
	if bridge_open: echo_label.text = "Écho stabilisé. L’observatoire est proche."

func _respawn() -> void:
	respawns += 1
	player.position = checkpoint
	player.velocity = Vector3.ZERO
	_message("Inès reprend son souffle au dernier repère.",2.5)
	_update_hud()

func _physics_process(delta: float) -> void:
	elapsed += delta
	if is_instance_valid(crystal):
		crystal.position.y = 1.57+sin(elapsed*2.2)*0.13
	for i in range(torch_lights.size()):
		torch_lights[i].light_energy = 1.2+sin(elapsed*4.3+i*1.4)*0.16
	var xr_input := {"move":0.0, "jump":false, "interact":false, "echo":false, "pause":false}
	if is_instance_valid(vr_stage):
		xr_input = vr_stage.poll_input()
	if state == "pause" and (Input.is_action_just_pressed("pause_game") or xr_input["pause"] or xr_input["jump"]):
		_start_game()
		return
	if state != "playing":
		if is_instance_valid(vr_stage):
			if xr_input["jump"]:
				_continue_game()
			elif state == "pause" and xr_input["interact"]:
				_reset_game()
				_start_game()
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
	player.velocity.x = move_toward(player.velocity.x,move*WALK_SPEED,delta*25.0)
	player.velocity.z = 0
	if not player.is_on_floor(): player.velocity.y -= GRAVITY*delta
	elif jump: player.velocity.y = JUMP_SPEED
	player.move_and_slide()
	player.position.z = 0.0
	player.position.x = maxf(player.position.x,-8.25)
	if player.position.y < -3.4:
		_respawn()
	if player.position.x > 10.8 and player.position.x < 20.7 and player.is_on_floor():
		checkpoint = MID
	if player.position.x > 28.7 and player.position.x < 30.6 and player.is_on_floor():
		checkpoint = Vector3(29.5,0.08,0)
	if player.position.x > 37.2 and player.position.x < 39.9 and player.is_on_floor():
		checkpoint = Vector3(37.5,0.08,0)
	if absf(move) > 0.05: facing = signf(move)
	figure.rotation.y = lerp_angle(figure.rotation.y,PI/2*facing,delta*13.0)
	var stride := sin(elapsed*11.0)*0.58*absf(move) if player.is_on_floor() else 0.25
	for i in range(2):
		legs[i].rotation.x = stride*(1 if i == 0 else -1)
		arms[i].rotation.x = -stride*(1 if i == 0 else -1)*0.8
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
	camera.position.x = lerpf(camera.position.x,clampf(player.position.x+facing*1.9,-3.3,44.0),delta*4.0)
	camera.position.y = lerpf(camera.position.y,3.65+maxf(player.position.y,0)*0.25,delta*3.5)
	if hint_time > 0:
		hint_time -= delta
		if hint_time <= 0: story_label.text = ""
	_context()
	if act: _interact()
	if echo: _echo()

func _run_self_test() -> void:
	# Runs after scene initialization in CI. A real device test is still required.
	_start_game()
	assert(state == "playing")
	# Let the capsule settle, verify floor, movement, and a real physics jump.
	for frame in range(12): await get_tree().physics_frame
	assert(player.is_on_floor())
	var initial_x := player.position.x
	Input.action_press("move_right")
	for frame in range(18): await get_tree().physics_frame
	Input.action_release("move_right")
	assert(player.position.x > initial_x + 0.6)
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
	_activate_rune(0)
	assert(sequence.is_empty())
	for i in SOLUTION: _activate_rune(i)
	assert(bridge_open and bridge_body.collision_layer == 1)
	for frame in range(36): await get_tree().physics_frame
	player.position = Vector3(24.5,0.3,0)
	player.velocity = Vector3.ZERO
	for frame in range(20): await get_tree().physics_frame
	assert(player.is_on_floor() and player.position.y > -0.5)
	player.position = Vector3(39.1,0.1,0)
	player.velocity = Vector3.ZERO
	_interact()
	assert(door_open and gate_body.collision_layer == 0)
	player.position = Vector3(45.1,0.1,0)
	_interact()
	assert(completed and state == "complete")
	_reset_game()
	assert(not completed and not bridge_open and not crystal_found)
	print("SELF_TEST_OK: sol, mouvement, saut tactile, relique, echo, mauvais ordre, séquence, collision passerelle, porte, fin, reset")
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
	if await _capture_frame(output, "01_menu.png"): count += 1
	_start_game()
	_capture_position(1.6)
	_context()
	if await _capture_frame(output, "02_autel.png"): count += 1
	_capture_position(2.5)
	_interact()
	_capture_position(14.45)
	_echo()
	_context()
	if await _capture_frame(output, "03_steles_et_echo.png"): count += 1
	for symbol in SOLUTION:
		_activate_rune(symbol)
	bridge.position.y = 0.0
	_update_hud()
	_capture_position(23.3)
	_context()
	if await _capture_frame(output, "04_passerelle.png"): count += 1
	_capture_position(30.7)
	for hazard in hazards:
		hazard.position.y = 0.03
	_context()
	if await _capture_frame(output, "05_pieges.png"): count += 1
	_capture_position(39.1)
	_interact()
	gate.position.y = 4.7
	_capture_position(43.2)
	_context()
	if await _capture_frame(output, "06_observatoire.png"): count += 1
	print("SCREENSHOTS_SAVED: %d/6" % count)
	get_tree().quit(0 if count == 6 else 1)

func _capture_position(x: float, y: float = 0.08) -> void:
	player.position = Vector3(x,y,0)
	player.velocity = Vector3.ZERO
	figure.rotation.y = PI/2
	camera.position.x = clampf(x+1.9,-3.3,44.0)
	camera.position.y = 3.65 + maxf(y,0)*0.25

func _capture_frame(folder: String, filename: String) -> bool:
	# Two completed frames ensure transform and CanvasLayer changes are drawn.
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
	if not _start_pcvr(true):
		get_tree().quit(1)
		return
	var count := 0
	_start_game()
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
	_capture_position(39.1)
	_interact()
	gate.position.y = 4.7
	_capture_position(43.2)
	_context()
	vr_stage.place_preview(43.2)
	if await _capture_frame(output, "09_pcvr_observatoire_apercu.png"): count += 1
	print("VR_PREVIEWS_SAVED: %d/3" % count)
	get_tree().quit(0 if count == 3 else 1)
