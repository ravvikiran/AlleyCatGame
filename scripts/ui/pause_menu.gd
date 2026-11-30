extends CanvasLayer
## PauseMenu - Overlay shown when game is paused.
## Handles Android back button and pause/resume lifecycle.

var _panel: Control
var _is_paused: bool = false
var _resume_btn: Button
var _restart_btn: Button
var _quit_btn: Button
var _armed: Button = null  # the destructive button waiting for its confirming second press
var _armed_until_msec: int = 0
const CONFIRM_WINDOW_MSEC := 3000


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
		# The safe, expected choice is the visually primary one; Restart and Quit
		# (which lose the run or leave the app) stay in the plain style beneath it.
		var primary_fill := Color(0.05, 0.22, 0.28, 0.95)
		resume_btn.add_theme_stylebox_override("normal", UITheme.make_button_style(primary_fill, UITheme.COLOR_ACCENT))
	if restart_btn:
		restart_btn.pressed.connect(func() -> void: _confirm_then(restart_btn, "TAP AGAIN TO RESTART (run is lost)", _on_restart))
		UITheme.attach_button_feedback(restart_btn)
	if quit_btn:
		quit_btn.pressed.connect(func() -> void: _confirm_then(quit_btn, "TAP AGAIN TO QUIT THE GAME", _on_quit))
		UITheme.attach_button_feedback(quit_btn)
	_restart_btn = restart_btn
	_quit_btn = quit_btn

	if reduce_motion_toggle:
		reduce_motion_toggle.button_pressed = bool(SaveManager.get_setting("reduce_motion"))
		_update_toggle_text(reduce_motion_toggle, reduce_motion_toggle.button_pressed)
		reduce_motion_toggle.toggled.connect(func(on: bool) -> void: _update_toggle_text(reduce_motion_toggle, on))
		reduce_motion_toggle.toggled.connect(_on_reduce_motion_toggled)
		UITheme.attach_button_feedback(reduce_motion_toggle, true)
		UITheme.set_a11y(reduce_motion_toggle, "Reduce motion", "Turns off screen shake, flashes and moving effects")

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


func _confirm_then(button: Button, confirm_text: String, action: Callable) -> void:
	## Restart throws the run away and Quit closes the app, so one stray tap must not
	## do either. The first press asks; a second press on the same button within 3 s acts.
	var now: int = Time.get_ticks_msec()
	if _armed == button and now <= _armed_until_msec:
		_disarm()
		action.call()
		return
	_disarm()
	_armed = button
	_armed_until_msec = now + CONFIRM_WINDOW_MSEC
	button.set_meta("_plain_text", button.text)
	# "TAP AGAIN" becomes "PRESS ENTER AGAIN" / "PRESS A AGAIN" for keys and gamepads.
	button.text = confirm_text.replace("TAP", UITheme.prompt_verb())
	button.add_theme_color_override("font_color", UITheme.COLOR_WARNING)
	button.add_theme_color_override("font_focus_color", UITheme.COLOR_WARNING)
	# Time out on REAL time: the tree is paused, so a normal timer would never fire.
	get_tree().create_timer(CONFIRM_WINDOW_MSEC / 1000.0, true, false, true).timeout.connect(func() -> void:
		if _armed == button and Time.get_ticks_msec() >= _armed_until_msec:
			_disarm()
	)


func _disarm() -> void:
	if _armed and is_instance_valid(_armed):
		_armed.text = str(_armed.get_meta("_plain_text", _armed.text))
		_armed.remove_theme_color_override("font_color")
		_armed.remove_theme_color_override("font_focus_color")
	_armed = null


func _on_resume() -> void:
	_disarm()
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
