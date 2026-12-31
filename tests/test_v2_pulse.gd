extends "res://tests/helpers/v2_case.gd"
# F13-3 도착 반짝임은 1초에 한 번까지. 등대의 light_level()로 밖에서 본다.

const STEP_MS := 50
const FRAMES: Array[int] = [33, 34, 16, 70, 33, 47, 34, 100]   # 화면 간격이 들쭉날쭉할 때(ms)


func _fast(action: Callable, test_name: String) -> void:
	if ready_v2():
		await scene(test_name, action, {"island_states": lit(SPRING),
				"upgrade_levels": {"rotation": db.get_upgrade(&"rotation").max_level, "density": 0, "polish": 2}})


# 밝기를 STEP_MS마다 적는다.
func _levels(fixture, total_ms: int) -> Array[float]:
	var lighthouse: Node = fixture.find("Lighthouse")
	var levels: Array[float] = []
	for i in total_ms / STEP_MS:
		fixture.step(STEP_MS)
		levels.append(lighthouse.call("light_level"))
	return levels


func test_f13_3_one_pulse_per_second() -> void:
	await _fast(_one_pulse, "test_f13_3")


func _one_pulse(fixture) -> void:
	var lighthouse: Node = fixture.find("Lighthouse")
	if not has_all(lighthouse, ["light_level", "blinking"], "등대"):
		return
	check(game.spawn_interval_ms() < 300.0, "별빛이 1초에 3개 넘게 나옴")
	var idle: float = lighthouse.call("light_level")
	_levels(fixture, 2000)   # 실제처럼 조금씩 진행해 도착이 이어지게
	var levels := _levels(fixture, 20000)
	var top: float = levels.max()
	var low: float = levels.min()
	check(top > low and low > idle, "반짝임 %.2f, 사이 %.2f, 평소 %.2f" % [top, low, idle])
	var clock := 0
	var before: float = lighthouse.call("light_level")
	var rising := false
	var starts: Array[int] = []
	while clock < 30000:
		var frame: int = FRAMES[clock % FRAMES.size()] if clock >= 10000 else STEP_MS
		fixture.step(frame)
		clock += frame
		var level: float = lighthouse.call("light_level")
		var up: bool = level > before + 0.0001
		if up and not rising:   # 부드럽게 밝아져도 한 번으로 센다
			starts.append(clock)
		rising = up
		before = level
	check(starts.size() >= 2 and starts.size() <= 30, "30초 동안 반짝임 %d번" % starts.size())
	for i in range(1, starts.size()):
		check(starts[i] - starts[i - 1] >= 1000, "%dms의 반짝임이 %dms 만에 다시 시작" % [starts[i], starts[i] - starts[i - 1]])


func test_f13_3_new_lens_blink_still_distinct() -> void:
	await _fast(_blink, "test_f13_3_blink")


func _blink(fixture) -> void:
	var lighthouse: Node = fixture.find("Lighthouse")
	if not has_all(lighthouse, ["light_level", "blinking"], "등대"):
		return
	_levels(fixture, 2000)   # 실제처럼 조금씩 진행해 도착이 이어지게
	var arrivals := _levels(fixture, 5000)
	lighthouse.set("blinking", true)
	var blink := _levels(fixture, 5000)
	check(blink.max() >= arrivals.max() + 0.2, "깜빡임 켜짐이 도착 반짝임보다 뚜렷이 밝음")
	check(blink.min() <= arrivals.min() - 0.2, "깜빡임 꺼짐이 평소 불빛보다 뚜렷이 어두움")
	var changes := 0
	for i in range(1, blink.size()):
		if absf(blink[i] - blink[i - 1]) > 0.0001:
			changes += 1
	check(changes >= 9 and changes <= 10, "도착과 상관없이 0.5초마다 바뀜: 5초에 %d번" % changes)


# 천천히 도착할 때는 지금처럼 도착할 때마다 한 번 밝아지고 평소 밝기로 돌아온다.
func test_f13_3_slow_arrivals_unchanged() -> void:
	if ready_v2():
		await scene("test_f13_3_slow", _slow, {"island_states": lit(SPRING)})


func _slow(fixture) -> void:
	var lighthouse: Node = fixture.find("Lighthouse")
	if not has_all(lighthouse, ["light_level"], "등대"):
		return
	var idle: float = lighthouse.call("light_level")
	fixture.step(3000)
	var levels := _levels(fixture, 10000)
	var ups := 0
	for i in range(1, levels.size()):
		if levels[i] > levels[i - 1] + 0.0001:
			ups += 1
	equal(ups, 5, "2초마다 하나씩, 10초에 5번")
	near(levels.min(), idle, 0.0001, "사이에는 평소 밝기")
