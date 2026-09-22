extends Control
## TitleScreen - Atmospheric title with floating particles, animated title text,
## daily challenge teaser, streak display, and smooth UI entrance animations.

@onready var _title_label: Label = $TitleLabel
@onready var _high_score_label: Label = $HighScoreLabel
@onready var _start_label: Label = $StartLabel
@onready var _difficulty_label: Label = $DifficultyLabel
@onready var _player_label: Label = $PlayerLabel
@onready var _leaderboard_button: Button = $LeaderboardButton
@onready var _tutorial_button: Button = $TutorialButton

var _blink_timer: float = 0.0
var _is_first_launch: bool = false

# Particle background system
var _particles: Array = []
const PARTICLE_COUNT: int = 30
const STAR_COUNT: int = 50

# UI animation state
var _ui_animated_in: bool = false

# Daily challenge display
var _daily_panel: PanelContainer
var _streak_label: Label
var _achievements_label: Label


func _ready() -> void:
	AudioManager.play_music("title")

	# Check if this is first launch
	_is_first_launch = not SaveManager.get_setting("tutorial_completed")

	# Create atmospheric background particles
	_create_background_particles()
	_create_starfield()

	# Setup daily challenge teaser
	_create_daily_challenge_panel()
	_create_streak_display()
	_create_achievement_progress()

	# Load and display high score
	var high_score: int = ScoreManager.get_high_score()
	if _high_score_label:
		_high_score_label.text = "HIGH SCORE: %d" % high_score

	if _difficulty_label:
		_difficulty_label.text = "Difficulty: %s" % DifficultyManager.get_tier_name()

	# Show player name if registered
	if _player_label:
		if LeaderboardManager.is_player_registered():
			_player_label.text = "Player: %s" % LeaderboardManager.get_current_player_name()
			_player_label.visible = true
		else:
			_player_label.visible = false

	# Connect buttons
	if _leaderboard_button:
		_leaderboard_button.pressed.connect(_on_leaderboard_pressed)
		UITheme.attach_button_feedback(_leaderboard_button, false)  # handler already fires haptic
	if _tutorial_button:
		_tutorial_button.pressed.connect(_on_tutorial_pressed)
		UITheme.attach_button_feedback(_tutorial_button, false)

	# Animate UI entrance
	_animate_entrance()

	# Auto-launch tutorial on first ever launch
	if _is_first_launch and not LeaderboardManager.is_player_registered():
		get_tree().create_timer(0.5).timeout.connect(func():
			GameManager.change_state(GameManager.GameState.PLAYER_REGISTRATION)
		)


func _process(delta: float) -> void:
	# Blink "tap to start"
	_blink_timer += delta
	if _start_label:
		var pulse: float = (sin(_blink_timer * 3.0) + 1.0) / 2.0
		_start_label.modulate.a = 0.4 + pulse * 0.6

	# Animate title with subtle float
	if _title_label:
		_title_label.position.y = _title_label.get_meta("base_y", _title_label.position.y) + sin(_blink_timer * 1.2) * 4.0

	# Update background particles
	_update_particles(delta)


func _input(event: InputEvent) -> void:
	# Don't process taps if auto-launching registration
	if _is_first_launch and not LeaderboardManager.is_player_registered():
		return

	if event is InputEventScreenTouch and event.pressed:
		if _leaderboard_button and _leaderboard_button.get_global_rect().has_point(event.position):
			return
		if _tutorial_button and _tutorial_button.get_global_rect().has_point(event.position):
			return
		_try_start_game()
	elif event is InputEventMouseButton and event.pressed:
		_try_start_game()


func _try_start_game() -> void:
	if not LeaderboardManager.is_player_registered():
		GameManager.change_state(GameManager.GameState.PLAYER_REGISTRATION)
		return
	if not SaveManager.get_setting("tutorial_completed"):
		GameManager.change_state(GameManager.GameState.TUTORIAL)
		return
	_start_game()


