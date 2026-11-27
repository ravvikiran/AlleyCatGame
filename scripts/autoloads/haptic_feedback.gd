extends Node
## HapticFeedback - Mobile vibration patterns for game feedback (Autoload Singleton)
## Provides contextual haptic responses that enhance the tactile game experience.
## Falls back gracefully on platforms without vibration support.

var _enabled: bool = true
var _is_mobile: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_is_mobile = OS.has_feature("android") or OS.has_feature("ios")
	# Only on mobile, and only if the saved "haptic_enabled" setting allows it
	# (it defaults to true, so behaviour is unchanged until a player turns it off).
	_enabled = _is_mobile and bool(SaveManager.get_setting("haptic_enabled"))


# --- Public API ---

func light() -> void:
	## Light tap - for UI interactions, collecting items.
	if not _enabled:
		return
	Input.vibrate_handheld(20)


func medium() -> void:
	## Medium tap - for jumps, catching mice.
	if not _enabled:
		return
	Input.vibrate_handheld(40)


func heavy() -> void:
	## Heavy tap - for taking damage, landing hard.
	if not _enabled:
		return
	Input.vibrate_handheld(80)


func success() -> void:
	## Double tap pattern - for achievements, level ups, combo milestones.
	if not _enabled:
		return
	Input.vibrate_handheld(30)
	get_tree().create_timer(0.1).timeout.connect(func(): Input.vibrate_handheld(60))


func death() -> void:
	## Long buzz - for dying.
	if not _enabled:
		return
	Input.vibrate_handheld(200)


func combo_tap(level: int) -> void:
	## Increasing intensity with combo level.
	if not _enabled:
		return
	var duration: int = clampi(15 + level * 5, 15, 100)
	Input.vibrate_handheld(duration)


func error() -> void:
	## Quick double buzz for errors/wrong actions.
	if not _enabled:
		return
	Input.vibrate_handheld(50)
	get_tree().create_timer(0.08).timeout.connect(func(): Input.vibrate_handheld(50))


# --- Settings ---

func set_enabled(enabled: bool) -> void:
	_enabled = enabled and _is_mobile


func is_enabled() -> bool:
	return _enabled
