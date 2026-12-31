extends "res://tests/helpers/game_case.gd"
# 리뷰에서 나온 문제의 회귀 테스트(승인 목록과 별개). 저장 도우미는 test_save.gd와 같고 user://test/ 아래만 쓴다.

var dir := ""


func _begin(folder: String) -> bool:
	if not setup():
		return false
	dir = "user://test/save_" + folder
	_clean()
	saves.base_dir = dir
	return true


func _clean() -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		DirAccess.remove_absolute(dir.path_join(sub))
	DirAccess.remove_absolute(dir)


func _path(file: String) -> String:
	return dir.path_join(file)


func _write(file: String, text: String) -> void:
	var out := FileAccess.open(_path(file), FileAccess.WRITE)
	out.store_string(text)
	out.close()


func _saved_light(file := "save.json") -> float:
	if not FileAccess.file_exists(_path(file)):
		return -1.0
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(_path(file))) != OK:
		return -2.0
	return float(json.data.get("starlight", -3.0))


# 별빛만 다른 저장을 차례로 남긴다. 마지막이 save.json, 그 앞이 save.bak.
func _commit_lights(lights: Array) -> void:
	for light: float in lights:
		start({"starlight": light})
		check(saves.commit(game.make_snapshot()), "별빛 %s 저장" % light)


# 업데이트로 설정·업그레이드가 늘면 옛 저장에는 그 키가 없다. 깨진 저장이 아니라 이어서 해야 한다.
func test_review_old_save_without_new_keys_is_kept() -> void:
	if not _begin("old_keys"):
		return
	_commit_lights([110.0])
	var old: Dictionary = game.make_snapshot()
	old["starlight"] = 120.0
	old.settings.erase("screen")
	old.upgrade_levels.erase(&"density")
	_write("save.json", JSON.stringify(old))
	var loaded: Dictionary = saves.load_snapshot()
	equal(loaded.status, "ok", "옛 저장으로 이어 함")
	game.initialize(loaded.snapshot, 1)
	near(game.starlight, 120.0, 0.0001, "별빛 유지")
	equal(game.upgrade_level(&"density"), 0, "없던 업그레이드는 0단계")
	check(saves.commit(game.make_snapshot()), "다음 저장")
	equal(_saved_light("save.bak"), 120.0, "옛 저장이 백업으로 남음")
	_clean()


# 밸런스 수정으로 최대 단계가 낮아져도 진행을 버리지 않는다.
func test_review_lowered_max_level_keeps_save() -> void:
	if not _begin("max_level"):
		return
	start({"starlight": 120.0, "upgrade_levels": {"rotation": 5, "density": 0, "polish": 0}})
	check(saves.commit(game.make_snapshot()), "저장")
	override(db.get_upgrade(&"rotation"), "max_level", 3)
	var loaded: Dictionary = saves.load_snapshot()
	equal(loaded.status, "ok", "상태")
	game.initialize(loaded.snapshot, 1)
	near(game.starlight, 120.0, 0.0001, "별빛 유지")
	equal(game.upgrade_level(&"rotation"), 3, "새 최대 단계로 맞춤")
	_clean()
	restore()


# 화면 0번이 주 모니터가 아닌 PC가 있어, 고르지 않은 상태는 -1(주 모니터)이다.
func test_review_new_game_uses_primary_screen() -> void:
	if not _begin("screen"):
		return
	start()
	equal(game.settings.screen, -1, "새 게임은 주 모니터")
	check(game.update_setting("screen", 0), "0번 모니터 고르기")
	check(game.update_setting("screen", -1), "다시 주 모니터")
	check(not game.update_setting("screen", -2), "-2는 거부")
	_clean()


