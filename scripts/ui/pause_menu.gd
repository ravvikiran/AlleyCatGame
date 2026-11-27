extends CanvasLayer
## PauseMenu - Overlay shown when game is paused.
## Handles Android back button and pause/resume lifecycle.

var _panel: Control
var _is_paused: bool = false
var _resume_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = get_node_or_null("Panel")
	if _panel:
		_panel.visible = false
		# Controls under a CanvasLayer don't inherit the window theme.
		_panel.theme = UITheme.get_shared_theme()

	# Connect buttons
	var resume_btn: Button = get_node_or_null("Panel/VBoxContainer/ResumeButton")
	var restart_btn: Button = get_node_or_null("Panel/VBoxContainer/RestartButton")
	var quit_btn: Button = get_node_or_null("Panel/VBoxContainer/QuitButton")
	var reduce_motion_toggle: CheckButton = get_node_or_null("Panel/VBoxContainer/ReduceMotionToggle")

	if resume_btn:
		resume_btn.pressed.connect(_on_resume)
		UITheme.attach_button_feedback(resume_btn)
	if restart_btn:
		restart_btn.pressed.connect(_on_restart)
		UITheme.attach_button_feedback(restart_btn)
	if quit_btn:
		quit_btn.pressed.connect(_on_quit)
		UITheme.attach_button_feedback(quit_btn)

	if reduce_motion_toggle:
		reduce_motion_toggle.button_pressed = bool(SaveManager.get_setting("reduce_motion"))
		_update_toggle_text(reduce_motion_toggle, reduce_motion_toggle.button_pressed)
		reduce_motion_toggle.toggled.connect(func(on: bool) -> void: _update_toggle_text(reduce_motion_toggle, on))
		reduce_motion_toggle.toggled.connect(_on_reduce_motion_toggled)
		UITheme.attach_button_feedback(reduce_motion_toggle, true)

	_resume_btn = resume_btn


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_pause_game()
		NOTIFICATION_APPLICATION_RESUMED:
			pass
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if _is_paused:
				_on_resume()
			elif GameManager.current_state == GameManager.GameState.TITLE_SCREEN:
				SaveManager.save()
				get_tree().quit()
			else:
				_pause_game()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _is_paused:
			_on_resume()
		else:
			_pause_game()


func _pause_game() -> void:
	if GameManager.current_state == GameManager.GameState.TITLE_SCREEN:
		return
	if GameManager.current_state == GameManager.GameState.GAME_OVER:
		return

	_is_paused = true
	if _panel:
		_panel.visible = true
	get_tree().paused = true
	# Land keyboard/controller focus on the primary action so the visible focus
	# ring has a starting point.
	if _resume_btn:
		_resume_btn.grab_focus()


func _on_resume() -> void:
	_is_paused = false
	if _panel:
		_panel.visible = false
	get_tree().paused = false


func _on_restart() -> void:
	_is_paused = false
	if _panel:
		_panel.visible = false
	get_tree().paused = false
	GameManager.reset_game()
	GameManager.change_state(GameManager.GameState.ALLEYWAY_HUB)


func _on_quit() -> void:
	SaveManager.save()
	get_tree().quit()


func _update_toggle_text(toggle: CheckButton, on: bool) -> void:
	## State is spelled out in words so it never relies on the small switch icon.
	toggle.text = "Reduce Motion: %s" % ("ON" if on else "OFF")


func _on_reduce_motion_toggled(enabled: bool) -> void:
	SaveManager.set_setting("reduce_motion", enabled)
	SaveManager.save()


func is_paused() -> bool:
	return _is_paused
