extends RefCounted
class_name Tactics

## First-class Callable tactics library for AI Arena 20v20!
## Assign any combo per team via TeamConfig or the [B] Arena Control Panel.

const TARGET_MODES := ["nearest", "lowest_hp", "heavy_priority", "random"]
const MOVE_MODES := ["utility", "rush_direct", "flank_wide", "hold_cover"]
const SPECIAL_MODES := ["none", "dodge_hop", "burst_focus", "heal_pulse"]

static func get_target_fn(mode: String) -> Callable:
	match mode:
		"lowest_hp": return Callable(Tactics, "pick_lowest_hp")
		"heavy_priority": return Callable(Tactics, "pick_heavy_priority")
		"random": return Callable(Tactics, "pick_random")
		_: return Callable(Tactics, "pick_nearest")

static func get_move_fn(mode: String) -> Callable:
	match mode:
		"rush_direct": return Callable(Tactics, "move_rush_direct")
		"flank_wide": return Callable(Tactics, "move_flank_wide")
		"hold_cover": return Callable(Tactics, "move_hold_cover")
		_: return Callable(Tactics, "move_utility")

static func get_special_fn(mode: String) -> Callable:
	match mode:
		"dodge_hop": return Callable(Tactics, "special_dodge_hop")
		"burst_focus": return Callable(Tactics, "special_burst_focus")
		"heal_pulse": return Callable(Tactics, "special_heal_pulse")
		_: return Callable(Tactics, "special_none")

# --- TARGET PICKERS ---
static func pick_nearest(bot: Node3D, foes: Array) -> Node3D:
	var best: Node3D = null
	var best_d := 999999.0
	for e in foes:
		if not is_instance_valid(e) or e.get("dead"):
			continue
		var d: float = bot.global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best

static func pick_lowest_hp(bot: Node3D, foes: Array) -> Node3D:
	var best: Node3D = null
	var best_sc := 999999.0
	for e in foes:
		if not is_instance_valid(e) or e.get("dead"):
			continue
		var d: float = bot.global_position.distance_to(e.global_position)
		var sc: float = float(e.get("hp")) * 0.7 + d * 0.3
		if sc < best_sc:
			best_sc = sc
			best = e
	return best

static func pick_heavy_priority(bot: Node3D, foes: Array) -> Node3D:
	var best: Node3D = null
	var best_sc := 999999.0
	for e in foes:
		if not is_instance_valid(e) or e.get("dead"):
			continue
		var d: float = bot.global_position.distance_to(e.global_position)
		var r: String = str(e.get("role"))
		var bonus: float = -18.0 if r == "heavy" else (-8.0 if r == "shotgun" else 0.0)
		var sc: float = d + bonus
		if sc < best_sc:
			best_sc = sc
			best = e
	return best

static func pick_random(_bot: Node3D, foes: Array) -> Node3D:
	var alive: Array[Node3D] = []
	for e in foes:
		if is_instance_valid(e) and not e.get("dead"):
			alive.append(e)
	return alive[randi() % alive.size()] if not alive.is_empty() else null

# --- MOVEMENT STRATEGIES ---
static func _sep_vec(bot: Node3D, allies: Array, sep_r: float) -> Vector3:
	var sep := Vector3.ZERO
	for a in allies:
		if a == bot or not is_instance_valid(a) or a.get("dead"):
			continue
		var diff: Vector3 = bot.global_position - a.global_position
		diff.y = 0.0
		var ad := diff.length()
		if ad > 0.01 and ad < sep_r:
			sep += diff.normalized() * ((sep_r - ad) / sep_r) * 1.4
	return sep

static func move_rush_direct(bot: Node3D, target: Node3D, allies: Array, sep_r: float) -> Vector3:
	var to_t := target.global_position - bot.global_position
	to_t.y = 0.0
	var dir := to_t.normalized() if to_t.length() > 0.05 else Vector3.ZERO
	var v := dir * 1.1 + _sep_vec(bot, allies, sep_r)
	return v.normalized() if v.length() > 0.05 else Vector3.ZERO

static func move_flank_wide(bot: Node3D, target: Node3D, allies: Array, sep_r: float) -> Vector3:
	var to_t := target.global_position - bot.global_position
	to_t.y = 0.0
	var dist := to_t.length()
	var dir := to_t.normalized() if dist > 0.05 else Vector3.ZERO
	var right := Vector3(-dir.z, 0.0, dir.x)
	var sgn: float = float(bot.get("flank_sign"))
	var v := (dir * 0.48 + right * (0.95 * sgn)) if dist > 9.0 else (right * sgn - dir * 0.35)
	v += _sep_vec(bot, allies, sep_r)
	return v.normalized() if v.length() > 0.05 else Vector3.ZERO

static func move_hold_cover(bot: Node3D, target: Node3D, allies: Array, sep_r: float) -> Vector3:
	var pref_r := 18.0
	var prof = bot.get("profile")
	if prof != null:
		pref_r = float(prof.get("preferred_range"))
	var to_t := target.global_position - bot.global_position
	to_t.y = 0.0
	var dist := to_t.length()
	var dir := to_t.normalized() if dist > 0.05 else Vector3.ZERO
	var right := Vector3(-dir.z, 0.0, dir.x)
	var sgn: float = float(bot.get("flank_sign"))
	var v := Vector3.ZERO
	if dist < pref_r - 3.0:
		v = -dir * 0.85 + right * (0.35 * sgn)
	elif dist > pref_r + 4.0:
		v = dir * 0.65 + right * (0.35 * sgn)
	else:
		v = right * (0.65 * sgn)
	v += _sep_vec(bot, allies, sep_r)
	return v.normalized() if v.length() > 0.05 else Vector3.ZERO

static func move_utility(_bot: Node3D, _target: Node3D, _allies: Array, _sep_r: float) -> Vector3:
	# Sentinel: ArenaBot runs its full BotProfile Utility-Scoring when movement_name == "utility"
	return Vector3.ZERO

# --- SPECIAL ABILITIES ---
static func special_none(_bot: Node3D, _delta: float) -> void:
	pass

static func special_dodge_hop(bot: Node3D, delta: float) -> void:
	if float(bot.get("was_recently_hit")) > 0.0 and bot.call("is_on_floor") and float(bot.get("jump_cd")) <= 0.0 and randf() < delta * 2.4:
		bot.velocity.y = 8.4
		bot.set("jump_cd", 1.25)

static func special_burst_focus(bot: Node3D, delta: float) -> void:
	var hp_v: float = float(bot.get("hp"))
	var max_v: float = maxf(1.0, float(bot.get("max_hp")))
	if hp_v / max_v < 0.65:
		bot.set("fire_cd", maxf(0.0, float(bot.get("fire_cd")) - delta * 0.55))

static func special_heal_pulse(bot: Node3D, delta: float) -> void:
	var hp_v: float = float(bot.get("hp"))
	var max_v: float = maxf(1.0, float(bot.get("max_hp")))
	if hp_v < max_v and float(bot.get("was_recently_hit")) <= 0.0:
		bot.set("hp", minf(max_v, hp_v + 7.5 * delta))
