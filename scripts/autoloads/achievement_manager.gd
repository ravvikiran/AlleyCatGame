extends Node
## AchievementManager - Tracks milestones, unlocks, and progression rewards (Autoload Singleton)
## Achievements persist across sessions and provide replayability motivation.

signal achievement_unlocked(achievement_id: String, data: Dictionary)
signal progress_updated(achievement_id: String, current: int, target: int)

# Achievement definitions
const ACHIEVEMENTS: Dictionary = {
	# --- Catch milestones ---
	"first_catch": {
		"name": "First Catch",
		"description": "Catch your first mouse",
		"icon": "🐭",
		"category": "catching",
		"target": 1,
		"stat": "total_mice_caught",
	},
	"mouse_hunter": {
		"name": "Mouse Hunter",
		"description": "Catch 25 mice total",
		"icon": "🎯",
		"category": "catching",
		"target": 25,
		"stat": "total_mice_caught",
	},
	"cat_supreme": {
		"name": "Cat Supreme",
		"description": "Catch 100 mice total",
		"icon": "👑",
		"category": "catching",
		"target": 100,
		"stat": "total_mice_caught",
	},
	"mouse_legend": {
		"name": "Mouse Legend",
		"description": "Catch 500 mice total",
		"icon": "🏆",
		"category": "catching",
		"target": 500,
		"stat": "total_mice_caught",
	},
	# --- Combo achievements ---
	"combo_starter": {
		"name": "Combo Starter",
		"description": "Get a 3x combo",
		"icon": "⚡",
		"category": "combo",
		"target": 3,
		"stat": "best_combo",
	},
	"combo_master": {
		"name": "Combo Master",
		"description": "Get a 5x combo",
		"icon": "🔥",
		"category": "combo",
		"target": 5,
		"stat": "best_combo",
	},
	"combo_king": {
		"name": "Combo King",
		"description": "Get a 10x combo",
		"icon": "💥",
		"category": "combo",
		"target": 10,
		"stat": "best_combo",
	},
	# --- Difficulty achievements ---
	"house_cat_rank": {
		"name": "House Cat",
		"description": "Reach House Cat difficulty",
		"icon": "🏠",
		"category": "progression",
		"target": 1,
		"stat": "highest_difficulty",
	},
	"tomcat_rank": {
		"name": "Tomcat",
		"description": "Reach Tomcat difficulty",
		"icon": "😼",
		"category": "progression",
		"target": 2,
		"stat": "highest_difficulty",
	},
	"alley_cat_rank": {
		"name": "Alley Cat",
		"description": "Reach Alley Cat difficulty",
		"icon": "🐱",
		"category": "progression",
		"target": 3,
		"stat": "highest_difficulty",
	},
	# --- Survival achievements ---
	"survivor": {
		"name": "Survivor",
		"description": "Complete a minigame without taking damage",
		"icon": "🛡️",
		"category": "survival",
		"target": 1,
		"stat": "flawless_rooms",
	},
	"untouchable": {
		"name": "Untouchable",
		"description": "Complete 5 minigames without damage",
		"icon": "✨",
		"category": "survival",
		"target": 5,
		"stat": "flawless_rooms",
	},
	# --- Love game achievements ---
	"first_love": {
		"name": "First Love",
		"description": "Complete the Love Game for the first time",
		"icon": "💕",
		"category": "love",
		"target": 1,
		"stat": "love_games_won",
	},
	"romantic": {
		"name": "Romantic",
		"description": "Win the Love Game 10 times",
		"icon": "💖",
		"category": "love",
		"target": 10,
		"stat": "love_games_won",
	},
	# --- Score achievements ---
	"score_1000": {
		"name": "Getting Started",
		"description": "Score 1,000 points in a single game",
		"icon": "⭐",
		"category": "score",
		"target": 1000,
		"stat": "high_score",
	},
	"score_5000": {
		"name": "Score Master",
		"description": "Score 5,000 points in a single game",
		"icon": "🌟",
		"category": "score",
		"target": 5000,
		"stat": "high_score",
	},
	"score_10000": {
		"name": "Legendary Score",
		"description": "Score 10,000 points in a single game",
		"icon": "💫",
		"category": "score",
		"target": 10000,
		"stat": "high_score",
	},
	# --- Play time achievements ---
	"dedicated": {
		"name": "Dedicated",
		"description": "Play 10 games total",
		"icon": "🎮",
		"category": "dedication",
		"target": 10,
		"stat": "total_games_played",
	},
	"veteran": {
		"name": "Veteran",
		"description": "Play 50 games total",
		"icon": "🎖️",
		"category": "dedication",
		"target": 50,
		"stat": "total_games_played",
	},
	# --- Daily streak achievements ---
	"daily_visitor": {
		"name": "Daily Visitor",
		"description": "Play 3 days in a row",
		"icon": "📅",
		"category": "streak",
		"target": 3,
		"stat": "daily_streak",
	},
	"week_warrior": {
		"name": "Week Warrior",
		"description": "Play 7 days in a row",
		"icon": "🗓️",
		"category": "streak",
		"target": 7,
		"stat": "daily_streak",
	},
	"month_master": {
		"name": "Month Master",
		"description": "Play 30 days in a row",
		"icon": "📆",
		"category": "streak",
		"target": 30,
		"stat": "daily_streak",
	},
	# --- Special achievements ---
	"speed_demon": {
		"name": "Speed Demon",
		"description": "Complete a minigame in under 30 seconds",
		"icon": "⏱️",
		"category": "special",
		"target": 1,
		"stat": "speed_completions",
	},
	"night_owl": {
		"name": "Night Owl",
		"description": "Play between midnight and 4 AM",
		"icon": "🦉",
		"category": "special",
		"target": 1,
		"stat": "night_plays",
	},
}

