extends CanvasLayer
## TransitionManager - Smooth scene transitions with various effect types (Autoload Singleton)
## Provides fade, wipe, circle, and slide transitions between scenes.

signal transition_started(type: String)
signal transition_midpoint()  # Fired when screen is fully covered (good time to swap scenes)
signal transition_completed()

enum TransitionType {
	FADE_BLACK,
	FADE_WHITE,
	CIRCLE_CLOSE,
	SLIDE_LEFT,
	SLIDE_RIGHT,
	PIXELATE,
}

const DEFAULT_DURATION: float = 0.4

var _overlay: ColorRect
var _circle_overlay: Control
var _is_transitioning: bool = false
var _current_type: TransitionType = TransitionType.FADE_BLACK


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 99  # Above everything except debug

	# Full-screen color overlay for fades
	_overlay = ColorRect.new()
	_overlay.name = "TransitionOverlay"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.anchors_preset = Control.PRESET_FULL_RECT
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.color = Color(0, 0, 0, 0)
	_overlay.visible = false
	add_child(_overlay)

	# Circle transition overlay (custom draw)
	_circle_overlay = _CircleTransition.new()
	_circle_overlay.name = "CircleTransition"
	_circle_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_circle_overlay.anchors_preset = Control.PRESET_FULL_RECT
	_circle_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_circle_overlay.visible = false
	add_child(_circle_overlay)


# --- Public API ---

func transition_to_scene(scene_path: String, type: TransitionType = TransitionType.FADE_BLACK, duration: float = DEFAULT_DURATION) -> void:
	## Perform a full transition: out -> change scene -> in
	if _is_transitioning:
		return
	_is_transitioning = true
	# Reduce-motion: no sliding wipes, no iris, no full-screen white. A plain fade.
	if UITheme.reduce_motion():
		type = TransitionType.FADE_BLACK
	_current_type = type
	transition_started.emit(_get_type_name(type))

	# Start loading the destination on a worker thread NOW, while the fade covers
	# the screen, so the swap below doesn't stall the main thread on a cold load.
	var preloading: bool = ResourceLoader.load_threaded_request(scene_path) == OK

	# Transition out (cover screen)
	await _transition_out(type, duration)
	transition_midpoint.emit()

	# Change scene (uses the preloaded copy when available; falls back to a normal load)
	var packed: PackedScene = null
	if preloading:
		packed = ResourceLoader.load_threaded_get(scene_path) as PackedScene
	var err: Error
	if packed != null:
		err = get_tree().change_scene_to_packed(packed)
	else:
		err = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("TransitionManager: Failed to change scene to '%s'" % scene_path)

	# Wait a frame for the new scene to load
	await get_tree().process_frame
	await get_tree().process_frame

	# Transition in (reveal screen)
	await _transition_in(type, duration)

	_is_transitioning = false
	transition_completed.emit()


func fade_out(duration: float = DEFAULT_DURATION, color: Color = Color.BLACK) -> void:
	## Just fade out (cover the screen).
	_overlay.color = Color(color.r, color.g, color.b, 0)
	_overlay.visible = true
	var tween := create_tween()
	tween.tween_property(_overlay, "color:a", 1.0, duration)
	await tween.finished


func fade_in(duration: float = DEFAULT_DURATION) -> void:
	## Just fade in (reveal the screen).
	var tween := create_tween()
	tween.tween_property(_overlay, "color:a", 0.0, duration)
	await tween.finished
	_overlay.visible = false


func is_transitioning() -> bool:
	return _is_transitioning


# --- Internal ---

