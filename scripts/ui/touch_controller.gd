extends CanvasLayer
## TouchController - Aggregates all touch input and exposes unified signals.
## Self-contained: handles all touch detection without requiring child scripts.

signal move_input(direction: Vector2)
signal jump_pressed()
signal jump_released()
signal action_pressed()
signal action_held(duration: float)
signal drop_requested()

# Joystick config
const JOYSTICK_DEAD_ZONE: float = 20.0
const JOYSTICK_MAX_RADIUS: float = 80.0
const DROP_THRESHOLD: float = 0.7

# Button config
const JUMP_BUTTON_RADIUS: float = 60.0
const ACTION_BUTTON_RADIUS: float = 50.0

# On-screen control visuals (design px, 1920x1080 canvas). Shared with the tutorial,
# which highlights these exact spots.
const JOY_REST_CENTER := Vector2(260, 860)
const JOY_BASE_SIZE := 280.0
const JOY_KNOB_SIZE := 110.0
const JUMP_CENTER := Vector2(1700, 880)
const JUMP_SIZE := 200.0
const ACTION_CENTER := Vector2(1700, 590)
const ACTION_SIZE := 170.0

var _joy_base: TextureRect
var _joy_knob: TextureRect
var _jump_visual: Control
var _action_visual: Control
var _idle_alpha: float = 0.6

# Touch tracking
var _joystick_touch: int = -1
var _jump_touch: int = -1
var _action_touch: int = -1
var _joystick_center: Vector2 = Vector2.ZERO
var _joystick_output: Vector2 = Vector2.ZERO
var _is_dropping: bool = false
var _action_press_time: float = 0.0

# Screen regions (calculated on ready)
var _screen_size: Vector2 = Vector2(1920, 1080)
var _joystick_region: Rect2 = Rect2()
var _jump_region: Rect2 = Rect2()
var _action_region: Rect2 = Rect2()

var action_button_visible: bool = false:
	set(value):
		action_button_visible = value
		var btn: Control = get_node_or_null("ActionButton")
		if btn:
			btn.visible = value


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Defer region calculation to ensure viewport is ready
	call_deferred("_calculate_regions")
	_setup_visuals()
	# Recalculate on viewport size change
	get_viewport().size_changed.connect(_calculate_regions)


func _calculate_regions() -> void:
	_screen_size = get_viewport().get_visible_rect().size
	if _screen_size.x <= 0 or _screen_size.y <= 0:
		return
	# Joystick: left 35% of screen, bottom 40%
	_joystick_region = Rect2(0, _screen_size.y * 0.6, _screen_size.x * 0.35, _screen_size.y * 0.4)
	_joystick_center = _joystick_region.get_center()
	# Jump button: right side, bottom
	_jump_region = Rect2(_screen_size.x * 0.75, _screen_size.y * 0.65, _screen_size.x * 0.25, _screen_size.y * 0.35)
	# Action button: right side, above jump
	_action_region = Rect2(_screen_size.x * 0.75, _screen_size.y * 0.35, _screen_size.x * 0.25, _screen_size.y * 0.3)


func _setup_visuals() -> void:
	# On-screen controls are drawn at fixed, thumb-sized spots (design px on the
	# 1920x1080 canvas). Input is still handled by the larger regions above.
	_idle_alpha = clampf(float(SaveManager.get_setting("joystick_opacity")), 0.2, 1.0)

	_joy_base = get_node_or_null("VirtualJoystick/Base") as TextureRect
	_joy_knob = get_node_or_null("VirtualJoystick/Base/Knob") as TextureRect
	if _joy_base and _joy_knob:
		_style_circle(_joy_base, JOY_BASE_SIZE, UITheme.COLOR_INFO, 0.28, true)
		_style_circle(_joy_knob, JOY_KNOB_SIZE, UITheme.COLOR_TEXT_STRONG, 0.55, false)
		_place_joystick(JOY_REST_CENTER)
		_joy_base.modulate.a = _idle_alpha

	_jump_visual = _build_button("JumpButton", "JUMP", JUMP_CENTER, JUMP_SIZE, UITheme.COLOR_ACCENT)
	_action_visual = _build_button("ActionButton", "ACTION", ACTION_CENTER, ACTION_SIZE, UITheme.COLOR_WARNING)
	# The action button only works when a room enables it, so only show it then.
	if _action_visual:
		_action_visual.visible = action_button_visible


func _build_button(node_name: String, caption: String, center: Vector2, diameter: float, color: Color) -> Control:
	var holder := get_node_or_null(node_name) as Control
	if holder == null:
		return null
	for child in holder.get_children():
		child.queue_free()
	holder.position = center - Vector2(diameter, diameter) / 2.0
	holder.size = Vector2(diameter, diameter)

	var disc := TextureRect.new()
	disc.name = "Disc"
	_style_circle(disc, diameter, color, 0.32, true)
	holder.add_child(disc)

	var label := Label.new()
	label.text = caption
	label.size = Vector2(diameter, diameter)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", UITheme.FS_LABEL)
	label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_STRONG)
	label.add_theme_color_override("font_shadow_color", UITheme.COLOR_SHADOW)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(label)

	holder.modulate.a = _idle_alpha
	return holder


