class_name BaseEnemy extends Area3D

@export var health: float = 100
@export var speed: float = 1.0
@export var mass: float = 1.0

@export var use_preset_path: bool = false
@export var preset_path: NodePath
var path_follow: PathFollow3D
var path_speed: float = 12.0

@export var enemy_bullet_scene: PackedScene
@export var shoot_cooldown: float = 1.8

@export var drop_health_chance: float = 0.0
@export var drop_weapon_chance: float = 0.005 # 0.5%
@export var drop_weapon_upgrade_chance: float = 0.05 # 5%
@export var drop_bomb_chance: float = 0.0

@export var score_value: int = 100

var shoot_timer: float = 0.0
var has_entered_screen: bool = false
var dying: bool = false
var subtype: int = 0
var knockback_velocity: Vector3 = Vector3.ZERO

var percent_traveled: float = 0.0

func _ready() -> void:
	if use_preset_path and preset_path != NodePath():
		path_follow = get_node(preset_path)
	else:
		path_follow = null

	# shoot shortly after appearing on screen
	shoot_timer = randf_range(0.25, 0.9)

func _process(delta: float) -> void:
	if health <= 0 and not dying:
		die()
		return
	if dying:
		return

	# movement logic
	_move(delta)

	# handle shooting once on screen
	if has_node("VisibleOnScreenNotifier3D") and $VisibleOnScreenNotifier3D.is_on_screen():
		if shoot_timer > 0.0:
			shoot_timer -= delta
		else:
			_shoot()
			shoot_timer = shoot_cooldown + randf_range(0.0, 0.8)

func apply_impulse(force_vector: Vector3) -> void:
	# newton's 2nd law: a = F / m
	knockback_velocity += force_vector / maxf(mass, 0.1)

func _move(delta: float) -> void:
	# default base movement logic
	if is_instance_valid(path_follow):
		path_follow.progress += path_speed * delta
		global_position = path_follow.global_position
		percent_traveled = path_follow.progress_ratio
		if percent_traveled >= 0.99:
			path_follow.queue_free()
			path_follow = null
			queue_free()
			return
	else:
		translate(Vector3(-speed * delta, 0, 0))
		if global_position.x < -8: # speeds up if it goes too far down
			speed += delta * 10

	if knockback_velocity.length_squared() > 0.001:
		global_position += knockback_velocity * delta
		knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, 18.0 * delta)

func _shoot() -> void:
	pass # for child classes to implement

func roll_drops() -> void:
	var scene := get_tree().current_scene
	if not scene or not scene.has_method("spawn_drop"):
		return
		
	var rand = randf()
	if rand < drop_health_chance:
		scene.spawn_drop(global_position, 0, 25.0)

	var rand_weapon = randf()
	if rand_weapon < drop_weapon_upgrade_chance:
		scene.spawn_drop(global_position, 1, 0.0, 1)

	var rand_weapon_drop = randf()
	if rand_weapon_drop < drop_weapon_chance:
		var random_weapon = Global.weapon_info[randi() % Global.weapon_info.size()]
		scene.spawn_drop(global_position, 2, 0.0, 1, random_weapon["name"])

	var rand_bomb = randf()
	if rand_bomb < drop_bomb_chance:
		scene.spawn_drop(global_position, Global.PickupType.Bomb, 0.0, 1)

func die() -> void:
	if dying:
		return

	roll_drops()
	dying = true
	_scoring_update()
	
	var random_pitch = randf_range(0.8, 1.2)

	$DeathSound.pitch_scale = random_pitch
	$DeathSound.play()

	$MeshHolder.visible = false

	$CollisionShape3D.set_deferred("disabled", true)

	$DeathParticles.emitting = true

	await get_tree().create_timer(0.1).timeout
	$DeathParticles.emitting = false

	await get_tree().create_timer(1).timeout
	if is_instance_valid(path_follow):
		path_follow.queue_free()
	queue_free()

func _scoring_update() -> void:
	Global.add_score(score_value)

func _on_area_entered(area: Area3D) -> void:
	# Take damage from player bullets
	if area.is_in_group("player_projectiles"):
		health -= area.damage
		var hit_dir: Vector3 = (global_position - area.global_position).normalized()
		hit_dir.y = 0.0
		if hit_dir.length_squared() < 0.01:
			hit_dir = Vector3(1, 0, 0)
		apply_impulse(hit_dir * clampf(area.damage * 0.08, 1.5, 10.0))
		if area.has_method("on_hit_enemy"):
			area.on_hit_enemy()
		else:
			area.queue_free()
		if health <= 0 and not dying:
			die()

func setup(new_health: float, new_speed: float, new_subtype: int = 0) -> void:
	health = new_health
	speed = new_speed
	subtype = new_subtype

func multiply_health(multiplier: float) -> void:
	health *= multiplier

func _on_visible_on_screen_notifier_3d_screen_exited() -> void:
	if has_entered_screen:
		queue_free()

func _on_visible_on_screen_notifier_3d_screen_entered() -> void:
	has_entered_screen = true
