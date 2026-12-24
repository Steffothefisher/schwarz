extends RefCounted

# TEAM BLUE AI BRAIN — Edit this file and press [RELOAD AI] in AI Arena!
# Return Dictionary: { "move": Vector3, "shoot": Node3D (or null), "speed_mult": float }

func think(bot: Node3D, enemies: Array, allies: Array, _delta: float) -> Dictionary:
	var best_enemy: Node3D = null
	var best_dist: float = 99999.0
	for e in enemies:
		if not is_instance_valid(e) or e.get("dead"):
			continue
		var d: float = bot.global_position.distance_to(e.global_position)
		if d < best_dist:
			best_dist = d
			best_enemy = e

	if best_enemy == null:
		return {"move": Vector3.ZERO, "shoot": null, "speed_mult": 1.0}

	var to_e: Vector3 = best_enemy.global_position - bot.global_position
	to_e.y = 0.0
	var dir: Vector3 = to_e.normalized() if to_e.length() > 0.05 else Vector3.ZERO
	var right := Vector3(-dir.z, 0.0, dir.x)

	# Blue default tactic: Coordinated FLANKING + separation!
	var flank_sign: float = -1.0 if (int(bot.get("bot_id")) % 2 == 0) else 1.0
	var move: Vector3 = Vector3.ZERO
	if best_dist > 18.0:
		move = (dir * 0.75 + right * (0.65 * flank_sign)).normalized()
	elif best_dist > 9.0:
		move = right * flank_sign
	else:
		move = (-dir * 0.6 + right * (0.8 * flank_sign)).normalized()

	# Keep spacing from allies
	for a in allies:
		if a == bot or not is_instance_valid(a) or a.get("dead"):
			continue
		var diff: Vector3 = bot.global_position - a.global_position
		diff.y = 0.0
		var ad: float = diff.length()
		if ad > 0.01 and ad < 2.8:
			move += diff.normalized() * ((2.8 - ad) / 2.8) * 1.4

	return {
		"move": move.normalized() if move.length() > 0.05 else Vector3.ZERO,
		"shoot": best_enemy if best_dist < 62.0 else null,
		"speed_mult": 1.08,
	}
