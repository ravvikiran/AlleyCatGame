extends CanvasLayer
## ScreenEffects - Game juice manager (Autoload Singleton)
## Provides screen shake, white flash, freeze frames, slow-motion,
## chromatic aberration pulse, and vignette effects for impactful moments.

signal shake_started()
signal shake_ended()
signal freeze_ended()

const SHAKE_DECAY_RATE: float = 5.0
const MAX_SHAKE_OFFSET: float = 20.0

var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_timer: float = 0.0
var _is_shaking: bool = false

var _flash_rect: ColorRect
var _vignette_rect: ColorRect
var _freeze_end_msec: int = 0
var _is_frozen: bool = false
var _last_flash_msec: int = -100000     # white / colour flash overlay
var _last_vignette_msec: int = -100000  # red damage vignette overlay
var _slow_mo_tween: Tween

# Camera reference (found dynamically)
var _camera: Camera2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100  # Always on top

	# Create flash overlay
	_flash_rect = ColorRect.new()
	_flash_rect.name = "FlashOverlay"
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.anchors_preset = Control.PRESET_FULL_RECT
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_flash_rect)

	# Create vignette overlay for damage
	_vignette_rect = ColorRect.new()
	_vignette_rect.name = "VignetteOverlay"
	_vignette_rect.color = Color(0.8, 0, 0, 0)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_rect.anchors_preset = Control.PRESET_FULL_RECT
	_vignette_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_vignette_rect)


func _process(delta: float) -> void:
	# Handle freeze frame
	if _is_frozen:
		# Measured in REAL time: while time_scale is 0, `delta` is 0 too, so a
		# delta-based countdown would never finish and the game would stay frozen.
		if Time.get_ticks_msec() >= _freeze_end_msec:
			_is_frozen = false
			Engine.time_scale = 1.0
			freeze_ended.emit()

	# Handle screen shake
	if _is_shaking:
		_shake_timer -= delta
		if _shake_timer <= 0:
			_is_shaking = false
			_shake_intensity = 0.0
			_apply_shake_offset(Vector2.ZERO)
			shake_ended.emit()
		else:
			var decay: float = _shake_timer / _shake_duration
			var offset := Vector2(
				randf_range(-1, 1) * _shake_intensity * decay,
				randf_range(-1, 1) * _shake_intensity * decay
			)
			_apply_shake_offset(offset)


# --- Accessibility ---

func _shake_allowed() -> bool:
	## Screen shake is a vestibular trigger; suppress it under reduce_motion
	## or when the player disabled shake explicitly.
	if not SaveManager.get_setting("screen_shake_enabled"):
		return false
	if SaveManager.get_setting("reduce_motion"):
		return false
	return true


func _flash_allowed() -> bool:
	## Full-screen flashes are a photosensitivity trigger; suppress under reduce_motion.
	return not SaveManager.get_setting("reduce_motion")


func _flash_rate_ok(last_msec: int) -> bool:
	## Even with reduce-motion off, never flash more than 3 times a second (WCAG
	## 2.3.1). Rapid combo catches used to flash on every single catch.
	return Time.get_ticks_msec() - last_msec >= UITheme.FLASH_MIN_GAP_MSEC


# --- Public API ---

func shake(intensity: float = 8.0, duration: float = 0.3) -> void:
	## Shake the screen. Great for hits, explosions, landing hard.
	if not _shake_allowed():
		return
	_shake_intensity = clampf(intensity, 0.0, MAX_SHAKE_OFFSET)
	_shake_duration = duration
	_shake_timer = duration
	_is_shaking = true
	shake_started.emit()


func shake_small() -> void:
	## Minor shake for light impacts (landing, broom push).
	shake(4.0, 0.15)


func shake_medium() -> void:
	## Medium shake for taking damage.
	shake(10.0, 0.3)


func shake_heavy() -> void:
	## Heavy shake for death or big events.
	shake(16.0, 0.5)


func flash_white(duration: float = 0.1) -> void:
	## Brief white flash for catches, achievements, power-ups.
	if not _flash_rect or not _flash_allowed() or not _flash_rate_ok(_last_flash_msec):
		return
	_last_flash_msec = Time.get_ticks_msec()
	_flash_rect.color = Color(1, 1, 1, 0.7)
	var tween := create_tween()
	tween.tween_property(_flash_rect, "color:a", 0.0, duration)


func flash_color(color: Color, duration: float = 0.15) -> void:
	## Flash a specific color (gold for combos, red for damage).
	if not _flash_rect or not _flash_allowed() or not _flash_rate_ok(_last_flash_msec):
		return
	_last_flash_msec = Time.get_ticks_msec()
	_flash_rect.color = Color(color.r, color.g, color.b, 0.5)
	var tween := create_tween()
	tween.tween_property(_flash_rect, "color:a", 0.0, duration)


func damage_vignette(duration: float = 0.4) -> void:
	## Red vignette pulse when taking damage.
	if not _vignette_rect or not _flash_allowed() or not _flash_rate_ok(_last_vignette_msec):
		return
	_last_vignette_msec = Time.get_ticks_msec()
	_vignette_rect.color = Color(0.8, 0.0, 0.0, 0.4)
	var tween := create_tween()
	tween.tween_property(_vignette_rect, "color:a", 0.0, duration).set_ease(Tween.EASE_OUT)


func death_flash() -> void:
	## Dramatic death effect: heavy shake + red flash + slow-mo.
	shake_heavy()
	flash_color(Color(0.9, 0.1, 0.1), 0.3)
	damage_vignette(0.8)
	freeze_frame(0.08)


func freeze_frame(duration: float = 0.05) -> void:
	## Briefly stop time for impact emphasis (hitstop).
	if _is_frozen:
		return
	_is_frozen = true
	_freeze_end_msec = Time.get_ticks_msec() + int(duration * 1000.0)
	Engine.time_scale = 0.0


func slow_motion(time_scale: float = 0.3, duration: float = 1.0) -> void:
	## Smooth slow-motion effect with ramp back to normal.
	if _slow_mo_tween:
		_slow_mo_tween.kill()
	Engine.time_scale = time_scale
	_slow_mo_tween = create_tween()
	_slow_mo_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_slow_mo_tween.tween_property(Engine, "time_scale", 1.0, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func catch_effect() -> void:
	## Satisfying effect when catching a mouse or completing an objective.
	flash_white(0.08)
	freeze_frame(0.04)
	shake_small()


func level_up_effect() -> void:
	## Celebratory effect for completing a minigame or advancing difficulty.
	flash_color(Color(1.0, 0.85, 0.0), 0.2)  # Gold flash
	shake_medium()
	slow_motion(0.5, 0.8)


func combo_pulse(combo_level: int) -> void:
	## Increasing intensity pulse for combos.
	var intensity: float = clampf(float(combo_level) * 2.0, 2.0, 12.0)
	shake(intensity, 0.1)
	var gold := Color(1.0, 0.85, 0.0)
	flash_color(gold.lerp(Color(1.0, 0.3, 0.0), clampf(float(combo_level) / 10.0, 0.0, 1.0)), 0.08)


# --- Internal ---

func _apply_shake_offset(offset: Vector2) -> void:
	_camera = _find_camera()
	if _camera:
		_camera.offset = offset


func _find_camera() -> Camera2D:
	## Find active camera in the scene tree.
	var viewport := get_viewport()
	if not viewport:
		return null
	var cam_2d = viewport.get_camera_2d()
	if cam_2d:
		return cam_2d
	return null
