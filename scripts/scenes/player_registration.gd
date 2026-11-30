extends Control
## PlayerRegistration - UI for entering player name and email before playing.
## Shown on first launch or when player wants to change identity.

signal registration_complete()

@onready var _name_input: LineEdit = $Panel/VBox/NameInput
@onready var _email_input: LineEdit = $Panel/VBox/EmailInput
@onready var _play_button: Button = $Panel/VBox/PlayButton
@onready var _error_label: Label = $Panel/VBox/ErrorLabel
@onready var _skip_button: Button = $Panel/VBox/SkipButton


func _ready() -> void:
	if _play_button:
		_play_button.pressed.connect(_on_play_pressed)
		UITheme.attach_button_feedback(_play_button)
	if _skip_button:
		_skip_button.pressed.connect(_on_skip_pressed)
		UITheme.attach_button_feedback(_skip_button)

	var panel: PanelContainer = get_node_or_null("Panel") as PanelContainer
	if panel:
		panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COLOR_SURFACE_1, UITheme.COLOR_INFO))

	# Enter moves on instead of making keyboard users hunt for the button:
	# name -> email -> submit.
	if _name_input:
		_name_input.text_submitted.connect(func(_t: String) -> void:
			if _email_input:
				_email_input.grab_focus()
		)
		UITheme.set_a11y(_name_input, "Your name")
	if _email_input:
		_email_input.text_submitted.connect(func(_t: String) -> void: _on_play_pressed())
		UITheme.set_a11y(_email_input, "Email, optional", "Used as your unique ID on the leaderboard")

	# Land initial focus on the name field so keyboard users can type immediately.
	if _name_input:
		_name_input.grab_focus()
	if _error_label:
		_error_label.visible = false

	# Pre-fill if player already registered
	if LeaderboardManager.is_player_registered():
		if _name_input:
			_name_input.text = LeaderboardManager.get_current_player_name()
		if _email_input:
			# A player without an email has their lowercased name as ID. Pre-filling that
			# into the email box would fail validation, so only fill real email IDs.
			var known_id: String = LeaderboardManager.get_current_player_id()
			_email_input.text = known_id if "@" in known_id else ""


func _on_play_pressed() -> void:
	var player_name: String = _name_input.text.strip_edges() if _name_input else ""
	var email: String = _email_input.text.strip_edges() if _email_input else ""

	if player_name.length() < 2:
		_show_error("Please enter a name (at least 2 characters)")
		return

	if email != "" and not _is_valid_email(email):
		_show_error("Please enter a valid email or leave it blank")
		return

	LeaderboardManager.register_player(player_name, email)
	_confirm_and_continue("Welcome, %s!" % player_name)


func _on_skip_pressed() -> void:
	# Register as anonymous player
	LeaderboardManager.register_player("Player_%d" % (randi() % 9999))
	_go_next()


func _confirm_and_continue(message: String) -> void:
	## Brief success confirmation so registration doesn't just silently vanish
	## into a scene transition.
	if _error_label:
		_error_label.text = "✓  " + message
		_error_label.add_theme_color_override("font_color", UITheme.COLOR_SUCCESS)
		_error_label.visible = true
	if _play_button:
		_play_button.disabled = true  # prevent double-submit
	var delay: float = 0.0 if UITheme.reduce_motion() else 0.45
	get_tree().create_timer(delay).timeout.connect(_go_next)


func _go_next() -> void:
	# If tutorial not completed, go to tutorial. Otherwise title screen.
	if not SaveManager.get_setting("tutorial_completed"):
		GameManager.change_state(GameManager.GameState.TUTORIAL)
	else:
		GameManager.change_state(GameManager.GameState.TITLE_SCREEN)


func _show_error(message: String) -> void:
	if not _error_label:
		return
	_error_label.text = "⚠  " + message
	_error_label.add_theme_color_override("font_color", UITheme.COLOR_DANGER)
	_error_label.visible = true
	if not UITheme.reduce_motion():
		_error_label.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(_error_label, "modulate:a", 1.0, UITheme.DUR_FAST)
	# Auto-hide after 3 seconds
	get_tree().create_timer(3.0).timeout.connect(func():
		if _error_label:
			_error_label.visible = false
	)


func _is_valid_email(email: String) -> bool:
	# Basic email validation
	if email.length() < 5 or email.length() > 254:
		return false
	if not "@" in email:
		return false
	var parts: PackedStringArray = email.split("@")
	if parts.size() != 2:
		return false
	var local: String = parts[0]
	var domain: String = parts[1]
	if local.length() == 0 or local.length() > 64:
		return false
	if domain.length() < 3 or domain.length() > 253:
		return false
	if not "." in domain:
		return false
	# Domain must not start/end with dot or hyphen
	if domain.begins_with(".") or domain.ends_with("."):
		return false
	if domain.begins_with("-") or domain.ends_with("-"):
		return false
	return true
