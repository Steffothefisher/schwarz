extends SceneTree

const RagdollRigScript := preload("res://scripts/SoldierRagdollBuilder.gd")
const BONES := [
	"mixamorig_Hips", "mixamorig_Spine", "mixamorig_Spine2", "mixamorig_Head",
	"mixamorig_LeftArm", "mixamorig_LeftForeArm", "mixamorig_RightArm", "mixamorig_RightForeArm",
	"mixamorig_LeftUpLeg", "mixamorig_LeftLeg", "mixamorig_RightUpLeg", "mixamorig_RightLeg"
]
const IMPULSES := [0.0, 15.0, 30.0, 45.0, 60.0]

var soldier_scn: PackedScene = null
var world_root: Node3D = null
var started: bool = false

var cur_soldier: Node3D = null
var cur_skel: Skeleton3D = null
var cur_rig: Node3D = null
var test_idx: int = 0
var total_tests: int = 100
var frame_in_test: int = 0

var passed: int = 0
var warned: int = 0
var failed: int = 0
var fail_details: Array[String] = []
var worst_sync_err: float = 0.0
var min_hips_y_all: float = 999.0
var max_hips_y_all: float = -999.0
var max_spread_all: float = 0.0
var max_head_y_final: float = -999.0

func _init() -> void:
	soldier_scn = load("res://assets/models/Soldier.glb")
	world_root = Node3D.new()
	get_root().add_child(world_root)
	var floor_sb := StaticBody3D.new()
	floor_sb.collision_layer = 1
	floor_sb.collision_mask = 0
	var fcs := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(60.0, 1.0, 60.0)
	fcs.shape = fbox
	fcs.position = Vector3(0.0, -0.5, 0.0)
	floor_sb.add_child(fcs)
	world_root.add_child(floor_sb)

func _start_next_test() -> void:
	if cur_rig != null and is_instance_valid(cur_rig):
		cur_rig.queue_free()
	cur_soldier = soldier_scn.instantiate()
	cur_rig = RagdollRigScript.new()
	world_root.add_child(cur_rig)
	cur_rig.add_child(cur_soldier)
	cur_skel = _find_skel(cur_soldier)
	var ap := _find_ap(cur_soldier)
	if ap != null and ap.has_animation("Idle"):
		ap.play("Idle")
	cur_rig.setup(cur_skel, world_root, 8, 1)
	frame_in_test = 0

func _physics_process(_d: float) -> bool:
	if not started:
		started = true
		_start_next_test()
		return false
	frame_in_test += 1
	if frame_in_test == 2:
		var ap := _find_ap(cur_soldier)
		if ap != null:
			ap.stop()
		cur_rig.start_simulation()
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + test_idx * 7919
		var bn: String = BONES[test_idx % BONES.size()]
		var mag: float = IMPULSES[(test_idx / BONES.size()) % IMPULSES.size()]
		var yaw: float = rng.randf_range(0.0, TAU)
		var elev: float = rng.randf_range(-0.25, 0.35)
		var dir := Vector3(cos(yaw) * cos(elev), sin(elev), sin(yaw) * cos(elev)).normalized()
		if mag > 0.0:
			cur_rig.apply_bone_impulse(bn, dir * mag)
	elif frame_in_test >= 95:
		_evaluate_test()
		test_idx += 1
		if test_idx >= total_tests:
			_print_summary()
			quit(0)
			return true
		_start_next_test()
	return false

func _evaluate_test() -> void:
	var hips_rb: RigidBody3D = cur_rig.bodies["mixamorig_Hips"]
	var head_rb: RigidBody3D = cur_rig.bodies["mixamorig_Head"]
	var hp := hips_rb.global_position
	var hdp := head_rb.global_position

	var has_nan := false
	var max_dist := 0.0
	var min_y := 999.0
	var max_sync := 0.0
	for d in cur_rig.body_data:
		var rb: RigidBody3D = d["rb"]
		var p := rb.global_position
		if not p.is_finite():
			has_nan = true
			continue
		max_dist = maxf(max_dist, p.distance_to(hp))
		min_y = minf(min_y, p.y)
		var bw: Transform3D = cur_skel.global_transform * cur_skel.get_bone_global_pose(int(d["bidx"]))
		max_sync = maxf(max_sync, absf(p.y - bw.origin.y))

	worst_sync_err = maxf(worst_sync_err, max_sync)
	min_hips_y_all = minf(min_hips_y_all, hp.y)
	max_hips_y_all = maxf(max_hips_y_all, hp.y)
	max_spread_all = maxf(max_spread_all, max_dist)
	max_head_y_final = maxf(max_head_y_final, hdp.y)

	var bn: String = BONES[test_idx % BONES.size()]
	var mag: float = IMPULSES[(test_idx / BONES.size()) % IMPULSES.size()]

	var reasons: Array[String] = []
	if has_nan:
		reasons.append("NaN")
	if max_dist > 2.2:
		reasons.append("EXPLODE(%.2fm)" % max_dist)
	if min_y < -0.05 or hp.y < -0.05:
		reasons.append("TUNNEL(y=%.3f)" % min_y)
	if hp.y > 0.75:
		reasons.append("FLOATING_HIPS(y=%.2f)" % hp.y)

	if not reasons.is_empty():
		failed += 1
		if fail_details.size() < 15:
			fail_details.append("#%02d %s imp=%.0f: %s" % [test_idx + 1, bn.replace("mixamorig_", ""), mag, ", ".join(reasons)])
	elif hdp.y > 0.90:
		warned += 1
		if fail_details.size() < 15:
			fail_details.append("#%02d WARN %s imp=%.0f: HEAD_UP(y=%.2f)" % [test_idx + 1, bn.replace("mixamorig_", ""), mag, hdp.y])
	else:
		passed += 1

func _print_summary() -> void:
	print("=== 100 RAGDOLL STRESS TESTS COMPLETE ===")
	print("PASS=%d / %d   WARN=%d   FAIL=%d" % [passed, total_tests, warned, failed])
	print("HIPS_Y_RANGE=[%.3f, %.3f] m" % [min_hips_y_all, max_hips_y_all])
	print("MAX_HEAD_Y_FINAL=%.3f m" % max_head_y_final)
	print("MAX_BONE_SPREAD=%.3f m" % max_spread_all)
	print("WORST_RB_TO_SKEL_Y_DIFF=%.3f m" % worst_sync_err)
	if not fail_details.is_empty():
		print("DETAILS:")
		for fd in fail_details:
			print("  ", fd)

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for c in n.get_children():
		var r := _find_skel(c)
		if r != null: return r
	return null

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null: return r
	return null
