extends Node
## DailyChallenge - Generates unique daily challenges with bonus rewards (Autoload Singleton)
## Uses date-based seeding for deterministic challenge generation.
## Tracks daily play streaks for retention.

signal challenge_completed(challenge: Dictionary, reward: int)
signal streak_updated(new_streak: int)
signal new_day_detected()

# Challenge types
enum ChallengeType {
	CATCH_MICE,        # Catch N mice in a single session
	COMBO_REACH,       # Reach a combo of N
	FLAWLESS_ROOM,     # Complete a room without damage
	SPEED_RUN,         # Complete a room in under N seconds
	SCORE_TARGET,      # Reach a score of N
	NO_DEATH_RUN,      # Survive N rooms without dying
	LOVE_GAME_WIN,     # Win the love game
}

const CHALLENGE_TEMPLATES: Array = [
	{
		"type": ChallengeType.CATCH_MICE,
		"name_template": "Catch %d mice",
		"description": "Show those mice who's boss!",
		"icon": "🐭",
		"min_target": 5,
		"max_target": 15,
		"base_reward": 200,
	},
	{
		"type": ChallengeType.COMBO_REACH,
		"name_template": "Reach a %dx combo",
		"description": "Keep the catches coming!",
		"icon": "⚡",
		"min_target": 3,
		"max_target": 8,
		"base_reward": 300,
	},
	{
		"type": ChallengeType.FLAWLESS_ROOM,
		"name_template": "Flawless completion",
		"description": "Complete a minigame without taking damage",
		"icon": "🛡️",
		"min_target": 1,
		"max_target": 1,
		"base_reward": 500,
	},
	{
		"type": ChallengeType.SPEED_RUN,
		"name_template": "Speed Run (under %ds)",
		"description": "Finish a room fast!",
		"icon": "⏱️",
		"min_target": 45,
		"max_target": 90,
		"base_reward": 400,
	},
	{
		"type": ChallengeType.SCORE_TARGET,
		"name_template": "Score %d points",
		"description": "Rack up those points!",
		"icon": "⭐",
		"min_target": 1000,
		"max_target": 5000,
		"base_reward": 250,
	},
	{
		"type": ChallengeType.NO_DEATH_RUN,
		"name_template": "Survive %d rooms",
		"description": "Don't lose a life!",
		"icon": "💪",
		"min_target": 2,
		"max_target": 5,
		"base_reward": 350,
	},
	{
		"type": ChallengeType.LOVE_GAME_WIN,
		"name_template": "Win Felicia's heart",
		"description": "Complete the Love Game",
		"icon": "💕",
		"min_target": 1,
		"max_target": 1,
		"base_reward": 400,
	},
]

var today_challenge: Dictionary = {}
var is_completed_today: bool = false
var daily_streak: int = 0
var last_play_date: String = ""

# Tracking vars for today's challenge progress
var _session_mice_caught: int = 0
var _session_best_combo: int = 0
var _session_flawless_rooms: int = 0
var _session_fastest_room: float = INF
var _session_rooms_without_death: int = 0
var _session_love_wins: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_initialize")


func _initialize() -> void:
	_load_data()
	_check_new_day()
	_generate_today_challenge()


# --- Public API ---

func get_today_challenge() -> Dictionary:
	return today_challenge


func get_challenge_progress() -> Dictionary:
	## Returns current progress toward today's challenge.
	if today_challenge.is_empty():
		return {"current": 0, "target": 1, "fraction": 0.0}

	var current: int = _get_current_progress()
	var target: int = today_challenge.get("target", 1)
	return {
		"current": current,
		"target": target,
		"fraction": clampf(float(current) / float(target), 0.0, 1.0),
		"completed": is_completed_today,
	}


func get_streak() -> int:
	return daily_streak


func report_mice_caught(count: int = 1) -> void:
	_session_mice_caught += count
	_check_completion()


func report_combo(combo: int) -> void:
	if combo > _session_best_combo:
		_session_best_combo = combo
		_check_completion()


func report_flawless_room() -> void:
	_session_flawless_rooms += 1
	_check_completion()


func report_room_time(seconds: float) -> void:
	if seconds < _session_fastest_room:
		_session_fastest_room = seconds
		_check_completion()


func report_room_survived() -> void:
	_session_rooms_without_death += 1
	_check_completion()


func report_death() -> void:
	_session_rooms_without_death = 0
	_check_completion()


func report_love_win() -> void:
	_session_love_wins += 1
	_check_completion()


