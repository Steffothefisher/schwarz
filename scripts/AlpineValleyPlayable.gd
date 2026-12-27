extends Node3D

## Standalone Playable Alpine Valley Scene:
##   - Embeds AlpineValleyTest terrain, craggy peak, cliff waterfall, river & foliage
##   - Adds real trimesh physics collision on the sculpted valley floor
##   - Spawns our actual Schwarz player model (player_ch15.scn) with 3rd-person camera
##   - Places 3 Soldier.glb enemies up the riverbanks for real gameplay scale
##   - Supports simple WASD movement + mouse-look when launched interactively

var valley: Node = null
var player_root: Node3D = null
var tps_cam: Camera3D = null
var _yaw: float = 0.0
var _pitch: float = -0.06
var _vel: Vector3 = Vector3.ZERO

func _ready() -> void:
	var v_scn := load("res://scenes/AlpineValleyTest.tscn") as PackedScene
	valley = v_scn.instantiate()
	add_child(valley)

	# Disable valley's static preview camera so our 3rd-person gameplay cam takes over
	if valley.get("cam") != null:
		var old_cam: Camera3D = valley.get("cam")
		old_cam.current = false

	# Add real StaticBody3D trimesh collision on the valley ground mesh
	for child in valley.get_children():
		if child is MeshInstance3D and child.material_override is ShaderMaterial:
			var mi := child as MeshInstance3D
			if mi.mesh != null and mi.mesh.get_aabb().size.x > 60.0:
				mi.create_trimesh_collision()

	_spawn_player()
	_spawn_enemies()

func _ground_y(wx: float, wz: float) -> float:
	if valley != null and valley.has_method("_height_at"):
		return float(valley.call("_height_at", wx, wz))
	return 0.0

func _spawn_player() -> void:
	var px := -2.2
	var pz := 22.0
	var py := _ground_y(px, pz)
	player_root = Node3D.new()
	player_root.name = "AlpinePlayer"
	player_root.position = Vector3(px, py, pz)
	add_child(player_root)

	var p_scn := load("res://assets/models/player_ch15.scn") as PackedScene
	if p_scn != null:
		var model := p_scn.instantiate() as Node3D
		model.name = "Model"
		# Face down the valley toward the central peak, river & waterfall
		model.rotation.y = PI
		player_root.add_child(model)
		_apply_idle_pose(model, true)
		# Attach signature katana for instant Schwarz identity
		if ResourceLoader.exists("res://assets/weapons/styloo/katana.res"):
			var k_mesh := load("res://assets/weapons/styloo/katana.res") as Mesh
			if k_mesh != null:
				var skel := _find_skeleton(model)
				if skel != null:
					for bname in ["mixamorig_RightHand", "RightHand", "hand_r"]:
						var bi := skel.find_bone(bname)
						if bi >= 0:
							var ba := BoneAttachment3D.new()
							ba.bone_idx = bi
							skel.add_child(ba)
							var km := MeshInstance3D.new()
							km.mesh = k_mesh
							km.scale = Vector3.ONE * 0.85
							km.position = Vector3(0.02, 0.06, 0.02)
							km.rotation_degrees = Vector3(82, 0, -10)
							ba.add_child(km)
							break

	# Third-person over-the-shoulder camera (matching Schwarz gameplay framing)
	tps_cam = Camera3D.new()
	tps_cam.fov = 62.0
	tps_cam.current = true
	add_child(tps_cam)
	_update_cam()

func _spawn_enemies() -> void:
	if not ResourceLoader.exists("res://assets/models/Soldier.glb"):
		return
	var s_scn := load("res://assets/models/Soldier.glb") as PackedScene
	if s_scn == null:
		return
	var enemy_spots := [
		Vector3(3.6, 0.0, 5.5),
		Vector3(-4.8, 0.0, -3.5),
		Vector3(1.8, 0.0, -14.0),
	]
	for es in enemy_spots:
		var en := s_scn.instantiate() as Node3D
		en.position = Vector3(es.x, _ground_y(es.x, es.z), es.z)
		en.look_at_from_position(en.position, player_root.position, Vector3.UP)
		en.rotate_y(PI)
		add_child(en)
		_apply_idle_pose(en)

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r != null:
			return r
	return null

func _apply_idle_pose(model: Node, use_schwarz_remap := false) -> void:
	var ap := _find_anim_player(model)
	if ap == null:
		ap = AnimationPlayer.new()
		model.add_child(ap)
	var skel := _find_skeleton(model)
	if use_schwarz_remap and skel != null and ResourceLoader.exists("res://assets/animations/schwarz_anim_lib.tres"):
		var raw_lib := load("res://assets/animations/schwarz_anim_lib.tres") as AnimationLibrary
		var tmp_e: Node = load("res://scripts/Enemy.gd").new()
		var mapped_lib: AnimationLibrary = tmp_e.call("_get_remapped_lib", raw_lib, model, skel, "res://assets/models/player_ch15.scn")
		tmp_e.free()
		if mapped_lib != null:
			if ap.has_animation_library(&"schwarz"):
				ap.remove_animation_library(&"schwarz")
			ap.add_animation_library(&"schwarz", mapped_lib)
			if ap.has_animation(&"schwarz/pistol_idle"):
				ap.play(&"schwarz/pistol_idle")
				return
			if ap.has_animation(&"schwarz/rifle_idle"):
				ap.play(&"schwarz/rifle_idle")
				return
	if ap.has_animation("Idle"):
		ap.play("Idle")
		return
	for an in ap.get_animation_list():
		if "idle" in an.to_lower() or "walk" in an.to_lower():
			ap.play(an)
			return

func _update_cam() -> void:
	if player_root == null or tps_cam == null:
		return
	var basis := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	var shoulder_offset := basis * Vector3(0.75, 2.05, 4.1)
	var cam_pos := player_root.global_position + shoulder_offset
	var look_target := player_root.global_position + basis * Vector3(0.25, 1.85, -18.0)
	tps_cam.look_at_from_position(cam_pos, look_target, Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * 0.0028
		_pitch = clampf(_pitch - event.relative.y * 0.0025, -0.55, 0.45)

func _physics_process(delta: float) -> void:
	if player_root == null:
		return
	var inp := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): inp.y -= 1.0
	if Input.is_key_pressed(KEY_S): inp.y += 1.0
	if Input.is_key_pressed(KEY_A): inp.x -= 1.0
	if Input.is_key_pressed(KEY_D): inp.x += 1.0
	if inp.length_squared() > 0.001:
		inp = inp.normalized()
		var dir := (Basis(Vector3.UP, _yaw) * Vector3(inp.x, 0.0, inp.y)).normalized()
		player_root.position.x += dir.x * 6.5 * delta
		player_root.position.z += dir.z * 6.5 * delta
		player_root.position.y = lerpf(player_root.position.y, _ground_y(player_root.position.x, player_root.position.z), clampf(delta * 14.0, 0.0, 1.0))
		player_root.rotation.y = lerp_angle(player_root.rotation.y, atan2(dir.x, dir.z) + PI, clampf(delta * 10.0, 0.0, 1.0))
	_update_cam()
