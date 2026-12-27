extends GdUnitTestSuite

## Core Regression Test Suite for Schwarz (powered by gdUnit4 6.2.0)

func test_lobby_destructibles_count() -> void:
	var main: Node = auto_free((load("res://scenes/Main.tscn") as PackedScene).instantiate())
	add_child(main)
	main.call("start_game")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var total: int = main.pillars.size()
	var props := 0
	for p in main.pillars:
		if p.is_prop_mode:
			props += 1
	assert_int(total).is_equal(50)
	assert_int(props).is_equal(34)

func test_clean_restart_removes_projectiles_and_ragdoll() -> void:
	var main: Node = auto_free((load("res://scenes/Main.tscn") as PackedScene).instantiate())
	add_child(main)
	main.call("start_game")
	await get_tree().physics_frame
	main.call("spawn_grenade", Vector3(0.0, 2.0, 0.0), Vector3(0.0, 4.0, -5.0))
	var prop: Node = null
	for p in main.pillars:
		if p.is_prop_mode:
			prop = p
			p.call("take_wall_damage", 999.0, p.global_position, Vector3.UP)
			break
	main.player.call("take_damage", 99999.0)
	await get_tree().physics_frame
	main.call("start_game")
	await get_tree().physics_frame
	var proj_count := 0
	for ch in main.get_children():
		if ch is Projectile:
			proj_count += 1
	assert_int(proj_count).is_equal(0)
	assert_object(main.player.player_ragdoll).is_null()
	assert_bool(main.is_game_over).is_false()
	assert_str(str(main.player.current_anim_state)).is_equal("walk")
	if prop != null:
		assert_bool(bool(prop.prop_broken)).is_false()

func test_headshot_hitbox_accuracy() -> void:
	var main: Node = auto_free((load("res://scenes/Main.tscn") as PackedScene).instantiate())
	add_child(main)
	main.call("start_game")
	await get_tree().physics_frame
	var e: Node = null
	for cand in main.enemies:
		if is_instance_valid(cand) and not cand.dying:
			e = cand
			break
	assert_object(e).is_not_null()
	var head_pt: Vector3 = e.global_position + Vector3(0.0, 1.65, 0.0)
	assert_bool(bool(e.call("is_headshot_pos", head_pt))).is_true()
	assert_bool(bool(e.call("is_headshot_pos", head_pt + Vector3(0.45, 0.0, 0.0)))).is_false()