func _style_circle(rect: TextureRect, diameter: float, color: Color, fill_alpha: float, ring: bool) -> void:
	## Crisp circle (optionally with a brighter rim) from a radial gradient, so no
	## per-pixel image building is needed.
	var fill := Color(color.r, color.g, color.b, fill_alpha)
	var rim := Color(color.r, color.g, color.b, 0.95)
	var clear := Color(color.r, color.g, color.b, 0.0)
	var gradient := Gradient.new()
	if ring:
		gradient.offsets = PackedFloat32Array([0.0, 0.86, 0.90, 0.97, 1.0])
		gradient.colors = PackedColorArray([fill, fill, rim, rim, clear])
	else:
		gradient.offsets = PackedFloat32Array([0.0, 0.96, 1.0])
		gradient.colors = PackedColorArray([fill, fill, clear])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.custom_minimum_size = Vector2(diameter, diameter)
	rect.size = Vector2(diameter, diameter)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _place_joystick(center: Vector2) -> void:
	_joy_base.position = center - _joy_base.size / 2.0
	_joy_knob.position = (_joy_base.size - _joy_knob.size) / 2.0


func _return_joystick_to_rest() -> void:
	var rest: Vector2 = JOY_REST_CENTER - _joy_base.size / 2.0
	if UITheme.reduce_motion():
		_joy_base.position = rest
		return
	var tween := create_tween()
	tween.tween_property(_joy_base, "position", rest, UITheme.DUR_FAST).set_ease(Tween.EASE_OUT)


func _update_knob() -> void:
	if _joy_base and _joy_knob:
		_joy_knob.position = (_joy_base.size - _joy_knob.size) / 2.0 + _joystick_output * JOYSTICK_MAX_RADIUS


func _set_pressed_look(node: CanvasItem, pressed: bool) -> void:
	## Instant visual confirmation that the touch registered.
	if node:
		node.modulate.a = 1.0 if pressed else _idle_alpha


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)


func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		var pos: Vector2 = event.position

		# Check joystick region
		if _joystick_region.has_point(pos) and _joystick_touch == -1:
			_joystick_touch = event.index
			_joystick_center = pos
			if _joy_base:
				# The base appears under the thumb (kept fully on-screen), so the
				# player always sees where the stick is centred.
				var half: float = JOY_BASE_SIZE / 2.0
				_place_joystick(Vector2(clampf(pos.x, half, _screen_size.x - half), clampf(pos.y, half, _screen_size.y - half)))
				_set_pressed_look(_joy_base, true)
			_update_joystick(pos)

		# Check jump button region
		elif _jump_region.has_point(pos) and _jump_touch == -1:
			_jump_touch = event.index
			_set_pressed_look(_jump_visual, true)
			jump_pressed.emit()

		# Check action button region
		elif action_button_visible and _action_region.has_point(pos) and _action_touch == -1:
			_action_touch = event.index
			_action_press_time = 0.0
			_set_pressed_look(_action_visual, true)
			action_pressed.emit()

	else:
		# Touch released
		if event.index == _joystick_touch:
			_joystick_touch = -1
			_joystick_output = Vector2.ZERO
			_is_dropping = false
			move_input.emit(Vector2.ZERO)
			_update_knob()
			if _joy_base:
				_set_pressed_look(_joy_base, false)
				_return_joystick_to_rest()

		elif event.index == _jump_touch:
			_jump_touch = -1
			_set_pressed_look(_jump_visual, false)
			jump_released.emit()

		elif event.index == _action_touch:
			_action_touch = -1
			_set_pressed_look(_action_visual, false)


func _handle_screen_drag(event: InputEventScreenDrag) -> void:
	if event.index == _joystick_touch:
		_update_joystick(event.position)


func _update_joystick(touch_pos: Vector2) -> void:
	var offset: Vector2 = touch_pos - _joystick_center
	var distance: float = offset.length()

	if distance < JOYSTICK_DEAD_ZONE:
		_joystick_output = Vector2.ZERO
	else:
		var clamped: Vector2 = offset.limit_length(JOYSTICK_MAX_RADIUS)
		_joystick_output = clamped / JOYSTICK_MAX_RADIUS

	move_input.emit(_joystick_output)
	_update_knob()

	# Drop detection
	if _joystick_output.y > DROP_THRESHOLD and not _is_dropping:
		_is_dropping = true
		drop_requested.emit()
	elif _joystick_output.y <= DROP_THRESHOLD:
		_is_dropping = false


func _process(delta: float) -> void:
	if _action_touch != -1:
		_action_press_time += delta
		action_held.emit(_action_press_time)


func get_move_direction() -> Vector2:
	return _joystick_output


func is_jump_held() -> bool:
	return _jump_touch != -1


func show_action_button() -> void:
	action_button_visible = true


func hide_action_button() -> void:
	action_button_visible = false
