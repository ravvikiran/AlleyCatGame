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

const FS_DISPLAY := 48   # title-screen hero
const FS_H1 := 32        # major heading / combo counter
const FS_H2 := 24        # section heading
const FS_H3 := 20        # sub-heading
const FS_BODY_LG := 18   # emphasized body
const FS_BODY := 16      # default body
const FS_LABEL := 14     # labels / captions
const FS_SMALL := 12     # fine print

# --- Spacing rhythm (4 / 8) ------------------------------------------------

const SPACE_XS := 4
const SPACE_S := 8
const SPACE_M := 16
const SPACE_L := 24
const SPACE_XL := 32

# Corner radii, kept on the same rhythm.
const RADIUS_S := 4
const RADIUS_M := 8

# Standard motion durations (seconds) — see Area 4. 150-300ms band.
const DUR_FAST := 0.15
const DUR_BASE := 0.20
const DUR_SLOW := 0.30


# --- StyleBox factories ----------------------------------------------------
# Small helpers so panels, tracks, and fills stop being re-implemented per screen.

static func make_panel(bg: Color = COLOR_SURFACE_1, border: Color = COLOR_INFO) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color(border.r, border.g, border.b, 0.6)
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_width_top = 2
	s.border_width_bottom = 2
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


# --- Interaction feedback --------------------------------------------------

static func make_focus_style() -> StyleBoxFlat:
	## A visible focus ring for keyboard/controller navigation. Transparent fill
	## so it overlays the button's own background; bright accent border.
	var s := StyleBoxFlat.new()
	s.bg_color = Color(COLOR_ACCENT.r, COLOR_ACCENT.g, COLOR_ACCENT.b, 0.12)
	s.border_color = COLOR_ACCENT
	s.border_width_left = 3
	s.border_width_right = 3
	s.border_width_top = 3
	s.border_width_bottom = 3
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

	# Visible focus ring — a focused control must look different from an idle one.
	button.add_theme_stylebox_override("focus", make_focus_style())

	# Accessible name: if no tooltip is set, derive one from the label with emoji
	# stripped, so screen readers / hover get plain text.
	if button.tooltip_text == "":
		var plain := _strip_leading_symbols(button.text)
		if plain != "":
			button.tooltip_text = plain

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
