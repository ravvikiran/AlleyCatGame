extends Control
## HUD - Displays score, lives, high score, combo meter, daily challenge progress,
## streak indicator, and contextual meters with juicy animations.

var _score_label: Label
var _high_score_label: Label
var _lives_container: HBoxContainer
var _air_meter: ProgressBar
var _difficulty_label: Label
var _combo_container: Control
var _combo_label: Label
var _combo_timer_bar: ProgressBar
var _streak_label: Label
var _daily_progress_bar: ProgressBar
var _daily_label: Label
var _multiplier_label: Label

var _air_meter_visible: bool = false
var _score_tween: Tween
var _displayed_score: int = 0
var _target_score: int = 0


func _ready() -> void:
	# Find or create nodes safely
	_score_label = get_node_or_null("ScoreLabel") as Label
	_high_score_label = get_node_or_null("HighScoreLabel") as Label
	_lives_container = get_node_or_null("LivesContainer") as HBoxContainer
	_air_meter = get_node_or_null("AirMeter") as ProgressBar
	_difficulty_label = get_node_or_null("DifficultyLabel") as Label

	# Create combo UI elements
	_setup_combo_ui()
	# Create daily challenge progress
	_setup_daily_ui()
	# Create streak display
	_setup_streak_ui()

	# Connect signals
	if ScoreManager:
		ScoreManager.score_changed.connect(_on_score_changed)
		ScoreManager.high_score_changed.connect(_on_high_score_changed)
	if GameManager:
		GameManager.lives_changed.connect(_on_lives_changed)
	if DifficultyManager:
		DifficultyManager.difficulty_changed.connect(_on_difficulty_changed)
	if ComboManager:
		ComboManager.combo_started.connect(_on_combo_started)
		ComboManager.combo_increased.connect(_on_combo_increased)
		ComboManager.combo_ended.connect(_on_combo_ended)
		ComboManager.combo_milestone.connect(_on_combo_milestone)

	# Initial display
	_update_score(ScoreManager.get_score() if ScoreManager else 0)
	_update_high_score(ScoreManager.get_high_score() if ScoreManager else 0)
	_update_lives(GameManager.lives if GameManager else 9)
	_update_difficulty()
	_update_daily_progress()
	_update_streak()

	if _air_meter:
		_air_meter.visible = false


func _process(_delta: float) -> void:
	# Animate combo timer bar
	if ComboManager and ComboManager.is_active and _combo_timer_bar:
		_combo_timer_bar.value = ComboManager.get_time_fraction() * 100.0
		# Flash warning when about to expire
		if ComboManager.is_warning():
			_combo_timer_bar.modulate = Color(1, 0.3, 0.3) if fmod(Time.get_ticks_msec() / 1000.0, 0.3) < 0.15 else Color(1, 1, 1)
		else:
			_combo_timer_bar.modulate = Color(1, 1, 1)


# --- Combo UI Setup ---

