extends Node3D
## V11 original weighted skin: one Skeleton3D, continuous clothing, rigid
## accessories bound to bones. Visual IK and poses never move the capsule.

const MODEL = preload("res://assets/characters/ines.glb")
const UPPER_LEG := 0.390
const LOWER_LEG := 0.351
const HIP_HEIGHT := 0.885
const ANKLE_GROUND := 0.179
var model: Node3D
var skeleton: Skeleton3D
var torso: Node3D
var head: Node3D
var hair: Node3D
var thigh: Array[Node3D] = []
var shin: Array[Node3D] = []
var ankle: Array[Node3D] = []
var shoulder: Array[Node3D] = []
var elbow: Array[Node3D] = []
var wrist: Array[Node3D] = []
var pose_channels: Dictionary = {}
var bone_ids: Dictionary = {}
var rest_rot: Dictionary = {}
var global_axes: Dictionary = {}
var phase := 0.0
var breath := 0.0
var locomotion := 0.0
var gait_speed := 0.0
var valid_rig := false
var was_grounded := true
var land_timer := 0.0
var reach_timer := 0.0
var pose_mode := "idle"

func _channel(bone_name: String) -> Node3D:
	var channel := Node3D.new()
	channel.name = bone_name + "_Pose"
	add_child(channel)
	pose_channels[bone_name] = channel
	var idx := skeleton.find_bone(bone_name)
	bone_ids[bone_name] = idx
	if idx >= 0:
		rest_rot[bone_name] = skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()
		global_axes[bone_name] = skeleton.get_bone_global_rest(idx).basis.orthonormalized()
	return channel

func _ready() -> void:
	model = MODEL.instantiate() as Node3D
	add_child(model)
	for node in model.find_children("*","Skeleton3D",true,false):
		skeleton = node as Skeleton3D
		break
	if not is_instance_valid(skeleton):
		push_error("INES_RIG: squelette pondéré absent")
		return
	torso = _channel("TorsoPivot")
	head = _channel("HeadPivot")
	hair = _channel("HairPivot")
	for side in ["L","R"]:
		thigh.append(_channel("Thigh_"+side))
		shin.append(_channel("Shin_"+side))
		ankle.append(_channel("Ankle_"+side))
		shoulder.append(_channel("Shoulder_"+side))
		elbow.append(_channel("Elbow_"+side))
		wrist.append(_channel("Wrist_"+side))
	valid_rig = skeleton.get_bone_count() >= 16
	for bone_name in bone_ids:
		valid_rig = valid_rig and bone_ids[bone_name] >= 0
	if not valid_rig:
		push_error("INES_RIG: articulation absente du squelette GLB")
		return
	_idle_pose()

func _sync_pose() -> void:
	if not valid_rig: return
	for bone_name in pose_channels:
		var channel: Node3D = pose_channels[bone_name]
		var axes: Basis = global_axes[bone_name]
		var base: Quaternion = rest_rot[bone_name]
		# Conversion from visual model axes to each bone's rest coordinate frame.
		var delta_basis := axes.inverse() * Basis.from_euler(channel.rotation) * axes
		skeleton.set_bone_pose_rotation(int(bone_ids[bone_name]),(base * delta_basis.get_rotation_quaternion()).normalized())

func _idle_pose() -> void:
	if not valid_rig: return
	locomotion = 0.0
	gait_speed = 0.0
	land_timer = 0.0
	reach_timer = 0.0
	phase = 0.0
	was_grounded = true
	pose_mode = "idle"
	torso.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	hair.rotation = Vector3.ZERO
	position.y = 0.030
	for i in range(2):
		var leg := _solve_leg(0.035 if i==0 else -0.035,ANKLE_GROUND,position.y)
		thigh[i].rotation = Vector3(leg.x,0,0)
		shin[i].rotation = Vector3(leg.y,0,0)
		ankle[i].rotation = Vector3(leg.z,0,0)
		shoulder[i].rotation = Vector3(-0.10,0,-0.07 if i==0 else 0.07)
		elbow[i].rotation = Vector3(-0.23,0,0)
		wrist[i].rotation = Vector3(0.05,0,0)
	_sync_pose()

