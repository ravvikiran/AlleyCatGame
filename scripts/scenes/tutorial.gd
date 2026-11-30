extends Node2D
## Tutorial - Interactive guided tutorial with step-by-step instructions.
## Player can practice each mechanic in a safe sandbox environment.

signal tutorial_completed()

# Shared with the on-screen controls so highlights land exactly on them.
const TouchCtl = preload("res://scripts/ui/touch_controller.gd")

enum TutorialStep {
	WELCOME,
	MOVE_LEFT_RIGHT,
	JUMP_STANDING,
	JUMP_RUNNING,
	CLIMB_HANG,
	ENTER_WINDOW,
	MINIGAME_INTRO,
	ACTION_BUTTON,
	HAZARDS_INTRO,
	LOVE_GAME_INTRO,
	COMPLETE,
}

const STEP_DATA: Dictionary = {
	TutorialStep.WELCOME: {
		"title": "Welcome to Midnight Prowl!",
		"description": "You are Freddy, a scrappy stray cat on a quest for love.\nLet's learn the basics!",
		"action": "Tap anywhere to continue",
		"show_controls": false,
		"auto_advance": false,
	},
	TutorialStep.MOVE_LEFT_RIGHT: {
		"title": "Moving Around",
		"description": "Use the joystick on the LEFT side of the screen\nto move Freddy left and right.",
		"action": "Try moving left and right!",
		"show_controls": true,
		"auto_advance": false,
		"goal": "move",
		"goal_distance": 200.0,
	},
	TutorialStep.JUMP_STANDING: {
		"title": "Standing Jump",
		"description": "Tap the JUMP button on the right side\nwhile standing still for a short hop.",
		"action": "Try a standing jump!",
		"show_controls": true,
		"auto_advance": false,
		"goal": "jump_standing",
	},
	TutorialStep.JUMP_RUNNING: {
		"title": "Running Jump",
		"description": "Hold the joystick to run, then tap JUMP\nfor a longer, higher leap!",
		"action": "Try a running jump!",
		"show_controls": true,
		"auto_advance": false,
		"goal": "jump_running",
	},
	TutorialStep.CLIMB_HANG: {
		"title": "Climbing & Hanging",
		"description": "Jump toward a clothesline or ledge to grab on.\nPush UP to climb, DOWN to drop.",
		"action": "Jump toward the clothesline above!",
		"show_controls": true,
		"auto_advance": false,
		"goal": "hang",
	},
	TutorialStep.ENTER_WINDOW: {
		"title": "Entering Windows",
		"description": "Open windows glow blue. Jump INTO them\nwhile falling downward to enter a room.",
		"action": "Jump into the open window!",
		"show_controls": true,
		"auto_advance": false,
		"goal": "enter_window",
	},
	TutorialStep.MINIGAME_INTRO: {
		"title": "Minigame Rooms",
		"description": "Each window leads to a unique challenge:\n• Cheese Maze - Catch mice\n• Library - Dodge the spider\n• Kennel - Sneak past sleeping dogs\n• Aquarium - Swim and eat fish\n• Aviary - Free and catch the bird",
		"action": "Tap to continue",
		"show_controls": false,
		"auto_advance": false,
	},
	TutorialStep.ACTION_BUTTON: {
		"title": "Action Button",
		"description": "In some rooms, an ACTION button appears.\nUse it to teleport, drink, or drop items.",
		"action": "Try pressing the Action button!",
		"show_controls": true,
		"show_action": true,
		"auto_advance": false,
		"goal": "action",
	},
	TutorialStep.HAZARDS_INTRO: {
		"title": "Watch Out for Hazards!",
		"description": "🐕 Dogs on the street = instant death\n🧹 Brooms push you around\n🕷️ Spiders drop from above\n⚡ Eels zap underwater\n📦 Objects thrown from windows hurt!",
		"action": "Tap to continue",
		"show_controls": false,
		"auto_advance": false,
	},
	TutorialStep.LOVE_GAME_INTRO: {
		"title": "The Love Game",
		"description": "After completing a room, Felicia calls from a window!\nEnter her window for the bonus Love Game stage.\nReach the top to win her heart. 💕",
		"action": "Tap to continue",
		"show_controls": false,
		"auto_advance": false,
	},
	TutorialStep.COMPLETE: {
		"title": "You're Ready!",
		"description": "Good luck out there, Freddy!\nRemember: explore, avoid hazards,\ncomplete rooms, and find Felicia!",
		"action": "Tap to start playing!",
		"show_controls": false,
		"auto_advance": false,
	},
}

var _current_step: TutorialStep = TutorialStep.WELCOME
var _player: CharacterBody2D
var _touch_controller: CanvasLayer
var _instruction_panel: Control
var _title_label: Label
var _description_label: Label
var _action_label: Label
var _progress_label: Label
var _skip_button: Button
var _highlight_rect: ColorRect

# Goal tracking
var _total_move_distance: float = 0.0
var _last_player_x: float = 0.0
var _has_jumped_standing: bool = false
var _has_jumped_running: bool = false
var _has_hung: bool = false
var _has_entered_window: bool = false
var _has_used_action: bool = false
var _player_was_on_floor: bool = true


