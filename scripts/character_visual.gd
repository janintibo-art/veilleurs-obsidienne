extends Node3D
## Original articulated GLB character (meshes grouped by joint and material).
## Cosmetic animation is driven by actual CharacterBody velocity. It never
## changes collision, movement speed, the jump trajectory or progression.

const MODEL = preload("res://assets/characters/ines.glb")
var model: Node3D
var torso: Node3D
var head: Node3D
var hair: Node3D
var thigh: Array[Node3D] = []
var shin: Array[Node3D] = []
var ankle: Array[Node3D] = []
var shoulder: Array[Node3D] = []
var elbow: Array[Node3D] = []
var phase := 0.0
var breath := 0.0
var locomotion := 0.0
var valid_rig := false
var was_grounded := true
var land_timer := 0.0

func _ready() -> void:
	model = MODEL.instantiate() as Node3D
	add_child(model)
	torso = model.find_child("TorsoPivot",true,false) as Node3D
	head = model.find_child("HeadPivot",true,false) as Node3D
	hair = model.find_child("HairPivot",true,false) as Node3D
	for side in ["L","R"]:
		thigh.append(model.find_child("Thigh_"+side,true,false) as Node3D)
		shin.append(model.find_child("Shin_"+side,true,false) as Node3D)
		ankle.append(model.find_child("Ankle_"+side,true,false) as Node3D)
		shoulder.append(model.find_child("Shoulder_"+side,true,false) as Node3D)
		elbow.append(model.find_child("Elbow_"+side,true,false) as Node3D)
	valid_rig = is_instance_valid(torso) and is_instance_valid(head) and is_instance_valid(hair)
	for list in [thigh,shin,ankle,shoulder,elbow]:
		valid_rig = valid_rig and list.size() == 2 and is_instance_valid(list[0]) and is_instance_valid(list[1])
	if not valid_rig:
		push_error("INES_RIG: un pivot est absent du modèle GLB")
		return
	_idle_pose()

func _idle_pose() -> void:
	if not valid_rig: return
	locomotion = 0.0
	land_timer = 0.0
	phase = 0.0
	torso.rotation = Vector3.ZERO
	head.rotation = Vector3(0,0,0)
	hair.rotation = Vector3.ZERO
	for i in range(2):
		thigh[i].rotation = Vector3(-0.02 if i == 0 else 0.035,0,0)
		shin[i].rotation.x = 0.035
		ankle[i].rotation.x = -0.015
		shoulder[i].rotation = Vector3(-0.11,0,(-0.12 if i == 0 else 0.12))
		elbow[i].rotation.x = -0.17
	position.y = 0.0

