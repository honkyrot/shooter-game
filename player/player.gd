extends CharacterBody3D

# a player ship script

# variables

@export var lives: int = 3
@export var health: float = 100 # does NOT regen
@export var max_health: float = 100
@export var shield: float = 100 # health bar #2 # DOES regen
@export var max_shield: float = 100
@export var shield_regen_rate: float = 12.0
@export var shield_regen_cooldown: float = 4.0
var shield_regen_timer: float = 0.0

@export var speed: float = 20.0
@export var speed_multiplier: float = 1.0

# based on a 42m wide viewport at 16:9 aspect ratio
@export var limit_z: float = 37.33
@export var limit_x: float = 21.0 

@export var primary_weapon_scene: PackedScene
@export var primary_weapon_name: String = "bullet"
var primary_weapon_index: int = 0 
@export var secondary_weapon_scene: PackedScene = preload("res://player_weapons/bomb_shockwave.tscn") # bomb
@export var weapon_level: int = 1 # affects primary only, up to 10
@export var bombs: int = 2
@export var max_bombs: int = 5
@export var death_blast_radius: float = 12.0
var bomb_cooldown: float = 1.5

var state: State = State.ACTIVE
var warping: bool = false
var warp_sound: AudioStreamPlayer
var cooldown: float = 0.0
var used_bomb: float = 0.0 # cooldown

var vertical_input: float = 0.0
var horizontal_input: float = 0.0
var slowdown: bool = false

var graze = 0

enum State {
	ACTIVE,
	DAMAGED,
	DEAD,
	INVULNERABLE
}

# events

signal DEBUG_STATE_CHANGE(new_state)
signal health_changed(new_health, new_shield, new_max_health, new_max_shield)
signal lives_changed(new_lives)
signal weapon_upgraded(new_weapon_level)
signal weapon_changed(new_weapon_name)
signal bombs_changed(new_bombs)
signal grazed(new_graze_count)

# signals

# funcs

func _process(delta: float) -> void:
	emit_signal("DEBUG_STATE_CHANGE", state)

	shield_regen_timer += delta
	if shield_regen_timer >= shield_regen_cooldown:
		if shield < max_shield:
			shield += shield_regen_rate * delta
			if shield > max_shield:
				shield = max_shield
			emit_signal("health_changed", health, shield, max_health, max_shield)


func _ready() -> void:
	emit_signal("weapon_changed", primary_weapon_name)
	emit_signal("bombs_changed", bombs)

func shoot() -> void:
	var weapon = Global.weapon_info[primary_weapon_index]
	cooldown += weapon["cooldown"]
	if state != State.DEAD and primary_weapon_scene:
		# use the highest available muzzle level based on current weapon level
		var available_levels = weapon["muzzle_level_positioner"].keys()

		available_levels.sort()
		var muzzle_level_key = 1

		for level_req in available_levels:
			if weapon_level >= level_req:
				muzzle_level_key = level_req
			else:
				break

		# spawn a bullet at each active muzzle position
		var active_muzzles = weapon["muzzle_level_positioner"][muzzle_level_key]

		for muzzle_name in active_muzzles:
			for i in range(weapon["amount"]): 
				var muzzle = get_node("Muzzles/" + muzzle_name)
				var weapon_instance = primary_weapon_scene.instantiate()
				get_parent().add_child(weapon_instance)
				weapon_instance.global_position = muzzle.global_position
				weapon_instance.rotation = rotation
				
				# setup bullet properties based on weapon_info
				var base_damage: float = weapon["damage"]
				var additional_damage: float = weapon["damage"] * (weapon["damage_multiplier_per_level"] * max(0, weapon_level - 1))
				var damage_boost: float = 1.0 + (float(max(1, Global.level) - 1) / 10.0) # small damage boost per level to keep up with pacing if underleveled
				
				var final_damage: float = (base_damage * damage_boost) + additional_damage
				weapon_instance.setup(weapon["speed"], final_damage, weapon_level)

				if weapon["spread"] > 0:
					var spread_angle: float = 0.0
					if weapon["amount"] > 1:
						var t: float = float(i) / float(weapon["amount"] - 1)
						spread_angle = lerpf(-weapon["spread"], weapon["spread"], t) + randf_range(-1.5, 1.5)
					else:
						spread_angle = randf_range(-weapon["spread"], weapon["spread"])
					var speed_variation = randf_range(-weapon["speed"] * 0.08, weapon["speed"] * 0.08)
					weapon_instance.speed += speed_variation
					weapon_instance.rotate_y(deg_to_rad(spread_angle))

		# visual recoil kick on ship mesh
		var recoil: float = weapon.get("recoil", 0.0)
		if recoil > 0.0:
			$PlayerMesh.position.x = clampf($PlayerMesh.position.x - recoil * 0.04, -0.35, 0.0)

		# sound effect
		$ShootSound.play()

func update_bounds(camera_size) -> void:
	## calculate limits based on camera size for dynamic resizing
	limit_z = (camera_size.x * 16/9) / 2
	limit_x = camera_size.y / 2

