extends Node3D
class_name ProjectileTrail

# Camera-billboarded Ribbon Trail + subtle Gold->White-Gray micro sonic rings (0.1m -> 0.2m) + detach_and_fade!
@export var trail_color: Color = Color(0.85, 0.92, 1.0, 0.65)
@export var trail_width: float = 0.06
@export var trail_max_points: int = 18
@export var trail_point_spacing: float = 0.25
@export var fade_out_time: float = 0.25

@export var spawn_rings: bool = true
@export var ring_interval_dist: float = 2.5
@export var ring_start_radius: float = 0.05 # 0.10m diameter
@export var ring_end_scale: float = 2.0     # Expands cleanly to 0.20m diameter
@export var ring_fade_time: float = 0.26
@export var ring_alpha: float = 0.42
@export var ring_start_color: Color = Color(1.0, 0.80, 0.25) # Warm gold near bullet
@export var ring_end_color: Color = Color(0.86, 0.88, 0.90)  # Soft white-gray fading out

var _trail_mesh_inst: MeshInstance3D
var _trail_im: ImmediateMesh
var _trail_mat: StandardMaterial3D
var _points: Array[Vector3] = []
var _is_fading: bool = false
var _fade_alpha: float = 1.0

var _last_ring_pos: Vector3
var _ring_mesh: TorusMesh
var _ring_base_mat: StandardMaterial3D

func _ready() -> void:
	_trail_im = ImmediateMesh.new()

	_trail_mat = StandardMaterial3D.new()
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.vertex_color_use_as_albedo = true
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mat.emission_enabled = true
	_trail_mat.emission = trail_color
	_trail_mat.emission_energy_multiplier = 2.0

	_trail_mesh_inst = MeshInstance3D.new()
	_trail_mesh_inst.mesh = _trail_im
	_trail_mesh_inst.material_override = _trail_mat
	_trail_mesh_inst.top_level = true
	_trail_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail_mesh_inst)

	# Ultra-thin micro TorusMesh (0.10m diameter -> 0.20m diameter)
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = ring_start_radius * 0.82
	_ring_mesh.outer_radius = ring_start_radius
	_ring_mesh.rings = 14
	_ring_mesh.ring_segments = 6

	_ring_base_mat = StandardMaterial3D.new()
	_ring_base_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_base_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_base_mat.albedo_color = Color(ring_start_color.r, ring_start_color.g, ring_start_color.b, ring_alpha)
	_ring_base_mat.emission_enabled = true
	_ring_base_mat.emission = ring_start_color
	_ring_base_mat.emission_energy_multiplier = 1.6

	_last_ring_pos = global_position
	_points.append(global_position)

func _process(delta: float) -> void:
	if _is_fading:
		_fade_alpha -= delta / maxf(0.01, fade_out_time)
		if _fade_alpha <= 0.0:
			queue_free()
			return
		_redraw_ribbon()
		return

	var cur_pos := global_position
	if _points.is_empty() or _points[_points.size() - 1].distance_to(cur_pos) >= trail_point_spacing:
		_points.append(cur_pos)
		if _points.size() > trail_max_points:
			_points.remove_at(0)
	else:
		_points[_points.size() - 1] = cur_pos

	if spawn_rings and cur_pos.distance_to(_last_ring_pos) >= ring_interval_dist:
		var fly_dir := (cur_pos - _last_ring_pos).normalized()
		_spawn_micro_ring(cur_pos, fly_dir)
		_last_ring_pos = cur_pos

	_redraw_ribbon()

func _spawn_micro_ring(pos: Vector3, fly_dir: Vector3) -> void:
	var host: Node = get_tree().current_scene
	if host == null:
		return
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := _ring_base_mat.duplicate() as StandardMaterial3D
	var start_a: float = clampf(ring_alpha * (1.35 if Engine.time_scale < 0.8 else 1.0), 0.0, 0.72)
	mat.albedo_color = Color(ring_start_color.r, ring_start_color.g, ring_start_color.b, start_a)
	mat.emission = ring_start_color
	ring.material_override = mat

	host.add_child(ring)
	ring.global_position = pos

	if fly_dir.length_squared() > 0.001:
		var up := Vector3.UP if absf(fly_dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		ring.look_at(pos + fly_dir, up)
		ring.rotate_object_local(Vector3.RIGHT, PI / 2.0)

	var end_col := Color(ring_end_color.r, ring_end_color.g, ring_end_color.b, 0.0)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * ring_end_scale, ring_fade_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color", end_col, ring_fade_time)
	tw.tween_property(mat, "emission", ring_end_color, ring_fade_time)
	tw.chain().tween_callback(ring.queue_free)

func detach_and_fade() -> void:
	if _is_fading or not is_inside_tree():
		return
	_is_fading = true
	var host: Node = get_tree().current_scene
	if host != null and host != get_parent():
		reparent(host, true)

func _redraw_ribbon() -> void:
	_trail_im.clear_surfaces()
	var count := _points.size()
	if count < 2:
		return

	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cam_pos := cam.global_position

	_trail_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _trail_mat)
	for i in range(count):
		var frac := float(i) / float(count - 1)
		var p := _points[i]

		var dir: Vector3
		if i < count - 1:
			dir = (_points[i + 1] - p).normalized()
		else:
			dir = (p - _points[i - 1]).normalized()

		var to_cam := (cam_pos - p).normalized()
		var side := dir.cross(to_cam).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.UP

		var half_w := trail_width * 0.5 * frac
		var col := trail_color
		col.a = trail_color.a * frac * frac * _fade_alpha

		_trail_im.surface_set_color(col)
		_trail_im.surface_add_vertex(p + side * half_w)
		_trail_im.surface_set_color(col)
		_trail_im.surface_add_vertex(p - side * half_w)

	_trail_im.surface_end()