# 띠의 바다 높이는 띠 높이를 따라가야 한다(보통과 크게가 같은 108이던 문제).
func test_review_strip_sea_height_follows_strip_size() -> void:
	equal(WindowLayout.strip_dot(120, 1920), 2, "작게 배율")
	equal(WindowLayout.strip_dot(180, 1920), 3, "보통 배율")
	equal(WindowLayout.strip_dot(240, 1920), 3, "크게 배율")
	equal(WindowLayout.sea_height(120, 2), 72, "작게 바다")
	equal(WindowLayout.sea_height(180, 3), 108, "보통 바다")
	equal(WindowLayout.sea_height(240, 3), 144, "크게 바다")
	equal(WindowLayout.sea_height(216, 3), 129, "배율 3, 216")
	check(WindowLayout.sea_height(240, 3) > WindowLayout.sea_height(180, 3), "크게가 더 높다")


# 일반 창은 창 크기에 따라 도트 배율이 바뀐다.
func test_review_window_dot_follows_window_size() -> void:
	equal(WindowLayout.window_dot(Vector2i(1280, 720)), 3, "1280x720")
	equal(WindowLayout.window_dot(Vector2i(1000, 600)), 2, "1000x600")
	equal(WindowLayout.window_dot(Vector2i(1920, 1009)), 4, "1920x1009")
	equal(WindowLayout.window_dot(Vector2i(300, 100)), 1, "아주 작아도 1")


# 창→띠→창에서 옮겨 둔 자리를 쓰되, 그 자리가 사라진 모니터에 있으면 기본값.
func test_review_remembered_window_rect() -> void:
	var screens: Array[Rect2i] = [Rect2i(0, 0, 1920, 1032), Rect2i(1920, 0, 1600, 900)]
	var moved: Rect2i = Rect2i(2000, 100, 800, 600)
	equal(WindowLayout.pick_window_rect(moved, screens), moved, "두 번째 모니터 기억")
	var only_first: Array[Rect2i] = [Rect2i(0, 0, 1920, 1032)]
	equal(WindowLayout.pick_window_rect(moved, only_first), Rect2i(), "모니터가 사라지면 기본값")
	equal(WindowLayout.pick_window_rect(Rect2i(), screens), Rect2i(), "기억 없음")


# 좁은 화면에서는 400도트 묶음이 잘리지 않게 띠 배율도 너비로 제한한다.
func test_review_strip_dot_limited_by_width() -> void:
	equal(WindowLayout.strip_dot(216, 1366), 3, "216x1366")
	equal(WindowLayout.strip_dot(360, 1080), 2, "360x1080")
	equal(WindowLayout.strip_dot(120, 300), 1, "아주 좁아도 1")


# 깨진 저장에서 새로 시작을 확인하기 전에는 렌즈·업그레이드 패널이 열리지 않는다.
func test_review_corrupt_blocks_panels() -> void:
	var fixture = preload("res://tests/helpers/scene_case.gd").new(self)
	await fixture.run("test_review_corrupt_blocks_panels", _corrupt_blocks_panels.bind(fixture), {}, {}, true)


func _corrupt_blocks_panels(fixture) -> void:
	var lens: CanvasItem = fixture.find("LensPanel") as CanvasItem
	var upgrades: CanvasItem = fixture.find("UpgradePanel") as CanvasItem
	if lens == null or upgrades == null:
		return
	if fixture.press("LensButton"):
		check(not lens.is_visible_in_tree(), "확인 전 렌즈 패널 닫힘 유지")
	if fixture.press("UpgradeButton"):
		check(not upgrades.is_visible_in_tree(), "확인 전 업그레이드 패널 닫힘 유지")
	check(fixture.find("NewGamePanel").is_visible_in_tree(), "새로 시작 패널 유지")
	check(fixture.press("NewGameButton"), "새로 시작 확인")
	if fixture.press("LensButton"):
		check(lens.is_visible_in_tree(), "확인 뒤에는 렌즈 패널이 열림")


const SCENE_CASE = preload("res://tests/helpers/scene_case.gd")


# 화면 점검: 열린 패널의 버튼은 켜진 모양, 닫히면 원래 모양.
func test_review_open_panel_button_style() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_review_open_panel_button_style", _open_panel_button_style.bind(fixture))


