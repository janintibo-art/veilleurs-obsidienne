extends Node3D
## PC VR: real OpenXR tracking/stereo, with a special non-XR preview for CI.
## The player controls Inès as a character in a full-scale 3D diorama.
## The viewer is never rotated automatically. Repositioning uses a short fade.

const VIEW_DISTANCE := 7.8
const ORIGIN_HEIGHT := 0.55
const SNAP_THRESHOLD := 3.8
const SNAP_DURATION := 0.34
const DEADZONE := 0.20

var game
var preview := false
var origin: Node3D
var view_camera: Camera3D
var left_hand: XRController3D
var right_hand: XRController3D
var interface: XRInterface
var board: Node3D
var board_title: Label3D
var board_mission: Label3D
var board_context: Label3D
var board_help: Label3D
var fade_mesh: MeshInstance3D
var fade_material: StandardMaterial3D
var ready_to_use := false
var previous_buttons := {}
var snap_elapsed := -1.0
var snap_target := 0.0
var snap_moved := false
var tracking_notice := ""

func setup(owner_game: Node3D, for_preview: bool = false) -> bool:
	game = owner_game
	preview = for_preview
	if not preview:
		interface = XRServer.find_interface("OpenXR")
		if interface == null:
			push_warning("PCVR: aucune interface OpenXR.")
			return false
		if not interface.is_initialized() and not interface.initialize():
			push_warning("PCVR: impossible d'initialiser OpenXR.")
			return false
		XRServer.primary_interface = interface
		var xr_origin := XROrigin3D.new()
		xr_origin.name = "XROrigin"
		add_child(xr_origin)
		xr_origin.current = true
		origin = xr_origin
		var xr_camera := XRCamera3D.new()
		xr_camera.name = "XRCamera"
		origin.add_child(xr_camera)
		view_camera = xr_camera
		left_hand = _make_controller(&"left_hand", "LeftHand", Color("#69c4cb"))
		right_hand = _make_controller(&"right_hand", "RightHand", Color("#e0c184"))
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		# Do not request a refresh rate that the headset does not advertise.
		Engine.max_fps = 0
		if interface is OpenXRInterface:
			var oxr := interface as OpenXRInterface
			oxr.session_stopping.connect(_on_session_stopping)
			oxr.session_focussed.connect(_on_session_focussed)
			oxr.session_loss_pending.connect(_on_session_lost)
	else:
		# A genuine engine-rendered mono view at a representative eye height.
		# Not a headset simulation or proof of working stereo tracking.
		origin = Node3D.new()
		origin.name = "PreviewOrigin"
		add_child(origin)
		view_camera = Camera3D.new()
		view_camera.name = "VRPreviewCamera"
		origin.add_child(view_camera)
		view_camera.position = Vector3(0, 1.65, 0)
		view_camera.rotation_degrees.x = -3.0
		view_camera.fov = 69.0

	view_camera.near = 0.045
	view_camera.far = 100.0
	view_camera.current = true
	origin.position = Vector3(_center_for(game.player.position.x), ORIGIN_HEIGHT, VIEW_DISTANCE)
	_build_gallery()
	_build_board()
	_build_fade()
	# XR-friendly settings independent from the flat PC Ultra preset.
	var env: Environment = game.environment.environment
	env.glow_enabled = false
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.volumetric_fog_enabled = false
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		get_viewport().msaa_3d = Viewport.MSAA_2X
	ready_to_use = true
	_update_board()
	return true

func _make_controller(tracker_name: StringName, node_name: String, color: Color) -> XRController3D:
	var controller := XRController3D.new()
	controller.name = node_name
	controller.tracker = tracker_name
	controller.pose = &"grip"
	controller.show_when_tracked = true
	origin.add_child(controller)
	var model := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.035
	capsule.height = 0.14
	capsule.radial_segments = 12
	model.mesh = capsule
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.65
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.25
	model.material_override = mat
	model.rotation_degrees.x = 40
	controller.add_child(model)
	return controller

