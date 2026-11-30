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

# Layout (design px, 1920x1080 landscape). Left: score + daily progress.
# Center: combo. Right: lives + difficulty. Nothing shares a row with another cluster.
const MARGIN := 32
const LEFT_W := 560
const RIGHT_W := 720
const LIFE_ICON := 40
const COMBO_W := 400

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

	# One consistent, phone-sized layout for every room's HUD.
	_layout_scene_nodes()

	# Create combo UI elements
	_setup_combo_ui()
	# Create daily challenge progress
	_setup_daily_ui()
	# Create streak display
	_setup_streak_ui()
	_add_scrims()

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
			# Blinking warns "about to expire"; under reduce-motion show it solid instead.
			var blink_on: bool = fmod(Time.get_ticks_msec() / 1000.0, 0.3) < 0.15
			_combo_timer_bar.modulate = UITheme.COLOR_DANGER if (blink_on or UITheme.reduce_motion()) else Color(1, 1, 1)
		else:
			_combo_timer_bar.modulate = Color(1, 1, 1)


# --- Layout ---

# Backing for HUD text. Rooms range from near-black to pale gold, and gold-on-gold
# measured 1:1. At 75% opacity the worst case (cream) still gives >= 4.9:1 for every
# HUD colour, and on a dark room it is nearly invisible.
const SCRIM_ALPHA := 0.75


func _make_scrim(rect: Rect2) -> Panel:
	var scrim := Panel.new()
	scrim.name = "Scrim"
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.position = rect.position
	scrim.size = rect.size
	var style := UITheme.make_bar_style(Color(UITheme.COLOR_SURFACE_0.r, UITheme.COLOR_SURFACE_0.g, UITheme.COLOR_SURFACE_0.b, SCRIM_ALPHA), UITheme.RADIUS_M)
	scrim.add_theme_stylebox_override("panel", style)
	return scrim


func _add_scrims() -> void:
	# Behind everything else in the HUD: first children draw first.
	var left := _make_scrim(Rect2(MARGIN - 16, 4, LEFT_W + 32, 240))
	add_child(left)
	move_child(left, 0)
	var right := _make_scrim(Rect2(1920 - MARGIN - RIGHT_W - 16, 4, RIGHT_W + 32, 118))
	add_child(right)
	move_child(right, 0)


func _hud_label_settings(font_size: int, color: Color) -> LabelSettings:
	var ls := LabelSettings.new()
	ls.font_size = font_size
	ls.font_color = color
	ls.shadow_size = 4
	ls.shadow_color = UITheme.COLOR_SHADOW
	return ls


func _layout_scene_nodes() -> void:
	## The scenes place these nodes at old, tiny sizes. Re-place them here so all
	## seven rooms share one layout.
	if _score_label:
		_score_label.position = Vector2(MARGIN, 12)
		_score_label.size = Vector2(LEFT_W, 64)
		_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_score_label.label_settings = _hud_label_settings(UITheme.FS_H3, UITheme.COLOR_TEXT_STRONG)
	if _high_score_label:
		_high_score_label.position = Vector2(MARGIN, 76)
		_high_score_label.size = Vector2(LEFT_W, 44)
		_high_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_high_score_label.label_settings = _hud_label_settings(UITheme.FS_LABEL, UITheme.COLOR_TEXT_MUTED)
	if _lives_container:
		_lives_container.position = Vector2(1920 - MARGIN - RIGHT_W, 20)
		_lives_container.size = Vector2(RIGHT_W, LIFE_ICON)
		_lives_container.alignment = BoxContainer.ALIGNMENT_END
		_lives_container.add_theme_constant_override("separation", UITheme.SPACE_S)
	if _difficulty_label:
		_difficulty_label.position = Vector2(1920 - MARGIN - RIGHT_W, 68)
		_difficulty_label.size = Vector2(RIGHT_W, 46)
		_difficulty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_difficulty_label.add_theme_font_size_override("font_size", UITheme.FS_LABEL)
		_difficulty_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	if _air_meter:
		_air_meter.position = Vector2((1920 - 500) / 2, 170)
		_air_meter.size = Vector2(500, 28)


# --- Combo UI Setup ---

func _setup_combo_ui() -> void:
	_combo_container = get_node_or_null("ComboContainer") as Control
	if not _combo_container:
		_combo_container = Control.new()
		_combo_container.name = "ComboContainer"
		_combo_container.position = Vector2((1920 - COMBO_W) / 2, 8)
		_combo_container.size = Vector2(COMBO_W, 150)
		_combo_container.visible = false
		add_child(_combo_container)
		# Its own scrim, so it only appears while the combo does.
		_combo_container.add_child(_make_scrim(Rect2(0, 0, COMBO_W, 148)))

	# Combo text
	_combo_label = Label.new()
	_combo_label.name = "ComboLabel"
	_combo_label.text = ""
	_combo_label.add_theme_font_size_override("font_size", UITheme.FS_H2)
	_combo_label.add_theme_color_override("font_color", UITheme.COLOR_GOLD)
	_combo_label.add_theme_color_override("font_shadow_color", UITheme.COLOR_SHADOW)
	_combo_label.add_theme_constant_override("shadow_offset_x", 2)
	_combo_label.add_theme_constant_override("shadow_offset_y", 2)
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.size = Vector2(COMBO_W, 76)
	_combo_container.add_child(_combo_label)

	# Timer bar under combo
	_combo_timer_bar = ProgressBar.new()
	_combo_timer_bar.name = "ComboTimerBar"
	_combo_timer_bar.position = Vector2(40, 78)
	_combo_timer_bar.size = Vector2(COMBO_W - 80, 14)
	_combo_timer_bar.max_value = 100
	_combo_timer_bar.value = 100
	_combo_timer_bar.show_percentage = false
	_combo_timer_bar.add_theme_stylebox_override("background", UITheme.make_bar_style(UITheme.COLOR_SURFACE_2))
	_combo_timer_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(UITheme.COLOR_WARNING))
	_combo_container.add_child(_combo_timer_bar)

	# Multiplier label
	_multiplier_label = Label.new()
	_multiplier_label.name = "MultiplierLabel"
	_multiplier_label.text = ""
	_multiplier_label.position = Vector2(0, 96)
	_multiplier_label.add_theme_font_size_override("font_size", UITheme.FS_LABEL)
	_multiplier_label.add_theme_color_override("font_color", UITheme.COLOR_SUCCESS)
	_multiplier_label.add_theme_color_override("font_shadow_color", UITheme.COLOR_SHADOW)
	_multiplier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_multiplier_label.size = Vector2(COMBO_W, 46)
	_combo_container.add_child(_multiplier_label)


