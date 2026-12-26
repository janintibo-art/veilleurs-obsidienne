extends Node3D
## Chapter II. Two connected reservoirs share six units of water. The
## sluices move 2 and 3 units respectively; equal levels unlock the crossing.
## Actual basin meshes, float deck and collision gate track this state.

const ENTRY_X := 70.25
const CLUE_X := 72.55
const VALVE_A_X := 75.15
const VALVE_B_X := 78.25
const GATE_X := 80.55
const LEFT_SHORE := 81.0
const RIGHT_SHORE := 89.2
const FINAL_X := 96.2
const TOTAL := 6
const TARGET := 3
const BASIN_X := [75.4,78.5]

var game
var enabled := false
var solved := false
var amount_a := TOTAL
var entry: Node3D
var entry_body: StaticBody3D
var crossing_gate: Node3D
var crossing_body: StaticBody3D
var float_deck: Node3D
var basin_water: Array[MeshInstance3D] = []
var basin_labels: Array[Label3D] = []
var level_lamps: Array[Array] = []
var valves: Array[Node3D] = []
var water_surface: MeshInstance3D
var dark_rock: StandardMaterial3D
var rock: StandardMaterial3D
var moss: StandardMaterial3D
var water_mat: ShaderMaterial
var lamp_on: StandardMaterial3D
var lamp_off: StandardMaterial3D
var amber: StandardMaterial3D
var rng := RandomNumberGenerator.new()

func setup(owner_game: Node3D) -> void:
	game = owner_game
	rng.seed = 82193
	rock = game._stone_material(Color("#526a62"),4.6)
	dark_rock = game._stone_material(Color("#253a3a"),3.8)
	moss = game._material(Color("#4b7460"),0.94)
	lamp_on = game._material(Color("#8be8c7"),0.38,0.06,Color("#4df7c5"),1.15)
	lamp_off = game._material(Color("#273e40"),0.72)
	amber = game._material(Color("#d0a05a"),0.44,0.25,Color("#ffc276"),0.44)
	water_mat = _water_material()
	_build_cavern()
	_build_machine()
	reset()

func _water_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = sin(world_pos.x * 5.2 + world_pos.z * 3.8 + TIME * 1.25);
	float b = sin(world_pos.z * 8.3 - world_pos.x * 2.8 - TIME * 0.9);
	float wave = (a*b + 1.0) * 0.5;
	float stripe = smoothstep(0.82, 0.99, wave);
	ALBEDO = mix(vec3(0.025,0.23,0.28), vec3(0.20,0.64,0.58), stripe*0.68 + wave*0.25);
	ROUGHNESS = 0.33;
	METALLIC = 0.15;
	EMISSION = vec3(0.02,0.17,0.16)*wave;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

