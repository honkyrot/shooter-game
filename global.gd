extends Node

const SAVE_PATH: String = "user://savegame.json"

var score: float = 0.0
var high_score: int = 0
var best_stage: String = "1-1"
var level: int = 0
var endless_cache: Dictionary = {}
var endless_sector_lengths: Array[int] = []

signal update_score(new_score: float)
signal update_level(new_level: int)
signal update_high_score(new_high_score: int)

func _ready() -> void:
	load_save()

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		high_score = int(parsed.get("high_score", 0))
		best_stage = str(parsed.get("best_stage", "1-1"))

func save_game() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if not file:
		return
	file.store_string(JSON.stringify({
		"high_score": high_score,
		"best_stage": best_stage
	}))

# functions
func add_score(points: float) -> void:
	score += points
	emit_signal("update_score", score)
	if int(score) > high_score:
		high_score = int(score)
		emit_signal("update_high_score", high_score)

func change_level(new_level: int) -> void:
	level = new_level
	emit_signal("update_level", level)
	if new_level > 0:
		best_stage = get_stage_label(new_level)
		save_game()

func _get_endless_sector_info(lvl: int) -> Dictionary:
	var remaining: int = lvl - 6
	var idx: int = 0
	while true:
		if idx >= endless_sector_lengths.size():
			endless_sector_lengths.append(randi_range(2, 4))
		var length: int = endless_sector_lengths[idx]
		if remaining < length:
			return {"sector": 3 + idx, "stage": remaining + 1, "length": length}
		remaining -= length
		idx += 1
	return {"sector": 3, "stage": 1, "length": 3}

func get_sector(lvl: int) -> int:
	if lvl <= 3:
		return 1
	elif lvl <= 5:
		return 2
	return _get_endless_sector_info(lvl)["sector"]

func get_stage_label(lvl: int) -> String:
	if lvl <= 3:
		return "1-" + str(maxi(1, lvl))
	elif lvl <= 5:
		return "2-" + str(lvl - 3)
	var info: Dictionary = _get_endless_sector_info(lvl)
	return str(info["sector"]) + "-" + str(info["stage"])

func get_sector_title(sector: int) -> String:
	match sector:
		1: return "SECTOR 1 — OUTER PERIMETER"
		2: return "SECTOR 2 — INNER PERIMETER"
		_: return "SECTOR " + str(sector) + " — ENDLESS SECTOR"

func restart_game() -> void:
	save_game()
	score = 0.0
	level = 0
	endless_cache.clear()
	endless_sector_lengths.clear()
	# reload scene
	get_tree().reload_current_scene()

enum PickupType {
	Health,
	WeaponUpgrade,
	Weapon,
	Bomb,
}

# jist is, each weapon has a name, damage, speed, cooldown, damage multiplier per level, the scene to instance when shooting, and a dictionary of muzzle positions based on weapon level
# each extra muzzle spot does increase damage output exponentially
var weapon_info: Array = [
	{"name": "bullet", "damage": 15.0, "speed": 150.0, "cooldown": 0.05, "damage_multiplier_per_level": 0.08,
		"type": "kinetic",
		"hitscan": false,
		"amount": 1, "spread": 2.5, "recoil": 0.4,
		"scene": preload("res://player_weapons/kinetic_bullet.tscn"),
		"muzzle_level_positioner": {
			1: ["Front"], 
			3: ["Left", "Right"],
			5: ["Front", "Left", "Right"],
			7: ["Front", "Left", "Right", "EngineLeft", "EngineRight"]}},
	{"name": "plasma", "damage": 95.0, "speed": 18.0, "cooldown": 0.30, "damage_multiplier_per_level": 0.08,
		"type": "energy",
		"hitscan": false,
		"amount": 1, "spread": 0.0, "recoil": 2.5,
		"scene": preload("res://player_weapons/plasma_projectile.tscn"),
		"muzzle_level_positioner": {
			1: ["Front"], 
			3: ["Left", "Right"],
			5: ["Front", "Left", "Right"],
			7: ["Front", "Left", "Right", "EngineLeft", "EngineRight"]}},
	{"name": "laser", "damage": 80.0, "speed": 0.0, "cooldown": 0.25, "damage_multiplier_per_level": 0.12,
		"type": "energy",
		"hitscan": true,
		"amount": 1, "spread": 0.0, "recoil": 1.5,
		"scene": preload("res://player_weapons/laser_beam.tscn"),
		"muzzle_level_positioner": {
			1: ["Front"], 
			5: ["Left", "Right"],
			9: ["Front", "EngineLeft", "EngineRight"]}},
	{"name": "scatter", "damage": 32.0, "speed": 115.0, "cooldown": 0.24, "damage_multiplier_per_level": 0.08,
		"type": "kinetic",
		"hitscan": false,
		"amount": 5, "spread": 14.0, "recoil": 5.0,
		"scene": preload("res://player_weapons/scatter_pellet.tscn"),
		"muzzle_level_positioner": {
			1: ["Front"],
			3: ["Left", "Right"],
			5: ["Front", "Left", "Right"],
			8: ["Front", "Left", "Right", "EngineLeft", "EngineRight"]}},
]

