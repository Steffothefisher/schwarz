extends SceneTree

## Real in-game VFX Verification Test:
##   Panel 1: Sniper Headshot   -> checks Vefects Blood Burst + 3D Decal
##   Panel 2: Knife Headshot    -> checks Vefects Blood Burst + 3D Decal
##   Panel 3: Flamethrower      -> checks Vefects Stylized Fire Pool
## Saves a clean 3x1 labeled sheet: res://screens/vfx_weapons_qa.png

const TILE_W := 640
const TILE_H := 360

var main_ref: Node = null
var sheet: Image = null
var cam: Camera3D = null
var phase := 0
var frames := 0

func _init() -> void:
	sheet = Image.create(TILE_W * 3, TILE_H, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.06, 0.08, 1.0))
	var sc := load("res://scenes/Main.tscn") as PackedScene
	main_ref = sc.instantiate()
	root.add_child(main_ref)
	call_deferred("_setup")

func _setup() -> void:
	main_ref.call("start_game")
	# Keep 1 dummy frozen off-screen? We'll place 3 clean targets right in front of our QA camera!
	for e in main_ref.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main_ref.enemies.clear()
	main_ref.player.hp = 99999.0
	main_ref.player.set_physics_process(false)
	main_ref.player.visible = false

	cam = Camera3D.new()
	cam.fov = 52.0
	cam.current = true
	main_ref.add_child(cam)
	cam.global_position = Vector3(0.0, 2.0, 6.2)
	cam.look_at(Vector3(0.0, 1.25, 0.0), Vector3.UP)

	# Keep wave spawner quiet
	main_ref.is_paused = false
	main_ref.set_process(false)

	# Add crisp close-up fill light so dark marble floor & VFX read clearly
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.0, 3.8, 3.2)
	fill.light_energy = 5.0
	fill.omni_range = 16.0
	main_ref.add_child(fill)

func _spawn_dummy(pos: Vector3) -> Node3D:
	var enemy_cls := load("res://scripts/Enemy.gd") as Script
	var e := CharacterBody3D.new()
	e.set_script(enemy_cls)
	main_ref.add_child(e)
	e.call("setup", "trooper", 1, main_ref, main_ref.player)
	e.global_position = pos
	e.rotation.y = 0.0
	e.set_physics_process(false)
	main_ref.enemies.append(e)
	return e

func _count_vfx() -> Dictionary:
	var decals := 0
	var v_blood := 0
	var v_fire := 0
	for ch in main_ref.get_children():
		if ch is Decal:
			decals += 1
		elif ch.name.contains("VFX_Splat"):
			v_blood += 1
		elif ch.name.contains("Flame") or ch.name.contains("VFX_Stylized_Fire"):
			v_fire += 1
	for fp in main_ref.fire_pools:
		var fn: Node = fp.get("node", null)
		if is_instance_valid(fn):
			for c in fn.get_children():
				if c.name.contains("VFX_Stylized_Fire"):
					v_fire += 1
	return {"decals": decals, "blood": v_blood, "fire": v_fire}

func _clear_stage() -> void:
	for e in main_ref.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main_ref.enemies.clear()
	for d in main_ref.bullet_decals:
		if is_instance_valid(d):
			d.queue_free()
	main_ref.bullet_decals.clear()
	for fp in main_ref.fire_pools:
		var fn: Node = fp.get("node", null)
		if is_instance_valid(fn):
			fn.queue_free()
	main_ref.fire_pools.clear()
	for rg in main_ref.ragdolls:
		if is_instance_valid(rg):
			rg.queue_free()
	main_ref.ragdolls.clear()
	for ch in main_ref.get_children():
		if ch is Decal or ch.name.contains("VFX_Splat") or ch is Projectile or ch is RigidBody3D:
			ch.queue_free()

func _capture_panel(idx: int, label_txt: String) -> void:
	var counts := _count_vfx()
	var img := root.get_viewport().get_texture().get_image()
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
		img.resize(TILE_W, TILE_H, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(0, 0, TILE_W, TILE_H), Vector2i(idx * TILE_W, 0))
	print("PANEL_%d %-14s | decals=%d vefects_blood=%d vefects_fire=%d" % [
		idx + 1, label_txt, counts["decals"], counts["blood"], counts["fire"]
	])

func _process(_delta: float) -> bool:
	if cam != null:
		cam.current = true
		cam.global_position = Vector3(0.0, 2.35, 6.8)
		cam.look_at(Vector3(0.0, 0.95, 0.0), Vector3.UP)
	frames += 1
	if phase == 0:
		if frames == 15:
			_clear_stage()
			var e1 := _spawn_dummy(Vector3(0.0, 0.0, 0.0))
			var hpos := Vector3(0.0, 1.65, 0.0)
			main_ref.player.weapon = "sniper"
			main_ref.call("on_enemy_hit", e1, 180.0, true, hpos, Vector3(0.0, 0.0, -1.0))
			e1.call("take_damage", 180.0, true, hpos, Vector3(0.0, 0.0, -1.0))
		elif frames == 19:
			_capture_panel(0, "SNIPER_HS")
			phase = 1
			frames = 0
	elif phase == 1:
		if frames == 10:
			_clear_stage()
			var e2 := _spawn_dummy(Vector3(0.0, 0.0, 0.0))
			var hpos2 := Vector3(0.0, 1.65, 0.0)
			main_ref.player.weapon = "knife"
			e2.last_hit_kind = "knife"
			main_ref.call("on_enemy_hit", e2, 160.0, true, hpos2, Vector3(0.0, 0.0, -1.0))
			e2.call("take_damage", 160.0, true, hpos2, Vector3(0.0, 0.0, -1.0))
		elif frames == 14:
			_capture_panel(1, "KNIFE_HS")
			phase = 2
			frames = 0
	elif phase == 2:
		if frames == 10:
			_clear_stage()
			main_ref.player.weapon = "flamethrower"
			main_ref.call("spawn_fire_pool", Vector3(-1.1, 0.05, 0.2))
			main_ref.call("spawn_fire_pool", Vector3(0.0, 0.05, -0.4))
			main_ref.call("spawn_fire_pool", Vector3(1.1, 0.05, 0.2))
		elif frames == 38:
			_capture_panel(2, "FLAMETHROWER")
			sheet.save_png("res://screens/vfx_weapons_qa.png")
			print("SAVED_VFX_WEAPONS_QA res://screens/vfx_weapons_qa.png")
			quit(0)
			return true
	return false