func _setup_daily_ui() -> void:
	var daily_container: Control = get_node_or_null("DailyContainer") as Control
	if not daily_container:
		daily_container = Control.new()
		daily_container.name = "DailyContainer"
		daily_container.position = Vector2(MARGIN, 124)
		daily_container.size = Vector2(LEFT_W, 70)
		add_child(daily_container)

	_daily_label = Label.new()
	_daily_label.name = "DailyLabel"
	_daily_label.add_theme_font_size_override("font_size", UITheme.FS_LABEL)
	_daily_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT)
	_daily_label.add_theme_color_override("font_shadow_color", UITheme.COLOR_SHADOW)
	_daily_label.size = Vector2(LEFT_W, 46)
	_daily_label.clip_text = true  # a long challenge name never reaches the center cluster
	daily_container.add_child(_daily_label)

	_daily_progress_bar = ProgressBar.new()
	_daily_progress_bar.name = "DailyProgressBar"
	_daily_progress_bar.position = Vector2(0, 52)
	_daily_progress_bar.size = Vector2(LEFT_W, 14)
	_daily_progress_bar.max_value = 100
	_daily_progress_bar.show_percentage = false
	_daily_progress_bar.add_theme_stylebox_override("background", UITheme.make_bar_style(UITheme.COLOR_SURFACE_2))
	_daily_progress_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(UITheme.COLOR_INFO))
	daily_container.add_child(_daily_progress_bar)


func _setup_streak_ui() -> void:
	_streak_label = get_node_or_null("StreakLabel") as Label
	if not _streak_label:
		_streak_label = Label.new()
		_streak_label.name = "StreakLabel"
		_streak_label.position = Vector2(MARGIN, 196)
		_streak_label.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
		_streak_label.add_theme_color_override("font_color", UITheme.COLOR_WARNING)
		_streak_label.add_theme_color_override("font_shadow_color", UITheme.COLOR_SHADOW)
		_streak_label.size = Vector2(LEFT_W, 40)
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
	UITheme.fade_in(_combo_container, UITheme.DUR_BASE)


func _on_combo_increased(count: int, multiplier: float) -> void:
	_combo_label.text = "%d COMBO" % count
	_multiplier_label.text = "x%.1f score" % multiplier

	# Pop on the combo label confirms the count went up
	UITheme.pop(_combo_label, 1.3, UITheme.DUR_FAST)

	# Color ramp with combo level
	var color: Color = UITheme.COLOR_GOLD.lerp(UITheme.COLOR_DANGER, clampf(float(count) / 15.0, 0.0, 1.0))
	_combo_label.add_theme_color_override("font_color", color)


func _on_combo_ended(_final_count: int, _total_bonus: int) -> void:
	var tween := UITheme.fade_out(_combo_container, UITheme.DUR_SLOW)
	if tween:
		tween.tween_callback(func(): _combo_container.visible = false)
	else:
		_combo_container.visible = false  # reduce-motion: no fade, just hide


func _on_combo_milestone(_count: int, _name: String) -> void:
	# Bigger pop on milestones. (It used to set scale 1.6 and never reset it.)
	if _combo_label:
		UITheme.pop(_combo_label, 1.6, UITheme.DUR_SLOW)


# --- Update Methods ---

func _animate_score(new_score: int) -> void:
	_target_score = new_score
	if _score_tween:
		_score_tween.kill()
	if UITheme.reduce_motion():
		_update_score_display(new_score)  # no count-up: show the value
		return
	_score_tween = create_tween()
	_score_tween.tween_method(_update_score_display, _displayed_score, new_score, UITheme.DUR_SLOW).set_ease(Tween.EASE_OUT)

	# Punch scale on the score label confirms the change
	if _score_label:
		UITheme.pop(_score_label, 1.15, UITheme.DUR_BASE)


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
	# The icons are plain squares with no text, so say the count for screen readers.
	UITheme.set_a11y(_lives_container, "%d %s left" % [lives, "life" if lives == 1 else "lives"])

	# Clear existing life icons
	for child in _lives_container.get_children():
		child.queue_free()

	# Add life icons as colored cat paw shapes
	for i in range(mini(lives, 15)):  # Cap display at 15
		var icon := ColorRect.new()
		icon.custom_minimum_size = Vector2(LIFE_ICON, LIFE_ICON)
		icon.color = UITheme.COLOR_ACCENT  # Cyan like Freddy
		_lives_container.add_child(icon)

		# Animate new life appearing
		if i == lives - 1 and lives < GameManager.DEFAULT_LIVES and not UITheme.reduce_motion():
			icon.scale = Vector2(0, 0)
			icon.pivot_offset = Vector2(LIFE_ICON, LIFE_ICON) / 2.0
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
			_daily_label.add_theme_color_override("font_color", UITheme.COLOR_SUCCESS)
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
