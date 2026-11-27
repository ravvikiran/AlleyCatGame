extends CanvasLayer
## AtmosphereManager - Dynamic visual theming based on difficulty progression (Autoload Singleton)
## Creates an evolving night atmosphere with color grading, ambient particles,
## and environmental mood changes as the player advances through difficulty tiers.

signal atmosphere_changed(tier: int)

# Color palettes per difficulty tier (background tint, ambient light, accent)
const TIER_PALETTES: Dictionary = {
	0: {  # KITTEN - Early evening, warm twilight
		"sky_top": Color(0.05, 0.03, 0.15),
		"sky_bottom": Color(0.12, 0.05, 0.2),
		"ambient": Color(0.6, 0.5, 0.8, 0.15),
		"accent": Color(0.7, 0.5, 1.0),
		"fog_color": Color(0.15, 0.1, 0.25, 0.1),
		"moon_color": Color(1.0, 0.95, 0.8),
		"star_density": 0.3,
		"name": "Twilight",
	},
	1: {  # HOUSE_CAT - Night settling in, cooler blues
		"sky_top": Color(0.02, 0.02, 0.1),
		"sky_bottom": Color(0.05, 0.03, 0.15),
		"ambient": Color(0.3, 0.4, 0.7, 0.2),
		"accent": Color(0.4, 0.6, 1.0),
		"fog_color": Color(0.1, 0.1, 0.2, 0.15),
		"moon_color": Color(0.9, 0.92, 1.0),
		"star_density": 0.5,
		"name": "Moonrise",
	},
	2: {  # TOMCAT - Deep night, high contrast
		"sky_top": Color(0.01, 0.01, 0.06),
		"sky_bottom": Color(0.03, 0.02, 0.1),
		"ambient": Color(0.2, 0.3, 0.6, 0.25),
		"accent": Color(0.3, 0.5, 0.9),
		"fog_color": Color(0.05, 0.08, 0.15, 0.2),
		"moon_color": Color(0.85, 0.9, 1.0),
		"star_density": 0.8,
		"name": "Midnight",
	},
	3: {  # ALLEY_CAT - Witching hour, dramatic reds and deep blues
		"sky_top": Color(0.02, 0.0, 0.04),
		"sky_bottom": Color(0.06, 0.01, 0.08),
		"ambient": Color(0.4, 0.15, 0.3, 0.2),
		"accent": Color(0.9, 0.3, 0.5),
		"fog_color": Color(0.1, 0.02, 0.08, 0.25),
		"moon_color": Color(1.0, 0.7, 0.6),  # Blood moon
		"star_density": 1.0,
		"name": "Witching Hour",
	},
}

var _color_overlay: ColorRect
var _gradient_overlay: Control
var _current_tier: int = 0
var _transition_tween: Tween

# Ambient particle layer
var _ambient_particles: Array = []
const AMBIENT_PARTICLE_COUNT: int = 15


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	layer = -1  # Behind game content

	# Create gradient background overlay
	_gradient_overlay = _GradientBackground.new()
	_gradient_overlay.name = "GradientBG"
	_gradient_overlay.anchors_preset = Control.PRESET_FULL_RECT
	_gradient_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gradient_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_gradient_overlay)

	# Color tint overlay (above gradient, below game)
	_color_overlay = ColorRect.new()
	_color_overlay.name = "AmbientTint"
	_color_overlay.anchors_preset = Control.PRESET_FULL_RECT
	_color_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_color_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_color_overlay.color = Color(0, 0, 0, 0)
	add_child(_color_overlay)

	# Initialize ambient particles
	_create_ambient_particles()

	# Connect difficulty changes
	if DifficultyManager:
		DifficultyManager.difficulty_changed.connect(_on_difficulty_changed)

	# Apply initial atmosphere
	_apply_palette(0, true)


func _process(delta: float) -> void:
	_update_ambient_particles(delta)


func _on_difficulty_changed(new_tier) -> void:
	var tier_idx: int = int(new_tier)
	if tier_idx != _current_tier:
		_current_tier = tier_idx
		_apply_palette(tier_idx, false)
		atmosphere_changed.emit(tier_idx)


# --- Public API ---