func _start_game() -> void:
	HapticFeedback.medium()
	GameManager.reset_game()
	GameManager.change_state(GameManager.GameState.ALLEYWAY_HUB)


func _on_leaderboard_pressed() -> void:
	HapticFeedback.light()
	GameManager.change_state(GameManager.GameState.LEADERBOARD)


func _on_tutorial_pressed() -> void:
	HapticFeedback.light()
	GameManager.change_state(GameManager.GameState.TUTORIAL)


# --- Atmospheric Background ---

func _create_background_particles() -> void:
	for i in range(PARTICLE_COUNT):
		_particles.append({
			"pos": Vector2(randf_range(0, 1920), randf_range(0, 1080)),
			"vel": Vector2(randf_range(-15, 15), randf_range(-30, -10)),
			"size": randf_range(2, 6),
			"alpha": randf_range(0.1, 0.4),
			"color": Color(0.3, 0.5, 0.8).lerp(Color(0.6, 0.3, 0.8), randf()),
			"type": "float",
		})


func _create_starfield() -> void:
	for i in range(STAR_COUNT):
		_particles.append({
			"pos": Vector2(randf_range(0, 1920), randf_range(0, 1080)),
			"vel": Vector2.ZERO,
			"size": randf_range(1, 3),
			"alpha": randf_range(0.2, 0.8),
			"twinkle_speed": randf_range(1.0, 4.0),
			"twinkle_offset": randf() * TAU,
			"color": Color(0.9, 0.9, 1.0),
			"type": "star",
		})


func _update_particles(delta: float) -> void:
	queue_redraw()
	for p in _particles:
		if p["type"] == "float":
			p["pos"] += p["vel"] * delta
			# Wrap around screen
			if p["pos"].y < -10:
				p["pos"].y = 1090
				p["pos"].x = randf_range(0, 1920)
			if p["pos"].x < -10:
				p["pos"].x = 1930
			elif p["pos"].x > 1930:
				p["pos"].x = -10


func _draw() -> void:
	var time: float = _blink_timer
	for p in _particles:
		var alpha: float = p["alpha"]
		if p["type"] == "star":
			alpha *= (sin(time * p["twinkle_speed"] + p["twinkle_offset"]) + 1.0) / 2.0
		var color: Color = p["color"]
		color.a = alpha
		draw_circle(p["pos"], p["size"], color)


# --- Daily Challenge Panel ---

func _create_daily_challenge_panel() -> void:
	if not DailyChallenge:
		return

	var challenge: Dictionary = DailyChallenge.get_today_challenge()
	if challenge.is_empty():
		return

	# Bottom-right cluster, aligned to a consistent 60px screen margin so it
	# lines up with the bottom-left achievements label.
	const MARGIN := 60
	const PANEL_W := 350
	_daily_panel = PanelContainer.new()
	_daily_panel.name = "DailyPanel"
	_daily_panel.position = Vector2(1920 - PANEL_W - MARGIN, 840)
	_daily_panel.custom_minimum_size = Vector2(PANEL_W, 90)

	_daily_panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COLOR_SURFACE_1, UITheme.COLOR_INFO))

	var vbox := VBoxContainer.new()

	var header := Label.new()
	header.text = "TODAY'S CHALLENGE"
	header.add_theme_font_size_override("font_size", UITheme.FS_LABEL)
	header.add_theme_color_override("font_color", UITheme.COLOR_INFO)
	vbox.add_child(header)

	var progress: Dictionary = DailyChallenge.get_challenge_progress()
	var challenge_text := Label.new()
	if progress.get("completed", false):
		challenge_text.text = "✓ %s %s - COMPLETE!" % [challenge.get("icon", ""), challenge.get("name", "")]
		challenge_text.add_theme_color_override("font_color", UITheme.COLOR_SUCCESS)
	else:
		challenge_text.text = "%s %s" % [challenge.get("icon", ""), challenge.get("name", "")]
		challenge_text.add_theme_color_override("font_color", UITheme.COLOR_TEXT)
	challenge_text.add_theme_font_size_override("font_size", UITheme.FS_BODY_LG)
	vbox.add_child(challenge_text)

	var reward_label := Label.new()
	reward_label.text = "+%d bonus pts" % challenge.get("reward", 100)
	reward_label.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
	reward_label.add_theme_color_override("font_color", UITheme.COLOR_GOLD)
	vbox.add_child(reward_label)

	_daily_panel.add_child(vbox)
	add_child(_daily_panel)


