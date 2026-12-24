extends Resource
class_name BotProfile

@export_group("Aggression & Range")
@export_range(0.0, 1.0) var aggression: float = 0.5
@export_range(2.0, 35.0) var preferred_range: float = 14.0
@export_range(0.0, 1.0) var retreat_hp_ratio: float = 0.3

@export_group("Movement & Dynamics")
@export_range(0.0, 1.0) var flank_chance: float = 0.5
@export_range(0.0, 1.0) var strafe_intensity: float = 0.6
@export_range(0.0, 1.0) var jump_dodge_chance: float = 0.2
@export_range(0.5, 4.0) var separation_radius: float = 2.6

@export_group("Teamplay & Combat")
@export_range(0.0, 1.0) var focus_fire: float = 0.4
@export_range(0.0, 1.0) var suppression_fear: float = 0.5
@export_range(0.2, 2.0) var reaction_time: float = 0.5

static func make_preset(preset_name: String) -> Resource:
	var p := new()
	match preset_name:
		"rush":
			p.aggression = 0.95
			p.preferred_range = 6.0
			p.retreat_hp_ratio = 0.10
			p.flank_chance = 0.35
			p.strafe_intensity = 0.45
			p.jump_dodge_chance = 0.35
			p.separation_radius = 2.2
			p.focus_fire = 0.50
			p.suppression_fear = 0.15
			p.reaction_time = 0.35
		"tactical":
			p.aggression = 0.55
			p.preferred_range = 15.0
			p.retreat_hp_ratio = 0.32
			p.flank_chance = 0.72
			p.strafe_intensity = 0.70
			p.jump_dodge_chance = 0.25
			p.separation_radius = 2.8
			p.focus_fire = 0.75
			p.suppression_fear = 0.55
			p.reaction_time = 0.45
		"sniper":
			p.aggression = 0.22
			p.preferred_range = 28.0
			p.retreat_hp_ratio = 0.45
			p.flank_chance = 0.30
			p.strafe_intensity = 0.50
			p.jump_dodge_chance = 0.12
			p.separation_radius = 3.2
			p.focus_fire = 0.85
			p.suppression_fear = 0.75
			p.reaction_time = 0.65
		"chaos":
			p.aggression = 0.82
			p.preferred_range = 11.0
			p.retreat_hp_ratio = 0.20
			p.flank_chance = 0.90
			p.strafe_intensity = 1.0
			p.jump_dodge_chance = 0.65
			p.separation_radius = 2.0
			p.focus_fire = 0.15
			p.suppression_fear = 0.25
			p.reaction_time = 0.25
	return p
