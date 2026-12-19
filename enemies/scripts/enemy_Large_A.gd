extends BaseEnemy

# enemy ship script
# enemy type large A

var time_to_shoot: float = 1.0

func _shoot() -> void:
	if enemy_bullet_scene and !dying:
		var player = get_tree().get_first_node_in_group("player")

		var lazer_beam = enemy_bullet_scene.instantiate()
		var targeting_laser = lazer_beam.get_node("TargetingLaser") as MeshInstance3D
		targeting_laser.visible = true

		var actual_laser = lazer_beam.get_node("ActualLaser") as MeshInstance3D
		actual_laser.visible = false

		var collision_shape = lazer_beam.get_node("CollisionShape3D") as CollisionShape3D
		collision_shape.disabled = true

		var mat = targeting_laser.get_active_material(0).duplicate()
		targeting_laser.set_surface_override_material(0, mat)

		var initial_color = mat.albedo_color
		initial_color.a = 0.0
		mat.albedo_color = initial_color

		get_parent().add_child(lazer_beam)
		lazer_beam.global_position = global_position

		var transparency_tween = targeting_laser.create_tween()
		transparency_tween.tween_property(mat, "albedo_color:a", 1.0, time_to_shoot)
		transparency_tween.set_trans(Tween.TRANS_LINEAR)
		transparency_tween.set_ease(Tween.EASE_IN)
		transparency_tween.play()

		if player:
			lazer_beam.global_position = global_position

			lazer_beam.look_at(player.global_position)
			lazer_beam.rotate_y(deg_to_rad(90))
		
		await get_tree().create_timer(time_to_shoot).timeout

		if dying or not is_instance_valid(lazer_beam):
			if is_instance_valid(lazer_beam):
				lazer_beam.queue_free()
			return

		lazer_beam.setup(0, 100.0, 1)

		# fire the laser
		collision_shape.disabled = false
		targeting_laser.visible = false
		actual_laser.visible = true

		$ShootSound.play()

		await get_tree().create_timer(0.2).timeout

		if lazer_beam:
			lazer_beam.queue_free()




func _move(delta: float) -> void:
	# enemy type large A movement logic
	if is_instance_valid(path_follow):
		super._move(delta)
		return
	if global_position.x < 7:
		if speed > 0:
			speed -= delta
	translate(Vector3(-speed * delta, 0, 0))
	if knockback_velocity.length_squared() > 0.001:
		global_position += knockback_velocity * delta
		knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, 18.0 * delta)
