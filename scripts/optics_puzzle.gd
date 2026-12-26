extends Node3D
## Discrete, deterministic optical simulation in the room's XY plane.
## Each mirror has a real visible angle and reflects the actual incoming ray.
## The receiver accepts a ray from above; direct horizontal shortcuts fail.

const ENTRY_X := 47.6
const EXIT_X := 64.8
const CLUE_X := 50.15
const FINAL_X := 68.1
const RAY_Z := -1.72
const SOURCE := Vector2(51.3,1.52)
const RECEIVER := Vector2(60.0,1.52)
const MIRRORS := [Vector2(54.0,1.52),Vector2(54.0,3.55),Vector2(60.0,3.55)]
const CONTROLS := [53.2,56.35,59.35]
const ANGLES := [0.0,45.0,90.0,135.0]
const INITIAL := [2,0,1]
const SOLUTION := [1,1,3]
const ANGLE_NAMES := ["horizontale","montante","verticale","descendante"]
const MIRROR_NAMES := ["I","II","III"]

var game
var enabled := false
var solved := false
var settings: Array[int] = [2,0,1]
var mirror_discs: Array[Node3D] = []
var control_discs: Array[Node3D] = []
var angle_labels: Array[Label3D] = []
var beams: Array[MeshInstance3D] = []
var entry_gate: Node3D
var exit_gate: Node3D
var entry_body: StaticBody3D
var exit_body: StaticBody3D
var receiver_core: MeshInstance3D
var receiver_light: OmniLight3D
var source_core: MeshInstance3D
var inactive_mat: StandardMaterial3D
var beam_mat: StandardMaterial3D
var solved_mat: StandardMaterial3D
var frame_mat: StandardMaterial3D
var dark_mat: StandardMaterial3D
var silver: StandardMaterial3D
var amber_mat: StandardMaterial3D
var trace: Dictionary = {}

func setup(owner_game: Node3D) -> void:
	game = owner_game
	frame_mat = game._stone_material(Color("#536f79"),3.4)
	dark_mat = game._stone_material(Color("#273743"),3.8)
	silver = game._material(Color("#c2d5cb"),0.19,0.65)
	amber_mat = game._material(Color("#f7b76a"),0.45,0.1,Color("#ffac53"),0.8)
	inactive_mat = game._material(Color("#31515b"),0.65,0.12)
	beam_mat = _luminous(Color("#ffb35e"))
	solved_mat = _luminous(Color("#78f8e0"))
	_build_hall()
	_build_puzzle()
	reset()