func _ready() -> void:
	_player = $Freddy
	_touch_controller = $UILayer/TouchController
	_instruction_panel = $UILayer/InstructionPanel
	_title_label = $UILayer/InstructionPanel/VBox/TitleLabel
	_description_label = $UILayer/InstructionPanel/VBox/DescriptionLabel
	_action_label = $UILayer/InstructionPanel/VBox/ActionLabel
	_progress_label = $UILayer/InstructionPanel/ProgressLabel
	_skip_button = $UILayer/InstructionPanel/SkipButton
	_highlight_rect = $UILayer/HighlightRect

	# Connect inputs
	if _touch_controller:
		_touch_controller.move_input.connect(_on_move_input)
		_touch_controller.jump_pressed.connect(_on_jump_pressed)
		_touch_controller.action_pressed.connect(_on_action_pressed)

	# The instruction UI lives under a CanvasLayer, which does not inherit the
	# window theme, so give it the shared one explicitly.
	if _instruction_panel:
		_instruction_panel.theme = UITheme.get_shared_theme()
	if _skip_button:
		_skip_button.pressed.connect(_on_skip_pressed)
		UITheme.attach_button_feedback(_skip_button)

	_enlarge_world_labels()
	# Re-word ONLY the prompt if the player switches between touch and keys mid-step
	# (re-running _show_step would reset the step's practice progress).
	UITheme.input_kind_changed.connect(func(_k: int) -> void: _refresh_action_prompt())

	if _player:
		_last_player_x = _player.position.x

	_show_step(_current_step)


func _process(delta: float) -> void:
	_check_goal_completion(delta)
	_update_progress_label()


func _input(event: InputEvent) -> void:
	# Tap to advance on non-interactive steps
	var step_data: Dictionary = STEP_DATA.get(_current_step, {})
	var goal: String = step_data.get("goal", "")
	if goal == "":
		var pressed_at := Vector2.ZERO
		if event is InputEventScreenTouch and event.pressed:
			pressed_at = event.position
		elif event is InputEventMouseButton and event.pressed:
			pressed_at = event.position
		else:
			return
		# A tap on Skip must reach the button, not be swallowed as "advance".
		if _skip_button and _skip_button.get_global_rect().has_point(pressed_at):
			return
		_advance_step()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	## Keyboard / gamepad: Enter or A advances the read-only steps. On the practice
	## steps Space is the jump key, so it must not advance them, and a focused Skip
	## button keeps its own Enter/A press.
	var step_data: Dictionary = STEP_DATA.get(_current_step, {})
	if step_data.get("goal", "") == "" and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_advance_step()


func _show_step(step: TutorialStep) -> void:
	var data: Dictionary = STEP_DATA.get(step, {})
	if data.is_empty():
		return

	if _title_label:
		_title_label.text = data.get("title", "")
	if _description_label:
		_description_label.text = data.get("description", "")
	_refresh_action_prompt()

	# Show/hide controls
	if _touch_controller:
		_touch_controller.visible = data.get("show_controls", false)
		if data.get("show_action", false):
			_touch_controller.show_action_button()
		else:
			_touch_controller.hide_action_button()

	# Show highlight for relevant area
	_update_highlight(step)
	_fit_panel.call_deferred()

	# Reset goal tracking for this step
	_total_move_distance = 0.0
	_has_jumped_standing = false
	_has_jumped_running = false
	_has_hung = false
	_has_entered_window = false
	_has_used_action = false


func _refresh_action_prompt() -> void:
	if not _action_label:
		return
	var data: Dictionary = STEP_DATA.get(_current_step, {})
	var action: String = str(data.get("action", ""))
	# "Tap anywhere to continue" -> "Press Enter to continue" for keyboard/gamepad.
	if action.begins_with("Tap") and UITheme.last_input != UITheme.InputKind.TOUCH:
		var verb: String = "Press Enter" if UITheme.last_input == UITheme.InputKind.KEYBOARD else "Press A"
		action = verb + action.trim_prefix("Tap anywhere").trim_prefix("Tap")
	_action_label.text = "→ %s" % action


func _fit_panel() -> void:
	## Sizes the dark panel to the current step's text so short steps are compact
	## and the long minigame list still fits, then keeps the step counter beneath it.
	if not _instruction_panel:
		return
	var vbox: Control = _instruction_panel.get_node_or_null("VBox")
	var bg: ColorRect = _instruction_panel.get_node_or_null("PanelBG")
	if vbox == null or bg == null:
		return
	# reset_size() collapses to the MINIMUM width, and wrapped labels have a tiny
	# minimum width, so pin the column width first and let the labels re-wrap at it.
	vbox.custom_minimum_size.x = bg.size.x - (vbox.position.x - bg.position.x) * 2.0
	vbox.reset_size()
	await get_tree().process_frame  # wrapped labels recompute their height at the new width
	await get_tree().process_frame
	if not is_inside_tree():
		return
	bg.size.y = (vbox.position.y - bg.position.y) + vbox.get_combined_minimum_size().y + UITheme.SPACE_L
	if _progress_label:
		_progress_label.position.y = bg.position.y + bg.size.y + UITheme.SPACE_S