# VR-only observation gallery: a stationary floor and dark architectural
# framing provide a stable visual reference when turning the head. None
# of these objects has collision or changes the playable level.
func _gallery_box(loc: Vector3, dims: Vector3, material: Material) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dims
	mi.mesh = box
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = loc

func _build_gallery() -> void:
	var stone_mat: Material = game.stone_dark
	var metal_mat: Material = game.obsidian
	var brass_mat: Material = game.brass
	# Standing/seated observer floor, separate from the character's walkway.
	_gallery_box(Vector3(45,ORIGIN_HEIGHT-0.18,10.05),Vector3(122,0.36,9.3),stone_mat)
	_gallery_box(Vector3(45,ORIGIN_HEIGHT+0.035,5.45),Vector3(122,0.075,0.20),brass_mat)
	# Recessed gallery ceiling and back wall enclose the 360° scene.
	_gallery_box(Vector3(45,9.1,2.0),Vector3(124,0.45,26.0),stone_mat)
	_gallery_box(Vector3(45,4.7,14.4),Vector3(124,9.5,0.7),stone_mat)
	_gallery_box(Vector3(-16.9,4.7,2.0),Vector3(0.7,9.5,26.0),stone_mat)
	_gallery_box(Vector3(106.9,4.7,2.0),Vector3(0.7,9.5,26.0),stone_mat)
	_gallery_box(Vector3(45,4.6,-12.7),Vector3(124,9.6,0.6),stone_mat)
	for i in range(17):
		var x := -13.6+7.4*i
		_gallery_box(Vector3(x,4.7,13.8),Vector3(0.55,9.4,0.5),metal_mat)
		_gallery_box(Vector3(x,0.85,5.5),Vector3(0.22,0.58,0.22),metal_mat)
		_gallery_box(Vector3(x,1.14,5.5),Vector3(0.31,0.06,0.31),brass_mat)

func _build_board() -> void:
	board = Node3D.new()
	board.name = "VRMissionBoard"
	origin.add_child(board)
	# World-locked information, comfortably in front of the viewer, above
	# the level. It does not rotate or move with the HMD and is not a 2D layer.
	board.position = Vector3(0, 2.95, -4.1)
	var edge := MeshInstance3D.new()
	var edge_quad := QuadMesh.new()
	edge_quad.size = Vector2(4.05, 0.88)
	edge.mesh = edge_quad
	var border := StandardMaterial3D.new()
	border.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	border.albedo_color = Color("#67897d")
	edge.material_override = border
	board.add_child(edge)
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(4.015, 0.85)
	face.mesh = quad
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#102323")
	face.material_override = material
	board.add_child(face)
	face.position.z = 0.005

	board_title = _board_label(0.31, 32, Color("#dfbd83"))
	board_mission = _board_label(0.105, 38, Color("#f6eed9"))
	board_context = _board_label(-0.12, 30, Color("#97f4d0"))
	board_help = _board_label(-0.32, 24, Color("#aecac0"))

