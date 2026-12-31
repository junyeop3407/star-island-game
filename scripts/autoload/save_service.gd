extends Node

signal save_failed
signal save_succeeded

const SAVE_INTERVAL_MS: int = 30000
const MAX_SAVE_BYTES: int = 1048576
const MAX_SAVE_DEPTH: int = 16
const FocusSession = preload("res://scripts/domain/focus_session.gd")
# Godot accepts some invalid JSON syntax, including trailing commas.
const JSON_PATTERN: String = r"""(?x)\A(?&ws)(?&value)(?&ws)\z
	(?(DEFINE)
		(?<ws>[\x20\t\r\n]*)
		(?<string>"(?:[^"\\\x00-\x1f]|\\(?:["\\/bfnrt]|u[0-9a-fA-F]{4}))*")
		(?<number>-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?)
		(?<member>(?&string)(?&ws):(?&ws)(?&value)(?&ws))
		(?<value>(?&string)|(?&number)|true|false|null|
			\[(?&ws)(?:(?&value)(?&ws)(?:,(?&ws)(?&value)(?&ws))*)?\]|
			\{(?&ws)(?:(?&member)(?:,(?&ws)(?&member))*)?\})
	)"""

var base_dir: String = "user://full"
var now_utc: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var _waiting: bool = false
var _locked: bool = false  # 저장 파일을 다른 프로그램이 잡고 있어 못 읽음: 이번 실행에서는 저장하지 않는다
var _watching: bool = false
var _elapsed_ms: int = 0
var _json_syntax: RegEx = RegEx.new()


func load_snapshot() -> Dictionary:
	if _waiting:
		return {"status": "corrupt", "snapshot": {}}
	var primary: String = _path("save.json")
	var backup: String = _path("save.bak")
	var primary_bytes: Variant = _read_when_free(primary)
	_locked = primary_bytes == null and FileAccess.file_exists(primary)
	if _locked:  # 깨진 것이 아니다. 백업으로 넘어가면 멀쩡한 새 저장을 덮는다
		return {"status": "locked", "snapshot": {}}
	var snapshot: Dictionary = _parse_snapshot(primary_bytes)
	if not snapshot.is_empty():
		return {"status": "ok", "snapshot": snapshot}
	var backup_bytes: Variant = _read_when_free(backup)
	_locked = backup_bytes == null and FileAccess.file_exists(backup)
	if _locked:
		return {"status": "locked", "snapshot": {}}
	snapshot = _parse_snapshot(backup_bytes)
	if not snapshot.is_empty():
		return {"status": "backup", "snapshot": snapshot}
	# 보관한 깨진 파일만 있으면 지난번 안내에 답하지 않고 끈 것이다. 다시 묻는다.
	if primary_bytes == null and backup_bytes == null and not _has_archive():
		return {"status": "new", "snapshot": {}}
	_waiting = true
	_archive(primary)
	_archive(backup)
	return {"status": "corrupt", "snapshot": {}}


func commit(snapshot: Dictionary) -> bool:
	if _waiting or _locked:
		return false
	if not _commit(snapshot):
		_remove_temporary()
		save_failed.emit()
		return false
	_elapsed_ms = 0
	save_succeeded.emit()
	return true


# 끌 때만: 다른 프로그램이 파일을 잠깐 잡고 있을 수 있어 1초쯤 다시 해 본다. 그래도 안 되면 그대로 꺼진다(F6-5).
func commit_before_quit(snapshot: Dictionary) -> bool:
	for attempt: int in range(5):
		if commit(snapshot):
			return true
		if _waiting or _locked:
			return false
		if attempt < 4:
			OS.delay_msec(250)
	return false


