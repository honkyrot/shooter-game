extends Area3D

# your basic bullet

var speed: float = 0.0
var damage: float = 0.0
var pierce_count: int = -1
var starting_position: Vector3
var look_direction: Vector3
var level: int = 0

func setup(_speed: float, _damage: float, _level: int) -> void:
	speed = _speed
	damage = _damage
	level = _level

	var mesh := $MeshInstance3D
	var material: StandardMaterial3D = mesh.get_active_material(0).duplicate()
	mesh.material_override = material

	var tween_out = create_tween()
	tween_out.set_trans(Tween.TRANS_CUBIC)
	tween_out.set_ease(Tween.EASE_IN)
	tween_out.tween_property(material, "emission_energy_multiplier", 0.0, 0.1)
	tween_out.play()
	await get_tree().create_timer(0.1).timeout
	queue_free()

func _ready() -> void:
	starting_position = global_position
	look_direction = -transform.basis.z.normalized()