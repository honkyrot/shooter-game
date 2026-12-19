extends Area3D

# your basic bullet

var speed: float = 0
var damage: int = 0
var starting_position: Vector3
var look_direction: Vector3
var level: int = 0

func setup(_speed: float, _damage: int, _level: int) -> void:
	speed = _speed
	damage = _damage
	level = _level

func _ready() -> void:
	await get_tree().create_timer(5).timeout
	queue_free()