func _board_label(y: float, size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.position = Vector3(0,y,0.015)
	label.font_size = size
	label.pixel_size = 0.0031
	label.modulate = color
	label.outline_size = 2
	label.outline_modulate = Color("#0c1719")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.shaded = false
	board.add_child(label)
	return label

func _update_board() -> void:
	if not is_instance_valid(board_mission):
		return
	board_title.text = "LES VEILLEURS D’OBSIDIENNE  /  " + ("APERÇU VR (MONO)" if preview else "PC VR")
	match str(game.state):
		"menu":
			board_mission.text = "Le signal sous la pierre"
			board_context.text = str(game.subtitle_label.text).replace("\n"," — ")
			board_help.text = "A : jouer  •  X : nouvelle partie  •  Y : son (%s)  •  clic stick D : recentrer" % ["0 %","35 %","70 %","100 %"][game.sound_level]
		"pause":
			board_mission.text = "PAUSE"
			board_context.text = "A ou B : reprendre  •  X : nouvelle partie"
			board_help.text = "Y : son (%s)  •  Tourne la tête pour explorer." % ["0 %","35 %","70 %","100 %"][game.sound_level]
		"restart_confirm":
			board_mission.text = "NOUVELLE PARTIE ?"
			board_context.text = "La progression sera remplacée. Le dernier fichier valide reste en secours."
			board_help.text = "A : confirmer   •   X ou B : annuler"
		"journal":
			var note: Dictionary = game.journal_entries[game.journal_index]
			board_title.text = "CARNET D’INÈS     %d / %d" % [game.journal_index+1,game.journal_entries.size()]
			board_mission.text = str(note["title"])
			board_context.text = str(note["body"])
			board_help.text = "X : précédent  •  A : suivant  •  clic stick G ou B : fermer"
		"complete":
			board_mission.text = "L’archive du Sillage — chapitre II terminé"
			board_context.text = "A : rejouer"
			board_help.text = "A ou X : nouvelle partie  •  Y : son (%s)" % ["0 %","35 %","70 %","100 %"][game.sound_level]
		_:
			board_mission.text = str(game.mission_label.text)
			if bool(game.memory_taken) and not bool(game.cavern.solved):
				board_mission.text += "  •  A %d/6 · B %d/6" % [game.cavern.amount_a,game.cavern.amount_b()]
			if str(game.traversal) != "free" or bool(game.weight_attached):
				board_context.text = str(game.context_label.text).replace("AGIR / E","X / GÂCHETTE").replace("SAUT","A").replace("◀ ▶","Stick G")
			elif game.echo_panel.visible:
				board_context.text = str(game.echo_label.text).replace("\n"," — ")
			elif not str(game.context_label.text).is_empty():
				board_context.text = str(game.context_label.text).replace("AGIR / E","X / GÂCHETTE").replace("ÉCHO / R","Y / ÉCHO").replace("SAUT","A")
			elif not str(game.story_label.text).is_empty():
				board_context.text = str(game.story_label.text)
			elif not str(game.save_status).is_empty():
				board_context.text = str(game.save_status)
			else:
				board_context.text = str(game.mode_label.text)
			board_help.text = "Stick G : marcher  •  A : saut  •  X/gâchette : agir  •  Y : écho  •  clic stick G : carnet  •  B : pause"
	if not tracking_notice.is_empty():
		board_help.text = tracking_notice
	# Keep long text inside the physical board without moving the text baseline.
	if str(game.state) == "journal":
		for n in [board.get_child(0),board.get_child(1)]: n.scale.y = 2.2
		board_title.position.y = 0.79
		board_mission.position.y = 0.49
		board_context.position.y = -0.02
		board_help.position.y = -0.76
		board_context.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		board_context.width = 1100.0
		board_context.font_size = 27
		board_context.line_spacing = 0
		board_mission.font_size = 32
		return
	for n in [board.get_child(0),board.get_child(1)]: n.scale.y = 1.0
	board_title.position.y = 0.31
	board_mission.position.y = 0.105
	board_context.position.y = -0.12
	board_help.position.y = -0.32
	board_context.autowrap_mode = TextServer.AUTOWRAP_OFF
	board_mission.font_size = mini(38, int(1450.0 / maxf(1.0, board_mission.text.length()) * 1.45))
	board_context.font_size = mini(30, int(1450.0 / maxf(1.0, board_context.text.length()) * 1.45))
	board_mission.font_size = maxi(16, board_mission.font_size)
	board_context.font_size = maxi(16, board_context.font_size)

func _build_fade() -> void:
	fade_mesh = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.95, 0.95)
	fade_mesh.mesh = q
	fade_material = StandardMaterial3D.new()
	fade_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fade_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fade_material.no_depth_test = true
	fade_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	fade_material.render_priority = 127
	fade_material.albedo_color = Color(0,0,0,0)
	fade_mesh.material_override = fade_material
	view_camera.add_child(fade_mesh)
	fade_mesh.position = Vector3(0,0,-0.13)
	fade_mesh.hide()

