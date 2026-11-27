extends Node
## ParticleEffects - Spawns ephemeral visual effects at world positions (Autoload Singleton)
## Uses lightweight Node2D + draw calls for particles without requiring texture assets.
## All effects self-clean after their lifetime expires.

const MAX_PARTICLES_PER_EFFECT: int = 20
const MAX_CONCURRENT_EFFECTS: int = 30


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


# --- Public API ---

func _particles_allowed() -> bool:
	## Decorative particle bursts honour the saved "show_particles" setting and are
	## dropped entirely under reduce-motion. (Gameplay feedback elsewhere stays.)
	return bool(SaveManager.get_setting("show_particles")) and not UITheme.reduce_motion()


func spawn_dust_cloud(global_pos: Vector2, color: Color = Color(0.7, 0.65, 0.5, 0.8)) -> void:
	## Puff of dust when landing, wall-sliding, or fast stopping.
	if not _particles_allowed():
		return
	var effect := _create_burst_effect(global_pos, 6, color, 8.0, 0.4)
	effect.set_meta("spread", Vector2(30, 15))
	effect.set_meta("gravity", Vector2(0, -20))
	_add_effect(effect)


func spawn_catch_sparkle(global_pos: Vector2) -> void:
	## Sparkling stars/circles when catching a mouse or collectible.
	if not _particles_allowed():
		return
	var colors: Array[Color] = [
		Color(1.0, 0.9, 0.2),  # Gold
		Color(1.0, 1.0, 0.6),  # Light gold
		Color(1.0, 0.7, 0.0),  # Orange gold
	]
	var effect := _create_sparkle_effect(global_pos, 12, colors, 15.0, 0.6)
	_add_effect(effect)


func spawn_death_particles(global_pos: Vector2) -> void:
	## Dramatic burst of particles on death.
	if not _particles_allowed():
		return
	var effect := _create_burst_effect(global_pos, 16, Color(1, 0.2, 0.2, 0.9), 12.0, 0.8)
	effect.set_meta("spread", Vector2(80, 80))
	effect.set_meta("gravity", Vector2(0, 200))
	_add_effect(effect)


func spawn_score_pop(global_pos: Vector2, text: String, color: Color = Color(1, 1, 0)) -> void:
	## Floating score text that rises and fades.
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", UITheme.FS_BODY_LG)  # readable on a phone
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.position = global_pos - Vector2(70, 0)
	label.z_index = 100

	# Scale pop animation
	label.scale = Vector2(0.5, 0.5)
	label.pivot_offset = Vector2(70, 20)

	_get_target_parent().add_child(label)

	if UITheme.reduce_motion():
		# Still tells the player the points landed, but without travel or scaling.
		label.scale = Vector2.ONE
		var calm := create_tween()
		calm.tween_property(label, "modulate:a", 0.0, UITheme.DUR_SLOW).set_delay(0.6)
		calm.tween_callback(label.queue_free)
		return

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", global_pos.y - 60, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(label, "scale", Vector2(1.2, 1.2), 0.15).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(label, "scale", Vector2(1.0, 1.0), 0.1)
	tween.tween_property(label, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tween.chain().tween_callback(label.queue_free)


func spawn_combo_text(global_pos: Vector2, combo: int) -> void:
	## Big combo counter display.
	if not bool(SaveManager.get_setting("show_combo_effects")):
		return
	var color := Color(1, 0.85, 0).lerp(Color(1, 0.3, 0), clampf(float(combo) / 10.0, 0.0, 1.0))
	var text := "%dx COMBO!" % combo
	if combo >= 10:
		text = "%dx MEGA COMBO!" % combo
	elif combo >= 5:
		text = "%dx SUPER!" % combo

	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", UITheme.FS_H2 + mini(combo * 2, 20))
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 3)
	label.add_theme_constant_override("shadow_offset_y", 3)
	label.position = global_pos - Vector2(120, 60)
	label.z_index = 101

	_get_target_parent().add_child(label)

	if UITheme.reduce_motion():
		var calm := create_tween()
		calm.tween_property(label, "modulate:a", 0.0, UITheme.DUR_SLOW).set_delay(0.7)
		calm.tween_callback(label.queue_free)
		return

	var tween := create_tween()
	tween.set_parallel(true)
	# Pop in and float up
	label.scale = Vector2(0.3, 0.3)
	label.pivot_offset = Vector2(120, 30)
	tween.tween_property(label, "scale", Vector2(1.3, 1.3), 0.1).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(label, "scale", Vector2(1.0, 1.0), 0.15).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(label, "position:y", global_pos.y - 80, 1.0).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 1.0).set_delay(0.4)
	tween.chain().tween_callback(label.queue_free)


