extends StaticBody3D
class_name DestructibleLight

## Shootable overhead Schwarz fluorescent light strip:
## shatters with sparks, turns off its OmniLight3D, and contributes to emergency lighting trigger!

var broken: bool = false
var linked_light: OmniLight3D = null
var tube_mesh: MeshInstance3D = null
var orig_mat: Material = null
var main_ref: Node = null

func setup(pos: Vector3, sz: Vector3, mat: Material, p_light: OmniLight3D, p_main: Node) -> void:
	position = pos
	linked_light = p_light
	main_ref = p_main
	collision_layer = 1 # World (shootable!)
	collision_mask = 0

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz + Vector3(0.3, 0.3, 0.3)
	cs.shape = bs
	add_child(cs)

	tube_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	tube_mesh.mesh = bm
	tube_mesh.material_override = mat
	orig_mat = mat
	add_child(tube_mesh)

func take_wall_damage(_amount: float, hit_pos: Vector3, hit_norm: Vector3) -> void:
	if broken:
		return
	broken = true
	var off_mat := StandardMaterial3D.new()
	off_mat.albedo_color = Color(0.08, 0.1, 0.09)
	off_mat.roughness = 0.7
	tube_mesh.material_override = off_mat
	if linked_light != null:
		linked_light.light_energy = 0.0
	if main_ref != null:
		main_ref.on_light_destroyed(hit_pos, hit_norm)

func reset() -> void:
	broken = false
	if tube_mesh != null and orig_mat != null:
		tube_mesh.material_override = orig_mat