func reset_session() -> void:
	_session_mice_caught = 0
	_session_best_combo = 0
	_session_flawless_rooms = 0
	_session_fastest_room = INF
	_session_rooms_without_death = 0
	_session_love_wins = 0


func save_data() -> Dictionary:
	return {
		"daily_streak": daily_streak,
		"last_play_date": last_play_date,
		"daily_completed_today": is_completed_today,
		"daily_completed_date": _get_today_string() if is_completed_today else "",
	}


# --- Internal ---

func _check_new_day() -> void:
	var today: String = _get_today_string()
	if last_play_date == "":
		# First ever play
		daily_streak = 1
		last_play_date = today
		streak_updated.emit(daily_streak)
		return

	if today == last_play_date:
		return  # Same day, no update needed

	# Check if yesterday
	var yesterday: String = _get_yesterday_string()
	if last_play_date == yesterday:
		daily_streak += 1
		streak_updated.emit(daily_streak)
	else:
		# Streak broken
		daily_streak = 1
		streak_updated.emit(daily_streak)

	last_play_date = today
	is_completed_today = false
	new_day_detected.emit()

	# Check night owl achievement
	var hour: int = Time.get_datetime_dict_from_system()["hour"]
	if hour >= 0 and hour < 4:
		AchievementManager.increment_stat("night_plays")

	# Track streak achievements
	AchievementManager.check_stat("daily_streak", daily_streak)


func _generate_today_challenge() -> void:
	## Deterministically generate today's challenge from the date.
	var today: String = _get_today_string()
	var seed_value: int = today.hash()

	# Use seed to pick challenge type and target
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	var template_idx: int = rng.randi_range(0, CHALLENGE_TEMPLATES.size() - 1)
	var template: Dictionary = CHALLENGE_TEMPLATES[template_idx]

	var target: int = rng.randi_range(template["min_target"], template["max_target"])

	today_challenge = {
		"type": template["type"],
		"name": template["name_template"] % target if "%d" in template["name_template"] else template["name_template"],
		"description": template["description"],
		"icon": template["icon"],
		"target": target,
		"reward": template["base_reward"] + (target * 10),
		"date": today,
	}


func _get_current_progress() -> int:
	if today_challenge.is_empty():
		return 0

	match today_challenge.get("type", -1):
		ChallengeType.CATCH_MICE:
			return _session_mice_caught
		ChallengeType.COMBO_REACH:
			return _session_best_combo
		ChallengeType.FLAWLESS_ROOM:
			return _session_flawless_rooms
		ChallengeType.SPEED_RUN:
			# For speed runs, we check if fastest < target
			if _session_fastest_room <= today_challenge.get("target", 999):
				return 1
			return 0
		ChallengeType.SCORE_TARGET:
			return ScoreManager.get_score() if is_instance_valid(ScoreManager) else 0
		ChallengeType.NO_DEATH_RUN:
			return _session_rooms_without_death
		ChallengeType.LOVE_GAME_WIN:
			return _session_love_wins
	return 0


func _check_completion() -> void:
	if is_completed_today:
		return
	if today_challenge.is_empty():
		return

	var current: int = _get_current_progress()
	var target: int = today_challenge.get("target", 1)

	if current >= target:
		is_completed_today = true
		var reward: int = today_challenge.get("reward", 100)
		# Apply streak bonus
		var streak_bonus: float = 1.0 + (daily_streak - 1) * 0.1  # 10% per day of streak
		reward = int(reward * streak_bonus)

		challenge_completed.emit(today_challenge, reward)
		ScoreManager.award_points(ScoreManager.ScoreEvent.TIME_BONUS, reward)

		# Visual celebration
		ScreenEffects.level_up_effect()
		ParticleEffects.spawn_achievement_banner(
			"%s Daily Challenge Complete! +%d pts" % [today_challenge.get("icon", "🎯"), reward]
		)
		HapticFeedback.success()
		SaveManager.save()


func _load_data() -> void:
	var save_data_dict: Dictionary = SaveManager.load_data()
	daily_streak = save_data_dict.get("daily_streak", 0)
	last_play_date = save_data_dict.get("last_play_date", "")
	var completed_date: String = save_data_dict.get("daily_completed_date", "")
	is_completed_today = (completed_date == _get_today_string())


func _get_today_string() -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d" % [dt["year"], dt["month"], dt["day"]]


func _get_yesterday_string() -> String:
	var unix: int = int(Time.get_unix_time_from_system()) - 86400
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(unix)
	return "%04d-%02d-%02d" % [dt["year"], dt["month"], dt["day"]]
