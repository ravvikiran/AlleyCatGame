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
var _start_requested: bool = false  # one start per visit; also covers touch+emulated-mouse doubles
var _calm: bool = false  # reduce-motion: no ambient or entrance motion
var _entrance_done: bool = false  # the idle logo bob waits for the slide-in to finish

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
	_calm = UITheme.reduce_motion()
	AudioManager.play_music("title")
	_refresh_prompt()
	UITheme.input_kind_changed.connect(func(_k: int) -> void: _refresh_prompt())

	# Check if this is first launch
	_is_first_launch = not SaveManager.get_setting("tutorial_completed")

	_show_freddy()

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

	_show_save_notice()

	# Auto-launch tutorial on first ever launch
	if _is_first_launch and not LeaderboardManager.is_player_registered():
		get_tree().create_timer(0.5).timeout.connect(func():
			GameManager.change_state(GameManager.GameState.PLAYER_REGISTRATION)
		)


func _refresh_prompt() -> void:
	if _start_label:
		_start_label.text = "%s TO START" % UITheme.prompt_verb()


func _show_freddy() -> void:
	## The title used a plain cyan rectangle as a stand-in for Freddy. VisualFactory
	## already builds him (his real animated sprite when the art is imported, else the
	## game's procedural cat), so use that in the same spot.
	var placeholder: ColorRect = get_node_or_null("CatSprite") as ColorRect
	if placeholder == null:
		return
	var freddy: Node2D = VisualFactory.create_freddy_visual()
	if freddy == null:
		return  # keep the placeholder rather than show nothing
	var holder := Control.new()
	holder.name = "Freddy"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = placeholder.position
	holder.size = placeholder.size
	add_child(holder)
	move_child(holder, placeholder.get_index())
	# Character visuals (sprite and procedural cat alike) are ~64 px tall, drawn
	# around their own centre: centre him in the 70x90 slot at 1.5x (~96 px).
	freddy.position = placeholder.size / 2.0
	freddy.scale = Vector2(1.5, 1.5)
	holder.add_child(freddy)
	placeholder.visible = false


func _show_save_notice() -> void:
	## If the save file was damaged, say so once, plainly, instead of quietly handing
	## the player an empty profile.
	var notice: int = SaveManager.consume_load_notice()
	if notice == SaveManager.LoadNotice.NONE:
		return
	var message: String = "Your save was damaged, so we restored your last good copy. Your most recent progress may be missing."
	if notice == SaveManager.LoadNotice.RESET:
		message = "We couldn't read your saved progress, so you're starting fresh."
	# Left side of the lower area: clear of the daily panel (right) and the button row (above).
	UITheme.show_toast(self, message, UITheme.ToastKind.WARNING, 8.0, 60.0, 790.0, 1100.0)


func _process(delta: float) -> void:
	# Reduce-motion: a still title. (The setting can't change while this screen is
	# up, so it is read once in _ready instead of every frame.)
	if _calm:
		return
	# Blink "tap to start"
	_blink_timer += delta
	if _start_label:
		var pulse: float = (sin(_blink_timer * 3.0) + 1.0) / 2.0
		_start_label.modulate.a = 0.4 + pulse * 0.6

	# Animate title with subtle float
	if _title_label and _entrance_done:
		_title_label.position.y = _title_label.get_meta("base_y", _title_label.position.y) + sin(_blink_timer * 1.2) * 4.0

	# Update background particles
	_update_particles(delta)


func _input(event: InputEvent) -> void:
	# Don't process taps if auto-launching registration
	if _is_first_launch and not LeaderboardManager.is_player_registered():
		return

	# Touch and mouse share one path. Android also emulates a mouse click from each
	# touch, so both branches must apply the same "tapped a button?" check, and the
	# start must only fire once per press.
	var pressed_at := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		pressed_at = event.position
	elif event is InputEventMouseButton and event.pressed:
		pressed_at = event.position
	else:
		return

	if _is_over_button(pressed_at):
		return
	_request_start()


func _unhandled_input(event: InputEvent) -> void:
	## Keyboard / gamepad start. A focused button consumes ui_accept itself, so this
	## only fires when nothing is focused: "TAP TO START" has no button of its own.
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_request_start()