# intended damage calculation formula: base damage + (base damage * damage multiplier per level * (weapon level - 1))

# level spawn design
# each level spawns enemies with weights controlling diversity

# enemies spawn either randomly or path
# trash spawns will allways spawn randomly OOB

# enemy_a = basic
# enemy_b = basic, shoots in a cross pattern
# enemy_c = adv, does not exit screen, shoots faster

# enemy_large_a = boss, shoots a laser at player

var level_design = [
	# SECTOR 1
	{"level": 1,
		"enemies": [
			{"enemy": "enemy_a", "weight": 1}
		],
		"path_spawns": [
			{"enemies": [{"enemy": "enemy_b", "weight": 1}], "count": 2, "path": "u_sweep", "delay": 1.0, "path_speed": 7.5, "mirrored": true, "start_delay": 0.9}
		],
		"trash_spawns": [],
		"rewards": [
			{"type": Global.PickupType.WeaponUpgrade, "amount": 1}
		],
		"spawn_method": "random",
		"spawn_params": {"count": 15, "bounds": Vector3(8, 0, 26), "delay": 0.28},
	},
	{"level": 2,
		"enemies": [
			{"enemy": "enemy_a", "weight": 1}
		],
		"path_spawns": [
			{"enemies": [{"enemy": "enemy_b", "weight": 3}, {"enemy": "enemy_c", "weight": 1}], "count": 5, "path": "sine_wave", "delay": 0.8, "path_speed": 8.5, "mirrored": false, "start_delay": 1.2}
		],
		"trash_spawns": [],
		"rewards": [
			{"type": Global.PickupType.Weapon, "amount": 1},
		],
		"spawn_method": "grid",
		"spawn_params": {"rows": 6, "cols": 3, "spacing": Vector3(5.5, 0, 8.5), "offset": Vector3(-1.0, 0, -21.25)},
	},
	{"level": 3,
		"enemies": [
			{"enemy": "enemy_a", "weight": 1}
		],
		"path_spawns": [
			{"enemies": [{"enemy": "enemy_b", "weight": 2}, {"enemy": "enemy_c", "weight": 1}], "count": 4, "path": "flank_arcs", "delay": 0.8, "path_speed": 9.0, "mirrored": true}
		],
		"trash_spawns": [],
		"environment": "debris_light",
		"rewards": [
			{"type": Global.PickupType.WeaponUpgrade, "amount": 1},
			{"type": Global.PickupType.Weapon, "amount": 1},
			{"type": Global.PickupType.Health, "amount": 25},
			{"type": Global.PickupType.Bomb, "amount": 1}
		],
		"spawn_method": "random",
		"spawn_params": {"count": 26, "bounds": Vector3(8, 0, 26), "delay": 0.22},
	},
	# SECTOR 2
	{"level": 4,
		"enemies": [
			{"enemy": "enemy_a", "weight": 4},
			{"enemy": "enemy_b", "weight": 1}
		],
		"path_spawns": [
			{"enemies": [{"enemy": "enemy_b", "weight": 2}, {"enemy": "enemy_c", "weight": 2}], "count": 5, "path": "u_sweep", "delay": 0.65, "path_speed": 9.5, "mirrored": true}
		],
		"trash_spawns": [],
		"environment": "debris_light",
		"rewards": [
			{"type": Global.PickupType.WeaponUpgrade, "amount": 1}
		],
		"spawn_method": "random",
		"spawn_params": {"count": 40, "bounds": Vector3(12, 0, 32)},
	},
	{"level": 5,
		"enemies": [
			{"enemy": "enemy_a", "weight": 7},
			{"enemy": "enemy_b", "weight": 1}
		],
		"path_spawns": [
			{"enemies": [{"enemy": "enemy_b", "weight": 2}, {"enemy": "enemy_c", "weight": 1}], "count": 6, "path": "flank_arcs", "delay": 0.7, "path_speed": 9.5, "mirrored": true}
		],
		"trash_spawns": [],
		"force_spawn": [
			{"enemy": "enemy_large_a", "position": Vector3(12, 0, 0), "amount": 1}
		],
		"rewards": [
			{"type": Global.PickupType.WeaponUpgrade, "amount": 1}
		],
		"spawn_method": "random",
		"spawn_params": {"count": 45, "bounds": Vector3(12, 0, 32)},
	}
]