func _commit(snapshot: Dictionary) -> bool:
	if not _valid_snapshot(snapshot):
		return false
	var normalized: Dictionary = PlayerState.normalize(snapshot, ContentDB.get_catalog())
	if not snapshot.has("voyage"):
		normalized.erase("voyage")
	if not _matches(snapshot, normalized):
		return false
	if DirAccess.make_dir_recursive_absolute(_path("")) != OK:
		return false
	var primary: String = _path("save.json")
	var backup: String = _path("save.bak")
	var temporary: String = _path("save.tmp")
	var saved_snapshot: Dictionary = snapshot.duplicate()
	saved_snapshot["saved_at_utc"] = now_utc.call()
	var payload: PackedByteArray = JSON.stringify(saved_snapshot, "", true, true).to_utf8_buffer()
	if not _write_bytes(temporary, payload):
		return false
	if _parse_snapshot(_read_bytes(temporary)).is_empty():
		return false

	var primary_exists: bool = FileAccess.file_exists(primary)
	var old_primary: Variant = _read_bytes(primary) if primary_exists else null
	if primary_exists and old_primary == null:
		return false
	# Keep the previous backup in memory until the replacement succeeds.
	if not _parse_snapshot(old_primary).is_empty():
		if DirAccess.dir_exists_absolute(backup):
			return false
		var backup_exists: bool = FileAccess.file_exists(backup)
		var old_backup: Variant = _read_bytes(backup) if backup_exists else null
		if backup_exists and old_backup == null:
			return false
		if backup_exists and _parse_snapshot(old_backup).is_empty():
			if not _archive(backup):
				return false
			old_backup = null  # 보관했으니 저장이 실패해도 되돌려 쓰지 않는다(보관본이 늘지 않게)
		if not _write_bytes(backup, old_primary):
			_remove_temporary()
			_restore(backup, old_backup)
			return false
		if DirAccess.rename_absolute(temporary, primary) != OK:
			_remove_temporary()
			_restore(primary, old_primary)
			_restore(backup, old_backup)
			return false
		return true
	# After recovery, keep the last valid backup and the rejected primary (it may be from a newer version).
	if primary_exists and not _archive(primary):
		return false
	if DirAccess.rename_absolute(temporary, primary) != OK:
		_remove_temporary()  # 못 읽는 저장은 보관했으니 되돌려 쓰지 않는다
		return false
	return true


func watch() -> void:
	if _watching:
		return
	_watching = true
	GameState.loadout_changed.connect(_checkpoint)
	GameState.upgrade_changed.connect(_on_progress)
	GameState.island_changed.connect(_on_progress)
	GameState.quest_completed.connect(_on_quest_completed)
	GameState.quest_seen.connect(_on_quest_seen)
	GameState.settings_changed.connect(_checkpoint)


func stop() -> void:
	if _watching:
		GameState.loadout_changed.disconnect(_checkpoint)
		GameState.upgrade_changed.disconnect(_on_progress)
		GameState.island_changed.disconnect(_on_progress)
		GameState.quest_completed.disconnect(_on_quest_completed)
		GameState.quest_seen.disconnect(_on_quest_seen)
		GameState.settings_changed.disconnect(_checkpoint)
	_watching = false
	_waiting = false
	_locked = false
	_elapsed_ms = 0


func tick(elapsed_ms: int) -> void:
	if not _watching or _waiting or _locked or elapsed_ms <= 0:
		return
	_elapsed_ms += elapsed_ms
	if _elapsed_ms >= SAVE_INTERVAL_MS:
		_elapsed_ms = 0
		_checkpoint()


## 깨진 파일 보관에 성공하면 true. 실패하면 false(계속 대기, 다시 누를 수 있다).
func confirm_new_game() -> bool:
	if _waiting and not (_archive(_path("save.json")) and _archive(_path("save.bak"))):
		save_failed.emit()
		return false
	_waiting = false
	_elapsed_ms = 0
	return true


func _on_progress(_id: StringName) -> void:
	_checkpoint()


func checkpoint_voyage() -> void:
	if _watching:
		_checkpoint()


func _on_quest_completed() -> void:
	if not GameState.completing_voyage:
		_checkpoint()


# 의뢰가 끝나는 중이면 바로 뒤의 quest_completed가 함께 저장한다.
func _on_quest_seen(_id: StringName) -> void:
	if not GameState.completing_quest:
		_checkpoint()


func _checkpoint() -> void:
	commit(GameState.make_snapshot())


func _path(filename: String) -> String:
	return ProjectSettings.globalize_path(base_dir.path_join(filename))


func _parse_snapshot(bytes: Variant) -> Dictionary:
	if bytes == null:
		return {}
	if not _cheap_shape_ok(bytes):
		return {}
	var source: String = bytes.get_string_from_utf8()
	if not _json_syntax.is_valid() and _json_syntax.compile(JSON_PATTERN) != OK:
		return {}
	if _json_syntax.search(source) == null:
		return {}
	var json: JSON = JSON.new()
	if json.parse(source) != OK or not json.data is Dictionary:
		return {}
	var snapshot: Dictionary = json.data
	return snapshot if _valid_snapshot(snapshot) else {}


# The recursive regex gets very slow on deep nesting, so reject huge or deep files first.
func _cheap_shape_ok(bytes: PackedByteArray) -> bool:
	if bytes.size() > MAX_SAVE_BYTES:
		return false
	var depth: int = 0
	var in_string: bool = false
	var escaped: bool = false
	for b: int in bytes:
		if in_string:
			if escaped:
				escaped = false
			elif b == 92:
				escaped = true
			elif b == 34:
				in_string = false
		elif b == 34:
			in_string = true
		elif b == 91 or b == 123:
			depth += 1
			if depth > MAX_SAVE_DEPTH:
				return false
		elif b == 93 or b == 125:
			depth -= 1
	return true


