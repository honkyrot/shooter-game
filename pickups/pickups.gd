extends Area3D

@export var health_amount: float = 25.0
@export var weapon_upgrade_level: int = 1 
@export var weapon_name: String = "" # matches key in player weapon_info

@export var pickup_type: Global.PickupType = Global.PickupType.Health

var speed: float = 5.0

var rng_x: float
var rng_y: float
var rng_z: float

var setup_done: bool = false

func setup(p_type: Global.PickupType, health_amt: float = 25.0, weapon_upgrade_lvl: int = 1, weapon_name_str: String = "") -> void:
	setup_done = true
	pickup_type = p_type
	health_amount = health_amt
	weapon_upgrade_level = weapon_upgrade_lvl
	weapon_name = weapon_name_str

	if pickup_type == Global.PickupType.Health:
		$MeshHolder/MeshHealth.visible = true
	elif pickup_type == Global.PickupType.WeaponUpgrade:
		$MeshHolder/MeshPowerup.visible = true
	elif pickup_type == Global.PickupType.Weapon:
		match weapon_name:
			"bullet":
				$MeshHolder/MeshWeaponKinetic.visible = true
			"plasma":
				$MeshHolder/MeshWeaponPlasma.visible = true
			"laser":
				$MeshHolder/MeshWeaponLaser.visible = true
			"scatter":
				$MeshHolder/MeshWeaponScatter.visible = true
	elif pickup_type == Global.PickupType.Bomb:
		$MeshHolder/MeshBomb.visible = true

func _ready() -> void:
	rng_x = randf_range(-4.0, 4.0)
	rng_y = randf_range(-4.0, 4.0)
	rng_z = randf_range(-4.0, 4.0)

	await get_tree().create_timer(0.1).timeout
	if not setup_done:
		print("auto setup")
		setup(pickup_type, health_amount, weapon_upgrade_level, weapon_name)

func _process(delta: float) -> void:
	global_position.x -= speed * delta

	# rotate randomly for visual interest
	rotate_y(delta/rng_y)
	rotate_x(delta/rng_x)
	rotate_z(delta/rng_z)

func _on_visible_on_screen_notifier_3d_screen_exited() -> void:
	queue_free()