var _unlocked: Dictionary = {}  # achievement_id -> {unlocked_at: timestamp}
var _progress: Dictionary = {}  # stat -> current_value
var _pending_notifications: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_load_achievements")


func _load_achievements() -> void:
	var save_data: Dictionary = SaveManager.load_data()
	_unlocked = save_data.get("achievements_unlocked", {})
	_progress = save_data.get("achievement_progress", {})


# --- Public API ---

func check_stat(stat_name: String, value: int) -> void:
	## Update a stat and check if any achievements are unlocked.
	# Update progress tracking
	var prev_value: int = _progress.get(stat_name, 0)
	if value > prev_value:
		_progress[stat_name] = value

	# Check all achievements tied to this stat
	for id in ACHIEVEMENTS:
		if _unlocked.has(id):
			continue  # Already unlocked
		var ach: Dictionary = ACHIEVEMENTS[id]
		if ach.get("stat", "") != stat_name:
			continue
		var target: int = ach.get("target", 1)
		if value >= target:
			_unlock(id)
		else:
			progress_updated.emit(id, value, target)


func increment_stat(stat_name: String, amount: int = 1) -> void:
	## Increment a cumulative stat (mice caught, games played, etc.)
	var current: int = _progress.get(stat_name, 0)
	var new_value: int = current + amount
	_progress[stat_name] = new_value
	check_stat(stat_name, new_value)


func is_unlocked(achievement_id: String) -> bool:
	return _unlocked.has(achievement_id)


func get_unlocked_achievements() -> Array:
	var result: Array = []
	for id in _unlocked:
		if ACHIEVEMENTS.has(id):
			var ach: Dictionary = ACHIEVEMENTS[id].duplicate()
			ach["id"] = id
			ach["unlocked_at"] = _unlocked[id].get("unlocked_at", 0)
			result.append(ach)
	return result


func get_progress(stat_name: String) -> int:
	return _progress.get(stat_name, 0)


func get_total_unlocked() -> int:
	return _unlocked.size()


func get_total_achievements() -> int:
	return ACHIEVEMENTS.size()


func get_completion_percentage() -> float:
	if ACHIEVEMENTS.size() == 0:
		return 0.0
	return float(_unlocked.size()) / float(ACHIEVEMENTS.size()) * 100.0


func get_achievements_by_category(category: String) -> Array:
	var result: Array = []
	for id in ACHIEVEMENTS:
		if ACHIEVEMENTS[id].get("category", "") == category:
			var ach: Dictionary = ACHIEVEMENTS[id].duplicate()
			ach["id"] = id
			ach["unlocked"] = _unlocked.has(id)
			ach["current"] = _progress.get(ach.get("stat", ""), 0)
			result.append(ach)
	return result


func save_data() -> Dictionary:
	## Returns data to be merged into the save file.
	return {
		"achievements_unlocked": _unlocked,
		"achievement_progress": _progress,
	}


# --- Internal ---

func _unlock(achievement_id: String) -> void:
	if _unlocked.has(achievement_id):
		return

	_unlocked[achievement_id] = {
		"unlocked_at": Time.get_unix_time_from_system(),
	}

	var ach: Dictionary = ACHIEVEMENTS[achievement_id]
	achievement_unlocked.emit(achievement_id, ach)

	# Visual notification
	var display_text: String = "%s %s" % [ach.get("icon", "🏆"), ach.get("name", "Achievement")]
	ParticleEffects.spawn_achievement_banner(display_text)
	ScreenEffects.flash_color(Color(1, 0.85, 0), 0.15)

	# Haptic feedback
	HapticFeedback.success()

	# Save immediately
	SaveManager.save()
