extends Node
## UITheme - Central design tokens for Midnight Prowl.
##
## This is a constants-only autoload: one type scale, one 4/8px spacing rhythm,
## and a semantic color system. UI code should reference these tokens instead of
## hardcoding Color(...) literals and magic font sizes, so every screen reads as
## one consistent, premium product.
##
## Nothing here has runtime behavior on its own — it is safe to load first and
## cheap to reference from anywhere via `UITheme.COLOR_ACCENT`, `UITheme.FS_H2`,
## `UITheme.SPACE_M`, or the StyleBox factory helpers at the bottom.

# --- Semantic colors -------------------------------------------------------
# Named by MEANING, not by hue, so intent stays consistent across screens.

const COLOR_SUCCESS := Color(0.30, 0.90, 0.40)   # positive / complete
const COLOR_DANGER := Color(1.00, 0.30, 0.30)    # damage / warning-flash / loss
const COLOR_WARNING := Color(1.00, 0.70, 0.20)   # streaks / caution / expiring
const COLOR_ACCENT := Color(0.00, 1.00, 1.00)    # Freddy cyan — primary brand accent
const COLOR_GOLD := Color(1.00, 0.85, 0.00)      # score / combo / rewards
const COLOR_INFO := Color(0.50, 0.80, 1.00)      # headers / informational highlights

# Text on dark surfaces, by emphasis.
const COLOR_TEXT := Color(0.92, 0.94, 1.00)      # primary body text
const COLOR_TEXT_MUTED := Color(0.70, 0.72, 0.80) # secondary / labels
const COLOR_TEXT_STRONG := Color(1.00, 1.00, 1.00)

# Surface levels (dark theme). Higher number = "closer" / lighter panel.
const COLOR_SURFACE_0 := Color(0.02, 0.02, 0.08, 1.0)   # app background (matches boot splash)
const COLOR_SURFACE_1 := Color(0.08, 0.08, 0.15, 0.85)  # panel
const COLOR_SURFACE_2 := Color(0.15, 0.15, 0.20, 0.70)  # raised element / track
const COLOR_SHADOW := Color(0.00, 0.00, 0.00, 0.80)     # text shadow

# --- Type scale ------------------------------------------------------------
# One modular scale. Pick the nearest role instead of inventing a new size.

# SIZING BASIS: the design canvas is 1920x1080 and is shown on landscape phones
# roughly 360-410 dp tall, so 1 design px is about 0.37 dp (about 2.7 px per dp).
# Sizes below are chosen so text lands at a readable 11-16 sp on a phone.
# (Approximate: derived from typical phone heights, not measured on a device.)

const FS_DISPLAY := 96   # title-screen hero            (~36 sp)
const FS_H1 := 72        # major heading / combo count  (~27 sp)
const FS_H2 := 56        # section heading              (~21 sp)
const FS_H3 := 48        # sub-heading                  (~18 sp)
const FS_BODY_LG := 44   # emphasized body              (~16 sp)
const FS_BODY := 40      # default body                 (~15 sp)
const FS_LABEL := 34     # labels / captions            (~13 sp)
const FS_SMALL := 30     # fine print, never smaller    (~11 sp)

# --- Spacing rhythm (8 / 16 on this canvas, still a 4/8 grid) ---------------

const SPACE_XS := 8
const SPACE_S := 16
const SPACE_M := 24
const SPACE_L := 32
const SPACE_XL := 48

# Corner radii, kept on the same rhythm.
const RADIUS_S := 8
const RADIUS_M := 16

# Minimum interactive size (48 dp is about 128 design px on this canvas).
const MIN_TOUCH := 128

# Standard motion durations (seconds). UI motion stays in the 150-300 ms band.
const DUR_FAST := 0.15
const DUR_BASE := 0.20
const DUR_SLOW := 0.30
# Only for numbers counting up to a value (score reveal). Not for UI movement.
const DUR_COUNT := 0.60

# Minimum gap between full-screen flashes. WCAG 2.3.1: no more than 3 flashes/second.
const FLASH_MIN_GAP_MSEC := 340


# --- StyleBox factories ----------------------------------------------------
# Small helpers so panels, tracks, and fills stop being re-implemented per screen.

const BORDER_W := 4        # standard outline on this canvas (~1.5 dp)
const BORDER_W_FOCUS := 6  # focus ring is deliberately thicker


static var _shared_theme: Theme


func _ready() -> void:
	# One theme for every Button / CheckButton / LineEdit in the game, so controls
	# are phone-sized and consistent without per-scene overrides.
	get_tree().root.theme = get_shared_theme()