# Two-bone sagittal IK. The ankle follows a planted target rather than a
# simple sinusoidal hip angle. Reach is clamped, avoiding hyperextension.
func _solve_leg(forward: float, ankle_height: float, root_height: float) -> Vector3:
	var down := maxf(0.10,HIP_HEIGHT+root_height-ankle_height)
	var distance := clampf(Vector2(forward,down).length(),0.12,UPPER_LEG+LOWER_LEG-0.007)
	var knee := acos(clampf((distance*distance-UPPER_LEG*UPPER_LEG-LOWER_LEG*LOWER_LEG)/(2.0*UPPER_LEG*LOWER_LEG),-1.0,1.0))
	var upper := -atan2(forward,down)-atan2(LOWER_LEG*sin(knee),UPPER_LEG+LOWER_LEG*cos(knee))
	return Vector3(upper,knee,-upper-knee)

func gesture() -> void:
	reach_timer = 0.38

func animate(speed: float, vertical_speed: float, grounded: bool, delta: float) -> void:
	if not valid_rig: return
	breath += delta
	var factor := clampf(absf(speed)/4.8,0.0,1.0)
	gait_speed = move_toward(gait_speed,absf(speed),delta*13.0)
	locomotion = move_toward(locomotion,factor,delta*4.6)
	var cycle_rate := lerpf(1.14,2.70,locomotion)
	if grounded:
		if factor>0.015 or locomotion>0.08:
			phase = fposmod(phase+cycle_rate*TAU*delta*clampf(gait_speed/0.55,0.0,1.0),TAU)
		elif pose_mode != "idle":
			phase = 0.0
	if grounded and not was_grounded:
		land_timer = 0.24
	was_grounded = grounded
	land_timer = maxf(0.0,land_timer-delta)
	reach_timer = maxf(0.0,reach_timer-delta)
	var compression := sin(land_timer/0.24*PI)*0.14 if land_timer>0.0 else 0.0
	var blend := clampf(delta*19.0,0.0,1.0)
	var running := locomotion>0.06
	pose_mode = ("land" if land_timer>0.0 else ("run" if running else "idle")) if grounded else ("rise" if vertical_speed>0.6 else "fall")
	var bob := (0.012-0.025*cos(phase*2.0))*locomotion
	var root_target := 0.030-0.058*locomotion+bob-compression
	position.y = lerpf(position.y,root_target if grounded else 0.0,clampf(delta*19.0,0.0,1.0))
	var stance := lerpf(0.63,0.44,locomotion)
	var travel := minf(0.79,gait_speed/maxf(cycle_rate,0.5)*stance)
	for i in range(2):
		var side := -1.0 if i==0 else 1.0
		var cycle := fposmod(phase/TAU+float(i)*0.5,1.0)
		var upper: float
		var knee: float
		var foot: float
		var arm: float
		var forearm: float
		var wrist_angle: float
		if grounded:
			var forward := 0.035*side
			var lift := 0.0
			var pitch := 0.0
			if cycle<stance:
				forward = lerpf(travel*0.5,-travel*0.5,cycle/stance)
				# Heel contact and toe-off during the stance phase.
				pitch = (0.12*(1.0-smoothstep(0.0,0.18,cycle/stance))-0.11*smoothstep(0.76,1.0,cycle/stance))*locomotion
			else:
				var swing := (cycle-stance)/(1.0-stance)
				forward = lerpf(-travel*0.5,travel*0.5,smoothstep(0.0,1.0,swing))
				lift = pow(maxf(0.0,sin(swing*PI)),1.2)*lerpf(0.07,0.26,locomotion)
				pitch = 0.13*sin(swing*PI)*locomotion
			forward = lerpf(0.035*side,forward,clampf(locomotion*5.0,0.0,1.0))
			var solved := _solve_leg(forward,ANKLE_GROUND+lift*clampf(locomotion*5.0,0.0,1.0),position.y)
			upper=solved.x
			knee=solved.y
			foot=solved.z+pitch
			# Counter-swing follows the signed foot target, not a second unsynced clock.
			arm=clampf(forward*1.25,-0.52,0.52)*locomotion-0.11
			forearm=-0.24-0.74*locomotion-0.12*sin(cycle*TAU)*locomotion
			wrist_angle=0.06+0.12*sin(cycle*TAU-0.4)*locomotion
			if reach_timer>0.0 and i==1:
				var reach:=sin(reach_timer/0.38*PI)
				arm=lerpf(arm,-1.02,reach)
				forearm=lerpf(forearm,-0.64,reach)
		else:
			var rise:=clampf(vertical_speed/8.5,-1.0,1.0)
			var tuck:=0.55+0.35*maxf(0.0,rise)
			upper = -0.25 - (0.33 if i==0 else -0.08) - tuck*0.25
			knee = (0.80 if i==0 else 0.58) + tuck*0.31
			foot = -0.18 - 0.10*rise
			arm = -0.40-0.36*maxf(0.0,rise)+side*0.16
			forearm = -0.52 - 0.18*maxf(0.0,rise)
			wrist_angle = 0.08
		thigh[i].rotation = thigh[i].rotation.lerp(Vector3(upper,0,0),blend)
		shin[i].rotation = shin[i].rotation.lerp(Vector3(knee,0,0),blend)
		ankle[i].rotation = ankle[i].rotation.lerp(Vector3(foot,0,0),blend)
		shoulder[i].rotation = shoulder[i].rotation.lerp(Vector3(arm,0,side*(0.075+0.035*locomotion)),blend)
		elbow[i].rotation = elbow[i].rotation.lerp(Vector3(forearm,0,0),blend)
		wrist[i].rotation = wrist[i].rotation.lerp(Vector3(wrist_angle,0,0),blend)
	var torsion := sin(phase)*0.09*locomotion if grounded else 0.0
	var lean := 0.12*locomotion+0.58*compression+0.012*sin(breath*2.0)
	torso.rotation=torso.rotation.lerp(Vector3(lean,torsion,sin(phase)*0.045*locomotion),blend)
	head.rotation=head.rotation.lerp(Vector3(-torso.rotation.x*0.72,-torsion*0.45+sin(breath*0.85)*0.025*(1.0-locomotion),-torso.rotation.z*0.65),blend)
	var hair_target:=Vector3(-0.12*locomotion+sin(phase-0.8)*locomotion*0.14+vertical_speed*0.014,0,sin(phase-0.65)*locomotion*0.14+sin(breath*1.7)*0.024)
	hair.rotation=hair.rotation.lerp(hair_target,clampf(delta*9.0,0.0,1.0))
	_sync_pose()

