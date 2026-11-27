extends Control
## LeaderboardScreen - Displays local leaderboard with share options.

@onready var _entries_container: VBoxContainer = $Panel/ScrollContainer/EntriesContainer
@onready var _player_rank_label: Label = $Panel/PlayerRankLabel
@onready var _share_button: Button = $Panel/ButtonsContainer/ShareButton
@onready var _export_button: Button = $Panel/ButtonsContainer/ExportButton
@onready var _back_button: Button = $Panel/ButtonsContainer/BackButton
@onready var _toast_label: Label = $Panel/ToastLabel


func _ready() -> void:
	if _share_button:
		_share_button.pressed.connect(_on_share_pressed)
		UITheme.attach_button_feedback(_share_button)
	if _export_button:
		_export_button.pressed.connect(_on_export_pressed)
		UITheme.attach_button_feedback(_export_button)
	if _back_button:
		_back_button.pressed.connect(_on_back_pressed)
		UITheme.attach_button_feedback(_back_button)
		_back_button.grab_focus()  # focus ring starting point
	if _toast_label:
		_toast_label.visible = false

	_populate_leaderboard()
	_show_player_rank()


func _populate_leaderboard() -> void:
	if not _entries_container:
		return

	# Clear existing entries
	for child in _entries_container.get_children():
		child.queue_free()

	var top_scores: Array = LeaderboardManager.get_top_scores(20)

	if top_scores.size() == 0:
		_build_empty_state()
		return

	# Header
	var header := _create_entry_row("RANK", "PLAYER", "SCORE", "DIFFICULTY", "DATE", true)
	_entries_container.add_child(_wrap_row(header, -1, false))

	# Add separator
	var sep := HSeparator.new()
	_entries_container.add_child(sep)

	# Entries
	for i in range(top_scores.size()):
		var entry: Dictionary = top_scores[i]
		var rank_text: String = ""
		match i:
			0: rank_text = "🥇"
			1: rank_text = "🥈"
			2: rank_text = "🥉"
			_: rank_text = "#%d" % (i + 1)

		var is_current: bool = entry.get("player_id", "") == LeaderboardManager.get_current_player_id()
		var row := _create_entry_row(
			rank_text,
			entry.get("name", "Unknown"),
			str(entry.get("score", 0)),
			entry.get("difficulty", ""),
			entry.get("date", "").substr(0, 10),
			false,
			is_current
		)
		_entries_container.add_child(_wrap_row(row, i, is_current))


func _wrap_row(row: HBoxContainer, index: int, is_current: bool) -> PanelContainer:
	## Wraps a data row in a subtle background: zebra striping for scan-ability,
	## and a filled accent tint for the current player so it stands out mid-scroll.
	var panel := PanelContainer.new()
	var bg: Color
	if is_current:
		bg = Color(UITheme.COLOR_ACCENT.r, UITheme.COLOR_ACCENT.g, UITheme.COLOR_ACCENT.b, 0.14)
	elif index >= 0 and index % 2 == 1:
		bg = Color(UITheme.COLOR_SURFACE_2.r, UITheme.COLOR_SURFACE_2.g, UITheme.COLOR_SURFACE_2.b, 0.35)
	else:
		bg = Color(0, 0, 0, 0)  # transparent for even rows / header
	var style := UITheme.make_bar_style(bg)
	style.content_margin_left = UITheme.SPACE_S
	style.content_margin_right = UITheme.SPACE_S
	style.content_margin_top = UITheme.SPACE_XS
	style.content_margin_bottom = UITheme.SPACE_XS
	panel.add_theme_stylebox_override("panel", style)
	panel.add_child(row)
	return panel


func _build_empty_state() -> void:
	## Guides the player to the next action instead of dead-ending on a blank board.
	var box := VBoxContainer.new()
	box.name = "EmptyState"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", UITheme.SPACE_M)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size = Vector2(0, 640)

	var icon := Label.new()
	icon.text = "🏆"
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", UITheme.FS_DISPLAY)
	box.add_child(icon)

	var headline := Label.new()
	headline.text = "The board is empty"
	headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	headline.add_theme_font_size_override("font_size", UITheme.FS_H2)
	headline.add_theme_color_override("font_color", UITheme.COLOR_TEXT)
	box.add_child(headline)

	var subline := Label.new()
	subline.text = "Play a run and you'll be the first name up here."
	subline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subline.add_theme_font_size_override("font_size", UITheme.FS_BODY)
	subline.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	box.add_child(subline)

	var cta := Button.new()
	cta.text = "▶  PLAY NOW"
	cta.custom_minimum_size = Vector2(480, UITheme.MIN_TOUCH)
	cta.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cta.pressed.connect(_on_play_now_pressed)
	UITheme.attach_button_feedback(cta, false)  # handler already fires haptic
	box.add_child(cta)

	_entries_container.add_child(box)


func _on_play_now_pressed() -> void:
	HapticFeedback.light()
	GameManager.change_state(GameManager.GameState.TITLE_SCREEN)


