extends RefCounted
class_name TacticalShieldBuilder

## Builds a realistic procedural ballistic tactical riot shield (Node3D).
## Oriented upright facing -Z (front face toward -Z, rear grip/straps toward +Z).
static func build(is_player: bool = true) -> Node3D:
	var root := Node3D.new()
	root.name = "TacticalRiotShield"

	# Materials
	var poly_mat := StandardMaterial3D.new()
	poly_mat.albedo_color = Color(0.11, 0.13, 0.16)
	poly_mat.metallic = 0.28
	poly_mat.roughness = 0.56

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.28, 0.31, 0.36)
	steel_mat.metallic = 0.88
	steel_mat.roughness = 0.28

	var dark_iron := StandardMaterial3D.new()
	dark_iron.albedo_color = Color(0.16, 0.18, 0.21)
	dark_iron.metallic = 0.82
	dark_iron.roughness = 0.36

	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.14, 0.36, 0.54, 0.46)
	glass_mat.metallic = 0.18
	glass_mat.roughness = 0.08
	glass_mat.rim_enabled = true
	glass_mat.rim = 0.65

	var trim_mat := StandardMaterial3D.new()
	if is_player:
		trim_mat.albedo_color = Color(0.16, 0.52, 0.96)
		trim_mat.metallic = 0.55
		trim_mat.roughness = 0.28
		trim_mat.emission_enabled = true
		trim_mat.emission = Color(0.14, 0.48, 0.92)
		trim_mat.emission_energy_multiplier = 0.35
	else:
		trim_mat.albedo_color = Color(0.46, 0.16, 0.14)
		trim_mat.metallic = 0.45
		trim_mat.roughness = 0.42

	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.08, 0.09, 0.10)
	pad_mat.metallic = 0.05
	pad_mat.roughness = 0.88

	# Shield dimensions: ~0.78m wide x 1.18m tall x 0.055m thick
	# Viewport opening at y in [0.22, 0.42], x in [-0.24, 0.24]
	var t := 0.055

	# 1. Main ballistic polymer panels split around real recessed viewport opening
	_add_box(root, Vector3(0.76, 0.78, t), Vector3(0.0, -0.17, 0.0), poly_mat)     # Lower main plate
	_add_box(root, Vector3(0.76, 0.18, t), Vector3(0.0, 0.51, 0.0), poly_mat)      # Upper brow plate
	_add_box(root, Vector3(0.14, 0.20, t), Vector3(-0.31, 0.32, 0.0), poly_mat)    # Left cheek
	_add_box(root, Vector3(0.14, 0.20, t), Vector3(0.31, 0.32, 0.0), poly_mat)     # Right cheek

	# 2. Angled front armor chest-plate & chamfered bottom skirt
	_add_box(root, Vector3(0.68, 0.50, 0.024), Vector3(0.0, -0.14, -0.032), steel_mat)
	var skirt := _add_box(root, Vector3(0.76, 0.12, t), Vector3(0.0, -0.58, 0.015), dark_iron)
	skirt.rotation_degrees = Vector3(14.0, 0.0, 0.0)
	var brow := _add_box(root, Vector3(0.76, 0.09, t), Vector3(0.0, 0.61, 0.012), dark_iron)
	brow.rotation_degrees = Vector3(-14.0, 0.0, 0.0)

	# 3. Steel perimeter frame bars
	_add_box(root, Vector3(0.045, 1.18, t + 0.018), Vector3(-0.385, 0.02, 0.0), steel_mat) # Left rail
	_add_box(root, Vector3(0.045, 1.18, t + 0.018), Vector3(0.385, 0.02, 0.0), steel_mat)  # Right rail
	_add_box(root, Vector3(0.81, 0.045, t + 0.020), Vector3(0.0, 0.59, 0.0), steel_mat)    # Top cap
	_add_box(root, Vector3(0.81, 0.045, t + 0.020), Vector3(0.0, -0.55, 0.0), steel_mat)   # Bottom cap

	# 4. Recessed ballistic tinted glass viewport + bolted bezel
	_add_box(root, Vector3(0.49, 0.21, 0.022), Vector3(0.0, 0.32, -0.008), glass_mat)
	_add_box(root, Vector3(0.52, 0.028, 0.072), Vector3(0.0, 0.425, 0.0), dark_iron)       # Top bezel
	_add_box(root, Vector3(0.52, 0.028, 0.072), Vector3(0.0, 0.215, 0.0), dark_iron)       # Bottom bezel
	_add_box(root, Vector3(0.028, 0.23, 0.072), Vector3(-0.255, 0.32, 0.0), dark_iron)     # Left bezel
	_add_box(root, Vector3(0.028, 0.23, 0.072), Vector3(0.255, 0.32, 0.0), dark_iron)      # Right bezel

	# 5. Subtle tactical accent trim strip (blue for player, muted crimson for enemy)
	_add_box(root, Vector3(0.68, 0.032, 0.014), Vector3(0.0, 0.145, -0.038), trim_mat)
	_add_box(root, Vector3(0.68, 0.026, 0.014), Vector3(0.0, -0.44, -0.038), trim_mat)

	# 6. Horizontal steel reinforcement ribs on front armor
	for ry in [-0.30, -0.02]:
		_add_box(root, Vector3(0.70, 0.028, 0.018), Vector3(0.0, ry, -0.044), dark_iron)

	# 7. Raised steel hex rivets around frame & viewport bezel
	var rivet_mesh := CylinderMesh.new()
	rivet_mesh.top_radius = 0.014
	rivet_mesh.bottom_radius = 0.014
	rivet_mesh.height = 0.022
	rivet_mesh.radial_segments = 6
	var rivet_pts := [
		Vector2(-0.34, 0.54), Vector2(0.0, 0.54), Vector2(0.34, 0.54),
		Vector2(-0.34, 0.18), Vector2(0.34, 0.18),
		Vector2(-0.34, -0.14), Vector2(0.34, -0.14),
		Vector2(-0.34, -0.48), Vector2(0.0, -0.48), Vector2(0.34, -0.48),
		Vector2(-0.18, 0.425), Vector2(0.18, 0.425),
		Vector2(-0.18, 0.215), Vector2(0.18, 0.215),
	]
	for pt in rivet_pts:
		var rv := MeshInstance3D.new()
		rv.mesh = rivet_mesh
		rv.material_override = steel_mat
		rv.position = Vector3(pt.x, pt.y, -0.040)
		rv.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		root.add_child(rv)

	# 8. Rear ergonomics (visible in third-person!): forearm pad, dual straps, vertical grip
	_add_box(root, Vector3(0.16, 0.28, 0.032), Vector3(-0.08, 0.04, 0.042), pad_mat)       # Elbow/forearm pad
	_add_box(root, Vector3(0.24, 0.035, 0.048), Vector3(-0.08, 0.12, 0.068), dark_iron)    # Upper strap
	_add_box(root, Vector3(0.24, 0.035, 0.048), Vector3(-0.08, -0.04, 0.068), dark_iron)   # Lower strap
	_add_box(root, Vector3(0.038, 0.22, 0.065), Vector3(0.14, 0.04, 0.072), pad_mat)       # Vertical grip handle
	_add_box(root, Vector3(0.042, 0.028, 0.065), Vector3(0.14, 0.14, 0.048), steel_mat)    # Grip top mount
	_add_box(root, Vector3(0.042, 0.028, 0.065), Vector3(0.14, -0.06, 0.048), steel_mat)   # Grip bottom mount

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