func get_input() -> void:
	horizontal_input = Input.get_axis("down", "up")
	vertical_input = Input.get_axis("left", "right")

	# your slowdown input
	if Input.is_action_pressed("slowdown"):
		slowdown = true
	else:
		slowdown = false
	
	# shooting
	if Input.is_action_pressed("primary"):
		if cooldown <= 0.0 and health > 0:
			shoot()
	elif cooldown < 0.0:
		cooldown = 0.0

	if Input.is_action_just_pressed("bomb"):
		if used_bomb <= 0.0 and bombs > 0 and state != State.DEAD and health > 0:
			use_bomb()

func use_bomb() -> void:
	bombs -= 1
	used_bomb = bomb_cooldown
	emit_signal("bombs_changed", bombs)

	for proj in get_tree().get_nodes_in_group("enemy_projectiles"):
		proj.queue_free()

	if secondary_weapon_scene:
		var shockwave = secondary_weapon_scene.instantiate()
		get_parent().add_child(shockwave)
		shockwave.global_position = global_position
		shockwave.setup(75.0 + float(max(0, Global.level - 1)) * 15.0)

	if $Bomb.stream:
		$Bomb.play()
	else:
		$Explosion.play()

func _physics_process(delta: float) -> void:
	if warping:
		return

	if cooldown > 0.0:
		cooldown -= delta
	if used_bomb > 0.0:
		used_bomb -= delta

	get_input()

	# movement
	if (state == State.ACTIVE or state == State.INVULNERABLE) and health > 0:
		if vertical_input != 0.0 or horizontal_input != 0.0:
			var direction = Vector3(horizontal_input, 0.0, vertical_input).normalized() * speed_multiplier
			if slowdown:
				direction *= 0.5
			velocity = direction * speed
			move_and_slide()
		else:
			velocity = Vector3.ZERO
			move_and_slide()

		# bank ship mesh based on lateral velocity and recover visual recoil
		var target_tilt: float = clampf(-velocity.z / maxf(speed, 1.0), -1.0, 1.0) * deg_to_rad(22.0)
		$PlayerMesh.rotation.x = lerpf($PlayerMesh.rotation.x, target_tilt, 14.0 * delta)
		$PlayerMesh.position.x = lerpf($PlayerMesh.position.x, 0.0, 18.0 * delta)
	else:
		velocity = Vector3.ZERO
		move_and_slide()
	# print(global_position)
	# clamp position to keep player within viewport bounds
	global_position.z = clamp(global_position.z, -limit_z, limit_z)
	global_position.x = clamp(global_position.x, -limit_x, limit_x)

func _play_warp_sound() -> void:
	if not warp_sound:
		warp_sound = AudioStreamPlayer.new()
		warp_sound.stream = load("res://assets/warp.wav")
		warp_sound.volume_db = -6.0
		add_child(warp_sound)
	if warp_sound.stream:
		warp_sound.play()

