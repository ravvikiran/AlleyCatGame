extends Node
## GameManager - Central game state coordinator (Autoload Singleton)
## Manages game state transitions, lives, and global flags.

signal state_changed(new_state: GameState)
signal lives_changed(new_lives: int)
signal game_over()

enum GameState {
	TITLE_SCREEN,
	PLAYER_REGISTRATION,
	TUTORIAL,
	LEADERBOARD,
	ALLEYWAY_HUB,
	MINIGAME_CHEESE,
	MINIGAME_VASE,
	MINIGAME_DOGFOOD,
	MINIGAME_FISHBOWL,
	MINIGAME_BIRDCAGE,
	LOVE_GAME,
	GAME_OVER
}

const SCENE_MAP: Dictionary = {
	GameState.TITLE_SCREEN: "res://scenes/title_screen.tscn",
	GameState.PLAYER_REGISTRATION: "res://scenes/player_registration.tscn",
	GameState.TUTORIAL: "res://scenes/tutorial.tscn",
	GameState.LEADERBOARD: "res://scenes/leaderboard_screen.tscn",
	GameState.ALLEYWAY_HUB: "res://scenes/alleyway_hub.tscn",
	GameState.MINIGAME_CHEESE: "res://scenes/minigames/cheese_room.tscn",
	GameState.MINIGAME_VASE: "res://scenes/minigames/vase_room.tscn",
	GameState.MINIGAME_DOGFOOD: "res://scenes/minigames/dogfood_room.tscn",
	GameState.MINIGAME_FISHBOWL: "res://scenes/minigames/fishbowl_room.tscn",
	GameState.MINIGAME_BIRDCAGE: "res://scenes/minigames/birdcage_room.tscn",
	GameState.LOVE_GAME: "res://scenes/love_game.tscn",
	GameState.GAME_OVER: "res://scenes/game_over.tscn",
}

const MINIGAME_STATES: Array = [
	GameState.MINIGAME_CHEESE,
	GameState.MINIGAME_VASE,
	GameState.MINIGAME_DOGFOOD,
	GameState.MINIGAME_FISHBOWL,
	GameState.MINIGAME_BIRDCAGE,
]

const DEFAULT_LIVES: int = 9

var current_state: GameState = GameState.TITLE_SCREEN
var lives: int = DEFAULT_LIVES
var minigame_completed: bool = false
var felicia_window_active: bool = false

# A state requested while a transition was already running (-1 = none).
var _pending_state: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# TransitionManager loads after this autoload, so connect on the next frame.
	_connect_transition_signal.call_deferred()


func _connect_transition_signal() -> void:
	if is_instance_valid(TransitionManager):
		TransitionManager.transition_completed.connect(_apply_pending_state)
	# The very first screen (Title) has no transition, so warm its likely next scene now.
	_prefetch_next(current_state)


func _apply_pending_state() -> void:
	if _pending_state == -1:
		# Nothing queued: the new screen is up, so warm the heavy scenes it leads to.
		_prefetch_next(current_state)
		return
	var queued: int = _pending_state
	_pending_state = -1
	change_state(queued as GameState)


func _prefetch_next(state: GameState) -> void:
	## Loads the HEAVY scenes the player is likely to reach next on a worker thread,
	## after the current screen is already showing. (Measured: the Hub took ~700 ms
	## to load cold, far more than the fade can hide.) Light scenes aren't worth it.
	var targets: Array[GameState] = []
	match state:
		GameState.TITLE_SCREEN, GameState.PLAYER_REGISTRATION, GameState.TUTORIAL:
			targets = [GameState.ALLEYWAY_HUB]
		GameState.LOVE_GAME:
			targets = [GameState.ALLEYWAY_HUB, GameState.GAME_OVER]
		_:
			if state in MINIGAME_STATES:
				targets = [GameState.ALLEYWAY_HUB, GameState.GAME_OVER]
	for target in targets:
		var path: String = SCENE_MAP.get(target, "")
		if path != "":
			ResourceLoader.load_threaded_request(path)