func _create_entry_row(rank: String, name: String, score: String, difficulty: String, date: String, is_header: bool, is_highlighted: bool = false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 56

	var rank_label := Label.new()
	rank_label.text = rank
	rank_label.custom_minimum_size.x = 140
	rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var name_label := Label.new()
	name_label.text = name
	name_label.custom_minimum_size.x = 300
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true  # long names never push the other columns off-screen

	var score_label := Label.new()
	score_label.text = score
	score_label.custom_minimum_size.x = 220
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var diff_label := Label.new()
	diff_label.text = difficulty
	diff_label.custom_minimum_size.x = 300
	diff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var date_label := Label.new()
	date_label.text = date
	date_label.custom_minimum_size.x = 280
	date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	for cell: Label in [rank_label, name_label, score_label, diff_label, date_label]:
		cell.add_theme_font_size_override("font_size", UITheme.FS_LABEL if is_header else UITheme.FS_BODY)
		cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	if is_highlighted:
		var highlight_color := UITheme.COLOR_ACCENT
		rank_label.add_theme_color_override("font_color", highlight_color)
		name_label.add_theme_color_override("font_color", highlight_color)
		score_label.add_theme_color_override("font_color", highlight_color)
		diff_label.add_theme_color_override("font_color", highlight_color)
		date_label.add_theme_color_override("font_color", highlight_color)

	if is_header:
		var header_color := UITheme.COLOR_TEXT_MUTED
		rank_label.add_theme_color_override("font_color", header_color)
		name_label.add_theme_color_override("font_color", header_color)
		score_label.add_theme_color_override("font_color", header_color)
		diff_label.add_theme_color_override("font_color", header_color)
		date_label.add_theme_color_override("font_color", header_color)

	row.add_child(rank_label)
	row.add_child(name_label)
	row.add_child(score_label)
	row.add_child(diff_label)
	row.add_child(date_label)

	return row


func _show_player_rank() -> void:
	if not _player_rank_label:
		return

	var rank: int = LeaderboardManager.get_player_rank()
	var best: int = LeaderboardManager.get_player_best_score()
	var total: int = LeaderboardManager.get_total_players()
	var name: String = LeaderboardManager.get_current_player_name()

	# Replace the run-on pipe-delimited string with scannable stat chips so each
	# value has its own label + emphasis instead of blurring into one gray line.
	_player_rank_label.visible = false

	var chips := HBoxContainer.new()
	chips.name = "PlayerRankChips"
	chips.position = _player_rank_label.position
	chips.add_theme_constant_override("separation", UITheme.SPACE_L)
	_player_rank_label.get_parent().add_child(chips)

	chips.add_child(_make_chip("PLAYER", name, UITheme.COLOR_ACCENT))
	if rank > 0:
		chips.add_child(_make_chip("YOUR RANK", "#%d of %d" % [rank, total], UITheme.COLOR_GOLD))
		chips.add_child(_make_chip("BEST", "%d pts" % best, UITheme.COLOR_TEXT))
	else:
		chips.add_child(_make_chip("YOUR RANK", "Unranked", UITheme.COLOR_TEXT_MUTED))
		chips.add_child(_make_chip("BEST", "Play to score", UITheme.COLOR_TEXT_MUTED))


func _make_chip(caption: String, value: String, value_color: Color) -> VBoxContainer:
	## A compact stat: small caption over an emphasized value.
	var chip := VBoxContainer.new()
	chip.add_theme_constant_override("separation", 0)

	var cap := Label.new()
	cap.text = caption
	cap.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
	cap.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	chip.add_child(cap)

	var val := Label.new()
	val.text = value
	val.add_theme_font_size_override("font_size", UITheme.FS_H3)
	val.add_theme_color_override("font_color", value_color)
	chip.add_child(val)

	return chip


func _on_share_pressed() -> void:
	var best: int = LeaderboardManager.get_player_best_score()
	var rank: int = LeaderboardManager.get_player_rank()
	if best <= 0:
		_show_toast("Play a run first — nothing to share yet", false)
		return
	LeaderboardManager.share_score(best, rank)
	_show_toast("Score copied — ready to share", true)


func _on_export_pressed() -> void:
	var path: String = LeaderboardManager.export_leaderboard_to_file()
	if path != "":
		_show_toast("Exported to %s" % path, true)
	else:
		_show_toast("Export failed — check storage permissions", false)


func _on_back_pressed() -> void:
	GameManager.change_state(GameManager.GameState.TITLE_SCREEN)


func _show_toast(message: String, success: bool = true) -> void:
	## Success and error toasts must look different — an error styled as success
	## misleads the player. Color-codes the message and fades it in.
	if not _toast_label:
		return
	_toast_label.text = ("✓  " if success else "⚠  ") + message
	_toast_label.add_theme_color_override("font_color", UITheme.COLOR_SUCCESS if success else UITheme.COLOR_DANGER)
	_toast_label.visible = true
	if not UITheme.reduce_motion():
		_toast_label.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(_toast_label, "modulate:a", 1.0, UITheme.DUR_BASE)
	else:
		_toast_label.modulate.a = 1.0
	get_tree().create_timer(2.0).timeout.connect(func():
		if _toast_label:
			_toast_label.visible = false
	)