func _edge(name: String, value: bool) -> bool:
	var pressed := value and not bool(previous_buttons.get(name,false))
	previous_buttons[name] = value
	return pressed

func poll_input() -> Dictionary:
	var actions := {"move":0.0, "jump":false, "interact":false, "echo":false, "pause":false, "journal":false}
	if not ready_to_use or preview:
		return actions
	# Godot's bundled action map binds primary to the Touch thumbsticks,
	# ax to Quest A/X and by to B/Y, with a trigger fallback for interaction.
	var analog := 0.0
	if left_hand.get_is_active():
		analog = left_hand.get_vector2(&"primary").x
	if absf(analog) > DEADZONE:
		actions["move"] = signf(analog) * (absf(analog)-DEADZONE)/(1.0-DEADZONE)
	var right_active := right_hand.get_is_active()
	var left_active := left_hand.get_is_active()
	actions["jump"] = _edge("jump",right_active and right_hand.is_button_pressed(&"ax_button"))
	actions["interact"] = _edge("interact",(left_active and (left_hand.is_button_pressed(&"ax_button") or left_hand.get_float(&"trigger") > 0.7)) or (right_active and right_hand.get_float(&"trigger") > 0.7))
	actions["echo"] = _edge("echo",left_active and left_hand.is_button_pressed(&"by_button"))
	actions["journal"] = _edge("journal",left_active and left_hand.is_button_pressed(&"primary_click"))
	actions["pause"] = _edge("pause",(right_active and right_hand.is_button_pressed(&"by_button")) or (left_active and left_hand.is_button_pressed(&"menu_button")))
	if _edge("recenter",right_active and right_hand.is_button_pressed(&"primary_click")):
		XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true)
		_request_snap(_center_for(game.player.position.x))
	return actions

func _center_for(player_x: float) -> float:
	return clampf(player_x + 1.2,-4.0,96.0)

func _request_snap(center_x: float) -> void:
	if snap_elapsed >= 0.0:
		return
	snap_target = center_x
	snap_elapsed = 0.0
	snap_moved = false
	fade_mesh.show()

func _set_fade(alpha: float) -> void:
	fade_material.albedo_color = Color(0,0,0,clampf(alpha,0.0,1.0))

func _advance_snap(delta: float) -> void:
	if snap_elapsed < 0:
		return
	snap_elapsed += delta
	var t := minf(1.0,snap_elapsed/SNAP_DURATION)
	if t >= 0.5 and not snap_moved:
		origin.position.x = snap_target
		snap_moved = true
	# Fade in, hold black for the cut, then fade out.
	_set_fade(clampf(minf(t*2.7,(1.0-t)*2.7),0.0,1.0))
	if t >= 1.0:
		fade_mesh.hide()
		_set_fade(0.0)
		snap_elapsed = -1.0

func _process(delta: float) -> void:
	if not ready_to_use:
		return
	_update_board()
	if not preview and game.state == "playing" and absf(game.player.position.x-origin.position.x) > SNAP_THRESHOLD:
		var center_x := _center_for(game.player.position.x)
		if absf(origin.position.x-center_x) > 0.6:
			_request_snap(center_x)
	_advance_snap(delta)

func _on_session_stopping() -> void:
	tracking_notice = "Session OpenXR en pause — reprendre depuis le casque."
	if game.state == "playing":
		game._show_menu("pause")

func _on_session_focussed() -> void:
	tracking_notice = ""

func _on_session_lost() -> void:
	tracking_notice = "Connexion OpenXR perdue : relance le jeu dans le casque."
	if game.state == "playing":
		game._show_menu("pause")

func place_preview(player_x: float) -> void:
	if preview:
		origin.position.x = _center_for(player_x)
		_update_board()