static func get_shared_theme() -> Theme:
	## Cached. Controls under a CanvasLayer do NOT inherit the window theme, so
	## CanvasLayer-based UI (pause menu, HUD layers) must assign this explicitly.
	if _shared_theme == null:
		_shared_theme = build_theme()
	return _shared_theme


static func build_theme() -> Theme:
	var t := Theme.new()

	for type_name in ["Button", "CheckButton"]:
		t.set_font_size("font_size", type_name, FS_BODY)
		t.set_color("font_color", type_name, COLOR_TEXT)
		t.set_color("font_hover_color", type_name, COLOR_TEXT_STRONG)
		t.set_color("font_pressed_color", type_name, COLOR_TEXT_STRONG)
		t.set_color("font_focus_color", type_name, COLOR_TEXT_STRONG)
		t.set_color("font_disabled_color", type_name, COLOR_TEXT_MUTED)
	t.set_stylebox("normal", "Button", make_button_style(Color(0.13, 0.14, 0.24, 0.95), COLOR_INFO))
	t.set_stylebox("hover", "Button", make_button_style(Color(0.18, 0.20, 0.34, 0.95), COLOR_ACCENT))
	t.set_stylebox("pressed", "Button", make_button_style(Color(0.05, 0.22, 0.28, 0.95), COLOR_ACCENT))
	t.set_stylebox("disabled", "Button", make_button_style(Color(0.10, 0.10, 0.16, 0.7), COLOR_TEXT_MUTED))
	t.set_stylebox("focus", "Button", make_focus_style())
	t.set_stylebox("focus", "CheckButton", make_focus_style())

	t.set_font_size("font_size", "LineEdit", FS_BODY)
	t.set_font_size("font_placeholder_size", "LineEdit", FS_BODY)
	t.set_color("font_color", "LineEdit", COLOR_TEXT)
	t.set_color("font_placeholder_color", "LineEdit", COLOR_TEXT_MUTED)
	t.set_stylebox("normal", "LineEdit", make_button_style(COLOR_SURFACE_0, COLOR_INFO))
	t.set_stylebox("focus", "LineEdit", make_focus_style())
	return t


static func make_button_style(bg: Color, border: Color) -> StyleBoxFlat:
	## Rounded control surface with generous padding for thumb-sized targets.
	var s := make_panel(bg, border)
	s.content_margin_left = SPACE_L
	s.content_margin_right = SPACE_L
	s.content_margin_top = SPACE_M
	s.content_margin_bottom = SPACE_M
	return s


static func make_panel(bg: Color = COLOR_SURFACE_1, border: Color = COLOR_INFO) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color(border.r, border.g, border.b, 0.6)
	s.border_width_left = BORDER_W
	s.border_width_right = BORDER_W
	s.border_width_top = BORDER_W
	s.border_width_bottom = BORDER_W
	s.corner_radius_top_left = RADIUS_M
	s.corner_radius_top_right = RADIUS_M
	s.corner_radius_bottom_left = RADIUS_M
	s.corner_radius_bottom_right = RADIUS_M
	s.content_margin_left = SPACE_M
	s.content_margin_right = SPACE_M
	s.content_margin_top = SPACE_S
	s.content_margin_bottom = SPACE_S
	return s


static func make_bar_style(color: Color, radius: int = RADIUS_S) -> StyleBoxFlat:
	## Flat rounded fill/track for ProgressBars.
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	return s


# --- Motion preference -----------------------------------------------------
# Single source of truth for "reduce motion". Fully wired to a user setting in
# Area 4; today it reads the saved setting and defaults to motion ON.

static func reduce_motion() -> bool:
	var loop := Engine.get_main_loop()
	if loop == null:
		return false
	var sm: Node = loop.root.get_node_or_null("/root/SaveManager")
	if sm and sm.has_method("get_setting"):
		return bool(sm.get_setting("reduce_motion"))
	return false


# --- Shared motion primitives ----------------------------------------------
# One easing convention: things ENTER with ease-out, LEAVE with ease-in. Every
# helper shows the end state immediately when reduce-motion is on, so callers
# never need their own check.

static func fade_in(node: CanvasItem, duration: float = DUR_BASE, delay: float = 0.0) -> Tween:
	if reduce_motion():
		node.modulate.a = 1.0
		return null
	node.modulate.a = 0.0
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 1.0, duration).set_delay(delay).set_ease(Tween.EASE_OUT)
	return tween