func _open_panel_button_style(fixture) -> void:
	var lens: Control = fixture.find("LensButton") as Control
	var upgrade: Control = fixture.find("UpgradeButton") as Control
	if lens == null or upgrade == null:
		return
	equal(lens.theme_type_variation, &"", "처음 렌즈 버튼")
	if fixture.press("LensButton"):
		equal(lens.theme_type_variation, &"ToggleOn", "렌즈 패널 열림")
		equal(upgrade.theme_type_variation, &"", "업그레이드는 닫힘")
	if fixture.press("UpgradeButton"):
		equal(lens.theme_type_variation, &"", "렌즈 패널 닫힘")
		equal(upgrade.theme_type_variation, &"ToggleOn", "업그레이드 패널 열림")
	if fixture.press("UpgradeButton"):
		equal(upgrade.theme_type_variation, &"", "업그레이드 패널 닫힘")


# 화면 점검: 일반 창에서는 띠 전용 [항상 위]·[크기]를 숨기고, 저장된 설정은 그대로 둔다.
func test_review_window_hides_strip_buttons() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_review_window_hides_strip_buttons", _window_hides_strip_buttons.bind(fixture))


func _window_hides_strip_buttons(fixture) -> void:
	var on_top: Control = fixture.find("OnTopButton") as Control
	var size_button: Control = fixture.find("SizeButton") as Control
	if on_top == null or size_button == null:
		return
	var wm: Node = fixture.window_manager
	check(on_top.is_visible_in_tree() and size_button.is_visible_in_tree(), "띠에서는 보임")
	wm.call("set_mode", "window")
	await fixture.tree.process_frame
	check(not on_top.is_visible_in_tree(), "일반 창에서 항상 위 숨김")
	check(not size_button.is_visible_in_tree(), "일반 창에서 크기 숨김")
	equal(wm.get("always_on_top"), true, "항상 위 설정 그대로")
	equal(wm.get("strip_size"), "small", "크기 설정 그대로")
	wm.call("set_mode", "strip")
	await fixture.tree.process_frame
	check(on_top.is_visible_in_tree() and size_button.is_visible_in_tree(), "띠로 돌아오면 다시 보임")


# QA: 렌즈 패널을 연 채 새 렌즈를 얻으면 등대가 깜빡이지 않는다(F13-2). 닫혀 있으면 깜빡인다.
func test_review_no_blink_with_lens_panel_open() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_review_no_blink_with_lens_panel_open", _no_blink_with_lens_panel_open.bind(fixture),
			{"starlight": 100.0}, {"polish": 10.0})


func _no_blink_with_lens_panel_open(fixture) -> void:
	var lighthouse: Node = fixture.find("Lighthouse")
	if lighthouse == null or not fixture.press("LensButton"):
		return
	fixture.state.call("buy_upgrade", &"polish")
	equal(fixture.state.get("unlocked").size(), 2, "연마로 새 렌즈 해금")
	equal(lighthouse.get("blinking"), false, "패널이 열려 있으면 깜빡이지 않음")
	if not fixture.press("LensButton"):
		return
	fixture.state.call("buy_upgrade", &"polish")
	equal(fixture.state.get("unlocked").size(), 3, "두 번째 해금")
	equal(lighthouse.get("blinking"), true, "패널이 닫혀 있으면 깜빡임")


# 화면 점검: 섬 비용 글자와 [밝히기]는 아래쪽 바·화면 밖·서로와 겹치지 않는다(작게·보통·크게·일반 창).
func test_review_island_hud_stays_above_bar() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_review_island_hud_stays_above_bar", _island_hud_stays_above_bar.bind(fixture),
			{"starlight": 123456.0})


