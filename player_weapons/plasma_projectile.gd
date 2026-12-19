extends Area3D

# your basic bullet

var speed: float = 0.0
var damage: float = 0.0
var pierce_count: int = 2
var starting_position: Vector3
var look_direction: Vector3
var level: int = 0

func setup(_speed: float, _damage: float, _level: int) -> void:
	speed = _speed
	damage = _damage
	level = _level

func on_hit_enemy() -> void:
	if pierce_count > 0:
		pierce_count -= 1
		if pierce_count == 0:
			queue_free()

func _ready() -> void:
	starting_position = global_position
	look_direction = -transform.basis.z.normalized()

func _physics_process(delta: float) -> void:
	translate(Vector3(speed * delta, 0, 0))

func _on_visible_on_screen_notifier_3d_screen_exited() -> void:
	queue_free()

# UNIQUE BEHAVIOR FOR PLASMA PROJECTILE

func _process(delta: float) -> void:
	speed += delta * 40