func _luminous(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 1.15
	return m

func _build_hall() -> void:
	game._platform(48.0,70.3,0.0,4.4)
	# Cool blue stone sets this laboratory apart from the older temple.
	game._box(self,Vector3(59.3,2.7,-8.6),Vector3(24.8,9.3,0.8),dark_mat)
	game._box(self,Vector3(59.3,-4.8,-7),Vector3(25.0,0.30,22.0),dark_mat)
	for x in [49.0,63.9,69.2]:
		game._column(x,-3.15,5.75,self)
	for i in range(10):
		var x := 48.8+i*2.35
		for row in range(4):
			game._box(self,Vector3(x+float(row%2)*0.20,0.75+row*1.52,-6.5),
				Vector3(2.26,1.43,0.46),frame_mat)
		game._box(self,Vector3(x,6.65,-6.2),Vector3(2.22,0.17,0.73),game.brass)
	# Recessed floor inlays are decoration, not collision.
	for i in range(10):
		var x := 49.0+i*2.05
		for z in [-1.76,1.76]:
			var tile: MeshInstance3D = game._box(self,Vector3(x,0.017,z),Vector3(0.39,0.034,0.39),game.teal)
			tile.rotation.y = PI*0.25
	# Huge brass frame and recessed optical board.
	game._box(self,Vector3(56.7,2.65,-2.62),Vector3(12.6,4.99,0.77),dark_mat)
	game._box(self,Vector3(56.7,2.65,-2.17),Vector3(12.05,4.52,0.12),game.obsidian)
	for y in [0.34,4.96]:
		game._box(self,Vector3(56.7,y,-1.99),Vector3(12.52,0.17,0.22),game.brass)
	for x in [50.5,62.9]:
		game._box(self,Vector3(x,2.65,-1.99),Vector3(0.18,4.51,0.22),game.brass)
	for i in range(13):
		var x := 50.7+i
		game._box(self,Vector3(x,2.63,-2.064),Vector3(0.015,4.49,0.024),frame_mat)
	for i in range(5):
		var y := 0.62+i*0.99
		game._box(self,Vector3(56.7,y,-2.064),Vector3(11.9,0.014,0.024),frame_mat)
	for p in [Vector2(52.4,3.9),Vector2(58.1,2.55),Vector2(61.6,4.46)]:
		game._torus(self,Vector3(p.x,p.y,-2.035),0.25,0.027,game.brass)
		game._sphere(self,Vector3(p.x,p.y,-2.02),Vector3(0.08,0.08,0.04),game.teal)
	game._label3d("CHAMBRE DES RÉSONANCES",Vector3(56.7,5.48,-1.85),Color("#c1eee0"),32)
	# The clue is an examinable stele with its own engraved glyph.
	game._box(self,Vector3(CLUE_X,0.71,-1.35),Vector3(0.81,1.42,0.70),frame_mat)
	game._box(self,Vector3(CLUE_X,1.42,-1.35),Vector3(0.94,0.13,0.82),game.brass)
	game._rune(self,Vector3(CLUE_X,1.02,-0.98),0,game.brass,0.25)
	game._label3d("INSCRIPTION",Vector3(CLUE_X,1.82,-0.95),Color("#efd6a2"),24)
	_make_gates()
	# Final chamber: an original star-map and suspended crystalline core.
	game._box(self,Vector3(FINAL_X,2.44,-3.45),Vector3(4.6,4.82,0.40),dark_mat)
	for radius in [1.73,1.35,0.98]:
		game._torus(self,Vector3(FINAL_X,2.36,-2.97),radius,0.034,game.brass)
	for i in range(12):
		var a := i*TAU/12
		var r := 1.39 if i%2==0 else 0.94
		game._sphere(self,Vector3(FINAL_X+cos(a)*r,2.36+sin(a)*r,-2.88),
			Vector3(0.13,0.13,0.10),solved_mat if i%2==0 else silver)
		var bar: MeshInstance3D = game._box(self,Vector3(FINAL_X+cos(a)*1.57,2.36+sin(a)*1.57,-2.93),Vector3(0.24,0.035,0.04),game.brass)
		bar.rotation.z = a
	game._cylinder(self,Vector3(FINAL_X,0.34,-0.95),0.61,0.86,0.68,frame_mat,16)
	game._torus(self,Vector3(FINAL_X,1.44,-0.95),0.60,0.045,game.brass)
	game._cylinder(self,Vector3(FINAL_X,1.63,-0.94),0.02,0.24,0.46,solved_mat,6)
	game._cylinder(self,Vector3(FINAL_X,1.21,-0.94),0.24,0.02,0.38,solved_mat,6)
	game._label3d("CŒUR DE MÉMOIRE",Vector3(FINAL_X,2.17,-0.84),Color("#a1fce5"),26)
	for x in [49.0,56.8,63.9,68.1]:
		var light := OmniLight3D.new()
		light.position = Vector3(x,3.2,0.5)
		light.light_color = Color("#82d5d5")
		light.light_energy = 0.83
		light.omni_range = 5.2
		add_child(light)
		game._sphere(self,Vector3(x,4.85,-1.99),Vector3(0.24,0.24,0.24),solved_mat)

func _make_gates() -> void:
	for i in range(2):
		var root := Node3D.new()
		root.name = "MemoryEntry" if i==0 else "MemoryExit"
		add_child(root)
		root.position.x = ENTRY_X if i==0 else EXIT_X
		var body: StaticBody3D = game._body_box(root,Vector3(0,2.10,0),Vector3(0.36,4.20,4.30))
		for row in range(6):
			game._box(root,Vector3(0,0.35+row*0.70,0),Vector3(0.34,0.65,4.20),game.obsidian)
			game._box(root,Vector3(0,0.35+row*0.70,2.11),Vector3(0.41,0.10,0.065),game.brass)
		if i==0:
			entry_gate = root
			entry_body = body
		else:
			exit_gate = root
			exit_body = body

func _build_puzzle() -> void:
	# Projection relay has visible angled mirror strips and matching dials
	# below, on the ordinary player interaction plane.
	source_core = game._sphere(self,Vector3(SOURCE.x,SOURCE.y,RAY_Z),Vector3(0.36,0.36,0.23),inactive_mat)
	game._torus(self,Vector3(SOURCE.x,SOURCE.y,RAY_Z-0.01),0.36,0.045,game.brass)
	game._label3d("SOURCE",Vector3(SOURCE.x,SOURCE.y+0.60,RAY_Z+0.07),Color("#f9d1a1"),22)
	receiver_core = game._sphere(self,Vector3(RECEIVER.x,RECEIVER.y,RAY_Z),Vector3(0.45,0.45,0.24),inactive_mat)
	game._torus(self,Vector3(RECEIVER.x,RECEIVER.y,RAY_Z-0.02),0.43,0.060,game.brass)
	game._label3d("RÉCEPTEUR ↓",Vector3(RECEIVER.x+0.14,RECEIVER.y+0.68,RAY_Z+0.05),Color("#a1fce5"),22)
	receiver_light = OmniLight3D.new()
	receiver_light.position = Vector3(RECEIVER.x,RECEIVER.y,RAY_Z+0.35)
	receiver_light.light_color = Color("#67f8d7")
	receiver_light.omni_range = 2.4
	receiver_light.light_energy = 1.0
	add_child(receiver_light)
	for i in range(3):
		var p: Vector2 = MIRRORS[i]
		var loc := Vector3(p.x,p.y,RAY_Z)
		game._torus(self,loc-Vector3(0,0,0.11),0.50,0.043,game.brass)
		game._torus(self,loc-Vector3(0,0,0.12),0.41,0.015,frame_mat)
		for a in [0.0,PI*0.5,PI,PI*1.5]:
			game._sphere(self,loc+Vector3(cos(a)*0.53,sin(a)*0.53,-0.09),Vector3(0.07,0.07,0.05),silver)
		var disc := Node3D.new()
		add_child(disc)
		disc.position = loc
		game._box(disc,Vector3.ZERO,Vector3(0.91,0.12,0.07),silver)
		game._box(disc,Vector3(0,0,0.042),Vector3(0.75,0.027,0.015),solved_mat)
		mirror_discs.append(disc)
		game._label3d(MIRROR_NAMES[i],loc+Vector3(-0.65,0.48,0.05),Color("#efd6a2"),24)
		var x: float = CONTROLS[i]
		game._box(self,Vector3(x,0.51,-0.96),Vector3(0.80,1.02,0.62),frame_mat)
		game._box(self,Vector3(x,1.04,-0.96),Vector3(0.95,0.14,0.75),game.brass)
		var dial := Node3D.new()
		add_child(dial)
		dial.position = Vector3(x,0.83,-0.60)
		game._torus(dial,Vector3.ZERO,0.28,0.027,game.brass)
		var pointer: Node3D = game._box(dial,Vector3(0,0,0.08),Vector3(0.40,0.060,0.045),silver)
		control_discs.append(pointer)
		angle_labels.append(game._label3d(MIRROR_NAMES[i],Vector3(x,1.33,-0.57),Color("#efd6a2"),24))
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.036
	mesh.bottom_radius = 0.036
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 0
	for i in range(12):
		var beam := MeshInstance3D.new()
		beam.mesh = mesh
		beam.material_override = beam_mat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
		beams.append(beam)
		beam.hide()

func compute_trace(orientations: Array[int]) -> Dictionary:
	var segments: Array[Vector4] = []
	var visited: Array[int] = []
	var origin := SOURCE
	var direction := Vector2.RIGHT
	var received := false
	var seen := {}
	var points: Array[Vector2] = [MIRRORS[0],MIRRORS[1],MIRRORS[2],RECEIVER,SOURCE]
	for step in range(12):
		var boundary := (63.0-origin.x) if direction.x>0 else ((origin.x-50.45) if direction.x<0 else ((4.86-origin.y) if direction.y>0 else (origin.y-0.43)))
		var distance := boundary
		var target := -1
		for i in range(points.size()):
			var offset := points[i]-origin
			var projected := offset.dot(direction)
			if projected>0.005 and projected<distance and absf(offset.cross(direction))<0.005:
				distance = projected
				target = i
		var endpoint := origin+direction*distance
		segments.append(Vector4(origin.x,origin.y,endpoint.x,endpoint.y))
		if target<0 or target==4: break
		if target==3:
			received = direction==Vector2(0,-1) and visited.has(0) and visited.has(1) and visited.has(2)
			break
		var key := "%d:%d:%d" % [target,int(direction.x),int(direction.y)]
		if seen.has(key): break
		seen[key]=true
		visited.append(target)
		var angle := deg_to_rad(ANGLES[orientations[target]])
		var tangent := Vector2(cos(angle),sin(angle))
		var reflected := 2.0*tangent*direction.dot(tangent)-direction
		direction = Vector2(roundf(reflected.x),roundf(reflected.y))
		origin = points[target]
	return {"segments":segments,"received":received,"visited":visited}

func _refresh_dials() -> void:
	for i in range(3):
		mirror_discs[i].rotation_degrees.z = ANGLES[settings[i]]
		control_discs[i].rotation_degrees.z = ANGLES[settings[i]]
		angle_labels[i].text = MIRROR_NAMES[i] + "  " + ANGLE_NAMES[settings[i]]

func _refresh_beam() -> void:
	trace = compute_trace(settings)
	for b in beams: b.hide()
	source_core.material_override = beam_mat if enabled else inactive_mat
	receiver_core.material_override = solved_mat if solved else inactive_mat
	receiver_light.visible = solved
	if not enabled: return
	var segments: Array = trace["segments"]
	for i in range(mini(segments.size(),beams.size())):
		var s: Vector4 = segments[i]
		var a := Vector3(s.x,s.y,RAY_Z+0.035)
		var b := Vector3(s.z,s.w,RAY_Z+0.035)
		var direction := b-a
		if direction.length()<0.001: continue
		var beam := beams[i]
		beam.position = (a+b)*0.5
		beam.quaternion = Quaternion(Vector3.UP,direction.normalized())
		beam.scale = Vector3(1,direction.length(),1)
		beam.material_override = solved_mat if solved else beam_mat
		beam.show()

func reset() -> void:
	enabled = false
	solved = false
	settings = [INITIAL[0],INITIAL[1],INITIAL[2]]
	entry_gate.position.y = 0.0
	exit_gate.position.y = 0.0
	entry_body.collision_layer = 1
	exit_body.collision_layer = 1
	_refresh_dials()
	_refresh_beam()

func activate() -> void:
	enabled = true
	_refresh_beam()

func nearest_control(x: float, y: float) -> int:
	if y>0.50: return -1
	for i in range(CONTROLS.size()):
		if absf(x-CONTROLS[i])<0.92: return i
	return -1

func turn(index: int) -> bool:
	if not enabled or solved or index<0 or index>=3: return false
	settings[index] = (settings[index]+1)%4
	solved = bool(compute_trace(settings)["received"])
	_refresh_dials()
	_refresh_beam()
	return solved

func tick(delta: float) -> void:
	if enabled:
		entry_gate.position.y = move_toward(entry_gate.position.y,4.70,delta*3.0)
		if entry_gate.position.y>=4.30: entry_body.collision_layer = 0
	if solved:
		exit_gate.position.y = move_toward(exit_gate.position.y,4.70,delta*2.8)
		if exit_gate.position.y>=4.30: exit_body.collision_layer = 0

# Restore a solved milestone by rebuilding the same trace and gate state.
func restore_solved() -> void:
	enabled = true
	settings = [SOLUTION[0],SOLUTION[1],SOLUTION[2]]
	solved = bool(compute_trace(settings)["received"])
	_refresh_dials()
	_refresh_beam()
	tick(3.0)
