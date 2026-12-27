extends RefCounted
class_name ThorHammerBuilder

## Builds a detailed procedural Mjolnir-inspired tactical war hammer (Node3D).
## Oriented upright with handle along Y (pommel down, hammer head at +Y).
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "ThorHammerMjolnir"

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.56, 0.60, 0.66)
	steel_mat.metallic = 0.92
	steel_mat.roughness = 0.22

	var dark_iron := StandardMaterial3D.new()
	dark_iron.albedo_color = Color(0.18, 0.20, 0.24)
	dark_iron.metallic = 0.85
	dark_iron.roughness = 0.34

	var leather_mat := StandardMaterial3D.new()
	leather_mat.albedo_color = Color(0.24, 0.14, 0.09)
	leather_mat.metallic = 0.05
	leather_mat.roughness = 0.82

	var rune_mat := StandardMaterial3D.new()
	rune_mat.albedo_color = Color(0.32, 0.90, 1.0)
	rune_mat.emission_enabled = true
	rune_mat.emission = Color(0.24, 0.86, 1.0)
	rune_mat.emission_energy_multiplier = 2.6
	rune_mat.roughness = 0.18

	# 1. Leather-wrapped handle + steel grip rings
	var handle := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.026
	hm.bottom_radius = 0.028
	hm.height = 0.56
	hm.radial_segments = 12
	handle.mesh = hm
	handle.material_override = leather_mat
	handle.position = Vector3(0.0, 0.18, 0.0)
	root.add_child(handle)

	for ry in [-0.02, 0.08, 0.18, 0.28, 0.38]:
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.032
		rm.bottom_radius = 0.032
		rm.height = 0.018
		rm.radial_segments = 12
		ring.mesh = rm
		ring.material_override = dark_iron
		ring.position = Vector3(0.0, ry, 0.0)
		root.add_child(ring)

	# 2. Steel pommel cap
	var pommel := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.038
	pm.bottom_radius = 0.028
	pm.height = 0.055
	pm.radial_segments = 8
	pommel.mesh = pm
	pommel.material_override = steel_mat
	pommel.position = Vector3(0.0, -0.11, 0.0)
	root.add_child(pommel)

	# 3. Heavy beveled steel hammer head (centered at y = 0.52)
	var head_core := _add_box(root, Vector3(0.22, 0.20, 0.34), Vector3(0.0, 0.52, 0.0), steel_mat)
	head_core.name = "HammerHead"
	# Beveled striking face caps (front -Z & back +Z)
	_add_box(root, Vector3(0.18, 0.16, 0.035), Vector3(0.0, 0.52, -0.182), dark_iron)
	_add_box(root, Vector3(0.18, 0.16, 0.035), Vector3(0.0, 0.52, 0.182), dark_iron)
	# Top crown plate & neck collar
	_add_box(root, Vector3(0.18, 0.035, 0.28), Vector3(0.0, 0.632, 0.0), dark_iron)
	_add_box(root, Vector3(0.12, 0.038, 0.18), Vector3(0.0, 0.41, 0.0), dark_iron)

	# 4. Glowing cyan electric rune strips along both sides & striking faces
	_add_box(root, Vector3(0.228, 0.022, 0.26), Vector3(0.0, 0.56, 0.0), rune_mat)
	_add_box(root, Vector3(0.228, 0.022, 0.26), Vector3(0.0, 0.48, 0.0), rune_mat)
	_add_box(root, Vector3(0.14, 0.022, 0.405), Vector3(0.0, 0.52, 0.0), rune_mat)

	return root

static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