func capture_pose(moving: bool = false) -> void:
	_idle_pose()
	if moving and valid_rig:
		phase = 0.75
		locomotion = 1.0
		gait_speed = 4.0
		animate(4.0,0.0,true,0.055)

func hang_pose(progress: float) -> void:
	if not valid_rig: return
	locomotion = 0.0
	gait_speed = 0.0
	land_timer = 0.0
	reach_timer = 0.0
	pose_mode = "hang" if progress<=0.0 else "climb"
	position.y = 0.0
	var pull := smoothstep(0.0,0.68,progress)
	var stand := smoothstep(0.68,1.0,progress)
	torso.rotation = Vector3(lerpf(-0.02,0.28,pull)*(1.0-stand),0,0)
	head.rotation = Vector3(lerpf(-0.18,0.12,pull)*(1.0-stand),0,0)
	hair.rotation = Vector3(0.15*pull,0,0)
	for i in range(2):
		var side := -1.0 if i==0 else 1.0
		shoulder[i].rotation = Vector3(lerpf(-2.12,-0.72,pull)*(1.0-stand)-0.10*stand,0,side*0.07)
		elbow[i].rotation = Vector3(lerpf(-0.59,-1.36,pull)*(1.0-stand)-0.24*stand,0,0)
		wrist[i].rotation = Vector3(lerpf(0.55,-0.10,pull)*(1.0-stand),0,0)
		var tuck := sin(pull*PI*0.85)*(0.86 if i==0 else 0.61)
		thigh[i].rotation = Vector3((-0.15-tuck)*(1.0-stand),0,side*0.025)
		shin[i].rotation = Vector3((0.16+tuck*0.72)*(1.0-stand)+0.04,0,0)
		ankle[i].rotation = Vector3(-0.06*(1.0-stand),0,0)
	_sync_pose()

func push_pose() -> void:
	if not valid_rig: return
	pose_mode = "push"
	torso.rotation.x = 0.18
	for i in range(2):
		var side := -1.0 if i==0 else 1.0
		shoulder[i].rotation = Vector3(-0.89,0,side*0.06)
		elbow[i].rotation.x = -0.55
		wrist[i].rotation.x = 0.20
	_sync_pose()