func spawn_achievement_banner(text: String) -> void:
	## Full-width achievement unlock banner that slides in from top.
	var banner := _create_achievement_banner(text)
	# Will be added to a CanvasLayer for screen-space positioning
	var canvas := CanvasLayer.new()
	canvas.layer = 90
	canvas.add_child(banner)
	get_tree().root.add_child(canvas)

	# Animate in
	var hidden_y: float = -200.0  # taller banner now; start fully off-screen
	banner.position.y = hidden_y
	var tween := create_tween()
	tween.tween_property(banner, "position:y", float(UITheme.SPACE_L), UITheme.DUR_SLOW).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_interval(2.5)
	tween.tween_property(banner, "position:y", hidden_y, UITheme.DUR_SLOW).set_ease(Tween.EASE_IN)
	tween.tween_callback(canvas.queue_free)


func spawn_trail_dot(global_pos: Vector2, color: Color = Color(0.5, 0.8, 1, 0.4)) -> void:
	## Single trail dot for movement trails. Fades quickly.
	if not _particles_allowed():
		return
	var dot := _TrailDot.new()
	dot.color = color
	dot.position = global_pos
	_get_target_parent().add_child(dot)


func spawn_level_up_burst(global_pos: Vector2) -> void:
	## Celebratory ring expansion + sparkles for level/tier advancement.
	if not _particles_allowed():
		return
	var ring := _RingExpansion.new()
	ring.position = global_pos
	ring.set_meta("color", Color(1, 0.85, 0))
	ring.set_meta("max_radius", 120.0)
	ring.set_meta("duration", 0.6)
	_get_target_parent().add_child(ring)
	spawn_catch_sparkle(global_pos)


# --- Internal Effect Nodes ---

func _create_burst_effect(pos: Vector2, count: int, color: Color, size: float, lifetime: float) -> Node2D:
	var effect := _BurstEffect.new()
	effect.position = pos
	effect.set_meta("particle_count", count)
	effect.set_meta("color", color)
	effect.set_meta("particle_size", size)
	effect.set_meta("lifetime", lifetime)
	effect.set_meta("spread", Vector2(50, 50))
	effect.set_meta("gravity", Vector2(0, 100))
	return effect


func _create_sparkle_effect(pos: Vector2, count: int, colors: Array[Color], size: float, lifetime: float) -> Node2D:
	var effect := _SparkleEffect.new()
	effect.position = pos
	effect.set_meta("particle_count", count)
	effect.set_meta("colors", colors)
	effect.set_meta("particle_size", size)
	effect.set_meta("lifetime", lifetime)
	return effect


func _create_achievement_banner(text: String) -> Control:
	var panel := PanelContainer.new()
	const BANNER_W := 1100
	panel.position = Vector2((1920 - BANNER_W) / 2, 0)
	panel.custom_minimum_size = Vector2(BANNER_W, 0)

	# Style: tokens, so it matches every other panel.
	var style := UITheme.make_panel(UITheme.COLOR_SURFACE_1, UITheme.COLOR_GOLD)
	style.bg_color = Color(0.1, 0.1, 0.15, 0.95)
	style.border_color = UITheme.COLOR_GOLD
	style.content_margin_left = UITheme.SPACE_L
	style.content_margin_right = UITheme.SPACE_L
	style.content_margin_top = UITheme.SPACE_S
	style.content_margin_bottom = UITheme.SPACE_S
	panel.add_theme_stylebox_override("panel", style)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", UITheme.SPACE_S)

	var icon_label := Label.new()
	icon_label.text = "🏆"
	icon_label.add_theme_font_size_override("font_size", UITheme.FS_H3)
	hbox.add_child(icon_label)

	var text_label := Label.new()
	text_label.text = "ACHIEVEMENT UNLOCKED: %s" % text
	text_label.add_theme_font_size_override("font_size", UITheme.FS_BODY)
	text_label.add_theme_color_override("font_color", UITheme.COLOR_GOLD)
	# Wrap long achievement names instead of widening the banner off-screen.
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size.x = BANNER_W - 160
	hbox.add_child(text_label)

	panel.add_child(hbox)
	return panel


func _add_effect(effect: Node2D) -> void:
	var parent := _get_target_parent()
	if parent.get_child_count() > MAX_CONCURRENT_EFFECTS:
		# Remove oldest effect
		var oldest := parent.get_child(0)
		if oldest and oldest.has_meta("is_effect"):
			oldest.queue_free()
	effect.set_meta("is_effect", true)
	parent.add_child(effect)


func _get_target_parent() -> Node:
	## Get the current scene root for adding world-space effects.
	var scene := get_tree().current_scene
	return scene if scene else get_tree().root


# === Internal Effect Classes ===

class _TrailDot extends Node2D:
	var color: Color = Color(0.5, 0.8, 1, 0.4)
	var _life: float = 0.3

	func _ready() -> void:
		z_index = -1

	func _process(delta: float) -> void:
		_life -= delta
		if _life <= 0:
			queue_free()
			return
		modulate.a = _life / 0.3
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 3.0, color)


