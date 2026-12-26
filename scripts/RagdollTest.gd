extends Node3D

## Isolated sandbox scene to test & tune Soldier.glb 1:1 world-scale Jolt ragdolls
## with real bullet impulses and Slow-Mo (120 Hz physics ticks) — zero live-game changes!

const RagdollRigScript := preload("res://scripts/SoldierRagdollBuilder.gd")

var soldier_root: Node3D = null
var skel: Skeleton3D = null
var anim_player: AnimationPlayer = null
var ragdoll_rig: Node3D = null
var cam: Camera3D = null
var hud_lbl: Label = null
var simulating: bool = false
var slowmo: bool = false
var cam_angle: float = 0.35
var cam_dist: float = 4.2
var cam_pitch: float = -0.18

func _ready() -> void:
	_build_env()
	_build_hud()
	_spawn_soldier()
	_update_cam()
	_update_hud()

func _build_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.10, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.80, 0.88)
	env.ambient_light_energy = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun.light_energy = 2.0
	sun.shadow_enabled = true
	add_child(sun)

	var floor_sb := StaticBody3D.new()
	floor_sb.collision_layer = 1
	floor_sb.collision_mask = 0
	var fcs := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(30.0, 0.5, 30.0)
	fcs.shape = fbox
	fcs.position = Vector3(0.0, -0.25, 0.0)
	floor_sb.add_child(fcs)
	var fmi := MeshInstance3D.new()
	var fmesh := BoxMesh.new()
	fmesh.size = fbox.size
	fmi.mesh = fmesh
	fmi.position = fcs.position
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.20, 0.22, 0.25)
	fmat.roughness = 0.72
	fmi.material_override = fmat
	floor_sb.add_child(fmi)
	add_child(floor_sb)

	cam = Camera3D.new()
	cam.current = true
	add_child(cam)

func _build_hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	hud_lbl = Label.new()
	hud_lbl.position = Vector2(20, 20)
	hud_lbl.add_theme_font_size_override("font_size", 16)
	hud_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 0.95))
	cl.add_child(hud_lbl)

func _spawn_soldier() -> void:
	if ragdoll_rig != null and is_instance_valid(ragdoll_rig):
		ragdoll_rig.queue_free()
	if soldier_root != null and is_instance_valid(soldier_root):
		soldier_root.queue_free()
	simulating = false
	var scn: PackedScene = load("res://assets/models/Soldier.glb")
	soldier_root = scn.instantiate()
	add_child(soldier_root)

	skel = _find_skeleton(soldier_root)
	anim_player = _find_anim_player(soldier_root)
	if anim_player != null and anim_player.has_animation("Idle"):
		anim_player.play("Idle")
	if skel != null:
		ragdoll_rig = RagdollRigScript.new()
		add_child(ragdoll_rig) # Unscaled 1:1 world-scale sibling!
		ragdoll_rig.setup(skel, self, 2, 1)

func shoot_bone(bone_name: String, impulse_mag: float) -> void:
	if ragdoll_rig == null or skel == null:
		return
	if not simulating:
		if anim_player != null:
			anim_player.stop()
		simulating = true
		ragdoll_rig.start_simulation()

	if ragdoll_rig.bodies.has(bone_name):
		var rb: RigidBody3D = ragdoll_rig.bodies[bone_name]
		var shot_dir := (rb.global_position - cam.global_position).normalized()
		ragdoll_rig.apply_bone_impulse(bone_name, shot_dir * impulse_mag)
	_update_hud()

func _shoot_ray(screen_pos: Vector2) -> void:
	if cam == null:
		return
	var from := cam.project_ray_origin(screen_pos)
	var to := from + cam.project_ray_normal(screen_pos) * 40.0
	var sp := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 2
	var hit := sp.intersect_ray(q)
	if not hit.is_empty():
		var col = hit["collider"]
		if col is RigidBody3D and col.has_meta("bone_name"):
			var bname: String = str(col.get_meta("bone_name"))
			var sdir := (to - from).normalized()
			if not simulating:
				if anim_player != null:
					anim_player.stop()
				simulating = true
				ragdoll_rig.start_simulation()
			ragdoll_rig.apply_bone_impulse(bname, sdir * 55.0, hit["position"] - col.global_position)
			_update_hud()

func _toggle_slowmo() -> void:
	slowmo = not slowmo
	if slowmo:
		Engine.time_scale = 0.22
		Engine.physics_ticks_per_second = 120
	else:
		Engine.time_scale = 1.0
		Engine.physics_ticks_per_second = 60
	_update_hud()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_shoot_ray(event.position)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		cam_angle -= event.relative.x * 0.008
		cam_pitch = clampf(cam_pitch - event.relative.y * 0.006, -0.75, 0.25)
		_update_cam()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: shoot_bone("mixamorig_Head", 22.0)
			KEY_2: shoot_bone("mixamorig_Spine2", 32.0)
			KEY_3: shoot_bone("mixamorig_LeftArm", 16.0)
			KEY_4: shoot_bone("mixamorig_RightArm", 16.0)
			KEY_5: shoot_bone("mixamorig_LeftUpLeg", 28.0)
			KEY_6: shoot_bone("mixamorig_RightUpLeg", 28.0)
			KEY_T: _toggle_slowmo()
			KEY_R:
				_spawn_soldier()
				_update_hud()

func _update_cam() -> void:
	if cam == null:
		return
	var target := Vector3(0.0, 1.05, 0.0)
	var off := Vector3(sin(cam_angle) * cos(cam_pitch), -sin(cam_pitch), cos(cam_angle) * cos(cam_pitch)) * cam_dist
	cam.global_position = target + off
	cam.look_at(target, Vector3.UP)

func _update_hud() -> void:
	if hud_lbl == null:
		return
	var state_txt := "RAGDOLL ACTIVE" if simulating else "STANDING (Idle)"
	hud_lbl.text = "SCHWARZ — 1:1 Jolt Articulated Ragdoll Test [%s]\nTimeScale: %.2fx  |  Physics: %d Hz\n\nLMB: Shoot Exact Bone    •    RMB Drag: Orbit\n[1] Head   [2] Chest   [3] L-Arm   [4] R-Arm   [5] L-Leg   [6] R-Leg\n[T] Slow-Mo (0.22x / 120Hz)    •    [R] Reset Soldier" % [
		state_txt,
		Engine.time_scale,
		Engine.physics_ticks_per_second
	]

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null: return r
	return null

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r != null: return r
	return null
