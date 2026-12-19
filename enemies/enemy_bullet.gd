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
	starting_position = global_position
	look_direction = -transform.basis.z.normalized()

func _physics_process(delta: float) -> void:
	translate(Vector3(0, 0, -speed * delta))

func _on_visible_on_screen_notifier_3d_screen_exited() -> void:
	queue_free()
