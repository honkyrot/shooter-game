extends Node3D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

@onready
var enemies = {
	"enemy_a": preload("res://enemies/scenes/enemy_A.tscn"),
	"enemy_b": preload("res://enemies/scenes/enemy_B.tscn"),
	"enemy_c": preload("res://enemies/scenes/enemy_C.tscn"),
	"enemy_large_a": preload("res://enemies/scenes/enemy_large_A.tscn")
}

const SPACE_DEBRIS_SCRIPT = preload("res://game/space_debris.gd")

var trash_spawner_timer: float = 0.0
var active_path_spawners: int = 0
var active_paths: Array[Path3D] = []
var env_wave_token: int = 0

# signal
signal all_enemies_cleared

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func spawn_enemy(enemy_type: String, position: Vector3) -> BaseEnemy:
	if enemies.has(enemy_type):
		var enemy_scene = enemies[enemy_type]
		var enemy_instance = enemy_scene.instantiate()

		var maths = 1.0 + (Global.level - 1) * 0.4
		enemy_instance.multiply_health(maths) # increase health by 40% per level

		add_child(enemy_instance)
		enemy_instance.position = position
		return enemy_instance
	else:
		print("Error: Enemy type " + enemy_type + " not found in enemies dictionary.")
		return null

func get_weighted_random_enemy(enemy_weights: Array) -> String:
	var total_weight = 0
	for e in enemy_weights:
		total_weight += e["weight"]
	
	var roll = randi() % total_weight
	var current_weight = 0
	
	for e in enemy_weights:
		current_weight += e["weight"]
		if roll < current_weight:
			return e["enemy"]
			
	return enemy_weights[0]["enemy"]

func spawn_grid(enemy_weights: Array, rows: int, cols: int, spacing: Vector3, offset: Vector3) -> void:
	for i in range(rows):
		for j in range(cols):
			var selected_enemy = get_weighted_random_enemy(enemy_weights)
			spawn_enemy(selected_enemy, Vector3(j * spacing.x, 0, i * spacing.z) + offset)

func spawn_random(enemy_weights: Array, count: int, bounds: Vector3, spawn_delay: float = 0.22) -> void:
	active_path_spawners += 1
	for i in range(count):
		var selected_enemy = get_weighted_random_enemy(enemy_weights)
		# spawn just above screen edge so staggered trash arrives alongside pathed enemies
		var spawn_x: float = randf_range(0.0, minf(bounds.x, 4.0))
		spawn_enemy(selected_enemy, Vector3(spawn_x, 0, randf_range(-bounds.z, bounds.z)))
		if spawn_delay > 0.0 and i < count - 1:
			await get_tree().create_timer(spawn_delay).timeout
	active_path_spawners = maxi(0, active_path_spawners - 1)
	if active_path_spawners == 0 and get_tree().get_nodes_in_group("enemy").size() == 0:
		level_cleared()

func _build_curve(path_name: String, mirror_z: bool = false) -> Curve3D:
	var curve := Curve3D.new()
	var s: float = -1.0 if mirror_z else 1.0
	var pts: Array[Vector3] = []
	match path_name:
		"sine_wave":
			pts = [
				Vector3(2, 0, -20 * s),
				Vector3(-8, 0, 14 * s),
				Vector3(-20, 0, -14 * s),
				Vector3(-32, 0, 16 * s),
				Vector3(-48, 0, 0)
			]
		"u_sweep":
			pts = [
				Vector3(2, 0, -20 * s),
				Vector3(-16, 0, -12 * s),
				Vector3(-18, 0, 0),
				Vector3(-16, 0, 12 * s),
				Vector3(2, 0, 20 * s)
			]
		"flank_arcs":
			pts = [
				Vector3(2, 0, -22 * s),
				Vector3(-12, 0, -8 * s),
				Vector3(-24, 0, 8 * s),
				Vector3(-48, 0, 20 * s)
			]
		_:
			pts = [Vector3(2, 0, 0), Vector3(-48, 0, 0)]

	for i in range(pts.size()):
		var prev_p: Vector3 = pts[maxi(0, i - 1)]
		var next_p: Vector3 = pts[mini(pts.size() - 1, i + 1)]
		var tangent: Vector3 = (next_p - prev_p) * 0.25
		curve.add_point(pts[i], -tangent if i > 0 else Vector3.ZERO, tangent if i < pts.size() - 1 else Vector3.ZERO)
	return curve

func _cleanup_paths() -> void:
	for p in active_paths:
		if is_instance_valid(p):
			p.queue_free()
	active_paths.clear()

