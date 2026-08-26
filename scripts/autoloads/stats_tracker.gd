extends Node
## StatsTracker - Detailed gameplay analytics and statistics (Autoload Singleton)
## Tracks per-session and all-time statistics for player profile and analytics readiness.

signal stat_updated(stat_name: String, new_value: Variant)

# Session stats (reset each game)
var session: Dictionary = {}

# All-time persistent stats
var all_time: Dictionary = {}

const DEFAULT_ALL_TIME: Dictionary = {
	"total_play_time_seconds": 0,
	"total_games_played": 0,
	"total_mice_caught": 0,
	"total_rooms_completed": 0,
	"total_love_games_won": 0,
	"total_deaths": 0,
	"total_jumps": 0,
	"total_distance_traveled": 0.0,
	"best_combo": 0,
	"high_score": 0,
	"highest_difficulty": 0,
	"flawless_rooms": 0,
	"speed_completions": 0,
	"night_plays": 0,
	"love_games_won": 0,
	"deaths_by_dog": 0,
	"deaths_by_broom": 0,
	"deaths_by_spider": 0,
	"deaths_by_eel": 0,
	"deaths_by_cat": 0,
	"deaths_by_fall": 0,
	"rooms_cheese": 0,
	"rooms_vase": 0,
	"rooms_dogfood": 0,
	"rooms_fishbowl": 0,
	"rooms_birdcage": 0,
	"favorite_room": "",
	"daily_streak": 0,
	"longest_streak": 0,
}

const DEFAULT_SESSION: Dictionary = {
	"score": 0,
	"mice_caught": 0,
	"rooms_completed": 0,
	"love_games_won": 0,
	"deaths": 0,
	"best_combo": 0,
	"time_played": 0.0,
	"distance_traveled": 0.0,
	"jumps": 0,
	"damage_taken": 0,
	"flawless_rooms": 0,
	"fastest_room_time": INF,
}

var _session_start_time: float = 0.0
var _last_player_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_load_stats")
	reset_session()


func _process(delta: float) -> void:
	session["time_played"] += delta


func _load_stats() -> void:
	var save_data: Dictionary = SaveManager.load_data()
	all_time = save_data.get("stats_all_time", DEFAULT_ALL_TIME.duplicate(true))
	# Merge with defaults for forward compatibility
	for key in DEFAULT_ALL_TIME:
		if not all_time.has(key):
			all_time[key] = DEFAULT_ALL_TIME[key]


# --- Public API ---

func reset_session() -> void:
	session = DEFAULT_SESSION.duplicate(true)
	_session_start_time = Time.get_ticks_msec() / 1000.0


func end_session() -> void:
	## Called at game over. Merges session stats into all-time.
	all_time["total_play_time_seconds"] += int(session["time_played"])
	all_time["total_games_played"] += 1
	all_time["total_mice_caught"] += session["mice_caught"]
	all_time["total_rooms_completed"] += session["rooms_completed"]
	all_time["total_love_games_won"] += session["love_games_won"]
	all_time["total_deaths"] += session["deaths"]
	all_time["total_jumps"] += session["jumps"]
	all_time["total_distance_traveled"] += session["distance_traveled"]

	if session["best_combo"] > all_time["best_combo"]:
		all_time["best_combo"] = session["best_combo"]

	# Update favourite room
	_update_favorite_room()

	stat_updated.emit("session_ended", session)


# --- Tracking Methods ---

func track_mouse_caught() -> void:
	session["mice_caught"] += 1
	AchievementManager.check_stat("total_mice_caught", all_time["total_mice_caught"] + session["mice_caught"])
	DailyChallenge.report_mice_caught()


func track_room_completed(room_name: String, time_seconds: float, was_flawless: bool) -> void:
	session["rooms_completed"] += 1

	# Track per-room stats
	var room_key: String = "rooms_" + room_name.to_lower().replace("_room", "")
	if all_time.has(room_key):
		all_time[room_key] += 1

	# Fastest room
	if time_seconds < session["fastest_room_time"]:
		session["fastest_room_time"] = time_seconds

	if time_seconds < 30.0:
		all_time["speed_completions"] = all_time.get("speed_completions", 0) + 1
		AchievementManager.check_stat("speed_completions", all_time["speed_completions"])

	DailyChallenge.report_room_time(time_seconds)
	DailyChallenge.report_room_survived()

	if was_flawless:
		session["flawless_rooms"] += 1
		all_time["flawless_rooms"] = all_time.get("flawless_rooms", 0) + 1
		AchievementManager.check_stat("flawless_rooms", all_time["flawless_rooms"])
		DailyChallenge.report_flawless_room()


func track_love_game_won() -> void:
	session["love_games_won"] += 1
	all_time["love_games_won"] = all_time.get("love_games_won", 0) + 1
	AchievementManager.check_stat("love_games_won", all_time["love_games_won"])
	DailyChallenge.report_love_win()


func track_death(cause: String = "unknown") -> void:
	session["deaths"] += 1
	var key: String = "deaths_by_" + cause.to_lower()
	if all_time.has(key):
		all_time[key] += 1
	DailyChallenge.report_death()


func track_combo(combo: int) -> void:
	if combo > session["best_combo"]:
		session["best_combo"] = combo
	DailyChallenge.report_combo(combo)
	AchievementManager.check_stat("best_combo", combo)


func track_jump() -> void:
	session["jumps"] += 1


func track_damage() -> void:
	session["damage_taken"] += 1


func track_distance(distance: float) -> void:
	session["distance_traveled"] += distance


func track_difficulty(tier: int) -> void:
	if tier > all_time.get("highest_difficulty", 0):
		all_time["highest_difficulty"] = tier
		AchievementManager.check_stat("highest_difficulty", tier)


func track_score(score: int) -> void:
	session["score"] = score
	if score > all_time.get("high_score", 0):
		all_time["high_score"] = score
		AchievementManager.check_stat("high_score", score)


# --- Getters ---

func get_session_stats() -> Dictionary:
	return session.duplicate()


func get_all_time_stats() -> Dictionary:
	return all_time.duplicate()


func get_formatted_play_time() -> String:
	var seconds: int = all_time.get("total_play_time_seconds", 0) + int(session["time_played"])
	var hours: int = seconds / 3600
	var minutes: int = (seconds % 3600) / 60
	if hours > 0:
		return "%dh %dm" % [hours, minutes]
	return "%dm" % minutes


func save_data() -> Dictionary:
	return {
		"stats_all_time": all_time,
	}


# --- Internal ---

func _update_favorite_room() -> void:
	var rooms: Dictionary = {
		"cheese": all_time.get("rooms_cheese", 0),
		"vase": all_time.get("rooms_vase", 0),
		"dogfood": all_time.get("rooms_dogfood", 0),
		"fishbowl": all_time.get("rooms_fishbowl", 0),
		"birdcage": all_time.get("rooms_birdcage", 0),
	}
	var best_room: String = ""
	var best_count: int = 0
	for room in rooms:
		if rooms[room] > best_count:
			best_count = rooms[room]
			best_room = room
	all_time["favorite_room"] = best_room
