extends Node
class_name SquadCoordinator

## Half-Life / Source Engine inspired CAI_Squad coordinator for Schwarz:
## Shares LastKnownPlayerPos across the squad and enforces limited tactical slots
## so enemies coordinate (attackers suppress, flankers push wide, 1 grenadier flushes cover).

const MAX_ATTACKERS := 4 # 2x more simultaneous shooters!
const MAX_FLANKERS := 4

var last_known_pos: Vector3 = Vector3(0, 1.0, 34.0) # Full Z-length!
var last_seen_time: float = -10.0
var grenade_cooldown: float = 4.0

var attack_slots: Dictionary = {} # instance_id -> true
var flank_slots: Dictionary = {} # instance_id -> true
var danger_positions: Array[Vector3] = []
var cover_fire_timer: float = 0.0

func reset() -> void:
	attack_slots.clear()
	flank_slots.clear()
	danger_positions.clear()
	cover_fire_timer = 0.0
	grenade_cooldown = 4.0
	last_seen_time = -10.0

func _process(delta: float) -> void:
	grenade_cooldown = maxf(0.0, grenade_cooldown - delta)
	cover_fire_timer = maxf(0.0, cover_fire_timer - delta)
	danger_positions.clear()

func report_evade_cover() -> void:
	# Signals allies to lay down covering bursts while a teammate sprints from a grenade!
	cover_fire_timer = 2.0

func is_cover_fire_needed() -> bool:
	return cover_fire_timer > 0.0

func report_player_seen(pos: Vector3) -> void:
	last_known_pos = pos
	last_seen_time = Time.get_ticks_msec() * 0.001

func report_danger(pos: Vector3) -> void:
	danger_positions.append(pos)

func is_danger_near(pos: Vector3, radius: float = 9.0) -> Vector3:
	for dp in danger_positions:
		if pos.distance_to(dp) < radius:
			return dp
	return Vector3.INF

func claim_attack(id: int) -> bool:
	if attack_slots.has(id):
		return true
	if attack_slots.size() < MAX_ATTACKERS:
		attack_slots[id] = true
		flank_slots.erase(id)
		return true
	return false

func claim_flank(id: int) -> bool:
	if flank_slots.has(id):
		return true
	if flank_slots.size() < MAX_FLANKERS:
		flank_slots[id] = true
		attack_slots.erase(id)
		return true
	return false

func try_claim_grenade() -> bool:
	if grenade_cooldown <= 0.0:
		grenade_cooldown = 9.5
		return true
	return false

func release_all(id: int) -> void:
	attack_slots.erase(id)
	flank_slots.erase(id)

func get_stats() -> Dictionary:
	return {
		"attackers": attack_slots.size(),
		"flankers": flank_slots.size(),
		"grenade_cd": grenade_cooldown
	}
