extends Node
## ComboManager - Tracks consecutive catches/completions with time windows (Autoload Singleton)
## Higher combos grant score multipliers and trigger increasing visual/audio feedback.

signal combo_started(count: int)
signal combo_increased(count: int, multiplier: float)
signal combo_ended(final_count: int, total_bonus: int)
signal combo_milestone(count: int, name: String)

const COMBO_WINDOW: float = 4.0  # Seconds between catches to maintain combo
const MAX_COMBO_MULTIPLIER: float = 5.0
const COMBO_DECAY_WARNING: float = 1.5  # Seconds before expiry to warn player

# Multiplier curve: combo count -> multiplier
const MULTIPLIER_TABLE: Dictionary = {
	1: 1.0,
	2: 1.2,
	3: 1.5,
	4: 1.8,
	5: 2.0,
	6: 2.3,
	7: 2.6,
	8: 3.0,
	9: 3.5,
	10: 4.0,
}

# Milestones for special effects
const MILESTONES: Dictionary = {
	3: "Nice!",
	5: "Super!",
	7: "Amazing!",
	10: "INCREDIBLE!",
	15: "UNSTOPPABLE!",
	20: "LEGENDARY!",
}

var current_combo: int = 0
var current_multiplier: float = 1.0
var combo_timer: float = 0.0
var is_active: bool = false
var best_combo_this_session: int = 0
var total_combo_bonus: int = 0

# Track for statistics
var all_time_best_combo: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _process(delta: float) -> void:
	if not is_active:
		return

	combo_timer -= delta

	if combo_timer <= 0:
		_end_combo()


func register_catch(position: Vector2 = Vector2.ZERO) -> Dictionary:
	## Call this when the player catches something (mouse, fish, bird, etc.)
	## Returns {combo, multiplier, bonus_points} for the caller to use.
	current_combo += 1
	combo_timer = COMBO_WINDOW
	current_multiplier = _calculate_multiplier(current_combo)

	if current_combo == 1:
		is_active = true
		combo_started.emit(current_combo)
	else:
		combo_increased.emit(current_combo, current_multiplier)

	# Check milestones
	if MILESTONES.has(current_combo):
		combo_milestone.emit(current_combo, MILESTONES[current_combo])

	# Visual feedback
	if current_combo >= 2 and position != Vector2.ZERO:
		ParticleEffects.spawn_combo_text(position + Vector2(0, -50), current_combo)  # honours show_combo_effects itself
		if bool(SaveManager.get_setting("show_combo_effects")):
			ScreenEffects.combo_pulse(current_combo)

	# Calculate bonus
	var bonus: int = int((current_multiplier - 1.0) * 50)  # Extra points per combo level
	total_combo_bonus += bonus

	# Track best
	if current_combo > best_combo_this_session:
		best_combo_this_session = current_combo

	return {
		"combo": current_combo,
		"multiplier": current_multiplier,
		"bonus_points": bonus,
	}


func get_time_remaining() -> float:
	return combo_timer if is_active else 0.0


func get_time_fraction() -> float:
	## Returns 0-1 fraction of time remaining in combo window.
	if not is_active:
		return 0.0
	return clampf(combo_timer / COMBO_WINDOW, 0.0, 1.0)


func is_warning() -> bool:
	## Returns true if combo is about to expire.
	return is_active and combo_timer <= COMBO_DECAY_WARNING


func reset() -> void:
	## Reset for new game session.
	current_combo = 0
	current_multiplier = 1.0
	combo_timer = 0.0
	is_active = false
	best_combo_this_session = 0
	total_combo_bonus = 0


func _end_combo() -> void:
	var final_count: int = current_combo
	is_active = false
	combo_ended.emit(final_count, total_combo_bonus)
	current_combo = 0
	current_multiplier = 1.0
	total_combo_bonus = 0


func _calculate_multiplier(combo: int) -> float:
	if MULTIPLIER_TABLE.has(combo):
		return MULTIPLIER_TABLE[combo]
	elif combo > 10:
		return minf(4.0 + (combo - 10) * 0.2, MAX_COMBO_MULTIPLIER)
	return 1.0
