extends Node3D
## Original recorded/generated non-musical ambience. Flat listener follows Inès;
## the current headset camera remains the listener in OpenXR. No gameplay impact.
const TEMPLE = preload("res://assets/audio/temple_v14.ogg")
const WATER = preload("res://assets/audio/cascade_v14.ogg")
const STEP = preload("res://assets/audio/pas_pierre_v14.ogg")
const LEVELS: Array[float] = [0.0,0.35,0.70,1.0]
const BUS := &"VeilleursAmbiance"
var game: Node3D
var bed: AudioStreamPlayer
var floor_listener: AudioListener3D
var cascades: Array[AudioStreamPlayer3D] = []
var footsteps: AudioStreamPlayer3D
var level := 2
var distance_walked := 0.0
var last_position := Vector3.ZERO
var last_grounded := false
var previous_playing := false
var enabled := true
var rng := RandomNumberGenerator.new()

func setup(owner_game: Node3D, for_actual_playback: bool) -> void:
	game=owner_game
	enabled=for_actual_playback
	rng.seed=1406
	var bus_idx:=AudioServer.get_bus_index(BUS)
	if bus_idx<0:
		AudioServer.add_bus()
		bus_idx=AudioServer.bus_count-1
		AudioServer.set_bus_name(bus_idx,BUS)
		AudioServer.set_bus_send(bus_idx,&"Master")
	bed=AudioStreamPlayer.new()
	bed.name="TempleStereo"
	var bed_loop:=TEMPLE.duplicate() as AudioStreamOggVorbis
	bed_loop.loop=true
	bed.stream=bed_loop
	bed.bus=BUS
	bed.volume_db=-10.0
	add_child(bed)
	floor_listener=AudioListener3D.new()
	floor_listener.name="ListenerInes"
	game.player.add_child(floor_listener)
	floor_listener.position=Vector3(0,1.35,0)
	floor_listener.make_current()
	var water_loop:=WATER.duplicate() as AudioStreamOggVorbis
	water_loop.loop=true
	for fall in game.ruins.falls:
		var emitter:=AudioStreamPlayer3D.new()
		emitter.name="Cascade3D_%d"%cascades.size()
		emitter.stream=water_loop
		emitter.bus=BUS
		emitter.volume_db=-10.0
		emitter.unit_size=3.0
		emitter.max_distance=28.0
		emitter.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		emitter.panning_strength=0.78
		add_child(emitter)
		cascades.append(emitter)
		# Position updated from the actual waterfall transforms each tick.
	footsteps=AudioStreamPlayer3D.new()
	footsteps.name="PasInes"
	footsteps.stream=STEP
	footsteps.bus=BUS
	footsteps.volume_db=-10.0
	footsteps.unit_size=4.2
	footsteps.max_distance=24.0
	footsteps.max_polyphony=2
	add_child(footsteps)
	level_changed(game.sound_level)
	update_emitters()
	reset_motion()
	if enabled:
		bed.play()
		for i in range(cascades.size()):
			var emitter:=cascades[i]
			emitter.play(float(i)*2.7)

func set_xr(active: bool) -> void:
	if active:
		floor_listener.clear_current()
	else:
		floor_listener.make_current()

func level_changed(value: int) -> void:
	level=clampi(value,0,3)
	var idx:=AudioServer.get_bus_index(BUS)
	if idx<0: return
	AudioServer.set_bus_mute(idx,level==0)
	AudioServer.set_bus_volume_db(idx,linear_to_db(maxf(0.001,LEVELS[level])))

func update_emitters() -> void:
	for i in range(cascades.size()):
		var fall: Node3D=game.ruins.falls[i]
		cascades[i].global_position=fall.global_position+Vector3(0,-fall.scale.y*0.58,0.15)

func reset_motion() -> void:
	last_position=game.player.global_position
	distance_walked=0.0
	last_grounded=false
	previous_playing=false

func tick(delta: float) -> void:
	update_emitters()
	var x: float=game.player.global_position.x
	var playing: bool=game.state=="playing"
	var water_zone:=smoothstep(68.0,79.0,x)
	# Keep a quiet bed while reading a note or pausing; no abrupt starts.
	var target:=lerpf(-10.0,-16.0,water_zone)-(0.0 if playing else 8.0)
	bed.volume_db=lerpf(bed.volume_db,target,1.0-exp(-delta*3.3))
	for emitter in cascades:
		emitter.volume_db=lerpf(emitter.volume_db,-10.0 if playing else -24.0,1.0-exp(-delta*3.3))
	var current:Vector3=game.player.global_position
	var grounded:bool=game.player.is_on_floor() and game.traversal=="free"
	var distance:=absf(current.x-last_position.x)
	# Suppress sounds after teleports, scene resets and menu transitions.
	if not playing or not previous_playing or distance>1.1:
		distance_walked=0.0
	elif grounded:
		distance_walked+=distance
		if not last_grounded or distance_walked>=0.79:
			if enabled and level>0:
				footsteps.global_position=current+Vector3(0,0.10,0)
				footsteps.pitch_scale=rng.randf_range(0.88,1.12)
				footsteps.volume_db=rng.randf_range(-13.0,-10.0) if last_grounded else -8.0
				footsteps.play()
			distance_walked=0.0
	else:
		distance_walked=0.0
	last_position=current
	last_grounded=grounded
	previous_playing=playing
