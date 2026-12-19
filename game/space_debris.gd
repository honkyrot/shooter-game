extends Area3D

const DEATH_SOUND_STREAM = preload("res://assets/explosion.mp3")

# drifting space debris hazard (newton's 1st law: constant velocity coasting)
var drift_velocity: Vector3 = Vector3(-7.0, 0.0, 0.0)
var spin: Vector3 = Vector3.ZERO
var health: float = 80.0
var mass: float = 3.0
var damage: int = 20
var dying: bool = false

var mesh_inst: MeshInstance3D
var col: CollisionShape3D
var death_particles: GPUParticles3D
var death_sound: AudioStreamPlayer3D

func _ready() -> void:
	add_to_group("debris")
	collision_layer = 8
	collision_mask = 3
	spin = Vector3(randf_range(-1.8, 1.8), randf_range(-1.8, 1.8), randf_range(-1.8, 1.8))

	# faceted asteroid mesh
	mesh_inst = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	var r: float = randf_range(0.85, 1.45)
	sphere.radius = r
	sphere.height = r * 1.85
	sphere.radial_segments = 6
	sphere.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.40, 0.38, 1.0)
	mat.roughness = 0.9
	sphere.material = mat
	mesh_inst.mesh = sphere
	add_child(mesh_inst)

	col = CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = r * 0.85
	col.shape = shape
	add_child(col)

	# match enemy death particle burst
	death_particles = GPUParticles3D.new()
	death_particles.emitting = false
	death_particles.lifetime = 0.25
	var pmat := ParticleProcessMaterial.new()
	pmat.angle_min = -720.0
	pmat.angle_max = 720.0
	pmat.spread = 180.0
	pmat.initial_velocity_min = 5.0
	pmat.initial_velocity_max = 10.0
	pmat.gravity = Vector3.ZERO
	pmat.damping_min = 10.0
	pmat.damping_max = 15.0
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 1.0))
	scale_curve.add_point(Vector2(0.98, 0.0))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = scale_curve
	pmat.scale_curve = curve_tex
	death_particles.process_material = pmat
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.5, 0.5)
	death_particles.draw_pass_1 = plane
	add_child(death_particles)

	death_sound = AudioStreamPlayer3D.new()
	death_sound.stream = DEATH_SOUND_STREAM
	death_sound.volume_db = -15.0
	add_child(death_sound)

	area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	if dying:
		return
	global_position += drift_velocity * delta
	mesh_inst.rotate_x(spin.x * delta)
	mesh_inst.rotate_y(spin.y * delta)
	mesh_inst.rotate_z(spin.z * delta)

	# despawn once well off-screen
	if global_position.x < -28.0 or absf(global_position.z) > 48.0:
		queue_free()

func die() -> void:
	if dying:
		return
	dying = true
	Global.add_score(50)
	mesh_inst.visible = false
	col.set_deferred("disabled", true)

	death_sound.pitch_scale = randf_range(0.8, 1.2)
	death_sound.play()

	death_particles.emitting = true
	await get_tree().create_timer(0.1).timeout
	death_particles.emitting = false
	await get_tree().create_timer(1.0).timeout
	queue_free()

func _on_area_entered(area: Area3D) -> void:
	if dying:
		return
	if area.is_in_group("player_projectiles"):
		health -= area.damage
		var hit_dir: Vector3 = (global_position - area.global_position).normalized()
		hit_dir.y = 0.0
		# newton's 2nd law impulse
		drift_velocity += (hit_dir * clampf(area.damage * 0.06, 0.5, 4.0)) / mass
		if area.has_method("on_hit_enemy"):
			area.on_hit_enemy()
		else:
			area.queue_free()
		if health <= 0.0:
			die()
