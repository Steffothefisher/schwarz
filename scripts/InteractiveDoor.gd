extends Node3D
class_name InteractiveDoor

## Proximity-triggered interactive door (sliding elevator doors, castle portcullis, or warehouse roll-up bay).
## Opens smoothly when Player or Enemy enters its Area3D trigger zone and closes when cleared.

var open_mode: String = "slide_up" # "slide_up" or "split_x"
var door_size: Vector3 = Vector3(6.0, 5.0, 0.5)
var slide_dist: float = 4.6
var open_speed: float = 4.2
var is_open: bool = false
var open_amount: float = 0.0
var bodies_inside: int = 0

var panel_a: AnimatableBody3D = null
var panel_b: AnimatableBody3D = null
var status_mat: StandardMaterial3D = null

func setup(pos: Vector3, sz: Vector3, mode: String, mat: Material, trigger_radius: float = 8.5, indicator_col: Color = Color(0.22, 0.92, 0.65)) -> void:
	position = pos
	door_size = sz
	open_mode = mode
	slide_dist = (sz.y - 0.35) if mode == "slide_up" else (sz.x * 0.48)

	if mode == "split_x":
		var half_w := sz.x * 0.5
		panel_a = _make_panel(Vector3(-half_w * 0.5, sz.y * 0.5, 0.0), Vector3(half_w, sz.y, sz.z), mat)
		panel_b = _make_panel(Vector3(half_w * 0.5, sz.y * 0.5, 0.0), Vector3(half_w, sz.y, sz.z), mat)
	else:
		panel_a = _make_panel(Vector3(0.0, sz.y * 0.5, 0.0), sz, mat)

	# Subtle status indicator bar above the doorway
	status_mat = StandardMaterial3D.new()
	status_mat.albedo_color = indicator_col
	status_mat.emission_enabled = true
	status_mat.emission = indicator_col
	status_mat.emission_energy_multiplier = 1.6
	var lamp := MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(minf(sz.x * 0.6, 3.2), 0.16, sz.z + 0.16)
	lamp.mesh = lbm
	lamp.position = Vector3(0.0, sz.y + 0.25, 0.0)
	lamp.material_override = status_mat
	add_child(lamp)

	# Proximity trigger Area3D (detects Player layer 2 & Enemy layer 4)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2 | 4
	area.monitoring = true
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(trigger_radius * 2.0, sz.y + 2.0, trigger_radius * 2.0)
	cs.shape = bsh
	area.position = Vector3(0.0, sz.y * 0.4, 0.0)
	area.add_child(cs)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	add_child(area)

func _make_panel(local_pos: Vector3, sz: Vector3, mat: Material) -> AnimatableBody3D:
	var ab := AnimatableBody3D.new()
	ab.position = local_pos
	ab.collision_layer = 1
	ab.collision_mask = 0
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	ab.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	ab.add_child(cs)
	add_child(ab)
	return ab

func _on_body_entered(_b: Node3D) -> void:
	bodies_inside += 1
	is_open = true

func _on_body_exited(_b: Node3D) -> void:
	bodies_inside = maxi(0, bodies_inside - 1)
	if bodies_inside == 0:
		is_open = false

func _physics_process(delta: float) -> void:
	var target := 1.0 if is_open else 0.0
	if absf(open_amount - target) < 0.002:
		return
	open_amount = move_toward(open_amount, target, open_speed * delta * 0.35)
	var eased := 1.0 - pow(1.0 - open_amount, 3.0)
	if open_mode == "split_x":
		var half_w := door_size.x * 0.5
		if panel_a != null:
			panel_a.position.x = -half_w * 0.5 - slide_dist * eased
		if panel_b != null:
			panel_b.position.x = half_w * 0.5 + slide_dist * eased
	else:
		if panel_a != null:
			panel_a.position.y = door_size.y * 0.5 + slide_dist * eased
	if status_mat != null:
		status_mat.emission_energy_multiplier = 2.4 if is_open else 1.2