func _request_start() -> void:
	# A first launch is already on its way to registration; ignore starts meanwhile.
	if _is_first_launch and not LeaderboardManager.is_player_registered():
		return
	if _start_requested:
		return
	_start_requested = true
	_try_start_game()


func _is_over_button(point: Vector2) -> bool:
	for button: Button in [_leaderboard_button, _tutorial_button]:
		if button and button.get_global_rect().has_point(point):
			return true
	return false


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
	# lines up with the bottom-left achievements label. Sits below the button row
	# (which ends at y=768) and above the credits line (y=1028).
	const MARGIN := 60
	const PANEL_W := 640
	_daily_panel = PanelContainer.new()
	_daily_panel.name = "DailyPanel"
	_daily_panel.position = Vector2(1920 - PANEL_W - MARGIN, 816)
	_daily_panel.custom_minimum_size = Vector2(PANEL_W, 0)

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
	challenge_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # never widen the panel off-screen
	# A wrapped label with no minimum width measures itself one character wide at
	# first, which makes the panel far too tall. Give it the real inner width.
	challenge_text.custom_minimum_size.x = PANEL_W - 2 * (UITheme.SPACE_M + UITheme.BORDER_W)
	vbox.add_child(challenge_text)

	var reward_label := Label.new()
	reward_label.text = "+%d bonus pts" % challenge.get("reward", 100)
	reward_label.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
	reward_label.add_theme_color_override("font_color", UITheme.COLOR_GOLD)
	vbox.add_child(reward_label)

	_daily_panel.add_child(vbox)
	add_child(_daily_panel)
	_daily_panel.reset_size.call_deferred()  # shrink to content after first layout


func _create_streak_display() -> void:
	if not DailyChallenge:
		return
	var streak: int = DailyChallenge.get_streak()
	if streak < 2:
		return

	const MARGIN := 60
	const BLOCK_W := 640
	_streak_label = Label.new()
	_streak_label.name = "StreakLabel"
	# Sits ABOVE the daily panel (panel top is y=832), sharing its left edge.
	_streak_label.position = Vector2(1920 - BLOCK_W - MARGIN, 772)
	_streak_label.size = Vector2(BLOCK_W, 40)
	_streak_label.text = "🔥 %d Day Streak! (x%.1f bonus)" % [streak, 1.0 + (streak - 1) * 0.1]
	_streak_label.add_theme_font_size_override("font_size", UITheme.FS_LABEL)
	_streak_label.add_theme_color_override("font_color", UITheme.COLOR_WARNING)
	add_child(_streak_label)


func _create_achievement_progress() -> void:
	if not AchievementManager:
		return

	_achievements_label = Label.new()
	_achievements_label.name = "AchievementsLabel"
	# Bottom-left, sharing the 60px margin and vertical band of the daily cluster.
	_achievements_label.position = Vector2(60, 940)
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

	# The idle bob (in _process) is relative to this position.
	if _title_label:
		_title_label.set_meta("base_y", _title_label.position.y)

	if _calm:
		return  # reduce-motion: everything already sits in its final place

	# Short, staggered reveal. Every step is 150-300 ms and the whole sequence is
	# about 0.55 s (it used to take about 1.1 s before the screen felt ready).
	if _title_label:
		UITheme.slide_in(_title_label, Vector2(0, -60), UITheme.DUR_SLOW)
		UITheme.fade_in(_title_label, UITheme.DUR_BASE)
	if _high_score_label:
		UITheme.fade_in(_high_score_label, UITheme.DUR_BASE, 0.1)
	# "TAP TO START" is not faded here: it pulses on its own in _process.
	if _daily_panel:
		UITheme.slide_in(_daily_panel, Vector2(80, 0), UITheme.DUR_SLOW, 0.15)
		UITheme.fade_in(_daily_panel, UITheme.DUR_BASE, 0.15)
	if _leaderboard_button:
		UITheme.fade_in(_leaderboard_button, UITheme.DUR_BASE, 0.2)
	if _tutorial_button:
		UITheme.fade_in(_tutorial_button, UITheme.DUR_BASE, 0.25)

	# Start the idle bob only after the slide-in is done, or the two fight over y.
	get_tree().create_timer(UITheme.DUR_SLOW + 0.1).timeout.connect(func() -> void: _entrance_done = true)