func _create_streak_display() -> void:
	if not DailyChallenge:
		return
	var streak: int = DailyChallenge.get_streak()
	if streak < 2:
		return

	const MARGIN := 60
	const BLOCK_W := 350
	_streak_label = Label.new()
	_streak_label.name = "StreakLabel"
	# Sits ABOVE the daily panel (panel top is y=840), sharing its right margin.
	_streak_label.position = Vector2(1920 - BLOCK_W - MARGIN, 800)
	_streak_label.size = Vector2(BLOCK_W, 32)
	_streak_label.text = "🔥 %d Day Streak! (x%.1f bonus)" % [streak, 1.0 + (streak - 1) * 0.1]
	_streak_label.add_theme_font_size_override("font_size", UITheme.FS_BODY)
	_streak_label.add_theme_color_override("font_color", UITheme.COLOR_WARNING)
	add_child(_streak_label)


func _create_achievement_progress() -> void:
	if not AchievementManager:
		return

	_achievements_label = Label.new()
	_achievements_label.name = "AchievementsLabel"
	# Bottom-left, sharing the 60px margin and vertical band of the daily cluster.
	_achievements_label.position = Vector2(60, 895)
	var total: int = AchievementManager.get_total_achievements()
	var unlocked: int = AchievementManager.get_total_unlocked()
	_achievements_label.text = "🏆 %d/%d Achievements" % [unlocked, total]
	_achievements_label.add_theme_font_size_override("font_size", UITheme.FS_LABEL)
	_achievements_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	add_child(_achievements_label)


# --- UI Entrance Animation ---

func _animate_entrance() -> void:
	if _ui_animated_in:
		return
	_ui_animated_in = true

	# Store base positions
	if _title_label:
		_title_label.set_meta("base_y", _title_label.position.y)

	# Title slides down from above
	if _title_label:
		var target_y: float = _title_label.position.y
		_title_label.position.y = target_y - 100
		_title_label.modulate.a = 0
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(_title_label, "position:y", target_y, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tween.tween_property(_title_label, "modulate:a", 1.0, 0.5)

	# High score fades in
	if _high_score_label:
		_high_score_label.modulate.a = 0
		var tween := create_tween()
		tween.tween_property(_high_score_label, "modulate:a", 1.0, 0.5).set_delay(0.3)

	# Start label fades in
	if _start_label:
		_start_label.modulate.a = 0
		var tween := create_tween()
		tween.tween_property(_start_label, "modulate:a", 1.0, 0.5).set_delay(0.6)

	# Daily panel slides in from right
	if _daily_panel:
		var target_x: float = _daily_panel.position.x
		_daily_panel.position.x = 1920
		var tween := create_tween()
		tween.tween_property(_daily_panel, "position:x", target_x, 0.6).set_delay(0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

	# Buttons fade in
	if _leaderboard_button:
		_leaderboard_button.modulate.a = 0
		var tween := create_tween()
		tween.tween_property(_leaderboard_button, "modulate:a", 1.0, 0.4).set_delay(0.5)
	if _tutorial_button:
		_tutorial_button.modulate.a = 0
		var tween := create_tween()
		tween.tween_property(_tutorial_button, "modulate:a", 1.0, 0.4).set_delay(0.6)