func _setup_combo_ui() -> void:
	_combo_container = get_node_or_null("ComboContainer") as Control
	if not _combo_container:
		_combo_container = Control.new()
		_combo_container.name = "ComboContainer"
		_combo_container.position = Vector2(800, 20)
		_combo_container.size = Vector2(320, 80)
		_combo_container.visible = false
		add_child(_combo_container)

	# Combo text
	_combo_label = Label.new()
	_combo_label.name = "ComboLabel"
	_combo_label.text = ""
	_combo_label.add_theme_font_size_override("font_size", 32)
	_combo_label.add_theme_color_override("font_color", Color(1, 0.85, 0))
	_combo_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_combo_label.add_theme_constant_override("shadow_offset_x", 2)
	_combo_label.add_theme_constant_override("shadow_offset_y", 2)
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.size = Vector2(320, 40)
	_combo_container.add_child(_combo_label)

	# Timer bar under combo
	_combo_timer_bar = ProgressBar.new()
	_combo_timer_bar.name = "ComboTimerBar"
	_combo_timer_bar.position = Vector2(20, 45)
	_combo_timer_bar.size = Vector2(280, 12)
	_combo_timer_bar.max_value = 100
	_combo_timer_bar.value = 100
	_combo_timer_bar.show_percentage = false
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(0.2, 0.2, 0.2, 0.6)
	bar_style.corner_radius_top_left = 4
	bar_style.corner_radius_top_right = 4
	bar_style.corner_radius_bottom_left = 4
	bar_style.corner_radius_bottom_right = 4
	_combo_timer_bar.add_theme_stylebox_override("background", bar_style)
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(1, 0.7, 0)
	fill_style.corner_radius_top_left = 4
	fill_style.corner_radius_top_right = 4
	fill_style.corner_radius_bottom_left = 4
	fill_style.corner_radius_bottom_right = 4
	_combo_timer_bar.add_theme_stylebox_override("fill", fill_style)
	_combo_container.add_child(_combo_timer_bar)

	# Multiplier label
	_multiplier_label = Label.new()
	_multiplier_label.name = "MultiplierLabel"
	_multiplier_label.text = ""
	_multiplier_label.position = Vector2(0, 58)
	_multiplier_label.add_theme_font_size_override("font_size", 18)
	_multiplier_label.add_theme_color_override("font_color", Color(0.8, 1, 0.8))
	_multiplier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_multiplier_label.size = Vector2(320, 24)
	_combo_container.add_child(_multiplier_label)


func _setup_daily_ui() -> void:
	var daily_container: Control = get_node_or_null("DailyContainer") as Control
	if not daily_container:
		daily_container = Control.new()
		daily_container.name = "DailyContainer"
		daily_container.position = Vector2(1400, 10)
		daily_container.size = Vector2(300, 50)
		add_child(daily_container)

	_daily_label = Label.new()
	_daily_label.name = "DailyLabel"
	_daily_label.add_theme_font_size_override("font_size", 14)
	_daily_label.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	_daily_label.size = Vector2(300, 20)
	daily_container.add_child(_daily_label)

	_daily_progress_bar = ProgressBar.new()
	_daily_progress_bar.name = "DailyProgressBar"
	_daily_progress_bar.position = Vector2(0, 22)
	_daily_progress_bar.size = Vector2(300, 10)
	_daily_progress_bar.max_value = 100
	_daily_progress_bar.show_percentage = false
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.15, 0.15, 0.2, 0.7)
	bg_style.corner_radius_top_left = 3
	bg_style.corner_radius_top_right = 3
	bg_style.corner_radius_bottom_left = 3
	bg_style.corner_radius_bottom_right = 3
	_daily_progress_bar.add_theme_stylebox_override("background", bg_style)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.3, 0.8, 1.0)
	fill.corner_radius_top_left = 3
	fill.corner_radius_top_right = 3
	fill.corner_radius_bottom_left = 3
	fill.corner_radius_bottom_right = 3
	_daily_progress_bar.add_theme_stylebox_override("fill", fill)
	daily_container.add_child(_daily_progress_bar)


func _setup_streak_ui() -> void:
	_streak_label = get_node_or_null("StreakLabel") as Label
	if not _streak_label:
		_streak_label = Label.new()
		_streak_label.name = "StreakLabel"
		_streak_label.position = Vector2(1400, 45)
		_streak_label.add_theme_font_size_override("font_size", 12)
		_streak_label.add_theme_color_override("font_color", Color(1, 0.7, 0.3))
		_streak_label.size = Vector2(200, 20)
		add_child(_streak_label)


# --- Signal Handlers ---

func _on_score_changed(new_score: int) -> void:
	_animate_score(new_score)


func _on_high_score_changed(new_high: int) -> void:
	_update_high_score(new_high)


func _on_lives_changed(new_lives: int) -> void:
	_update_lives(new_lives)


func _on_difficulty_changed(_new_tier) -> void:
	_update_difficulty()


func _on_combo_started(_count: int) -> void:
	_combo_container.visible = true
	_combo_container.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_combo_container, "modulate:a", 1.0, 0.2)