func change_state(new_state: GameState) -> void:
	# Prevent duplicate game over transitions
	if new_state == GameState.GAME_OVER and current_state == GameState.GAME_OVER:
		return

	# A second request while a screen swap is running (a double tap, a death during
	# a transition) used to update the logical state but NOT the scene, leaving them
	# out of sync. Queue it and apply it when the running swap finishes. The latest
	# request wins, except that a pending GAME_OVER can never be overridden.
	if SCENE_MAP.get(new_state, "") != "" and is_instance_valid(TransitionManager) and TransitionManager.is_transitioning():
		# The same screen asked for again (a double tap, or touch plus its emulated
		# mouse click) is a duplicate of the swap already running: drop it, don't
		# queue a second identical scene load.
		if new_state == current_state and _pending_state == -1:
			return
		if _pending_state != GameState.GAME_OVER or new_state == GameState.GAME_OVER:
			_pending_state = new_state
		return

	current_state = new_state
	state_changed.emit(new_state)

	if new_state == GameState.GAME_OVER:
		game_over.emit()
		ScoreManager.check_high_score()
		StatsTracker.track_score(ScoreManager.get_score())
		SaveManager.save()
		# Submit score to local leaderboard
		if LeaderboardManager.is_player_registered():
			LeaderboardManager.submit_score(ScoreManager.get_score())

	var scene_path: String = SCENE_MAP.get(new_state, "")
	if scene_path != "":
		# Use transition effects for scene changes
		var transition_type = _get_transition_type(new_state)
		if is_instance_valid(TransitionManager) and TransitionManager.has_method("transition_to_scene"):
			TransitionManager.transition_to_scene(scene_path, transition_type, UITheme.DUR_SLOW)
		else:
			var err: Error = get_tree().change_scene_to_file(scene_path)
			if err != OK:
				push_error("GameManager: Failed to change scene to '%s' (error %d)" % [scene_path, err])


func lose_life() -> void:
	if current_state == GameState.GAME_OVER:
		return

	lives -= 1
	lives_changed.emit(lives)

	if lives <= 0:
		change_state(GameState.GAME_OVER)
	else:
		# Respawn in alleyway hub
		change_state(GameState.ALLEYWAY_HUB)


func gain_life() -> void:
	lives += 1
	lives_changed.emit(lives)


func complete_minigame() -> void:
	minigame_completed = true
	felicia_window_active = true
	change_state(GameState.ALLEYWAY_HUB)


func complete_love_game() -> void:
	felicia_window_active = false
	minigame_completed = false
	DifficultyManager.advance_tier()
	gain_life()
	change_state(GameState.ALLEYWAY_HUB)


func get_random_minigame() -> GameState:
	return MINIGAME_STATES.pick_random()


func reset_game() -> void:
	lives = DEFAULT_LIVES
	current_state = GameState.TITLE_SCREEN
	minigame_completed = false
	felicia_window_active = false
	DifficultyManager.reset()
	ScoreManager.reset()
	ComboManager.reset()
	StatsTracker.reset_session()
	DailyChallenge.reset_session()
	SaveManager.increment_games_played()
	SaveManager.reset_session_flags()
	SaveManager.save()
	lives_changed.emit(lives)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveManager.save()
		get_tree().quit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if current_state == GameState.TITLE_SCREEN:
			SaveManager.save()
			get_tree().quit()


func _get_transition_type(state: GameState) -> int:
	## Choose appropriate transition effect based on destination.
	match state:
		GameState.GAME_OVER:
			return 0  # FADE_BLACK - dramatic
		GameState.TITLE_SCREEN:
			return 0  # FADE_BLACK
		GameState.ALLEYWAY_HUB:
			return 2  # CIRCLE_CLOSE - classic retro feel
		GameState.LOVE_GAME:
			return 1  # FADE_WHITE - romantic
		_:
			if state in MINIGAME_STATES:
				return 3  # SLIDE_LEFT - entering a room
			return 0  # FADE_BLACK default
