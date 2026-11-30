extends Node
## LeaderboardManager - Local leaderboard with player identifiers and share functionality.
## Stores scores in a local JSON file with player name/email as unique identifier.
## Supports exporting/sharing scores via Android share intent.

signal leaderboard_updated()
signal player_registered(player_id: String)

const LEADERBOARD_PATH: String = "user://leaderboard.json"
const MAX_ENTRIES: int = 100  # Max leaderboard entries stored

var _leaderboard: Array = []  # Array of {player_id, name, score, difficulty, date}
var _current_player_id: String = ""
var _current_player_name: String = ""

## True when a leaderboard file existed but could not be read, so the screen can say
## so instead of showing a misleading "the board is empty".
var load_failed: bool = false

## What each result of share_score() should tell the player.
const SHARE_MESSAGES: Dictionary = {
	"clipboard": "Score copied to clipboard",
	"share_sheet": "Opening share options...",
	"email": "Opening your email app...",
	"clipboard_fallback": "No email app found, so the score was copied instead",
}


func _ready() -> void:
	_load_leaderboard()
	# The profile is independent of the leaderboard file. It used to be loaded only at
	# the end of _load_leaderboard(), which returns early on a first run with no scores,
	# so a registered player was forgotten on every restart until their first score.
	_load_player_profile()


# --- Player Registration ---

func register_player(name: String, email: String = "") -> void:
	## Register a player with a display name and optional email as unique ID.
	## If email is empty, uses name as the identifier.
	_current_player_name = name.strip_edges()
	_current_player_id = email.strip_edges() if email != "" else _current_player_name.to_lower()
	player_registered.emit(_current_player_id)
	_save_player_profile()


func is_player_registered() -> bool:
	return _current_player_id != ""


func get_current_player_name() -> String:
	return _current_player_name


func get_current_player_id() -> String:
	return _current_player_id


# --- Score Submission ---

func submit_score(score: int) -> Dictionary:
	## Submit a score for the current player. Returns the entry and rank.
	if _current_player_id == "":
		push_warning("LeaderboardManager: No player registered. Score not submitted.")
		return {}

	var entry: Dictionary = {
		"player_id": _current_player_id,
		"name": _current_player_name,
		"score": score,
		"difficulty": DifficultyManager.get_tier_name(),
		"date": _get_date_string(),
		"timestamp": Time.get_unix_time_from_system(),
	}

	# Check if this player already has an entry
	var existing_index: int = _find_player_entry(_current_player_id)
	if existing_index >= 0:
		# Only update if new score is higher
		if score > _leaderboard[existing_index]["score"]:
			_leaderboard[existing_index] = entry
		else:
			# Still return the existing entry info
			return {"entry": _leaderboard[existing_index], "rank": existing_index + 1, "is_new_best": false}
	else:
		_leaderboard.append(entry)

	# Sort by score descending
	_leaderboard.sort_custom(_sort_by_score)

	# Trim to max entries
	if _leaderboard.size() > MAX_ENTRIES:
		_leaderboard.resize(MAX_ENTRIES)

	_save_leaderboard()
	leaderboard_updated.emit()

	var rank: int = _find_player_entry(_current_player_id) + 1
	return {"entry": entry, "rank": rank, "is_new_best": true}


# --- Leaderboard Queries ---

func get_top_scores(count: int = 10) -> Array:
	## Returns the top N scores from the leaderboard.
	var result: Array = []
	for i in range(mini(count, _leaderboard.size())):
		result.append(_leaderboard[i])
	return result


func get_player_rank(player_id: String = "") -> int:
	## Returns 1-based rank for a player. Returns -1 if not found.
	var id: String = player_id if player_id != "" else _current_player_id
	var index: int = _find_player_entry(id)
	return index + 1 if index >= 0 else -1


func get_player_best_score(player_id: String = "") -> int:
	## Returns the best score for a player. Returns 0 if not found.
	var id: String = player_id if player_id != "" else _current_player_id
	var index: int = _find_player_entry(id)
	if index >= 0:
		return _leaderboard[index]["score"]
	return 0


func get_total_players() -> int:
	return _leaderboard.size()


# --- Share / Export ---

func share_score(score: int, rank: int) -> String:
	## Shares the score and says HOW, so the screen can tell the player the truth:
	## "clipboard", "share_sheet", "email" or "clipboard_fallback" (see SHARE_MESSAGES).
	var share_text: String = _build_share_text(score, rank)

	if OS.has_feature("android"):
		return _android_share(share_text)
	DisplayServer.clipboard_set(share_text)
	return "clipboard"


func export_leaderboard_to_file() -> String:
	## Export the full leaderboard to a shareable text file.
	## Returns the file path.
	var export_path: String = "user://midnight_prowl_leaderboard_export.txt"
	var file := FileAccess.open(export_path, FileAccess.WRITE)
	if not file:
		return ""

	file.store_line("=== MIDNIGHT PROWL LEADERBOARD ===")
	file.store_line("Exported: %s" % _get_date_string())
	file.store_line("Total Players: %d" % _leaderboard.size())
	file.store_line("")
	file.store_line("RANK | PLAYER | SCORE | DIFFICULTY | DATE")
	file.store_line("-----|--------|-------|------------|-----")

	for i in range(_leaderboard.size()):
		var entry: Dictionary = _leaderboard[i]
		file.store_line("%4d | %s | %d | %s | %s" % [
			i + 1,
			entry.get("name", "Unknown"),
			entry.get("score", 0),
			entry.get("difficulty", ""),
			entry.get("date", ""),
		])

	file.close()
	return export_path