func _island_hud_stays_above_bar(fixture) -> void:
	var cost: Control = fixture.find("IslandCostPanel") as Control
	var light: Control = fixture.find("LightButton") as Control
	if cost == null or light == null:
		return
	var wm: Node = fixture.window_manager
	for case: Array in [["strip", "small"], ["strip", "medium"], ["strip", "large"], ["window", "small"]]:
		wm.call("set_mode", case[0])
		if case[0] == "strip":
			wm.call("set_strip_size", case[1])
		await fixture.tree.process_frame
		var geo: Object = fixture.main.get("_geo")
		var label: String = "%s %s" % case
		var screen := Rect2(0, 0, geo.get("width"), geo.get("bar_top"))
		for item: Control in [cost, light]:
			check(item.is_visible_in_tree(), label + " 보임: " + item.name)
			check(screen.encloses(item.get_global_rect()), label + " 바 위·화면 안: " + item.name)
		check(not cost.get_global_rect().intersects(light.get_global_rect()), label + " 글자와 버튼이 겹치지 않음")


# QA: 실제 시계 경로(_process → step)가 시간을 진행시키고, 깨진 저장에서는 멈춘다.
func test_review_real_clock_advances() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_review_real_clock_advances", _real_clock.bind(fixture, true))


func test_review_real_clock_stops_when_corrupt() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_review_real_clock_stops_when_corrupt", _real_clock.bind(fixture, false), {}, {}, true)


func _real_clock(fixture, should_advance: bool) -> void:
	var before: float = fixture.state.get("_spawn_elapsed_ms")
	var packets: int = fixture.state.get("packets").size()
	fixture.main.set("_last_ms", Time.get_ticks_msec())
	fixture.main.set_process(true)
	var moved: bool = false
	var deadline: int = Time.get_ticks_msec() + (3000 if should_advance else 500)
	while Time.get_ticks_msec() < deadline and not moved:
		await fixture.tree.process_frame
		moved = fixture.state.get("_spawn_elapsed_ms") != before or fixture.state.get("packets").size() != packets
	fixture.main.set_process(false)
	equal(moved, should_advance, "실제 시계로 시간이 %s" % ("흐름" if should_advance else "멈춤"))


# 그림 리뷰: 바다 시계는 10분에서 0으로 돌아가지 않고 이어진다.
func test_review_sea_clock_is_continuous() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_review_sea_clock_is_continuous", _sea_clock.bind(fixture))


func _sea_clock(fixture) -> void:
	var sea: Node = fixture.find("SeaView")
	if sea == null:
		return
	for i: int in range(21):
		fixture.step(29000)  # 30초 미만씩 609초
	var material: ShaderMaterial = sea.get("_material")
	if fixture.check(material != null, "바다 재질"):
		check(float(material.get_shader_parameter("clock")) > 600.0, "600초를 넘어도 시계가 이어짐")


# Codex 최종 검수: 가장 작은 일반 창(640×360)에서도 섬 글자와 [밝히기]가 아래쪽 바 위·창 안에 있다.
func test_review_island_hud_min_window() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_review_island_hud_min_window", _island_hud_min_window.bind(fixture),
			{"starlight": 123456.0})


func _island_hud_min_window(fixture) -> void:
	var cost: Control = fixture.find("IslandCostPanel") as Control
	var light: Control = fixture.find("LightButton") as Control
	var hud: Node = fixture.find("IslandHud")
	if cost == null or light == null or hud == null:
		return
	fixture.window_manager.call("set_mode", "window")
	await fixture.tree.process_frame
	var geo: Object = fixture.main.get("_geo")
	for ui: float in [1.0, 1.25, 1.5]:
		geo.call("compute", Vector2i(640, 360), true, 0, ui)
		hud.call("place")
		var screen := Rect2(0, 0, geo.get("width"), geo.get("bar_top"))
		for item: Control in [cost, light]:
			check(screen.encloses(Rect2(item.position, item.size)), "640×360 배율 %s 바 위·창 안: %s" % [ui, item.name])
		check(not Rect2(cost.position, cost.size).intersects(Rect2(light.position, light.size)), "640×360 배율 %s 겹치지 않음" % ui)


# 플레이테스트 8번: 별빛이 자주 도착해도 새 렌즈 깜빡임은 꺼진 반쪽이 평소보다 어두워 눈에 띈다.
func test_review_blink_visible_over_arrivals() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_review_blink_visible_over_arrivals", _blink_visible_over_arrivals.bind(fixture))


