extends MeshInstance3D

@export var base_scroll_speed: float = 0.025
var scroll_speed: float = 0.025
var mat: StandardMaterial3D

var sector_colors: Dictionary = {
	1: Color(0.32, 0.36, 0.45, 1.0),
	2: Color(0.45, 0.24, 0.32, 1.0)
}

var endless_palettes: Array[Color] = [
	Color(0.30, 0.28, 0.48, 1.0), # nebula drift
	Color(0.46, 0.22, 0.24, 1.0), # crimson rift
	Color(0.22, 0.42, 0.34, 1.0), # emerald belt
	Color(0.44, 0.34, 0.20, 1.0), # amber void
	Color(0.24, 0.38, 0.48, 1.0)  # frost expanse
]

func _ready() -> void:
	mat = get_active_material(0).duplicate()
	material_override = mat
	scroll_speed = base_scroll_speed

func _process(delta: float) -> void:
	if mat:
		mat.uv1_offset.y -= scroll_speed * delta

func set_warp_speed(multiplier: float, duration: float = 0.4) -> void:
	var tween := create_tween()
	tween.tween_property(self, "scroll_speed", base_scroll_speed * multiplier, duration).set_trans(Tween.TRANS_SINE)

func set_sector_tint(sector: int, duration: float = 1.0) -> void:
	if not mat:
		return
	var target: Color
	if sector_colors.has(sector):
		target = sector_colors[sector]
	else:
		target = endless_palettes[(sector - 3) % endless_palettes.size()]
	var tween := create_tween()
	tween.tween_property(mat, "albedo_color", target, duration)
