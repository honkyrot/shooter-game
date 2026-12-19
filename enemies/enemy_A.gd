extends BaseEnemy

# enemy ship script
# enemy type A

func _shoot() -> void:
	if enemy_bullet_scene and !dying:
		var bullet_instance = enemy_bullet_scene.instantiate()
		get_parent().add_child(bullet_instance)
		bullet_instance.global_position = global_position

		bullet_instance.setup(20.0, 25, 1)

		if has_node("ShootSound"):
			$ShootSound.play()
		
		# target the player
		var player = get_tree().get_first_node_in_group("player")
		if player:
			bullet_instance.look_at(player.global_position)
