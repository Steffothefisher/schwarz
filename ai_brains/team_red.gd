extends RefCounted

# TEAM RED AI BRAIN — Edit this file and press [RELOAD AI] in AI Arena!
# Return Dictionary: { "move": Vector3, "shoot": Node3D (or null), "speed_mult": float }

func think(bot: Node3D, enemies: Array, allies: Array, _delta: float) -> Dictionary:
	# Red default tactic: FOCUS FIRE on the lowest-HP enemy while advancing steadily!
	var best_enemy: Node3D = null
	var best_score: float = 99999.0
	for e in enemies:
		if not is_instance_valid(e) or e.get("dead"):
			continue
		var d: float = bot.global_position.distance_to(e.global_position)
		var hp_val: float = float(e.get("hp"))
		var score: float = hp_val * 0.45 + d * 0.65
		if score < best_score:
			best_score = score
			best_enemy = e

	if best_enemy == null:
		return {"move": Vector3.ZERO, "shoot": null, "speed_mult": 1.0}

	var to_e: Vector3 = best_enemy.global_position - bot.global_position
	to_e.y = 0.0
	var dist: float = to_e.length()
	var dir: Vector3 = to_e.normalized() if dist > 0.05 else Vector3.ZERO
	var right := Vector3(-dir.z, 0.0, dir.x)

	var move: Vector3 = Vector3.ZERO
	if dist > 14.0:
		move = dir
	elif dist > 7.0:
		var sway: float = sin(Time.get_ticks_msec() * 0.002 + float(bot.get("bot_id")))
		move = (dir * 0.25 + right * sway).normalized()
	else:
		move = -dir * 0.5

	for a in allies:
		if a == bot or not is_instance_valid(a) or a.get("dead"):
			continue
		var diff: Vector3 = bot.global_position - a.global_position
		diff.y = 0.0
		var ad: float = diff.length()
		if ad > 0.01 and ad < 2.6:
			move += diff.normalized() * ((2.6 - ad) / 2.6) * 1.3

	return {
		"move": move.normalized() if move.length() > 0.05 else Vector3.ZERO,
		"shoot": best_enemy if dist < 64.0 else null,
		"speed_mult": 1.0,
	}