func get_leaderboard_as_text() -> String:
	## Returns the leaderboard formatted as shareable text.
	var lines: PackedStringArray = PackedStringArray()
	lines.append("🐱 MIDNIGHT PROWL LEADERBOARD 🐱")
	lines.append("")

	var top: Array = get_top_scores(10)
	for i in range(top.size()):
		var entry: Dictionary = top[i]
		var medal: String = ""
		match i:
			0: medal = "🥇"
			1: medal = "🥈"
			2: medal = "🥉"
			_: medal = "%d." % (i + 1)
		lines.append("%s %s - %d pts (%s)" % [
			medal,
			entry.get("name", "Unknown"),
			entry.get("score", 0),
			entry.get("difficulty", ""),
		])

	lines.append("")
	lines.append("Play Midnight Prowl and beat these scores!")
	return "\n".join(lines)


# --- Private Methods ---

func _build_share_text(score: int, rank: int) -> String:
	var text: String = "🐱 I scored %d points in Midnight Prowl! " % score
	if rank > 0:
		text += "Rank #%d on the local leaderboard. " % rank
	text += "Difficulty: %s. " % DifficultyManager.get_tier_name()
	text += "Can you beat my score? #MidnightProwl #RetroGaming"
	return text


func _android_share(text: String) -> String:
	## Trigger Android share intent using Godot's OS.shell_open or JavaSingleton.
	if Engine.has_singleton("GodotShare"):
		# If a share plugin is installed
		var share = Engine.get_singleton("GodotShare")
		share.shareText("My Midnight Prowl Score!", "Share Score", text)
		return "share_sheet"

	# Fallback: try to open a mailto link
	var encoded_text: String = text.uri_encode()
	var mailto: String = "mailto:?subject=My%20Midnight%20Prowl%20Score&body=%s" % encoded_text
	if OS.shell_open(mailto) == OK:
		return "email"
	# No app handled it. Don't leave the player with nothing: put it on the clipboard.
	DisplayServer.clipboard_set(text)
	return "clipboard_fallback"


func _find_player_entry(player_id: String) -> int:
	for i in range(_leaderboard.size()):
		if _leaderboard[i].get("player_id", "") == player_id:
			return i
	return -1


func _sort_by_score(a: Dictionary, b: Dictionary) -> bool:
	return a.get("score", 0) > b.get("score", 0)


func _get_date_string() -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d %02d:%02d" % [dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"]]


# --- Persistence ---

func _save_leaderboard() -> void:
	var data: Dictionary = {
		"version": 1,
		"entries": _leaderboard,
	}
	var json_string: String = JSON.stringify(data, "\t")
	if not SaveManager.write_text_atomic(LEADERBOARD_PATH, json_string):
		push_warning("LeaderboardManager: the leaderboard could not be saved.")


func _load_leaderboard() -> void:
	_leaderboard = []
	load_failed = false
	if not FileAccess.file_exists(LEADERBOARD_PATH):
		return

	var json := JSON.new()
	var parsed_ok: bool = json.parse(FileAccess.get_file_as_string(LEADERBOARD_PATH)) == OK
	var data: Variant = json.get_data() if parsed_ok else null
	if not (data is Dictionary) or not (data.get("entries") is Array):
		# Keep the unreadable file aside and say so, rather than showing an empty board
		# that the next score would silently overwrite.
		push_warning("LeaderboardManager: leaderboard file is unreadable; keeping a copy.")
		DirAccess.copy_absolute(LEADERBOARD_PATH, LEADERBOARD_PATH + ".corrupt")
		load_failed = true
		return

	for entry in data["entries"]:
		# A hand-edited or damaged row must not crash sorting or the table.
		if not (entry is Dictionary) or not (entry.get("score") is int or entry.get("score") is float):
			continue
		for text_key in ["player_id", "name", "difficulty", "date"]:
			entry[text_key] = str(entry.get(text_key, ""))
		_leaderboard.append(entry)
	_leaderboard.sort_custom(_sort_by_score)


func _save_player_profile() -> void:
	## Save current player identity separately for quick access.
	var profile_path: String = "user://player_profile.json"
	var data: Dictionary = {
		"player_id": _current_player_id,
		"name": _current_player_name,
	}
	if not SaveManager.write_text_atomic(profile_path, JSON.stringify(data)):
		push_warning("LeaderboardManager: the player profile could not be saved.")


func _load_player_profile() -> void:
	var profile_path: String = "user://player_profile.json"
	if not FileAccess.file_exists(profile_path):
		return

	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(profile_path)) != OK:
		return
	var data: Variant = json.get_data()
	if data is Dictionary:
		_current_player_id = str(data.get("player_id", ""))
		_current_player_name = str(data.get("name", ""))
