extends Node3D

# this thing is a game manager

# onready variables
@onready var player = $Player
@onready var enemy_spawner = $EnemySpawner
@onready var next_wave_sound = $NextWaveSound
@onready var hud = $HUD
@onready var space_bg = $SpaceBackground

# signals

signal start_next_level(level: int)
# variables

var level: int = 0
var current_sector: int = 0
var transitioning: bool = false

var level_cooldown: float = 0.0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	print("ready")
	# pause the game until the player clicks the start button
	get_tree().paused = true

func start_game() -> void:
	print("starting game")
	get_tree().paused = false
	current_sector = 1
	space_bg.set_sector_tint(1, 0.1)
	space_bg.set_warp_speed(8.0, 0.1)
	hud.show_banner(Global.get_sector_title(1), 1.6)
	await player.warp_in()
	space_bg.set_warp_speed(1.0, 0.5)
	await get_tree().create_timer(0.7).timeout
	next_level()
	Global.change_level(level)

func _process(delta: float) -> void:
	level_cooldown -= delta

func next_level() -> void:
	if level_cooldown > 0.0 or transitioning:
		print("too quick")
		return

	print("starting next level")
	level_cooldown = 10.0

	# grab rewards from completed wave (dropped after any sector warp-in so player doesn't miss them)
	var reward = []
	if self.level > 0:
		var prev_data: Dictionary = Global.get_level_data(self.level)
		reward = prev_data.get("rewards", [])

	var next_lvl: int = level + 1
	var next_sector: int = Global.get_sector(next_lvl)
	var did_sector_warp: bool = false

	# warp out & back in when entering a new sector
	if level > 0 and next_sector != current_sector:
		did_sector_warp = true
		transitioning = true
		for proj in get_tree().get_nodes_in_group("enemy_projectiles"):
			proj.queue_free()
		for rock in get_tree().get_nodes_in_group("debris"):
			rock.queue_free()
		space_bg.set_warp_speed(10.0, 0.35)
		await player.warp_out()
		current_sector = next_sector
		space_bg.set_sector_tint(current_sector, 0.8)
		hud.show_banner(Global.get_sector_title(current_sector), 2.2)
		await get_tree().create_timer(1.2).timeout
		await player.warp_in()
		space_bg.set_warp_speed(1.0, 0.6)

	var random_weapon = Global.weapon_info[randi() % Global.weapon_info.size()]
	if reward:
		for reward_item in reward:
			var random_position = Vector3(12, 0, randf_range(-12, 12))
			spawn_drop(random_position, reward_item["type"], reward_item["amount"], 1, random_weapon["name"])

	# drop a health pack on stage clear if the player took hull damage
	if level > 0 and is_instance_valid(player) and player.health < player.max_health:
		var heal_pos = Vector3(12, 0, randf_range(-10, 10))
		spawn_drop(heal_pos, Global.PickupType.Health, 35.0)

	if did_sector_warp:
		await get_tree().create_timer(0.8).timeout
		transitioning = false

	# post-level logic
	level = next_lvl
	Global.change_level(level)

	var next_data: Dictionary = Global.get_level_data(level)
	if level <= 5 and next_data.has("force_spawn"):
		hud.show_banner("WARNING — DREADNOUGHT DETECTED", 1.8)

	next_wave_sound.play()
	emit_signal("start_next_level", level)


func spawn_drop(position: Vector3, pickup_type: int, health_amount: float = 25.0, weapon_upgrade_lvl: int = 1, weapon_name_str: String = "") -> void:
	var pickup_scene: PackedScene = preload("res://pickups/pickups.tscn")
	var pickup_instance = pickup_scene.instantiate()
	get_parent().add_child(pickup_instance)
	pickup_instance.global_position = position
	pickup_instance.setup(pickup_type, health_amount, weapon_upgrade_lvl, weapon_name_str)

func _on_enemy_spawner_all_enemies_cleared() -> void:
	# give player a breather between stages to grab pickups and regen shields
	hud.show_stage_clear(1.4)
	get_tree().create_timer(3.8).timeout.connect(next_level)