func _enlarge_world_labels() -> void:
	## Small in-world captions (Clothesline, Ledge, Window, Freddy) were 16px.
	for path in ["Platform1/Label", "Platform2/Label", "TutorialWindow/Label", "Freddy/NameLabel"]:
		var label := get_node_or_null(path) as Label
		if label == null:
			continue
		label.add_theme_font_size_override("font_size", UITheme.FS_LABEL)
		label.add_theme_color_override("font_shadow_color", UITheme.COLOR_SHADOW)
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
		var width := 280.0
		label.position = Vector2(-width / 2.0, label.position.y - 18.0)
		label.size = Vector2(width, 46.0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _advance_step() -> void:
	var next_step: int = _current_step + 1
	if next_step > TutorialStep.COMPLETE:
		_complete_tutorial()
		return

	@warning_ignore("int_as_enum_without_cast")
	_current_step = next_step

	_show_step(_current_step)


func _check_goal_completion(delta: float) -> void:
	if not _player:
		return

	var step_data: Dictionary = STEP_DATA.get(_current_step, {})
	var goal: String = step_data.get("goal", "")

	match goal:
		"move":
			var dx: float = abs(_player.position.x - _last_player_x)
			_total_move_distance += dx
			_last_player_x = _player.position.x
			if _total_move_distance >= step_data.get("goal_distance", 200.0):
				_show_success("Great moving!")
				_advance_step()

		"jump_standing":
			if _has_jumped_standing:
				_show_success("Nice hop!")
				_advance_step()

		"jump_running":
			if _has_jumped_running:
				_show_success("Awesome leap!")
				_advance_step()

		"hang":
			if _has_hung:
				_show_success("You're hanging on!")
				_advance_step()

		"enter_window":
			if _has_entered_window:
				_show_success("You entered a window!")
				_advance_step()

		"action":
			if _has_used_action:
				_show_success("Action button works!")
				_advance_step()


func _on_move_input(direction: Vector2) -> void:
	if _player:
		_player.input_direction = direction


func _on_jump_pressed() -> void:
	if not _player:
		return

	_player.is_jump_pressed = true
	get_tree().create_timer(0.05).timeout.connect(func(): 
		if _player:
			_player.is_jump_pressed = false
	)

	# Track jump type
	if _player.is_on_floor():
		if _player.move_time >= Freddy.RUN_THRESHOLD_TIME:
			_has_jumped_running = true
		else:
			_has_jumped_standing = true


func _on_action_pressed() -> void:
	_has_used_action = true
	if _player:
		_player.is_action_pressed = true


func _on_skip_pressed() -> void:
	_complete_tutorial()


func _complete_tutorial() -> void:
	# Mark tutorial as seen
	SaveManager.set_setting("tutorial_completed", true)
	SaveManager.save()
	tutorial_completed.emit()
	GameManager.change_state(GameManager.GameState.ALLEYWAY_HUB)


func _show_success(message: String) -> void:
	if _action_label:
		_action_label.text = "✓ %s" % message
	# Briefly pause goal checking to prevent double-advance
	set_process(false)
	var timer := get_tree().create_timer(0.8)
	timer.timeout.connect(_resume_processing, CONNECT_ONE_SHOT)


func _resume_processing() -> void:
	if is_inside_tree():
		set_process(true)


func _update_highlight(step: TutorialStep) -> void:
	if not _highlight_rect:
		return

	# Position a highlight rectangle to draw attention to relevant UI
	match step:
		TutorialStep.MOVE_LEFT_RIGHT:
			# Highlight joystick area
			_highlight_rect.visible = true
			_highlight_around(TouchCtl.JOY_REST_CENTER, TouchCtl.JOY_BASE_SIZE)
			_highlight_rect.color = Color(0, 1, 1, 0.1)
		TutorialStep.JUMP_STANDING, TutorialStep.JUMP_RUNNING:
			# Highlight jump button area
			_highlight_rect.visible = true
			_highlight_around(TouchCtl.JUMP_CENTER, TouchCtl.JUMP_SIZE)
			_highlight_rect.color = Color(0, 0.8, 1, 0.1)
		TutorialStep.ACTION_BUTTON:
			# Highlight action button area
			_highlight_rect.visible = true
			_highlight_around(TouchCtl.ACTION_CENTER, TouchCtl.ACTION_SIZE)
			_highlight_rect.color = Color(1, 0.5, 0, 0.1)
		_:
			_highlight_rect.visible = false


func _highlight_around(center: Vector2, diameter: float) -> void:
	var pad: float = UITheme.SPACE_L
	var side: float = diameter + pad * 2.0
	_highlight_rect.position = center - Vector2(side, side) / 2.0
	_highlight_rect.size = Vector2(side, side)


func _update_progress_label() -> void:
	if _progress_label:
		var total: int = TutorialStep.COMPLETE
		var current: int = _current_step
		_progress_label.text = "Step %d / %d" % [current + 1, total + 1]
