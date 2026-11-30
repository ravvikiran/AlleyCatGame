extends Node
## SaveManager - Local persistence using JSON (Autoload Singleton)
## Stores high scores, settings, play statistics, achievements, daily challenges, and progression.

const SAVE_PATH: String = "user://midnight_prowl_save.json"
const SAVE_VERSION: int = 2  # Increment when adding breaking changes

const DEFAULT_DATA: Dictionary = {
	"save_version": 2,
	"high_score": 0,
	"highest_difficulty": 0,
	"total_games_played": 0,
	"settings": {
		"music_volume": 0.8,
		"sfx_volume": 1.0,
		"joystick_opacity": 0.6,
		"haptic_enabled": true,
		"screen_shake_enabled": true,
		"show_combo_effects": true,
		"show_particles": true,
		"reduce_motion": false,
	},
	# Achievement system
	"achievements_unlocked": {},
	"achievement_progress": {},
	# Daily challenge / streak
	"daily_streak": 0,
	"last_play_date": "",
	"daily_completed_today": false,
	"daily_completed_date": "",
	# All-time stats
	"stats_all_time": {},
}

const BACKUP_PATH: String = "user://midnight_prowl_save.json.bak"
const CORRUPT_PATH: String = "user://midnight_prowl_save.json.corrupt"

## What the player should be told after the last load. Read once with consume_load_notice().
enum LoadNotice { NONE, RESTORED_BACKUP, RESET }

var _cached_data: Dictionary = {}
var _games_played_incremented: bool = false
var _load_notice: int = LoadNotice.NONE


func _ready() -> void:
	_cached_data = _load_with_recovery(true)


func consume_load_notice() -> int:
	## Returns the pending notice once, then clears it, so a screen shows it one time.
	var notice: int = _load_notice
	_load_notice = LoadNotice.NONE
	return notice


func write_text_atomic(path: String, text: String, keep_backup: bool = false) -> bool:
	## Writes to a temp file, checks what actually reached storage, and only then
	## swaps it over the real file. A kill or a full disk mid-write used to leave a
	## truncated save that the next launch silently replaced with defaults.
	var temp_path: String = path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: cannot open %s for writing (error %d)." % [temp_path, FileAccess.get_open_error()])
		return false
	file.store_string(text)
	file.close()

	if FileAccess.get_file_as_string(temp_path) != text:
		push_error("SaveManager: %s did not verify after writing (storage full?)." % temp_path)
		DirAccess.remove_absolute(temp_path)
		return false

	# Keep the previous good copy, but never replace a good backup with a bad file.
	if keep_backup and FileAccess.file_exists(path) and _read_json_file(path) != null:
		DirAccess.copy_absolute(path, path + ".bak")

	var err: Error = DirAccess.rename_absolute(temp_path, path)
	if err != OK:
		push_error("SaveManager: could not move %s into place (error %d)." % [temp_path, err])
		return false
	return true


func save() -> bool:
	## Returns true when the save reached storage.
	# Update cached data with current game state
	_cached_data["save_version"] = SAVE_VERSION
	if is_instance_valid(ScoreManager):
		_cached_data["high_score"] = ScoreManager.get_high_score()
	if is_instance_valid(DifficultyManager):
		_cached_data["highest_difficulty"] = int(DifficultyManager.current_tier)

	# Merge in data from new systems
	if Engine.has_singleton("AchievementManager") or get_node_or_null("/root/AchievementManager"):
		var ach_data: Dictionary = AchievementManager.save_data()
		for key in ach_data:
			_cached_data[key] = ach_data[key]

	if Engine.has_singleton("DailyChallenge") or get_node_or_null("/root/DailyChallenge"):
		var daily_data: Dictionary = DailyChallenge.save_data()
		for key in daily_data:
			_cached_data[key] = daily_data[key]

	if Engine.has_singleton("StatsTracker") or get_node_or_null("/root/StatsTracker"):
		var stats_data: Dictionary = StatsTracker.save_data()
		for key in stats_data:
			_cached_data[key] = stats_data[key]

	var json_string: String = JSON.stringify(_cached_data, "\t")
	return write_text_atomic(SAVE_PATH, json_string, true)


