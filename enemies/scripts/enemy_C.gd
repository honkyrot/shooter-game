extends BaseEnemy

# enemy ship script
# enemy type B

func _shoot() -> void:
	if enemy_bullet_scene and !dying:
		for i in range(3):
			if dying:
				break
				
			var bullet_instance = enemy_bullet_scene.instantiate()
			get_parent().add_child(bullet_instance)
			bullet_instance.global_position = global_position

			bullet_instance.setup(20.0, 25, 1)

			if has_node("ShootSound"):
				$ShootSound.play()
			
			# lead the player using velocity vector
			var player = get_tree().get_first_node_in_group("player")
			if player:
				var dist: float = global_position.distance_to(player.global_position)
				var lead_time: float = clampf(dist / 20.0, 0.0, 0.5)
				var predicted_pos: Vector3 = player.global_position + player.velocity * lead_time
				predicted_pos.y = global_position.y
				bullet_instance.look_at(predicted_pos)

			await get_tree().create_timer(0.35).timeout

func _move(delta: float) -> void:
	# enemy type C movement logic
	if is_instance_valid(path_follow):
		super._move(delta)
		return
	if global_position.x < 9:
		if speed > 0:
			speed -= delta * 100
	translate(Vector3(-speed * delta, 0, 0))
	if knockback_velocity.length_squared() > 0.001:
		global_position += knockback_velocity * delta
		knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, 18.0 * delta)