func _valid_snapshot(snapshot: Dictionary) -> bool:
	if ContentDB.get_catalog() == null:
		return false
	var version: Variant = snapshot.get("schema_version")
	if not (version is int or version is float) or version != 1:
		return false
	var light: Variant = snapshot.get("starlight")
	if not (light is int or light is float) or not is_finite(float(light)) or light < 0:
		return false
	var unlocked: Variant = snapshot.get("unlocked_lens_ids")
	var equipped: Variant = snapshot.get("equipped_lens_ids")
	var levels: Variant = snapshot.get("upgrade_levels")
	var islands: Variant = snapshot.get("island_states")
	if not unlocked is Array or not equipped is Array or not levels is Dictionary \
			or not islands is Dictionary or not snapshot.get("settings") is Dictionary:
		return false
	for id: Variant in unlocked:
		if not (id is String or id is StringName) or ContentDB.get_lens(StringName(id)) == null:
			return false
	for id: Variant in equipped:
		if not (id is String or id is StringName) or (id != &"" and ContentDB.get_lens(StringName(id)) == null):
			return false
	for id: Variant in levels:
		if not (id is String or id is StringName) or ContentDB.get_upgrade(StringName(id)) == null:
			return false
		var level: Variant = levels[id]
		if not (level is int or level is float) or not is_finite(float(level)) \
				or level < 0 or floorf(level) != level:
			return false
	for id: Variant in islands:
		if not (id is String or id is StringName) or ContentDB.get_island(StringName(id)) == null:
			return false
		var state: Variant = islands[id]
		if not state is Dictionary or (state.has("lit") and not state.lit is bool):
			return false
	# 의뢰가 없던 예전 저장은 정상. 있는데 모양이 깨졌으면 백업을 쓴다(끝낸 기록을 잃으면 보상을 또 받는다).
	var quests: Variant = snapshot.get("quests", {})
	if not quests is Dictionary:
		return false
	for id: Variant in quests:
		var quest: Variant = quests[id]
		if not quest is Dictionary or not quest.get("done", false) is bool:
			return false
		var progress: Variant = quest.get("progress", 0.0)
		if not (progress is int or progress is float) or not is_finite(float(progress)) or progress < 0:
			return false
	# 항해가 없던 예전 저장은 정상. 항해 기록이 깨졌으면 백업을 쓴다.
	return not snapshot.has("voyage") or FocusSession.valid(snapshot.voyage)


func _matches(actual: Variant, expected: Variant) -> bool:
	if expected is Dictionary:
		if not actual is Dictionary or actual.size() != expected.size():
			return false
		for key: Variant in expected:
			if not actual.has(key) or not _matches(actual[key], expected[key]):
				return false
		return true
	if expected is Array:
		if not actual is Array or actual.size() != expected.size():
			return false
		for index: int in range(expected.size()):
			if not _matches(actual[index], expected[index]):
				return false
		return true
	if expected is String or expected is StringName:
		return (actual is String or actual is StringName) and str(actual) == str(expected)
	if expected is int or expected is float:
		return (actual is int or actual is float) and is_finite(float(actual)) and actual == expected
	return typeof(actual) == typeof(expected) and actual == expected


func _read_bytes(path: String) -> Variant:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	for attempt: int in range(2):
		if file != null or not FileAccess.file_exists(path):
			break
		OS.delay_msec(40)
		file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var size: int = file.get_length()
	var bytes: PackedByteArray = file.get_buffer(size)
	file.close()
	return bytes if bytes.size() == size else null


# 켤 때만: 백신·백업 프로그램이 잡고 있으면 놓을 때까지 3초쯤 기다린다.
func _read_when_free(path: String) -> Variant:
	for attempt: int in range(15):
		var bytes: Variant = _read_bytes(path)
		if bytes != null or not FileAccess.file_exists(path):
			return bytes
		OS.delay_msec(100)
	return null


func _has_archive() -> bool:
	if not DirAccess.dir_exists_absolute(_path("")):
		return false
	for file: String in DirAccess.get_files_at(_path("")):
		if file.contains(".corrupt."):
			return true
	return false


func _write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var written: bool = file.store_buffer(bytes)
	file.flush()
	var succeeded: bool = written and file.get_error() == OK
	file.close()
	return succeeded


func _restore(path: String, bytes: Variant) -> void:
	if bytes == null:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	elif _read_bytes(path) != bytes:
		_write_bytes(path, bytes)


func _remove_temporary() -> void:
	var temporary: String = _path("save.tmp")
	if FileAccess.file_exists(temporary):
		DirAccess.remove_absolute(temporary)


func _archive(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	var suffix: int = int(Time.get_unix_time_from_system())
	var archived: String = path + ".corrupt." + str(suffix)
	while FileAccess.file_exists(archived) or DirAccess.dir_exists_absolute(archived):
		suffix += 1
		archived = path + ".corrupt." + str(suffix)
	return DirAccess.rename_absolute(path, archived) == OK