func spawn_preset_path(enemy_weights: Array, count: int, path_name: String, spacing_delay: float = 0.35, path_spd: float = 12.0, mirrored: bool = false, start_delay: float = 0.0) -> void:
	active_path_spawners += 1
	if start_delay > 0.0:
		await get_tree().create_timer(start_delay).timeout
	var paths: Array[Path3D] = []
	var p1 := Path3D.new()
	p1.curve = _build_curve(path_name, false)
	add_child(p1)
	paths.append(p1)
	active_paths.append(p1)

	if mirrored:
		var p2 := Path3D.new()
		p2.curve = _build_curve(path_name, true)
		add_child(p2)
		paths.append(p2)
		active_paths.append(p2)

	for i in range(count):
		for p in paths:
			if not is_instance_valid(p):
				continue
			var selected_enemy = get_weighted_random_enemy(enemy_weights)
			var follow := PathFollow3D.new()
			follow.loop = false
			p.add_child(follow)
			var enemy := spawn_enemy(selected_enemy, follow.position)
			if enemy:
				enemy.use_preset_path = true
				enemy.path_follow = follow
				enemy.path_speed = path_spd
				enemy.global_position = follow.global_position
		if i < count - 1:
			await get_tree().create_timer(spacing_delay).timeout

	active_path_spawners = maxi(0, active_path_spawners - 1)
	if active_path_spawners == 0 and get_tree().get_nodes_in_group("enemy").size() == 0:
		level_cleared()

func spawn_environment_hazard(env_type: String, token: int) -> void:
	if env_type == "clear":
		return
	var is_light: bool = (env_type == "debris_light")
	var rock_count: int = 6 if is_light else 14
	var crosswind_dir: float = -1.0 if randf() < 0.5 else 1.0
	for i in range(rock_count):
		if token != env_wave_token:
			return
		var rock := Area3D.new()
		rock.set_script(SPACE_DEBRIS_SCRIPT)
		get_parent().add_child(rock)
		if env_type == "crosswind_debris":
			rock.global_position = Vector3(randf_range(16.0, 26.0), 0.0, randf_range(-28.0, 28.0))
			rock.drift_velocity = Vector3(-randf_range(6.0, 9.5), 0.0, crosswind_dir * randf_range(3.5, 6.5))
		elif is_light:
			rock.global_position = Vector3(26.0, 0.0, randf_range(-26.0, 26.0))
			rock.drift_velocity = Vector3(-randf_range(5.0, 7.5), 0.0, randf_range(-0.8, 0.8))
		else:
			rock.global_position = Vector3(26.0, 0.0, randf_range(-28.0, 28.0))
			rock.drift_velocity = Vector3(-randf_range(6.5, 10.5), 0.0, randf_range(-1.2, 1.2))
		await get_tree().create_timer(randf_range(1.8, 2.8) if is_light else randf_range(0.9, 1.8)).timeout

func level_cleared() -> void:
	env_wave_token += 1
	_cleanup_paths()
	spawn_rewards()
	emit_signal("all_enemies_cleared")

func spawn_rewards() -> void:
	# spawn rewards
	pass

func _on_main_start_next_level(level: int) -> void:
	print("spawning level ", level)
	env_wave_token += 1
	var design: Dictionary = Global.get_level_data(level)
	if design.is_empty():
		return

	var enemy_weights = design["enemies"]
	var params = design["spawn_params"]
	if design["spawn_method"] == "grid":
		spawn_grid(enemy_weights, params["rows"], params["cols"], params["spacing"], params["offset"])
	elif design["spawn_method"] == "random":
		spawn_random(enemy_weights, params["count"], params["bounds"], params.get("delay", 0.22))
	elif design["spawn_method"] == "preset_path":
		spawn_preset_path(
			enemy_weights,
			params.get("count", 10),
			params.get("path", "sine_wave"),
			params.get("delay", 0.35),
			params.get("path_speed", 12.0),
			params.get("mirrored", false)
		)

	if design.has("path_spawns"):
		for p_spawn in design["path_spawns"]:
			spawn_preset_path(
				p_spawn["enemies"],
				p_spawn.get("count", 4),
				p_spawn.get("path", "sine_wave"),
				p_spawn.get("delay", 0.6),
				p_spawn.get("path_speed", 8.5),
				p_spawn.get("mirrored", false),
				p_spawn.get("start_delay", 0.8)
			)

	if design.has("force_spawn"):
		for spawn in design["force_spawn"]:
			for i in range(spawn["amount"]):
				spawn_enemy(spawn["enemy"], spawn["position"] + Vector3(0, 0, randf_range(-15.0, 15.0)))

	var env_type: String = design.get("environment", "clear")
	if env_type != "clear":
		spawn_environment_hazard(env_type, env_wave_token)

func _on_child_exiting_tree(node: Node) -> void:
	if not node.is_in_group("enemy") or active_path_spawners > 0:
		return
	if get_tree().get_nodes_in_group("enemy").size() <= 1:
		level_cleared()
