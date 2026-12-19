extends Area3D

var damage: float = 75.0
var max_radius: float = 45.0
var duration: float = 0.65
var hit_enemies: Array = []

func setup(_damage: float) -> void:
	damage = _damage

func _ready() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector3(max_radius, max_radius, max_radius), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var mesh := $MeshInstance3D
	var mat: StandardMaterial3D = mesh.get_active_material(0).duplicate()
	mesh.material_override = mat
	tween.tween_property(mat, "albedo_color:a", 0.0, duration)
	tween.tween_property(mat, "emission_energy_multiplier", 0.0, duration)
	tween.chain().tween_callback(queue_free)

func _on_area_entered(area: Area3D) -> void:
	if area.is_in_group("enemy_projectiles"):
		area.queue_free()
	elif area.is_in_group("enemy") and not hit_enemies.has(area):
		hit_enemies.append(area)
		area.health -= damage
		if area.has_method("apply_impulse"):
			var push_dir: Vector3 = (area.global_position - global_position).normalized()
			push_dir.y = 0.0
			area.apply_impulse(push_dir * 25.0)
		if area.health <= 0 and not area.dying:
			area.die()
