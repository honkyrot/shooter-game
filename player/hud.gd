extends CanvasLayer

@onready var health_bar = $HealthBar
@onready var shield_bar = $ShieldBar
@onready var health_bar_tween = $HealthBarTween
@onready var shield_bar_tween = $ShieldBarTween
@onready var score_label = $ScoreLabel
@onready var debug_state_label = $DEBUG_StateLabel
@onready var lives_label = $LivesLabel
@onready var weapon_power_label = $WeaponPowerLabel
@onready var weapon_label = $WeaponLabel
@onready var bomb_label = $BombLabel
@onready var level_label = $LevelLabel
@onready var level_text_label = $LevelText
@onready var banner_label = $BannerLabel
@onready var graze_label = $GrazeLabel
@onready var controls_label = $ControlsLabel
@onready var high_score_text = $HighScoreText
@onready var high_score_label = $HighScoreLabel

var time_since_last_update: float = 0.0
var lives_count: int = 3
var old_graze_count: int = 0

func _ready() -> void:
	Global.connect("update_score", Callable(self, "_on_main_update_score"))
	Global.connect("update_high_score", Callable(self, "_on_high_score_updated"))
	high_score_label.text = str(Global.high_score)

func _process(delta: float) -> void:
	time_since_last_update += delta

	# if enough time passed, make bars transparent again
	if time_since_last_update >= 5.0:
		health_bar.modulate.a -= 0.01
		shield_bar.modulate.a -= 0.01
		health_bar_tween.modulate.a -= 0.01
		shield_bar_tween.modulate.a -= 0.01

func update_health(health: int, shield: int, max_health: int, max_shield: int) -> void:
	time_since_last_update = 0.0

	health_bar.modulate.a = 1.0
	shield_bar.modulate.a = 1.0
	health_bar_tween.modulate.a = 1.0
	shield_bar_tween.modulate.a = 1.0

	health_bar.value = health
	health_bar.max_value = max_health
	shield_bar.value = shield
	shield_bar.max_value = max_shield

	# tween secondary bars to show recent damage
	if health_bar_tween and shield_bar_tween:
		var health_tween := health_bar_tween.create_tween()
		health_tween.set_trans(Tween.TRANS_SINE)
		health_tween.set_ease(Tween.EASE_OUT)
		health_tween.tween_property(health_bar_tween, "value", health, 0.5)

		var shield_tween := shield_bar_tween.create_tween()
		shield_tween.set_trans(Tween.TRANS_SINE)
		shield_tween.set_ease(Tween.EASE_OUT)
		shield_tween.tween_property(shield_bar_tween, "value", shield, 0.5)

func _on_player_health_changed(new_health: Variant, new_shield: Variant, new_max_health: Variant, new_max_shield: Variant) -> void:
	update_health(new_health, new_shield, new_max_health, new_max_shield)

func _on_main_update_score(new_score: float) -> void:
	score_label.text = str(int(new_score))

func _on_high_score_updated(new_high_score: int) -> void:
	high_score_label.text = str(new_high_score)

enum State {
	ACTIVE,
	DAMAGED,
	DEAD,
	INVULNERABLE
}

func _on_player_debug_state_change(new_state: Variant) -> void:
	var state_text := str(new_state)
	if state_text.is_valid_int():
		var state_value = int(new_state)
		match state_value:
			State.ACTIVE:
				state_text = "ACTIVE"
			State.DAMAGED:
				state_text = "DAMAGED"
			State.DEAD:
				state_text = "DEAD"
			State.INVULNERABLE:
				state_text = "INVULNERABLE"
	debug_state_label.text = state_text

func _on_player_lives_changed(new_lives: Variant) -> void:
	lives_count = new_lives
	lives_label.text = str(lives_count)

	if lives_count <= 0:
		Global.save_game()
		high_score_label.text = str(Global.high_score)
		high_score_text.show()
		high_score_label.show()
		controls_label.show()
		$MenuLabel.text = """Final Score 
""" + score_label.text
		$MenuLabel.show()
		$Button.text = "Restart"
		$Button.show()

func _on_player_weapon_upgraded(new_weapon_level: Variant) -> void:
	weapon_power_label.text = str(new_weapon_level)	

func _on_player_weapon_changed(new_weapon_name: String) -> void:
	if not is_node_ready():
		await ready
	weapon_label.text = new_weapon_name.to_upper()

func _on_player_bombs_changed(new_bombs: int) -> void:
	if not is_node_ready():
		await ready
	bomb_label.text = str(new_bombs)


func _on_main_start_next_level(level: int) -> void:
	level_label.text = Global.get_stage_label(level)

func show_stage_clear(duration: float = 1.4) -> void:
	if not is_node_ready():
		await ready
	level_text_label.text = "STAGE CLEAR"
	await get_tree().create_timer(duration).timeout
	level_text_label.text = "LEVEL"

func show_banner(text: String, hold_time: float = 1.6) -> void:
	if not is_node_ready():
		await ready
	banner_label.text = text
	banner_label.modulate.a = 0.0
	banner_label.show()
	var tween := banner_label.create_tween()
	tween.tween_property(banner_label, "modulate:a", 1.0, 0.25)
	tween.tween_interval(hold_time)
	tween.tween_property(banner_label, "modulate:a", 0.0, 0.35)
	tween.tween_callback(banner_label.hide)


func _on_player_grazed(new_graze_count: Variant) -> void:
	graze_label.text = str(new_graze_count)

	if old_graze_count < new_graze_count:
		$GrazeLabel.modulate.a = 1.0
		$GrazeLabelText.modulate.a = 1

		old_graze_count = new_graze_count

		var tween1 = $GrazeLabel.create_tween()
		tween1.set_trans(Tween.TRANS_LINEAR)
		tween1.set_ease(Tween.EASE_IN)
		tween1.tween_property($GrazeLabel, "modulate:a", 0.5, 0.1)

		var tween2 = $GrazeLabelText.create_tween()
		tween2.set_trans(Tween.TRANS_LINEAR)
		tween2.set_ease(Tween.EASE_IN)
		tween2.tween_property($GrazeLabelText, "modulate:a", 0.5, 0.1)

		tween1.play()
		tween2.play()

# start game button
func _on_button_pressed() -> void:
	var main_node = get_tree().get_root().get_node("Main")
	if main_node:
		main_node.start_game()
		$MenuLabel.hide()
		$Button.hide()
		controls_label.hide()
		high_score_text.hide()
		high_score_label.hide()

	if lives_count <= 0:
		Global.restart_game()