func _on_combo_increased(count: int, multiplier: float) -> void:
	_combo_label.text = "%d COMBO" % count
	_multiplier_label.text = "x%.1f score" % multiplier

	# Pop animation on the combo label
	var tween := create_tween()
	_combo_label.scale = Vector2(1.3, 1.3)
	_combo_label.pivot_offset = _combo_label.size / 2
	tween.tween_property(_combo_label, "scale", Vector2(1.0, 1.0), 0.15).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

	# Color ramp with combo level
	var color: Color = Color(1, 0.85, 0).lerp(Color(1, 0.2, 0), clampf(float(count) / 15.0, 0.0, 1.0))
	_combo_label.add_theme_color_override("font_color", color)


func _on_combo_ended(_final_count: int, _total_bonus: int) -> void:
	var tween := create_tween()
	tween.tween_property(_combo_container, "modulate:a", 0.0, 0.5)
	tween.tween_callback(func(): _combo_container.visible = false)


func _on_combo_milestone(_count: int, _name: String) -> void:
	# Extra flash on milestones
	if _combo_label:
		_combo_label.scale = Vector2(1.6, 1.6)


# --- Update Methods ---

func _animate_score(new_score: int) -> void:
	_target_score = new_score
	if _score_tween:
		_score_tween.kill()
	_score_tween = create_tween()
	_score_tween.tween_method(_update_score_display, _displayed_score, new_score, 0.4).set_ease(Tween.EASE_OUT)

	# Punch scale on score label
	if _score_label:
		_score_label.scale = Vector2(1.15, 1.15)
		_score_label.pivot_offset = Vector2(_score_label.size.x / 2, _score_label.size.y / 2)
		var scale_tween := create_tween()
		scale_tween.tween_property(_score_label, "scale", Vector2(1.0, 1.0), 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _update_score_display(value: int) -> void:
	_displayed_score = value
	_update_score(value)


func _update_score(score: int) -> void:
	if _score_label:
		_score_label.text = "SCORE: %d" % score


func _update_high_score(high: int) -> void:
	if _high_score_label:
		_high_score_label.text = "HI: %d" % high


func _update_lives(lives: int) -> void:
	if not _lives_container:
		return

	# Clear existing life icons
	for child in _lives_container.get_children():
		child.queue_free()

	# Add life icons as colored cat paw shapes
	for i in range(mini(lives, 15)):  # Cap display at 15
		var icon := ColorRect.new()
		icon.custom_minimum_size = Vector2(20, 20)
		icon.color = Color(0, 1, 1, 1)  # Cyan like Freddy
		_lives_container.add_child(icon)

		# Animate new life appearing
		if i == lives - 1 and lives < GameManager.DEFAULT_LIVES:
			icon.scale = Vector2(0, 0)
			icon.pivot_offset = Vector2(10, 10)
			var tween := create_tween()
			tween.tween_property(icon, "scale", Vector2(1, 1), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _update_difficulty() -> void:
	if _difficulty_label:
		_difficulty_label.text = DifficultyManager.get_tier_name()


func _update_daily_progress() -> void:
	if not DailyChallenge:
		return
	var progress: Dictionary = DailyChallenge.get_challenge_progress()
	var challenge: Dictionary = DailyChallenge.get_today_challenge()

	if _daily_label:
		if progress.get("completed", false):
			_daily_label.text = "✓ Daily Complete!"
			_daily_label.add_theme_color_override("font_color", Color(0.3, 1, 0.3))
		else:
			_daily_label.text = "%s %s" % [challenge.get("icon", "🎯"), challenge.get("name", "Daily Challenge")]

	if _daily_progress_bar:
		_daily_progress_bar.value = progress.get("fraction", 0.0) * 100.0


func _update_streak() -> void:
	if not _streak_label or not DailyChallenge:
		return
	var streak: int = DailyChallenge.get_streak()
	if streak > 1:
		_streak_label.text = "🔥 %d day streak" % streak
		_streak_label.visible = true
	else:
		_streak_label.visible = false


# --- Public API ---

func show_air_meter() -> void:
	_air_meter_visible = true
	if _air_meter:
		_air_meter.visible = true


func hide_air_meter() -> void:
	_air_meter_visible = false
	if _air_meter:
		_air_meter.visible = false


func update_air_meter(percentage: float) -> void:
	if _air_meter and _air_meter_visible:
		_air_meter.value = percentage * 100.0