func _blink_visible_over_arrivals(fixture) -> void:
	var lighthouse: Node = fixture.find("Lighthouse")
	if lighthouse == null or not fixture.check(lighthouse.has_method("light_level"), "등대에 light_level()이 있음"):
		return
	var idle: float = lighthouse.call("light_level")
	lighthouse.set("blinking", true)
	lighthouse.call("tick", 600)  # 꺼진 반쪽
	fixture.state.emit_signal("packet_collected", 999, 1.0, false)  # 그 순간 별빛 도착
	var off: float = lighthouse.call("light_level")
	lighthouse.call("tick", 500)  # 켜진 반쪽
	var on: float = lighthouse.call("light_level")
	check(off < idle, "깜빡임의 꺼진 반쪽은 별빛이 도착해도 평소보다 어두움(%s < %s)" % [off, idle])
	check(on - off >= 0.5, "켜짐과 꺼짐의 차이가 큼(%s - %s)" % [on, off])
	lighthouse.set("blinking", false)
	fixture.state.emit_signal("packet_collected", 998, 1.0, false)
	check(lighthouse.call("light_level") > idle, "깜빡임이 없으면 도착 때 밝아짐")


# 플레이테스트 8번(2026-12-22): 별빛 도착 반짝임이 새 렌즈 깜빡임과 똑같이 1.0까지 밝아져, 렌즈 패널을 열어도
# 깜빡임이 안 멈춘 것처럼 보였다. 준엽님 결정: 도착 반짝임은 살짝만(평소와 깜빡임 켜짐의 중간 아래) 밝아진다.
func test_review_arrival_pulse_weaker_than_blink() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_review_arrival_pulse_weaker_than_blink", _arrival_pulse_weaker.bind(fixture))


func _arrival_pulse_weaker(fixture) -> void:
	var lighthouse: Node = fixture.find("Lighthouse")
	if lighthouse == null:
		return
	var idle: float = lighthouse.call("light_level")
	lighthouse.set("blinking", true)
	lighthouse.call("tick", 100)
	var blink_on: float = lighthouse.call("light_level")
	lighthouse.set("blinking", false)
	fixture.state.emit_signal("packet_collected", 997, 1.0, false)
	var arrival: float = lighthouse.call("light_level")
	check(arrival > idle + 0.08, "도착 때 여전히 보이게 밝아짐(%s > %s)" % [arrival, idle])
	check(arrival <= idle + (blink_on - idle) * 0.5, "도착 반짝임은 깜빡임 켜짐의 절반 이하(%s, 평소 %s, 깜빡임 %s)" % [arrival, idle, blink_on])


# 레드팀(2026-12-21): 아주 깊게 중첩된 저장 파일이 시작을 오래 멈추게 하면 안 된다. 정상 백업이 있으면 백업으로 이어 간다.
func test_review_deep_nested_save_is_fast() -> void:
	if not _begin("deep_nested"):
		return
	_commit_lights([110.0, 120.0])
	_write("save.json", "[".repeat(50000) + "]".repeat(50000))
	var started: int = Time.get_ticks_msec()
	var loaded: Dictionary = saves.load_snapshot()
	var took: int = Time.get_ticks_msec() - started
	check(took < 2000, "깊은 중첩 저장 판정이 2초 안(%dms)" % took)
	equal(loaded.status, "backup", "정상 백업으로 이어 감")
	_write("save.bak", "{\"a\":" .repeat(50000) + "1" + "}".repeat(50000))
	started = Time.get_ticks_msec()
	loaded = saves.load_snapshot()
	took = Time.get_ticks_msec() - started
	check(took < 2000, "둘 다 깊은 중첩이어도 2초 안(%dms)" % took)
	equal(loaded.status, "corrupt", "둘 다 깨지면 새로 시작을 묻는다")
	saves.stop()
	_clean()