func get_current_palette() -> Dictionary:
	return TIER_PALETTES.get(_current_tier, TIER_PALETTES[0])


func get_accent_color() -> Color:
	var palette: Dictionary = get_current_palette()
	return palette.get("accent", Color.WHITE)


func get_atmosphere_name() -> String:
	var palette: Dictionary = get_current_palette()
	return palette.get("name", "Night")


func force_tier(tier: int) -> void:
	## Force a specific atmosphere tier (useful for specific scenes).
	_current_tier = clampi(tier, 0, 3)
	_apply_palette(_current_tier, false)


func set_scene_override(sky_color: Color, ambient_color: Color) -> void:
	## Override atmosphere for specific scenes (minigames, love game, etc.)
	if _gradient_overlay and _gradient_overlay is _GradientBackground:
		(_gradient_overlay as _GradientBackground).set_colors(sky_color, sky_color.lightened(0.1))
	_color_overlay.color = ambient_color


func clear_override() -> void:
	## Return to difficulty-based atmosphere.
	_apply_palette(_current_tier, false)


# --- Internal ---

func _apply_palette(tier: int, instant: bool) -> void:
	instant = instant or UITheme.reduce_motion()  # no slow colour sweep under reduce-motion
	var palette: Dictionary = TIER_PALETTES.get(tier, TIER_PALETTES[0])
	var duration: float = 0.0 if instant else 2.0

	if _transition_tween:
		_transition_tween.kill()

	if instant:
		if _gradient_overlay and _gradient_overlay is _GradientBackground:
			(_gradient_overlay as _GradientBackground).set_colors(
				palette["sky_top"], palette["sky_bottom"]
			)
		_color_overlay.color = palette["ambient"]
	else:
		_transition_tween = create_tween()
		_transition_tween.set_parallel(true)
		_transition_tween.tween_property(_color_overlay, "color", palette["ambient"], duration).set_ease(Tween.EASE_IN_OUT)

		if _gradient_overlay and _gradient_overlay is _GradientBackground:
			_transition_tween.tween_method(func(t: float):
				var bg := _gradient_overlay as _GradientBackground
				var current_top: Color = bg.top_color
				var current_bottom: Color = bg.bottom_color
				bg.set_colors(
					current_top.lerp(palette["sky_top"], t),
					current_bottom.lerp(palette["sky_bottom"], t)
				)
			, 0.0, 1.0, duration)


# --- Ambient Particles (floating dust motes, fireflies) ---

func _create_ambient_particles() -> void:
	for i in range(AMBIENT_PARTICLE_COUNT):
		_ambient_particles.append({
			"pos": Vector2(randf_range(0, 1920), randf_range(0, 1080)),
			"vel": Vector2(randf_range(-8, 8), randf_range(-12, -3)),
			"size": randf_range(1.5, 4.0),
			"alpha": randf_range(0.1, 0.3),
			"phase": randf() * TAU,
			"frequency": randf_range(0.5, 2.0),
		})


func _update_ambient_particles(delta: float) -> void:
	if UITheme.reduce_motion():
		return  # the drifting motes hold still
	for p in _ambient_particles:
		p["phase"] += delta * p["frequency"]
		p["pos"] += p["vel"] * delta
		p["pos"].x += sin(p["phase"]) * 0.5  # Gentle sway

		# Wrap
		if p["pos"].y < -20:
			p["pos"].y = 1100
			p["pos"].x = randf_range(0, 1920)


# --- Gradient Background Custom Control ---

class _GradientBackground extends Control:
	var top_color: Color = Color(0.05, 0.03, 0.15)
	var bottom_color: Color = Color(0.12, 0.05, 0.2)

	func _draw() -> void:
		var rect: Rect2 = get_rect()
		# Draw vertical gradient
		var points := PackedVector2Array([
			Vector2(0, 0),
			Vector2(rect.size.x, 0),
			Vector2(rect.size.x, rect.size.y),
			Vector2(0, rect.size.y),
		])
		var colors := PackedColorArray([
			top_color, top_color, bottom_color, bottom_color
		])
		draw_polygon(points, colors)

	func set_colors(top: Color, bottom: Color) -> void:
		top_color = top
		bottom_color = bottom
		queue_redraw()
