extends BaseEnemy

# enemy ship script
# enemy type B

var volley_offset: float = 0.0

func _shoot() -> void:
	if enemy_bullet_scene and !dying:
		# shoot 4 bullets in a rotating radial pattern
		for i in range(4):
			var bullet_instance = enemy_bullet_scene.instantiate()
			get_parent().add_child(bullet_instance)
			bullet_instance.global_position = global_position

			bullet_instance.setup(15.0, 20, 1)

			var angle = deg_to_rad(i * 90.0 + volley_offset)
			var direction = Vector3(cos(angle), 0, sin(angle)).normalized()
			bullet_instance.look_at(global_position + direction)

		volley_offset = fmod(volley_offset + 45.0, 360.0)
		if has_node("ShootSound"):
			$ShootSound.play()

