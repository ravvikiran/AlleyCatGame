extends Control
## GameOverScreen - Rich post-game screen with session stats, achievements earned,
## score breakdown, motivational messages, and share/retry options.

@onready var _game_over_label: Label = $GameOverLabel
@onready var _score_label: Label = $ScoreLabel
@onready var _high_score_label: Label = $HighScoreLabel
@onready var _new_high_label: Label = $NewHighLabel
@onready var _rank_label: Label = $RankLabel
@onready var _restart_label: Label = $RestartLabel
@onready var _share_button: Button = $ShareButton
@onready var _leaderboard_button: Button = $LeaderboardButton

var _blink_timer: float = 0.0
var _input_delay: float = 2.0  # Slightly longer to show stats
var _player_rank: int = -1

# New stat display elements
var _stats_container: VBoxContainer
var _motivation_label: Label
var _achievements_earned_container: VBoxContainer


func _ready() -> void:
	AudioManager.play_music("game_over")

	# End stats session
	StatsTracker.end_session()

	var score: int = ScoreManager.get_score()
	var high: int = ScoreManager.get_high_score()
	var is_new_high: bool = score >= high and score > 0

	if _score_label:
		_score_label.text = "SCORE: %d" % score

	if _high_score_label:
		_high_score_label.text = "HIGH SCORE: %d" % high

	if _new_high_label:
		_new_high_label.visible = is_new_high
		if is_new_high:
			_animate_new_high_score()

	# Show leaderboard rank
	_player_rank = LeaderboardManager.get_player_rank()
	if _rank_label:
		if _player_rank > 0:
			_rank_label.text = "Leaderboard Rank: #%d of %d players" % [_player_rank, LeaderboardManager.get_total_players()]
			_rank_label.visible = true
		else:
			_rank_label.visible = false

	# Create session stats display
	_create_stats_display()

	# Create motivational message
	_create_motivation_message(score, is_new_high)

	# Animate entrance
	_animate_entrance()

	# Connect buttons
	if _share_button:
		_share_button.pressed.connect(_on_share_pressed)
		UITheme.attach_button_feedback(_share_button, false)  # handler already fires haptic
	if _leaderboard_button:
		_leaderboard_button.pressed.connect(_on_leaderboard_pressed)
		UITheme.attach_button_feedback(_leaderboard_button, false)

	# Trigger haptic
	HapticFeedback.heavy()


func _process(delta: float) -> void:
	_input_delay -= delta
	_blink_timer += delta
	if _restart_label and _input_delay <= 0:
		var pulse: float = (sin(_blink_timer * 3.0) + 1.0) / 2.0
		_restart_label.modulate.a = 0.4 + pulse * 0.6
		_restart_label.visible = true
	elif _restart_label:
		_restart_label.visible = false


func _input(event: InputEvent) -> void:
	if _input_delay > 0:
		return

	if event is InputEventScreenTouch and event.pressed:
		if _share_button and _share_button.get_global_rect().has_point(event.position):
			return
		if _leaderboard_button and _leaderboard_button.get_global_rect().has_point(event.position):
			return
		_restart()
	elif event is InputEventMouseButton and event.pressed:
		if _share_button and _share_button.get_global_rect().has_point(event.position):
			return
		if _leaderboard_button and _leaderboard_button.get_global_rect().has_point(event.position):
			return
		_restart()


func _on_share_pressed() -> void:
	HapticFeedback.light()
	var score: int = ScoreManager.get_score()
	LeaderboardManager.share_score(score, _player_rank)


func _on_leaderboard_pressed() -> void:
	HapticFeedback.light()
	GameManager.change_state(GameManager.GameState.LEADERBOARD)


func _restart() -> void:
	HapticFeedback.medium()
	GameManager.reset_game()
	GameManager.change_state(GameManager.GameState.TITLE_SCREEN)


# --- Session Stats Display ---

func _create_stats_display() -> void:
	var stats: Dictionary = StatsTracker.get_session_stats()

	# Centered card that sits in the gap between the score cluster (ends ~y=438)
	# and the action buttons (start y=880). Two responsive columns keep the whole
	# session visible without scrolling.
	const CARD_W := 760
	const CARD_X := (1920 - CARD_W) / 2
	_stats_container = VBoxContainer.new()
	_stats_container.name = "StatsContainer"
	_stats_container.position = Vector2(CARD_X, 478)
	_stats_container.custom_minimum_size = Vector2(CARD_W, 360)
	_stats_container.add_theme_constant_override("separation", UITheme.SPACE_S)
	add_child(_stats_container)

	# Section header
	var header := Label.new()
	header.text = "SESSION STATS"
	header.add_theme_font_size_override("font_size", UITheme.FS_H3)
	header.add_theme_color_override("font_color", UITheme.COLOR_INFO)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_container.add_child(header)

	# Two-column grid so twice the info fits per vertical space.
	var grid := GridContainer.new()
	grid.name = "StatsGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", UITheme.SPACE_XL)
	grid.add_theme_constant_override("v_separation", UITheme.SPACE_XS)
	_stats_container.add_child(grid)

	# Headline outcomes first — what the player cares about most.
	_add_stat_cell(grid, "🐭 Mice Caught", str(stats.get("mice_caught", 0)), true)
	_add_stat_cell(grid, "⚡ Best Combo", "%dx" % stats.get("best_combo", 0), true)
	_add_stat_cell(grid, "🏠 Rooms Cleared", str(stats.get("rooms_completed", 0)), true)
	_add_stat_cell(grid, "💕 Love Games Won", str(stats.get("love_games_won", 0)), true)

	# Secondary session detail.
	_add_stat_cell(grid, "⏱️ Time Played", _format_time(stats.get("time_played", 0.0)), false)
	_add_stat_cell(grid, "🦶 Jumps", str(stats.get("jumps", 0)), false)
	_add_stat_cell(grid, "📈 Difficulty", DifficultyManager.get_tier_name(), false)

	# Conditional highlights — only shown when earned, so they read as achievements.
	var fastest: float = stats.get("fastest_room_time", INF)
	if fastest < INF:
		_add_stat_cell(grid, "🏎️ Fastest Room", "%.1fs" % fastest, false)
	var flawless: int = stats.get("flawless_rooms", 0)
	if flawless > 0:
		_add_stat_cell(grid, "✨ Flawless Rooms", str(flawless), false)