func _build_cavern() -> void:
	game._platform(70.3,LEFT_SHORE,0.0,4.4)
	game._platform(RIGHT_SHORE,98.8,0.0,4.4)
	# Massive dark cavern behind the pumps, with uneven natural rocks.
	game._box(self,Vector3(84.5,4.0,-9.6),Vector3(29.5,14.0,1.3),dark_rock)
	game._box(self,Vector3(84.5,-4.6,-4.0),Vector3(31.0,0.5,17.0),dark_rock)
	for i in range(23):
		var x := 70.5+i*1.27
		var height := rng.randf_range(3.2,8.5)
		var boulder: MeshInstance3D = game._sphere(self,Vector3(x,height*0.45-0.8,-7.2+rng.randf_range(-0.45,0.35)),Vector3(rng.randf_range(1.7,3.8),height,rng.randf_range(2.0,3.9)),dark_rock if i%3==0 else rock)
		boulder.rotation = Vector3(rng.randf_range(-0.25,0.25),rng.randf_range(0,TAU),rng.randf_range(-0.35,0.35))
	for i in range(16):
		var x := 70.7+i*1.76
		var length := rng.randf_range(1.0,3.1)
		var stal: MeshInstance3D = game._cylinder(self,Vector3(x,7.2-length*0.5,-3.6-rng.randf_range(0.0,3.0)),rng.randf_range(0.42,0.85),0.025,length,rock,7)
		stal.rotation.z = rng.randf_range(-0.13,0.13)
	# Stone walkways get dark mossy inlays and crystalline pockets.
	for i in range(17):
		var x := 70.9+i*1.65
		if x>LEFT_SHORE-0.3 and x<RIGHT_SHORE+0.3: continue
		var z := rng.randf_range(-1.95,-1.45)
		game._sphere(self,Vector3(x,0.07,z),Vector3(0.66,0.15,0.4),moss)
		for j in range(3):
			var crystal_angle := rng.randf_range(-0.26,0.26)
			var c: MeshInstance3D = game._cylinder(self,Vector3(x+(j-1)*0.14,0.20+0.04*j,z),0.015,0.075,0.36+0.09*j,lamp_on,5)
			c.rotation.z = crystal_angle
	for x in [71.8,76.8,80.1,90.4,95.7]:
		var light := OmniLight3D.new()
		light.position = Vector3(x,2.4,-1.8)
		light.light_color = Color("#58dabc")
		light.light_energy = 1.25
		light.omni_range = 5.5
		add_child(light)
		game._sphere(self,Vector3(x,2.4,-2.16),Vector3(0.20,0.32,0.22),lamp_on)
	# Warm ochre brackets and cold water differentiate the chapter.
	game._label3d("CITERNE DES VEILLEURS",Vector3(77.0,5.25,-2.25),Color("#c7e9d8"),32)
	game._box(self,Vector3(CLUE_X,0.66,-1.23),Vector3(0.82,1.32,0.75),rock)
	game._box(self,Vector3(CLUE_X,1.32,-1.23),Vector3(0.97,0.13,0.86),game.brass)
	game._rune(self,Vector3(CLUE_X,0.96,-0.83),1,game.brass,0.26)
	game._label3d("INSCRIPTION",Vector3(CLUE_X,1.77,-0.78),Color("#e9d6a8"),24)
	_make_gates()
	# Water below the gap. It is not a walkable surface.
	water_surface = game._box(self,Vector3((LEFT_SHORE+RIGHT_SHORE)*0.5,-1.75,0),Vector3(8.2,0.10,7.8),game.teal)
	water_surface.material_override = water_mat
	# Float with real solid collision. It aligns with the shores at equality.
	float_deck = Node3D.new()
	float_deck.name = "FloatingDeck"
	add_child(float_deck)
	float_deck.position = Vector3(85.1,-1.8,0)
	game._body_box(float_deck,Vector3(0,-0.13,0),Vector3(3.7,0.26,3.8))
	for i in range(5):
		game._box(float_deck,Vector3(-1.44+i*0.72,-0.08,0),Vector3(0.69,0.21,3.70),game.wood)
	for z in [-1.57,1.57]:
		game._box(float_deck,Vector3(0,0.025,z),Vector3(3.67,0.075,0.11),game.brass)
		game._cylinder(float_deck,Vector3(0,-0.32,z),0.33,0.33,3.45,game.obsidian,14).rotation.z = PI*0.5
	# Far-shore archive: weathered pedestal and original crescent-shaped key.
	game._box(self,Vector3(FINAL_X,0.28,-1.10),Vector3(1.48,0.56,1.28),rock)
	game._cylinder(self,Vector3(FINAL_X,0.82,-1.1),0.55,0.75,0.58,game.brass,12)
	game._torus(self,Vector3(FINAL_X,1.59,-1.00),0.65,0.055,lamp_on)
	game._torus(self,Vector3(FINAL_X+0.16,1.59,-0.98),0.39,0.045,game.brass)
	game._sphere(self,Vector3(FINAL_X,1.59,-0.95),Vector3(0.22,0.22,0.17),amber)
	game._label3d("ARCHIVE DU SILLAGE",Vector3(FINAL_X,2.45,-0.9),Color("#c7e9d8"),27)
	game._body_box(self,Vector3(98.72,2.2,0),Vector3(0.32,4.4,4.4))
	game._box(self,Vector3(98.72,2.2,0),Vector3(0.32,4.4,4.4),dark_rock)

func _make_gates() -> void:
	for i in range(2):
		var root := Node3D.new()
		add_child(root)
		root.position.x = ENTRY_X if i==0 else GATE_X
		var body: StaticBody3D = game._body_box(root,Vector3(0,2.0,0),Vector3(0.38,4.0,4.25))
		for row in range(5):
			game._box(root,Vector3(0,0.39+row*0.79,0),Vector3(0.35,0.74,4.15),dark_rock)
			game._box(root,Vector3(0,0.39+row*0.79,2.08),Vector3(0.40,0.13,0.13),game.brass)
		if i==0:
			entry = root
			entry_body = body
		else:
			crossing_gate = root
			crossing_body = body

