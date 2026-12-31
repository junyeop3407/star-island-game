extends RefCounted

const MINUTE_MS: int = 60000


static func normalize(saved: Variant) -> Dictionary:
	var state: Dictionary = {
		"status": "idle", "duration_ms": 0, "remaining_ms": 0, "earned": 0.0,
		"box": 0.0, "today": "", "today_seconds": 0.0, "total_seconds": 0.0,
	}
	if valid(saved):
		for key: String in state:
			state[key] = saved[key]
		state.duration_ms = int(saved.duration_ms)
		state.remaining_ms = int(saved.remaining_ms)
		state.earned = float(saved.earned)
		state.box = float(saved.box)
		state.today_seconds = float(saved.today_seconds)
		state.total_seconds = float(saved.total_seconds)
	return state


static func valid(saved: Variant) -> bool:
	if not saved is Dictionary or not saved.get("status") is String or not saved.get("today") is String:
		return false
	for key: String in ["duration_ms", "remaining_ms", "earned", "box", "today_seconds", "total_seconds"]:
		var value: Variant = saved.get(key)
		if not (value is int or value is float) or not is_finite(float(value)) or value < 0:
			return false
	if floorf(saved.remaining_ms) != saved.remaining_ms or saved.remaining_ms > saved.duration_ms \
			or floorf(saved.today_seconds) != saved.today_seconds or floorf(saved.total_seconds) != saved.total_seconds \
			or saved.today_seconds > saved.total_seconds:
		return false
	if saved.status == "idle":
		return saved.duration_ms == 0 and saved.earned == 0 and saved.box == 0
	if floorf(saved.duration_ms) != saved.duration_ms or not _allowed_minutes(saved.duration_ms / float(MINUTE_MS)):
		return false
	match saved.status:
		"sailing":
			return saved.remaining_ms > 0 and saved.box == 0
		"box":
			# 파일에 썼다 읽으면 소수 끝자리가 달라질 수 있다.
			return saved.remaining_ms == 0 and is_equal_approx(saved.box, float(saved.earned) * 0.5)
	return false


static func start(state: Dictionary, minutes: Variant) -> bool:
	if state.status != "idle" or not (minutes is int or minutes is float) \
			or not _allowed_minutes(minutes):
		return false
	state.status = "sailing"
	state.duration_ms = int(minutes) * MINUTE_MS
	state.remaining_ms = state.duration_ms
	return true


static func _allowed_minutes(minutes: float) -> bool:
	return minutes == 15.0 or minutes == 25.0 or minutes == 50.0


static func reset(state: Dictionary) -> void:
	state.status = "idle"
	state.duration_ms = 0
	state.remaining_ms = 0
	state.earned = 0.0
	state.box = 0.0


static func refresh_today(state: Dictionary, day: String) -> bool:
	if state.today == day:
		return false
	state.today = day
	state.today_seconds = 0.0
	return true


static func elapse(state: Dictionary, tick_ms: int) -> bool:
	state.remaining_ms = maxi(0, state.remaining_ms - tick_ms)
	return state.remaining_ms == 0


static func finish(state: Dictionary, day: String) -> void:
	refresh_today(state, day)
	var seconds: float = state.duration_ms / 1000.0
	state.today_seconds += seconds
	state.total_seconds += seconds
	state.box = state.earned * 0.5
	state.status = "box"