func _transition_out(type: TransitionType, duration: float) -> void:
	match type:
		TransitionType.FADE_BLACK:
			_overlay.color = Color(0, 0, 0, 0)
			_overlay.visible = true
			var tween := create_tween()
			tween.tween_property(_overlay, "color:a", 1.0, duration).set_ease(Tween.EASE_IN)
			await tween.finished

		TransitionType.FADE_WHITE:
			_overlay.color = Color(1, 1, 1, 0)
			_overlay.visible = true
			var tween := create_tween()
			tween.tween_property(_overlay, "color:a", 1.0, duration).set_ease(Tween.EASE_IN)
			await tween.finished

		TransitionType.CIRCLE_CLOSE:
			_circle_overlay.visible = true
			(_circle_overlay as _CircleTransition).animate_close(duration)
			await get_tree().create_timer(duration).timeout

		TransitionType.SLIDE_LEFT:
			_overlay.color = Color(0, 0, 0, 1)
			_overlay.visible = true
			_overlay.position.x = 1920
			var tween := create_tween()
			tween.tween_property(_overlay, "position:x", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await tween.finished

		TransitionType.SLIDE_RIGHT:
			_overlay.color = Color(0, 0, 0, 1)
			_overlay.visible = true
			_overlay.position.x = -1920
			var tween := create_tween()
			tween.tween_property(_overlay, "position:x", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await tween.finished

		_:
			await fade_out(duration)


func _transition_in(type: TransitionType, duration: float) -> void:
	match type:
		TransitionType.FADE_BLACK, TransitionType.FADE_WHITE:
			var tween := create_tween()
			tween.tween_property(_overlay, "color:a", 0.0, duration).set_ease(Tween.EASE_OUT)
			await tween.finished
			_overlay.visible = false

		TransitionType.CIRCLE_CLOSE:
			(_circle_overlay as _CircleTransition).animate_open(duration)
			await get_tree().create_timer(duration).timeout
			_circle_overlay.visible = false

		TransitionType.SLIDE_LEFT:
			var tween := create_tween()
			tween.tween_property(_overlay, "position:x", -1920.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			await tween.finished
			_overlay.visible = false
			_overlay.position.x = 0

		TransitionType.SLIDE_RIGHT:
			var tween := create_tween()
			tween.tween_property(_overlay, "position:x", 1920.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			await tween.finished
			_overlay.visible = false
			_overlay.position.x = 0

		_:
			await fade_in(duration)


func _get_type_name(type: TransitionType) -> String:
	match type:
		TransitionType.FADE_BLACK: return "fade_black"
		TransitionType.FADE_WHITE: return "fade_white"
		TransitionType.CIRCLE_CLOSE: return "circle_close"
		TransitionType.SLIDE_LEFT: return "slide_left"
		TransitionType.SLIDE_RIGHT: return "slide_right"
		TransitionType.PIXELATE: return "pixelate"
	return "unknown"


# --- Circle Transition Custom Control ---

class _CircleTransition extends Control:
	var _progress: float = 0.0  # 0 = fully open, 1 = fully closed
	var _animating: bool = false

	func _draw() -> void:
		if not _animating and _progress <= 0:
			return
		# Draw a black rect with a circular hole
		var screen_size := get_viewport_rect().size
		var center := screen_size / 2.0
		var max_radius: float = screen_size.length() / 2.0
		var radius: float = max_radius * (1.0 - _progress)

		# Fill with black
		draw_rect(Rect2(Vector2.ZERO, screen_size), Color.BLACK)
		# Cut out circle (draw transparent circle on top)
		if radius > 0:
			# Draw circle segments to "cut" the hole
			var point_count: int = 64
			var points := PackedVector2Array()
			for i in range(point_count + 1):
				var angle: float = (float(i) / float(point_count)) * TAU
				points.append(center + Vector2(cos(angle), sin(angle)) * radius)
			# Fill circle with the clear color behind
			draw_colored_polygon(points, get_viewport().get_camera_2d().get_screen_center_position() if false else Color(0, 0, 0, 0))

	func animate_close(duration: float) -> void:
		_animating = true
		_progress = 0.0
		var tween := create_tween()
		tween.tween_method(_set_progress, 0.0, 1.0, duration)
		tween.tween_callback(func(): _animating = false)

	func animate_open(duration: float) -> void:
		_animating = true
		_progress = 1.0
		var tween := create_tween()
		tween.tween_method(_set_progress, 1.0, 0.0, duration)
		tween.tween_callback(func(): _animating = false; _progress = 0.0)

	func _set_progress(value: float) -> void:
		_progress = value
		queue_redraw()