func _build_machine() -> void:
	for i in range(2):
		var x: float = BASIN_X[i]
		game._box(self,Vector3(x,2.50,-2.64),Vector3(2.40,4.48,0.70),dark_rock)
		game._box(self,Vector3(x,2.50,-2.23),Vector3(2.11,4.14,0.13),game.obsidian)
		for side in [-1,1]:
			game._box(self,Vector3(x+side*1.12,2.50,-2.06),Vector3(0.15,4.20,0.20),game.brass)
		for y in [0.41,4.60]:
			game._box(self,Vector3(x,y,-2.06),Vector3(2.40,0.16,0.20),game.brass)
		var water := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.90,1.0,0.18)
		water.mesh = mesh
		water.material_override = water_mat
		add_child(water)
		water.position = Vector3(x,0.54,-2.03)
		basin_water.append(water)
		var lights: Array[MeshInstance3D] = []
		for unit in range(TOTAL):
			var y := 0.78+unit*0.60
			game._box(self,Vector3(x-0.22,y,-1.90),Vector3(1.42,0.025,0.05),game.brass)
			var lamp: MeshInstance3D = game._box(self,Vector3(x+0.89,y+0.18,-1.86),Vector3(0.16,0.29,0.09),lamp_off)
			lights.append(lamp)
		level_lamps.append(lights)
		basin_labels.append(game._label3d("",Vector3(x,4.92,-1.9),Color("#f0e2c6"),27))
		# Visible transfer valve and the unit capacity printed on its face.
		var vx := VALVE_A_X if i==0 else VALVE_B_X
		game._box(self,Vector3(vx,0.60,-0.84),Vector3(0.82,1.2,0.58),rock)
		game._box(self,Vector3(vx,1.20,-0.84),Vector3(0.96,0.14,0.72),game.brass)
		var wheel := Node3D.new()
		add_child(wheel)
		wheel.position = Vector3(vx,0.91,-0.45)
		game._torus(wheel,Vector3.ZERO,0.37,0.049,game.brass)
		for spoke in range(4):
			var bar: MeshInstance3D = game._box(wheel,Vector3(0,0,0.025),Vector3(0.62,0.055,0.065),game.brass)
			bar.rotation.z = spoke*PI/4.0
		game._sphere(wheel,Vector3(0,0,0.07),Vector3(0.15,0.15,0.10),amber)
		valves.append(wheel)
		game._label3d("A → B  /  2" if i==0 else "B → A  /  3",Vector3(vx,1.51,-0.32),Color("#f4d6a0"),25)
	# High connecting bronze pipe with an illuminated central coupling.
	game._box(self,Vector3((BASIN_X[0]+BASIN_X[1])*0.5,3.65,-1.98),Vector3(0.78,0.20,0.20),game.brass)
	game._torus(self,Vector3(76.95,3.65,-1.84),0.25,0.04,game.brass)

func amount_b() -> int:
	return TOTAL-amount_a

# Pure transition used by gameplay and exhaustive tests. Invalid transfer
# leaves the level unchanged: no spilling or manufacturing water.
func transfer_value(a: int, valve: int) -> int:
	if valve==0 and a>=2: return a-2
	if valve==1 and TOTAL-a>=3: return a+3
	return a

func nearest_valve(x: float, y: float) -> int:
	if y>0.6: return -1
	if absf(x-VALVE_A_X)<0.90: return 0
	if absf(x-VALVE_B_X)<0.90: return 1
	return -1

func _update_levels(immediate: bool = false, delta: float = 0.0) -> void:
	for i in range(2):
		var level := amount_a if i==0 else amount_b()
		var height := maxf(0.012,level*0.60)
		var water := basin_water[i]
		water.scale.y = height if immediate else move_toward(water.scale.y,height,delta*2.7)
		water.position.y = 0.56+water.scale.y*0.5
		water.visible = water.scale.y>0.035
	var target_y := float(amount_a-TARGET)*0.57
	float_deck.position.y = target_y if immediate else move_toward(float_deck.position.y,target_y,delta*1.8)
	water_surface.position.y = float_deck.position.y-0.48

func _refresh_indicators() -> void:
	for i in range(2):
		var level := amount_a if i==0 else amount_b()
		basin_labels[i].text = ("BASSIN A   " if i==0 else "BASSIN B   ") + "%d / %d" % [level,TOTAL]
		for j in range(TOTAL):
			level_lamps[i][j].material_override = lamp_on if j<level else lamp_off

func reset() -> void:
	enabled = false
	solved = false
	amount_a = TOTAL
	entry.position.y = 0.0
	entry_body.collision_layer = 1
	crossing_gate.position.y = 0.0
	crossing_body.collision_layer = 1
	for wheel in valves: wheel.rotation.z = 0
	_refresh_indicators()
	_update_levels(true)

func activate() -> void:
	enabled = true

func operate(index: int) -> bool:
	if not enabled or solved or index<0 or index>1: return false
	var next := transfer_value(amount_a,index)
	if next==amount_a: return false
	amount_a = next
	valves[index].rotation.z += PI/2.0
	solved = amount_a==TARGET
	_refresh_indicators()
	return true

func restore_solved() -> void:
	enabled = true
	solved = true
	amount_a = TARGET
	_refresh_indicators()
	_update_levels(true)
	tick(3.0)

func tick(delta: float) -> void:
	_update_levels(false,delta)
	if enabled:
		entry.position.y = move_toward(entry.position.y,4.7,delta*3.0)
		if entry.position.y>=4.2: entry_body.collision_layer = 0
	# Do not release the player until the floating deck is level.
	if solved and absf(float_deck.position.y)<0.05:
		crossing_gate.position.y = move_toward(crossing_gate.position.y,4.7,delta*2.7)
		if crossing_gate.position.y>=4.2: crossing_body.collision_layer = 0
