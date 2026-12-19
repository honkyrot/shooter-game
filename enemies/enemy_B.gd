extends BaseEnemy

# enemy ship script
# enemy type B

func _shoot() -> void:
	if enemy_bullet_scene and !dying:
		# shoot 4 bullets in a cross
		for i in range(4):
			var bullet_instance = enemy_bullet_scene.instantiate()
			get_parent().add_child(bullet_instance)
			bullet_instance.global_position = global_position

			bullet_instance.setup(15.0, 20, 1)

			var angle = deg_to_rad(i * 90)
			var direction = Vector3(cos(angle), 0, sin(angle))
			bullet_instance.look_at(global_position + direction)

		if has_node("ShootSound"):
			$ShootSound.play()