func increment_games_played() -> void:
	## Call this once when a new game session starts.
	if not _games_played_incremented:
		_cached_data["total_games_played"] = _cached_data.get("total_games_played", 0) + 1
		_games_played_incremented = true


func reset_session_flags() -> void:
	_games_played_incremented = false


func load_data() -> Dictionary:
	## Read-only view of the save for other managers. They each call this in their own
	## _ready, so it must NOT record notices or touch files; only _ready() does that.
	return _load_with_recovery(false)


func _load_with_recovery(announce: bool) -> Dictionary:
	if announce:
		_load_notice = LoadNotice.NONE

	if not FileAccess.file_exists(SAVE_PATH):
		# A first launch has nothing to restore. But if the main file vanished while a
		# backup exists (an interrupted swap), use the backup.
		var orphan_backup: Variant = _read_json_file(BACKUP_PATH) if FileAccess.file_exists(BACKUP_PATH) else null
		if orphan_backup != null:
			if announce:
				_load_notice = LoadNotice.RESTORED_BACKUP
			return _with_defaults(orphan_backup)
		return DEFAULT_DATA.duplicate(true)

	var data: Variant = _read_json_file(SAVE_PATH)
	if data != null:
		return _with_defaults(data)

	# The save exists but can't be read. Keep it aside (it may be recoverable by hand),
	# then try the last good backup before giving up.
	if announce:
		push_warning("SaveManager: %s is unreadable; keeping a copy at %s." % [SAVE_PATH, CORRUPT_PATH])
		DirAccess.copy_absolute(SAVE_PATH, CORRUPT_PATH)
	var backup: Variant = _read_json_file(BACKUP_PATH) if FileAccess.file_exists(BACKUP_PATH) else null
	if backup != null:
		if announce:
			_load_notice = LoadNotice.RESTORED_BACKUP
		return _with_defaults(backup)
	if announce:
		_load_notice = LoadNotice.RESET
	return DEFAULT_DATA.duplicate(true)


func _read_json_file(path: String) -> Variant:
	## Returns the parsed Dictionary, or null if the file is missing, empty, cut off,
	## or isn't a JSON object.
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	var data: Variant = json.get_data()
	return data if data is Dictionary else null


func _with_defaults(data: Dictionary) -> Dictionary:
	## Fill gaps from older saves with defaults.
	var merged: Dictionary = DEFAULT_DATA.duplicate(true)
	_merge_dict(merged, data)
	return merged


func get_setting(key: String) -> Variant:
	var settings: Dictionary = _cached_data.get("settings", {})
	var default_settings: Dictionary = DEFAULT_DATA.get("settings", {})
	return settings.get(key, default_settings.get(key, false))


func set_setting(key: String, value: Variant) -> void:
	if not _cached_data.has("settings"):
		_cached_data["settings"] = {}
	_cached_data["settings"][key] = value


func reset() -> void:
	_cached_data = DEFAULT_DATA.duplicate(true)
	save()


func _merge_dict(base: Dictionary, override: Dictionary) -> void:
	for key in override:
		var value: Variant = override[key]
		if value == null:
			continue
		if base.has(key):
			var expected: Variant = base[key]
			if expected is Dictionary:
				# Only merge real objects. A hand-edited "settings": 5 used to replace the
				# whole settings dictionary and crash every get_setting() call.
				if value is Dictionary:
					_merge_dict(expected, value)
				continue
			if not _same_kind(expected, value):
				continue  # wrong type for this key: keep the default
		base[key] = value


func _same_kind(a: Variant, b: Variant) -> bool:
	# JSON has one number type, so int defaults legitimately arrive as floats.
	var a_is_number: bool = a is int or a is float
	var b_is_number: bool = b is int or b is float
	if a_is_number and b_is_number:
		return true
	return typeof(a) == typeof(b)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		save()