class _RingExpansion extends Node2D:
	var _time: float = 0.0
	var _duration: float = 0.6
	var _max_radius: float = 120.0
	var _color: Color = Color(1, 0.85, 0)

	func _ready() -> void:
		if has_meta("color"):
			_color = get_meta("color")
		if has_meta("max_radius"):
			_max_radius = get_meta("max_radius")
		if has_meta("duration"):
			_duration = get_meta("duration")
		z_index = 50

	func _process(delta: float) -> void:
		_time += delta
		if _time >= _duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var progress: float = _time / _duration
		var radius: float = _max_radius * progress
		var alpha: float = 1.0 - progress
		var ring_color := Color(_color.r, _color.g, _color.b, alpha * 0.8)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 32, ring_color, 3.0)
		# Inner ring
		draw_arc(Vector2.ZERO, radius * 0.6, 0, TAU, 24, ring_color * 0.5, 2.0)


class _BurstEffect extends Node2D:
	var _particles: Array = []  # [{pos, vel, life, max_life, size}]
	var _color: Color = Color.WHITE
	var _gravity: Vector2 = Vector2(0, 100)

	func _ready() -> void:
		var count: int = get_meta("particle_count") if has_meta("particle_count") else 8
		_color = get_meta("color") if has_meta("color") else Color.WHITE
		var size: float = get_meta("particle_size") if has_meta("particle_size") else 8.0
		var lifetime: float = get_meta("lifetime") if has_meta("lifetime") else 0.5
		var spread: Vector2 = get_meta("spread") if has_meta("spread") else Vector2(50, 50)
		_gravity = get_meta("gravity") if has_meta("gravity") else Vector2(0, 100)

		for i in range(count):
			var angle: float = randf() * TAU
			var speed: float = randf_range(50, 150)
			_particles.append({
				"pos": Vector2.ZERO,
				"vel": Vector2(cos(angle) * speed * (spread.x / 50.0), sin(angle) * speed * (spread.y / 50.0)),
				"life": lifetime * randf_range(0.7, 1.0),
				"max_life": lifetime,
				"size": size * randf_range(0.5, 1.2),
			})
		z_index = 50

	func _process(delta: float) -> void:
		var all_dead := true
		for p in _particles:
			if p["life"] > 0:
				all_dead = false
				p["life"] -= delta
				p["vel"] += _gravity * delta
				p["pos"] += p["vel"] * delta
		if all_dead:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		for p in _particles:
			if p["life"] > 0:
				var alpha: float = p["life"] / p["max_life"]
				var c := Color(_color.r, _color.g, _color.b, _color.a * alpha)
				var s: float = p["size"] * alpha
				draw_circle(p["pos"], s, c)


class _SparkleEffect extends Node2D:
	var _particles: Array = []
	var _colors: Array[Color] = [Color(1, 0.9, 0.2)]

	func _ready() -> void:
		var count: int = get_meta("particle_count") if has_meta("particle_count") else 10
		_colors = get_meta("colors") if has_meta("colors") else [Color(1, 0.9, 0.2)]
		var size: float = get_meta("particle_size") if has_meta("particle_size") else 10.0
		var lifetime: float = get_meta("lifetime") if has_meta("lifetime") else 0.6

		for i in range(count):
			var angle: float = randf() * TAU
			var speed: float = randf_range(80, 200)
			_particles.append({
				"pos": Vector2.ZERO,
				"vel": Vector2(cos(angle) * speed, sin(angle) * speed - 50),
				"life": lifetime * randf_range(0.6, 1.0),
				"max_life": lifetime,
				"size": size * randf_range(0.4, 1.0),
				"color_idx": randi() % _colors.size(),
				"rotation": randf() * TAU,
				"rot_speed": randf_range(-5, 5),
			})
		z_index = 51

	func _process(delta: float) -> void:
		var all_dead := true
		for p in _particles:
			if p["life"] > 0:
				all_dead = false
				p["life"] -= delta
				p["vel"].y += 80 * delta  # Light gravity
				p["pos"] += p["vel"] * delta
				p["rotation"] += p["rot_speed"] * delta
		if all_dead:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		for p in _particles:
			if p["life"] > 0:
				var alpha: float = p["life"] / p["max_life"]
				var c: Color = _colors[p["color_idx"]]
				c.a = alpha
				var s: float = p["size"] * (0.5 + alpha * 0.5)
				# Draw a 4-pointed star
				var pos: Vector2 = p["pos"]
				var rot: float = p["rotation"]
				for j in range(4):
					var a: float = rot + j * PI / 2.0
					draw_line(pos, pos + Vector2(cos(a), sin(a)) * s, c, 2.0)