static func fade_out(node: CanvasItem, duration: float = DUR_BASE) -> Tween:
	if reduce_motion():
		node.modulate.a = 0.0
		return null
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	return tween


static func pop(node: Control, from_scale: float = 1.15, duration: float = DUR_BASE) -> Tween:
	## A quick scale overshoot that settles at 1.0, to confirm a value changed.
	if reduce_motion():
		node.scale = Vector2.ONE
		return null
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2(from_scale, from_scale)
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector2.ONE, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	return tween


static func slide_in(node: Control, from_offset: Vector2, duration: float = DUR_SLOW, delay: float = 0.0) -> Tween:
	## Enter from an offset position. No travel at all under reduce-motion.
	if reduce_motion():
		return null
	var target: Vector2 = node.position
	node.position = target + from_offset
	var tween := node.create_tween()
	tween.tween_property(node, "position", target, duration).set_delay(delay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	return tween


# --- Toasts ------------------------------------------------------------------
# One message style for every screen. Meaning is carried by the icon AND the
# colour, never by colour alone. It ignores input, so it never blocks a tap.

enum ToastKind { INFO, SUCCESS, WARNING, ERROR }


static func show_toast(host: Node, message: String, kind: int = ToastKind.INFO, hold: float = 2.5, x: float = -1.0, y: float = 830.0, width: float = 1100.0, bottom_anchored: bool = false) -> void:
	## y is the toast's top edge, or its BOTTOM edge when bottom_anchored (use that
	## above a button row, where a wrapped two-line message must grow upward).
	if host == null or not host.is_inside_tree():
		return
	# One toast per screen: a new message replaces the old one immediately.
	var old: Node = host.get_node_or_null("Toast")
	if old:
		host.remove_child(old)
		old.queue_free()

	var color: Color = COLOR_INFO
	var icon: String = "ℹ"
	match kind:
		ToastKind.SUCCESS:
			color = COLOR_SUCCESS
			icon = "✓"
		ToastKind.WARNING:
			color = COLOR_WARNING
			icon = "⚠"
		ToastKind.ERROR:
			color = COLOR_DANGER
			icon = "✕"

	var panel := PanelContainer.new()
	panel.name = "Toast"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A live region: a screen reader announces the message when it appears (errors
	# interrupt, everything else waits its turn). 1 = polite, 2 = assertive.
	panel.set("accessibility_live", 2 if kind == ToastKind.ERROR else 1)
	panel.set("accessibility_name", message)
	panel.z_index = 50
	panel.position = Vector2(x if x >= 0.0 else (1920.0 - width) / 2.0, y)
	panel.custom_minimum_size = Vector2(width, 0)
	var style := make_panel(Color(COLOR_SURFACE_1.r, COLOR_SURFACE_1.g, COLOR_SURFACE_1.b, 0.96), color)
	style.border_color = color
	style.content_margin_top = SPACE_XS
	style.content_margin_bottom = SPACE_XS
	panel.add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", SPACE_S)
	panel.add_child(row)

	var icon_label := Label.new()
	icon_label.text = icon
	icon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_label.add_theme_font_size_override("font_size", FS_LABEL)
	icon_label.add_theme_color_override("font_color", color)
	icon_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon_label)

	var text_label := Label.new()
	text_label.text = message
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_label.add_theme_font_size_override("font_size", FS_LABEL)
	text_label.add_theme_color_override("font_color", COLOR_TEXT)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size.x = width - 2.0 * (SPACE_M + BORDER_W) - 60.0
	row.add_child(text_label)

	host.add_child(panel)
	if bottom_anchored:
		# Wrapped labels only know their height after a layout pass, so stay invisible
		# for two frames, then lift the panel so its bottom edge sits at y.
		panel.modulate.a = 0.0
		await host.get_tree().process_frame
		await host.get_tree().process_frame
		if not is_instance_valid(panel):
			return
		panel.position.y = y - panel.size.y
	fade_in(panel, DUR_BASE)

	# Longer messages stay longer, so a two-line warning can actually be read.
	var stay: float = maxf(hold, 1.0 + 0.05 * message.length())
	var tween := panel.create_tween()
	tween.tween_interval(DUR_BASE + stay)
	if not reduce_motion():
		tween.tween_property(panel, "modulate:a", 0.0, DUR_BASE).set_ease(Tween.EASE_IN)
	tween.tween_callback(panel.queue_free)


# --- Interaction feedback --------------------------------------------------

# --- Input-aware prompts -----------------------------------------------------
# "TAP TO START" is wrong for someone holding a controller or using a keyboard.

enum InputKind { TOUCH, KEYBOARD, GAMEPAD }

static var last_input: int = InputKind.TOUCH
signal input_kind_changed(kind: int)


func _input(event: InputEvent) -> void:
	var kind: int = last_input
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		kind = InputKind.TOUCH
	elif event is InputEventKey and event.pressed:
		kind = InputKind.KEYBOARD
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		kind = InputKind.GAMEPAD
	if kind != last_input:
		last_input = kind
		input_kind_changed.emit(kind)


static func prompt_verb() -> String:
	## "TAP" / "PRESS ENTER" / "PRESS A", for prompts like "TAP TO START".
	match last_input:
		InputKind.KEYBOARD:
			return "PRESS ENTER"
		InputKind.GAMEPAD:
			return "PRESS A"
	return "TAP"


static func set_a11y(node: Control, accessible_name: String, description: String = "") -> void:
	## Screen-reader name/description (Godot 4.6 AccessKit). Uses set() so an engine
	## without these properties ignores it instead of failing to compile.
	node.set("accessibility_name", accessible_name)
	if description != "":
		node.set("accessibility_description", description)


static func make_focus_style() -> StyleBoxFlat:
	## A visible focus ring for keyboard/controller navigation. Transparent fill
	## so it overlays the button's own background; bright accent border.
	var s := StyleBoxFlat.new()
	s.bg_color = Color(COLOR_ACCENT.r, COLOR_ACCENT.g, COLOR_ACCENT.b, 0.12)
	s.border_color = COLOR_ACCENT
	s.border_width_left = BORDER_W_FOCUS
	s.border_width_right = BORDER_W_FOCUS
	s.border_width_top = BORDER_W_FOCUS
	s.border_width_bottom = BORDER_W_FOCUS
	s.corner_radius_top_left = RADIUS_M
	s.corner_radius_top_right = RADIUS_M
	s.corner_radius_bottom_left = RADIUS_M
	s.corner_radius_bottom_right = RADIUS_M
	return s


static func attach_button_feedback(button: Button, haptic: bool = true) -> void:
	## Gives a stock Button instant (<100ms) press acknowledgment: a quick
	## scale-down on press and a spring-back on release, plus optional haptic.
	## Also installs a visible focus ring for keyboard/controller navigation.
	## Safe on any Button; respects reduce_motion. Idempotent per button.
	if button == null or button.has_meta("_fb_attached"):
		return
	button.set_meta("_fb_attached", true)
	button.pivot_offset = button.size / 2.0

	# Every interactive button is at least a phone-sized touch target.
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, MIN_TOUCH)

	# Accessible name: if no tooltip is set, derive one from the label with emoji
	# stripped, so screen readers / hover get plain text.
	# Screen readers get a plain name, so "📤 SHARE SCORE" isn't read as an emoji.
	# (No auto tooltip: Godot draws tooltips as a small, unthemed popup that pops up
	# over neighbouring buttons and is noise on a touch game.)
	var plain: String = _strip_leading_symbols(button.text)
	if plain != "" and str(button.get("accessibility_name")) == "":
		button.set("accessibility_name", plain)

	button.button_down.connect(func() -> void:
		_press_haptic(haptic)
		if reduce_motion():
			return
		button.pivot_offset = button.size / 2.0
		var t := button.create_tween()
		t.tween_property(button, "scale", Vector2(0.94, 0.94), DUR_FAST).set_ease(Tween.EASE_OUT)
	)
	button.button_up.connect(func() -> void:
		if reduce_motion():
			return
		var t := button.create_tween()
		t.tween_property(button, "scale", Vector2(1.0, 1.0), DUR_BASE) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	)


static func _strip_leading_symbols(text: String) -> String:
	## Drops leading emoji/arrow glyphs and whitespace so the accessible name is
	## plain words (e.g. "📤 SHARE SCORE" -> "SHARE SCORE").
	var result := text.strip_edges()
	while result.length() > 0:
		var c := result[0]
		# Keep from the first ASCII letter/digit onward.
		if (c >= "A" and c <= "Z") or (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			break
		result = result.substr(1).strip_edges()
	return result


static func _press_haptic(enabled: bool) -> void:
	if not enabled:
		return
	var loop := Engine.get_main_loop()
	if loop == null:
		return
	var hf: Node = loop.root.get_node_or_null("/root/HapticFeedback")
	if hf and hf.has_method("light"):
		hf.light()