func get_level_data(lvl: int) -> Dictionary:
	for design in level_design:
		if design["level"] == lvl:
			return design
	if not endless_cache.has(lvl):
		endless_cache[lvl] = _generate_endless_level(lvl)
	return endless_cache[lvl]

func _generate_endless_level(lvl: int) -> Dictionary:
	# procedural endless wave generator (levels 6+ / sector 3+)
	var tier: int = maxi(1, lvl - 5)
	var info: Dictionary = _get_endless_sector_info(lvl)
	var stage: int = info["stage"]
	var is_boss: bool = (stage == info["length"])

	var use_grid: bool = (not is_boss) and (stage == 2 or randf() < 0.35)
	var spawn_method: String = "grid" if use_grid else "random"
	var spawn_params: Dictionary
	if use_grid:
		var cols: int = clampi(4 + int(tier / 3), 4, 6)
		var rows: int = clampi(2 + int(tier / 4), 2, 3)
		spawn_params = {
			"rows": cols,
			"cols": rows,
			"spacing": Vector3(5.5, 0, 8.5),
			"offset": Vector3(0, 0, -((cols - 1) * 8.5) * 0.5)
		}
	else:
		spawn_params = {
			"count": clampi(22 + tier * 3, 22, 48),
			"bounds": Vector3(8, 0, 28),
			"delay": clampf(0.24 - tier * 0.008, 0.12, 0.24)
		}

	var path_choices: Array[String] = ["u_sweep", "sine_wave", "flank_arcs"]
	var chosen_path: String = path_choices[randi() % path_choices.size()]
	var path_spawns: Array = [
		{
			"enemies": [{"enemy": "enemy_b", "weight": 2}, {"enemy": "enemy_c", "weight": 1 + int(tier / 2)}],
			"count": clampi(3 + int(tier / 2), 3, 6),
			"path": chosen_path,
			"delay": clampf(0.75 - tier * 0.02, 0.45, 0.75),
			"path_speed": clampf(9.0 + tier * 0.35, 9.0, 14.0),
			"mirrored": true,
			"start_delay": 0.7
		}
	]
	if tier >= 3 and not is_boss:
		var second_path: String = path_choices[(path_choices.find(chosen_path) + 1) % path_choices.size()]
		path_spawns.append({
			"enemies": [{"enemy": "enemy_c", "weight": 2}, {"enemy": "enemy_b", "weight": 1}],
			"count": clampi(2 + int(tier / 3), 2, 4),
			"path": second_path,
			"delay": 0.85,
			"path_speed": clampf(9.5 + tier * 0.3, 9.5, 14.0),
			"mirrored": true,
			"start_delay": 2.4
		})

	# procedural environment hazard roll
	var env_roll: float = randf()
	var env_type: String = "clear"
	if env_roll < 0.40:
		env_type = "debris_field"
	elif env_roll < 0.70:
		env_type = "crosswind_debris"

	var rewards: Array = [{"type": Global.PickupType.WeaponUpgrade, "amount": 1}]
	if stage == 2:
		rewards.append({"type": Global.PickupType.Weapon, "amount": 1})
	elif is_boss:
		rewards.append({"type": Global.PickupType.Bomb, "amount": 1})

	var data: Dictionary = {
		"level": lvl,
		"enemies": [
			{"enemy": "enemy_a", "weight": 6},
			{"enemy": "enemy_b", "weight": 2 + mini(4, int(tier / 2))},
			{"enemy": "enemy_c", "weight": 1 + mini(3, int(tier / 3))}
		],
		"path_spawns": path_spawns,
		"trash_spawns": [],
		"environment": env_type,
		"rewards": rewards,
		"spawn_method": spawn_method,
		"spawn_params": spawn_params
	}

	if is_boss:
		data["force_spawn"] = [
			{"enemy": "enemy_large_a", "position": Vector3(12, 0, 0), "amount": 1 if tier < 6 else 2}
		]

	return data
