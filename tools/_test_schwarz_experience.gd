extends SceneTree

var _frames := 0
var _main: Node = null

func _init() -> void:
	_main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(_main)

func _assert_ok(label: String, cond: bool, detail := "") -> bool:
	print("[%s] %s %s" % ["PASS" if cond else "FAIL", label, detail])
	return cond

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 10:
		_main.call("switch_level", "lobby")
		_main.call("start_game")
	if _frames == 22:
		var p: Node = _main.player
		var all_ok := true
		all_ok = _assert_ok("DEFAULT_MODE", _main.game_mode == "schwarz_experience", "mode=%s" % _main.game_mode) and all_ok
		all_ok = _assert_ok("WAVE1_SILENCED_SELECTED", p.weapon == "silenced_pistol" and p.ammo == 12, "weapon=%s ammo=%d" % [p.weapon, p.ammo]) and all_ok
		all_ok = _assert_ok("WAVE1_MELEE_KNIFE_UNLOCKED_NO_BOW", p.is_weapon_unlocked("melee_fists") and p.is_weapon_unlocked("dualswords") and p.is_weapon_unlocked("riot_shield") and p.is_weapon_unlocked("knife") and p.is_weapon_unlocked("silenced_pistol") and not p.is_weapon_unlocked("pistols") and not p.is_weapon_unlocked("bow") and not p.is_weapon_unlocked("railgun")) and all_ok
		var w1_dm: float = float(_main.enemies[0].get("dmg_mult")) if _main.enemies.size() > 0 else -1.0
		all_ok = _assert_ok("WAVE1_DMG_MULT_045", is_equal_approx(w1_dm, 0.45), "dmg_mult=%.2f" % w1_dm) and all_ok
		all_ok = _assert_ok("RELOAD_LOCKED_1", is_equal_approx(float(_main.get("reload_speed_mult")), 1.0), "reload_mult=%.2f" % float(_main.get("reload_speed_mult"))) and all_ok
		all_ok = _assert_ok("BT_10S_NO_INF", is_equal_approx(p.bullet_time, 10.0) and is_equal_approx(p.max_bullet_time, 10.0) and not p.infinite_bt, "bt=%.1f/%.1f inf=%s" % [p.bullet_time, p.max_bullet_time, str(p.infinite_bt)]) and all_ok
		all_ok = _assert_ok("GRENADES_1", p.grenades == 1, "grn=%d" % p.grenades) and all_ok
		all_ok = _assert_ok("ZIP_5", p.zip_charges_left == 5, "zip=%d" % p.zip_charges_left) and all_ok

		# Simulate taking damage & spending BT, then killing a Wave 1 enemy
		p.hp = 50.0
		p.bullet_time = 6.0
		var unlocked_before: int = p.exp_unlocked_weapons.size()
		_main.call("on_enemy_killed", _main.enemies[0], false)
		all_ok = _assert_ok("KILL_NO_HEAL", is_equal_approx(p.hp, 50.0), "hp=%.1f" % p.hp) and all_ok
		all_ok = _assert_ok("KILL_NO_BT_REFILL", is_equal_approx(p.bullet_time, 6.0), "bt=%.1f" % p.bullet_time) and all_ok
		all_ok = _assert_ok("KILL_NO_GRENADE_REFILL", p.grenades == 1, "grn=%d" % p.grenades) and all_ok
		all_ok = _assert_ok("KILL_NO_PISTOL_MAG_BONUS", p.exp_pistol_reserve_mags == 0, "reserve_mags=%d" % p.exp_pistol_reserve_mags) and all_ok

		# Verify excluded weapons remain in global WEAPON_ORDER (for all_guns / spiral)
		# but are NOT unlocked in schwarz_experience!
		var w_ord: Array = p.get("WEAPON_ORDER")
		var global_kept: bool = ("emp" in w_ord) and ("landshark" in w_ord) and ("dog" in w_ord) and ("balloon_crossbow" in w_ord)
		var exp_excluded: bool = not p.is_weapon_unlocked("emp") and not p.is_weapon_unlocked("landshark") and not p.is_weapon_unlocked("dog") and not p.is_weapon_unlocked("balloon_crossbow")
		all_ok = _assert_ok("EXP_ONLY_EXCLUSION", global_kept and exp_excluded, "global=%d" % w_ord.size()) and all_ok

		# Verify Wave 11 unlocks #12 (sniper) with 5 loaded + 5 reserve (2x real mag = 10 total!)
		p.weapon_ammo_cache.clear()
		p.weapon_reserve_cache.clear()
		_main.set("wave", 11)
		_main.call("spawn_wave", 11)
		var sn_loaded: int = int(p.weapon_ammo_cache.get("sniper", 0))
		var sn_res: int = int(p.weapon_reserve_cache.get("sniper", 0))
		all_ok = _assert_ok("WAVE11_UNLOCKS_SNIPER_2MAGS", p.is_weapon_unlocked("sniper") and sn_loaded == 5 and sn_res == 5 and not p.is_weapon_unlocked("heavy_mg"), "sniper=%d/5 (%d)" % [sn_loaded, sn_res]) and all_ok

		# Verify auto-downgrade follows exact strength ladder when ammo AND reserve are 0
		p.select_weapon("sniper")
		p.ammo = 0
		p.weapon_reserve_cache["sniper"] = 0
		p.weapon_ammo_cache["revolver"] = 6
		p.weapon_reserve_cache["revolver"] = 6
		p.call("_start_reload")
		all_ok = _assert_ok("DOWNGRADE_SNIPER_TO_REVOLVER", p.weapon == "revolver", "weapon=%s" % p.weapon) and all_ok
		p.ammo = 0
		p.weapon_reserve_cache["revolver"] = 0
		p.weapon_ammo_cache["revolver"] = 0
		p.call("_start_reload")
		all_ok = _assert_ok("DOWNGRADE_REVOLVER_TO_BOW", p.weapon == "bow", "weapon=%s" % p.weapon) and all_ok

		# Advance to Wave 2: full HP, zip reset to 5, dualswords removed & auto-switched!
		p.zip_charges_left = 1
		p.select_weapon("dualswords")
		_main.set("wave", 2)
		_main.call("spawn_wave", 2)
		all_ok = _assert_ok("WAVE2_FULL_HP", is_equal_approx(p.hp, p.max_hp), "hp=%.1f/%.1f" % [p.hp, p.max_hp]) and all_ok
		all_ok = _assert_ok("WAVE2_BT_REFILL_10S", is_equal_approx(p.bullet_time, 10.0), "bt=%.1f" % p.bullet_time) and all_ok
		all_ok = _assert_ok("WAVE2_ZIP_RESET_5", p.zip_charges_left == 5, "zip=%d" % p.zip_charges_left) and all_ok
		all_ok = _assert_ok("WAVE2_NO_DUALSWORDS", not p.is_weapon_unlocked("dualswords") and p.weapon != "dualswords", "weapon=%s unlocked=%s" % [p.weapon, str(p.exp_unlocked_weapons)]) and all_ok

		# Verify endless knife refills cleanly from 0 instead of sticking at 0!
		p.select_weapon("knife")
		p.ammo = 0
		p.call("_start_reload")
		all_ok = _assert_ok("KNIFE_ENDLESS_REFILL", p.ammo == p.max_ammo and p.ammo == 5, "knife_ammo=%d/%d" % [p.ammo, p.max_ammo]) and all_ok

		# Verify headshot kill instantly resets throwing knife cooldown!
		p.select_weapon("knife")
		p.fire_cooldown = 2.0
		p.throw_cooldown = 2.0
		_main.call("on_enemy_killed", _main.enemies[0], true)
		all_ok = _assert_ok("HEADSHOT_RESETS_KNIFE_CD", is_equal_approx(p.fire_cooldown, 0.0) and is_equal_approx(p.throw_cooldown, 0.0), "cd=%.2f" % p.fire_cooldown) and all_ok

		# Simulate dying with 168 ammo and restarting -> MUST reset cleanly to 12 silenced_pistol!
		p.ammo = 168
		p.weapon_ammo_cache["silenced_pistol"] = 168
		_main.call("start_game")
		all_ok = _assert_ok("RESPAWN_SILENCED_EXACT_12", p.weapon == "silenced_pistol" and p.ammo == 12 and int(p.weapon_ammo_cache.get("silenced_pistol", -1)) == 12, "ammo=%d cache=%d" % [p.ammo, int(p.weapon_ammo_cache.get("silenced_pistol", -1))]) and all_ok

		print("SCHWARZ_EXPERIENCE_OVERALL=%s" % ("PASS" if all_ok else "FAIL"))
		quit(0 if all_ok else 1)
		return true
	return false