func _add_stat_cell(grid: GridContainer, label_text: String, value_text: String, headline: bool) -> void:
	var cell := HBoxContainer.new()
	cell.custom_minimum_size = Vector2(350, 30)

	var name_label := Label.new()
	name_label.text = label_text
	name_label.add_theme_font_size_override("font_size", UITheme.FS_BODY if headline else UITheme.FS_LABEL)
	name_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT if headline else UITheme.COLOR_TEXT_MUTED)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(name_label)

	var value_label := Label.new()
	value_label.text = value_text
	# Headline values pop in gold; secondary values stay calm so the eye ranks them.
	value_label.add_theme_font_size_override("font_size", UITheme.FS_BODY_LG if headline else UITheme.FS_BODY)
	value_label.add_theme_color_override("font_color", UITheme.COLOR_GOLD if headline else UITheme.COLOR_TEXT)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cell.add_child(value_label)

	grid.add_child(cell)


# --- Motivational Message ---

func _create_motivation_message(score: int, is_new_high: bool) -> void:
	_motivation_label = Label.new()
	_motivation_label.name = "MotivationLabel"
	# Sits between the stats card (ends ~y=838) and the action buttons (y=880).
	_motivation_label.position = Vector2(460, 838)
	_motivation_label.custom_minimum_size = Vector2(1000, 36)
	_motivation_label.size = Vector2(1000, 36)
	_motivation_label.add_theme_font_size_override("font_size", UITheme.FS_BODY_LG)
	_motivation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var message: String = _get_motivation_message(score, is_new_high)
	_motivation_label.text = message
	_motivation_label.add_theme_color_override("font_color", UITheme.COLOR_INFO)
	_motivation_label.add_theme_color_override("font_shadow_color", UITheme.COLOR_SHADOW)
	_motivation_label.add_theme_constant_override("shadow_offset_x", 1)
	_motivation_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_motivation_label)


func _get_motivation_message(score: int, is_new_high: bool) -> String:
	if is_new_high:
		return ["🎉 NEW HIGH SCORE! You're unstoppable!",
				"🌟 New personal best! Freddy is proud!",
				"💫 Amazing run! You crushed your old record!"].pick_random()

	var stats: Dictionary = StatsTracker.get_session_stats()

	if stats.get("best_combo", 0) >= 5:
		return "⚡ That combo was fire! Try for a longer streak next time."
	elif stats.get("flawless_rooms", 0) > 0:
		return "✨ Flawless room completion! Can you keep it up all game?"
	elif score > 2000:
		return "💪 Solid run! You're getting better every time."
	elif stats.get("rooms_completed", 0) == 0:
		return "💡 Tip: Enter open windows to start minigames and earn big points!"
	else:
		return ["🐾 Every run makes Freddy faster. Try again!",
				"🌙 The night is young. One more run?",
				"😺 Freddy believes in you. Give it another shot!"].pick_random()


# --- Animations ---

func _animate_entrance() -> void:
	# Score counting animation
	if _score_label:
		var final_score: int = ScoreManager.get_score()
		_score_label.text = "SCORE: 0"
		var tween := create_tween()
		tween.tween_method(func(val: int):
			_score_label.text = "SCORE: %d" % val
		, 0, final_score, 1.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

	# Stats slide in from left
	if _stats_container:
		_stats_container.modulate.a = 0
		_stats_container.position.x -= 50
		var target_x: float = _stats_container.position.x + 50
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(_stats_container, "modulate:a", 1.0, 0.5).set_delay(0.8)
		tween.tween_property(_stats_container, "position:x", target_x, 0.5).set_delay(0.8).set_ease(Tween.EASE_OUT)

	# Motivation fades in
	if _motivation_label:
		_motivation_label.modulate.a = 0
		var tween := create_tween()
		tween.tween_property(_motivation_label, "modulate:a", 1.0, 0.6).set_delay(1.5)


func _animate_new_high_score() -> void:
	if not _new_high_label:
		return
	# Pulsing golden glow effect
	var tween := create_tween().set_loops()
	tween.tween_property(_new_high_label, "modulate", UITheme.COLOR_GOLD.lightened(0.35), 0.5)
	tween.tween_property(_new_high_label, "modulate", UITheme.COLOR_WARNING, 0.5)
	# Scale bounce
	_new_high_label.pivot_offset = _new_high_label.size / 2
	var scale_tween := create_tween()
	scale_tween.tween_property(_new_high_label, "scale", Vector2(1.15, 1.15), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	scale_tween.tween_property(_new_high_label, "scale", Vector2(1.0, 1.0), 0.2)


# --- Helpers ---

func _format_time(seconds: float) -> String:
	var mins: int = int(seconds) / 60
	var secs: int = int(seconds) % 60
	if mins > 0:
		return "%dm %ds" % [mins, secs]
	return "%ds" % secs