func _spawn_warp_smear(origin: Vector3, forward_exit: bool) -> void:
	# thick blue warp trail + expanding white ring
	var holder := Node3D.new()
	get_parent().add_child(holder)
	holder.global_position = origin

	# thick cyan-blue warp beam
	var trail_mat := StandardMaterial3D.new()
	trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_mat.albedo_color = Color(0.0, 0.65, 1.0, 0.95)
	trail_mat.emission_enabled = true
	trail_mat.emission = Color(0.0, 0.65, 1.0, 1.0)
	trail_mat.emission_energy_multiplier = 2.5

	var length: float = 44.0 if forward_exit else 26.0
	var trail := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(length, 0.08, 2.3)
	box.material = trail_mat
	trail.mesh = box
	trail.position = Vector3(length * 0.5, -0.2, 0.0) if forward_exit else Vector3(-1.0 - length * 0.5, -0.2, 0.0)
	holder.add_child(trail)

	# expanding crisp white circle
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.95)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 1.0, 1.0, 1.0)
	ring_mat.emission_energy_multiplier = 3.0

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.65
	torus.outer_radius = 1.85
	torus.material = ring_mat
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.2, 0.0)
	ring.scale = Vector3(0.45, 1.0, 0.45) if forward_exit else Vector3(0.8, 1.0, 0.8)
	holder.add_child(ring)

	var duration: float = 0.40 if forward_exit else 0.34
	var end_ring_scale: Vector3 = Vector3(2.3, 1.0, 2.3) if forward_exit else Vector3(1.5, 1.0, 1.5)

	var tween := holder.create_tween()
	tween.set_parallel(true)
	tween.tween_property(trail, "scale:z", 0.05, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(trail_mat, "albedo_color:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "scale", end_ring_scale, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring_mat, "albedo_color:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(holder.queue_free)

func warp_out() -> void:
	warping = true
	state = State.INVULNERABLE
	velocity = Vector3.ZERO
	$PlayerMesh.rotation.x = 0.0
	$PlayerMesh.visible = false
	_play_warp_sound()
	_spawn_warp_smear(global_position, true)
	await get_tree().create_timer(0.42).timeout

func warp_in() -> void:
	warping = true
	state = State.INVULNERABLE
	velocity = Vector3.ZERO
	global_position = Vector3(-13.0, 0.0, 0.0)
	$PlayerMesh.rotation.x = 0.0
	$PlayerMesh.visible = true
	_play_warp_sound()
	_spawn_warp_smear(global_position, false)
	await get_tree().create_timer(0.36).timeout

	warping = false
	if health > 0:
		state = State.ACTIVE

func die() -> void:
	state = State.DAMAGED
	lives -= 1

	# half weapon level on death
	weapon_level = maxi(1, int(weapon_level / 2))
	emit_signal("weapon_upgraded", weapon_level)

	emit_signal("lives_changed", lives)
	$Explosion.play()
	$PlayerMesh.visible = false
	$ExplosionSprite.visible = true

	# clear nearby enemies and bullets in death blast
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(enemy) and not enemy.dying and enemy.global_position.distance_to(global_position) <= death_blast_radius:
			enemy.health = 0
			enemy.die()
	for proj in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(proj) and proj.global_position.distance_to(global_position) <= death_blast_radius:
			proj.queue_free()

	var explosion_sprite_tween = $ExplosionSprite.create_tween()
	explosion_sprite_tween.tween_property($ExplosionSprite, "scale", Vector3(20, 20, 20), 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)	
	explosion_sprite_tween.tween_property($ExplosionSprite, "modulate:a", 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(2.0).timeout

	if lives > 0:
		# respawn
		health = max_health
		shield = max_shield
		emit_signal("health_changed", health, shield, max_health, max_shield)

		state = State.INVULNERABLE

		global_position = Vector3(-12, 0, 0)
		$PlayerMesh.visible = true
		$ExplosionSprite.visible = false
		$ExplosionSprite.scale = Vector3(1, 1, 1)
		$ExplosionSprite.modulate = Color(1, 1, 1, 1)

		state = State.ACTIVE
	else:
		state = State.DEAD
		print("Game Over")

func damage(value: int) -> void:
	shield_regen_timer = 0.0

	var remaining_damage = value
	if state == State.INVULNERABLE or state == State.DEAD or state == State.DAMAGED or health <= 0:
		return

	state = State.INVULNERABLE

	# chip shield first, then health
	if shield > 0:
		shield -= value

		if shield < 0:
			shield = 0

		# shield gating, absorb the total hit
		remaining_damage = 0

		$HitSprite.modulate = Color(0.5, 1, 1, 1)
		var hit_sprite_tween = $HitSprite.create_tween()
		hit_sprite_tween.tween_property($HitSprite, "modulate:a", 0.0, 0.5).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN)
		hit_sprite_tween.play()

	if remaining_damage > 0:
		health -= remaining_damage
		$DamageSound.play()
		
	if health <= 0:
		die()

	emit_signal("health_changed", health, shield, max_health, max_shield)
	await get_tree().create_timer(.1).timeout
	state = State.ACTIVE

func _on_player_hitbox_area_entered(area: Area3D) -> void:
	# if bullet
	if area.is_in_group("enemy_projectiles") and state != State.INVULNERABLE:
		area.queue_free()
		graze -= 1
		_scoring_update(-5)
		damage(area.damage)
	elif area.is_in_group("debris") and state != State.INVULNERABLE:
		var dmg: int = area.damage
		area.queue_free()
		damage(dmg)

	elif area.is_in_group("pickups"):
		_scoring_update(500)

		if area.pickup_type == Global.PickupType.Health:
			health += area.health_amount
			if health > max_health:
				health = max_health
			emit_signal("health_changed", health, shield, max_health, max_shield)
			area.queue_free()
		elif area.pickup_type == Global.PickupType.WeaponUpgrade:
			weapon_level += area.weapon_upgrade_level
			if weapon_level > 10:
				weapon_level = 10
			area.queue_free()

			emit_signal("weapon_upgraded", weapon_level)
		elif area.pickup_type == Global.PickupType.Weapon:
			# if weapon is same as current, just upgrade it
			if area.weapon_name == primary_weapon_name:
				weapon_level += area.weapon_upgrade_level
				if weapon_level > 10:
					weapon_level = 10
				emit_signal("weapon_upgraded", weapon_level)
			else:
				# switch to new weapon
				update_weapon(area.weapon_name)
				emit_signal("weapon_upgraded", weapon_level)
			area.queue_free()
		elif area.pickup_type == Global.PickupType.Bomb:
			bombs = mini(bombs + 1, max_bombs)
			emit_signal("bombs_changed", bombs)
			area.queue_free()

func update_weapon(new_weapon_name: String) -> void:
	for i in range(Global.weapon_info.size()):
		if Global.weapon_info[i]["name"] == new_weapon_name:
			primary_weapon_index = i
			primary_weapon_name = new_weapon_name
			primary_weapon_scene = Global.weapon_info[i]["scene"]
			emit_signal("weapon_changed", primary_weapon_name)
			break

func _scoring_update(score_value: int) -> void:
	Global.add_score(score_value)


func _on_graze_area_exited(area: Area3D) -> void:
	if area.is_in_group("enemy_projectiles"):
		$GrazeSound.play()
		graze += 1
		emit_signal("grazed", graze)
		_scoring_update(5) # small score for grazing
