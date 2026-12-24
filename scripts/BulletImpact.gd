extends Node3D

@onready var decal: Decal = $BulletHole
@onready var debris: GPUParticles3D = $Debris
@onready var dust: GPUParticles3D = $DustPuff

func _ready() -> void:
	if decal != null and decal.texture_albedo == null:
		var abs_path := ProjectSettings.globalize_path("res://assets/textures/bullet_hole.png")
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				decal.texture_albedo = ImageTexture.create_from_image(img)

func setup(hit_pos: Vector3, hit_normal: Vector3, lifetime: float = 15.0) -> void:
	global_position = hit_pos

	# Die lokale Y-Achse des Node3D auf die Wand-Normale ausrichten:
	# -> Decal projiziert entlang -Y IN die Wand hinein
	# -> Partikel fliegen entlang +Y AUS der Wand heraus
	var n := hit_normal.normalized()
	if n.length_squared() < 0.001:
		n = Vector3.UP
	var ref := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var x := ref.cross(n).normalized()
	var z := x.cross(n).normalized()
	global_basis = Basis(x, n, z)

	# Leicht zufällige Drehung, damit nicht jedes Loch gleich aussieht
	rotate_object_local(Vector3.UP, randf() * TAU)

	if debris != null:
		debris.emitting = true
	if dust != null:
		dust.emitting = true

	# Nach X Sekunden langsam aufräumen, damit die Performance bei 30 Waffen stabil bleibt
	await get_tree().create_timer(lifetime).timeout
	queue_free()