func animate(speed: float, vertical_speed: float, grounded: bool, delta: float) -> void:
	if not valid_rig:
		return
	breath += delta
	var factor := clampf(absf(speed)/4.8,0.0,1.0)
	locomotion = move_toward(locomotion,factor,delta*5.5)
	if grounded:
		phase = fposmod(phase+absf(speed)*delta*2.7,TAU)
	if grounded and not was_grounded:
		land_timer = 0.16
	was_grounded = grounded
	land_timer = maxf(0.0,land_timer-delta)
	var land_bend := sin(land_timer/0.16*PI)*0.22 if land_timer > 0 else 0.0
	var blend := clampf(delta*14.0,0.0,1.0)
	for i in range(2):
		var cyc := phase + float(i)*PI
		var stride := sin(cyc)
		var lifting := maxf(0.0,cos(cyc))
		var thigh_target: float
		var knee_target: float
		var ankle_target: float
		var arm_target: float
		var forearm_target: float
		if grounded:
			thigh_target = -stride*0.68*locomotion - land_bend
			knee_target = 0.065+lifting*0.86*locomotion + land_bend*1.6
			ankle_target = -(thigh_target+knee_target)*0.52
			arm_target = stride*0.52*locomotion-0.09
			forearm_target = -0.22-locomotion*0.78
		else:
			var rise := clampf(vertical_speed/8.0,-1.0,1.0)
			thigh_target = -0.32 - (0.32 if i==0 else -0.1) - maxf(0,rise)*0.20
			knee_target = 0.52 + (0.28 if i==0 else 0.14)
			ankle_target = -0.18
			arm_target = -0.45 - maxf(0,rise)*0.45
			forearm_target = -0.56
		thigh[i].rotation.x = lerp_angle(thigh[i].rotation.x,thigh_target,blend)
		shin[i].rotation.x = lerp_angle(shin[i].rotation.x,knee_target,blend)
		ankle[i].rotation.x = lerp_angle(ankle[i].rotation.x,ankle_target,blend)
		shoulder[i].rotation.x = lerp_angle(shoulder[i].rotation.x,arm_target,blend)
		shoulder[i].rotation.z = (-0.10 if i==0 else 0.10)*(1.0+locomotion*0.25)
		elbow[i].rotation.x = lerp_angle(elbow[i].rotation.x,forearm_target,blend)
	var torsion := sin(phase)*0.10*locomotion if grounded else 0.0
	torso.rotation.x = lerp_angle(torso.rotation.x,0.11*locomotion + land_bend + 0.014*sin(breath*2.1),blend)
	torso.rotation.y = lerp_angle(torso.rotation.y,torsion,blend)
	head.rotation.x = lerp_angle(head.rotation.x,-torso.rotation.x*0.52,blend)
	hair.rotation.x = lerp_angle(hair.rotation.x,-0.10*locomotion+sin(phase-0.65)*locomotion*0.14,blend)
	hair.rotation.z = sin(breath*2.2)*0.045 + sin(phase)*locomotion*0.09
	# Visual-only gait/landing compression; capsule remains at its base.
	position.y = -0.038*land_bend/0.22 if land_timer>0.0 else (0.028*absf(sin(phase))*locomotion if grounded else 0.0)

func capture_pose(moving: bool = false) -> void:
	_idle_pose()
	if moving and valid_rig:
		phase = 0.9
		locomotion = 1.0
		animate(4.0,0.0,true,0.08)

# Poses for the actual traversal state machine. Hands reach the lip while
# hanging; knees tuck while the collision capsule rises along the wall.
func hang_pose(progress: float) -> void:
	if not valid_rig: return
	locomotion = 0.0
	land_timer = 0.0
	position.y = 0.0
	var pull := smoothstep(0.0,0.68,progress)
	var stand := smoothstep(0.68,1.0,progress)
	torso.rotation = Vector3(lerpf(-0.02,0.30,pull)*(1.0-stand),0,0)
	head.rotation = Vector3(lerpf(-0.20,0.13,pull)*(1.0-stand),0,0)
	hair.rotation = Vector3(-0.11*pull,0,0)
	for i in range(2):
		var side := -1.0 if i==0 else 1.0
		shoulder[i].rotation = Vector3(lerpf(-2.17,-0.67,pull)*(1.0-stand)-0.11*stand,0,side*0.10)
		elbow[i].rotation = Vector3(lerpf(-0.30,-1.28,pull)*(1.0-stand)-0.17*stand,0,0)
		var knee := sin(pull*PI*0.88)*(0.85 if i==0 else 0.60)
		thigh[i].rotation = Vector3((-0.15-knee)*(1.0-stand),0,side*0.04)
		shin[i].rotation = Vector3((0.13+knee*0.70)*(1.0-stand)+0.04,0,0)
		ankle[i].rotation = Vector3(-0.06*(1.0-stand),0,0)

# Upper body reaches toward the cart while the ordinary gait drives the legs.
func push_pose() -> void:
	if not valid_rig: return
	torso.rotation.x = 0.20
	for i in range(2):
		var side := -1.0 if i==0 else 1.0
		shoulder[i].rotation = Vector3(-0.92,0,side*0.10)
		elbow[i].rotation.x = -0.50
