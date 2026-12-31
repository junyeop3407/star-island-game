extends "res://tests/helpers/test_case.gd"

const SceneCase = preload("res://tests/helpers/scene_case.gd")


func test_f1_4_switch_modes_in_flight() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f1_4_switch_modes_in_flight", _switch_modes.bind(fixture),
			{"starlight": 120.0})


func _switch_modes(fixture: SceneCase) -> void:
	var rules: Resource = fixture.database.call("get_rules")
	if rules == null:
		check(false, "게임 규칙 없음")
		return
	fixture.override_definition(rules, "rare_probability", 0.0)
	fixture.step(2000)
	var packets: Dictionary = fixture.state.get("packets")
	if not packets.size() == 1:
		check(false, "첫 별빛이 날아가는 중이어야 함")
		return
	var packet_id: Variant = packets.keys()[0]
	near(float(packets[packet_id].value), 3.0)
	var equipped: Array = fixture.state.get("equipped").duplicate()
	for index: int in range(10):
		if not fixture.press("ModeButton"):
			return
		equal(str(fixture.window_manager.get("mode")), "window" if index % 2 == 0 else "strip")
		near(float(fixture.state.get("starlight")), 120.0)
		equal(fixture.state.get("equipped"), equipped)
		var current: Dictionary = fixture.state.get("packets")
		check(current.has(packet_id) and current.size() == 1, "날아가던 별빛 유지")
	fixture.step(799)
	near(float(fixture.state.get("starlight")), 120.0)
	fixture.step(1)
	near(float(fixture.state.get("starlight")), 123.0)
	fixture.step(800)
	near(float(fixture.state.get("starlight")), 123.0, 0.0001, "중복 도착 없음")


func test_f1_7_quit_button_saves_first() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f1_7_quit_button_saves_first", _quit_saves.bind(fixture, false),
			{"starlight": 120.0})


func test_f1_7_close_request_saves_first() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f1_7_close_request_saves_first", _quit_saves.bind(fixture, true),
			{"starlight": 120.0})


func _quit_saves(fixture: SceneCase, close_request: bool) -> void:
	# 종료 전에 파일이 이미 있어도 통과하는 일을 막는다.
	if FileAccess.file_exists(fixture.save_dir.path_join("save.json")):
		if DirAccess.remove_absolute(fixture.save_dir.path_join("save.json")) != OK:
			check(false, "종료 시험용 이전 저장 삭제 실패")
			return
	if close_request:
		fixture.window_manager.call("request_quit")
	elif not fixture.press("QuitButton"):
		return
	equal(fixture.quit_count, 1, "종료 요청 한 번")
	near(float(fixture.quit_snapshot.get("starlight", -1)), 120.0, 0.0001, "종료 직전 저장")
	if await fixture.reload_main():
		near(float(fixture.state.get("starlight")), 120.0)


func test_f1_8_always_on_top_persisted() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f1_8_always_on_top_persisted", _always_on_top.bind(fixture))


func _always_on_top(fixture: SceneCase) -> void:
	equal(fixture.window_manager.get("always_on_top"), true, "기본값 켬")
	if not fixture.press("OnTopButton"):
		return
	equal(fixture.window_manager.get("always_on_top"), false, "즉시 끔")
	if await fixture.reload_main():
		equal(fixture.window_manager.get("always_on_top"), false, "다시 켜도 끔")
		var settings: Dictionary = fixture.state.get("settings")
		equal(settings.get("always_on_top"), false)


func test_f1_11_expands_and_folds() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f1_11_expands_and_folds", _expand_fold.bind(fixture),
			{"starlight": 320.0}, {"ursa_major": 300})


func _expand_fold(fixture: SceneCase) -> void:
	var constellation: Node = fixture.find("Constellation")
	var panel: CanvasItem = fixture.find("LensPanel") as CanvasItem
	if constellation == null or panel == null:
		return
	var strip: Rect2i = fixture.window_manager.call("layout_rect")
	equal(constellation.get("open"), false)
	if not fixture.press("LightButton"):
		return
	_expanded(fixture, strip)
	equal(constellation.get("open"), true)
	fixture.step(4999)
	_expanded(fixture, strip)
	equal(constellation.get("open"), true)
	fixture.step(1)
	equal(constellation.get("open"), false)
	equal(fixture.window_manager.call("layout_rect"), strip, "5초 후 접힘")
	if not fixture.press("LensButton"):
		return
	check(panel.is_visible_in_tree(), "렌즈 패널 열림")
	_expanded(fixture, strip)
	if not fixture.press("LensButton"):
		return
	check(not panel.is_visible_in_tree(), "렌즈 패널 닫힘")
	equal(fixture.window_manager.call("layout_rect"), strip, "즉시 접힘")


func _expanded(fixture: SceneCase, strip: Rect2i) -> void:
	var expanded: Rect2i = fixture.window_manager.call("layout_rect")
	check(expanded.size.y > strip.size.y, "창이 위로 펼쳐짐")
	equal(expanded.end.y, strip.end.y, "펼쳐도 하단 고정")


func test_f3_3_rate_label_updates() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f3_3_rate_label_updates", _rate_label.bind(fixture),
			{"unlocked_lens_ids": ["gather", "amplify"],
			"upgrade_levels": {"rotation": 0, "density": 0, "polish": 1}})


func _rate_label(fixture: SceneCase) -> void:
	var label: CanvasItem = fixture.find("RateLabel") as CanvasItem
	if label == null:
		return
	var number: RegEx = RegEx.new()
	number.compile("(^|[^0-9])93([^0-9]|$)")
	check(label.is_visible_in_tree() and number.search(fixture.text_of(label)) != null, "집광 93/분")
	check(fixture.state.call("equip_lens", 1, &"amplify") == true, "증폭 장착")
	number.compile("(^|[^0-9])185([^0-9]|$)")
	check(number.search(fixture.text_of(label)) != null, "집광→증폭 185/분")


func test_f3_5_beam_paths_update() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f3_5_beam_paths_update", _beam_paths.bind(fixture),
			{"unlocked_lens_ids": ["gather", "amplify", "split", "filter_blue"],
			"equipped_lens_ids": ["", "", ""],
			"upgrade_levels": {"rotation": 0, "density": 0, "polish": 2},
			"island_states": {"ursa_major": {"lit": true}}})


func _beam_paths(fixture: SceneCase) -> void:
	var beam: Node = fixture.find("Beam")
	if beam == null:
		return
	var baseline: Array = beam.call("paths", 1)
	if not baseline.size() == 1:
		check(false, "빈 칸 뒤 광선 1개")
		return
	var original: Array = []
	for stage: int in range(4):
		var paths: Array = beam.call("paths", stage)
		if paths.size() != 1:
			check(false, "빈 렌즈 배치에서는 각 칸에 한 갈래")
			return
		equal(int(paths[0].color), -1, "분광 전 색")
		original.append(paths.duplicate(true))
	check(fixture.state.call("equip_lens", 0, &"amplify") == true, "증폭 장착")
	var amplified: Array = beam.call("paths", 1)
	if amplified.size() == 1:
		check(float(amplified[0].width) > float(original[1][0].width), "증폭 뒤 굵어짐")
	else:
		check(false, "증폭은 한 갈래")
	equal(beam.call("paths", 0), original[0], "증폭 앞은 그대로")
	check(fixture.state.call("equip_lens", 0, &"") == true, "증폭 제거")
	check(fixture.state.call("equip_lens", 1, &"split") == true, "분광 장착")
	equal(beam.call("paths", 1), original[1], "분광 앞은 그대로")
	var split: Dictionary = _widths_by_color(beam.call("paths", 2))
	if not _three_colors(split):
		return
	check(fixture.state.call("equip_lens", 2, &"filter_blue") == true, "청색 필터 장착")
	var filter: Dictionary = _widths_by_color(beam.call("paths", 3))
	if not _three_colors(filter):
		return
	check(float(filter[0]) > float(split[0]), "청색 굵어짐")
	for color: int in [1, 2]:
		check(float(filter[color]) < float(split[color]), "나머지 색 가늘어짐")
	equal(_widths_by_color(beam.call("paths", 2)), split, "필터 앞 광선 유지")
	check(fixture.state.call("equip_lens", 2, &"") == true, "필터 제거")
	equal(_widths_by_color(beam.call("paths", 3)), split)
	check(fixture.state.call("equip_lens", 1, &"") == true, "분광 제거")
	for stage: int in range(4):
		equal(beam.call("paths", stage), original[stage], "빈 칸 광선 복원")


func _widths_by_color(paths: Array) -> Dictionary:
	var widths: Dictionary = {}
	equal(paths.size(), 3, "세 갈래")
	for path: Dictionary in paths:
		widths[int(path.color)] = float(path.width)
	return widths


func _three_colors(widths: Dictionary) -> bool:
	var valid: bool = widths.size() == 3 and widths.has(0) and widths.has(1) and widths.has(2)
	check(valid, "청·금·홍 세 색")
	return valid


func test_f4_4_max_level_labels() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f4_4_max_level_labels", _max_level.bind(fixture),
			{"starlight": 1000000.0,
			"unlocked_lens_ids": ["gather", "amplify", "filter_blue"],
			"upgrade_levels": {"rotation": 20, "density": 20, "polish": 2, "net": 5}})


func _max_level(fixture: SceneCase) -> void:
	if not fixture.press("UpgradeButton"):
		return
	var expected: String = str(TranslationServer.translate("UI_MAX_LEVEL"))
	check(expected.contains("최고 단계"), "최고 단계 번역")
	for name: String in ["BuyRotation", "BuyDensity", "BuyPolish", "BuyNet"]:
		var button: BaseButton = fixture.find(name) as BaseButton
		if button == null:
			continue
		check(button.is_visible_in_tree() and fixture.text_of(button).contains(expected),
				name + " 최고 단계 문구")


func test_f5_1_constellation_edges() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f5_1_constellation_edges", _constellation_edges.bind(fixture),
			{"starlight": 320.0}, {"ursa_major": 300})


func _constellation_edges(fixture: SceneCase) -> void:
	var constellation: Node = fixture.find("Constellation")
	if constellation == null:
		return
	equal(constellation.get("drawn_edges"), 0, "점등 전 선 없음")
	if fixture.press("LightButton"):
		fixture.step(4999)
		equal(constellation.get("drawn_edges"), 6, "북두칠성 6개 선")


func test_f6_3_corrupt_save_prompt() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f6_3_corrupt_save_prompt", _corrupt_prompt.bind(fixture), {}, {}, true)


func _corrupt_prompt(fixture: SceneCase) -> void:
	var panel: CanvasItem = fixture.find("NewGamePanel") as CanvasItem
	if panel == null:
		return
	check(panel.is_visible_in_tree(), "새로 시작할지 묻는 화면")
	fixture.step(15000)
	fixture.step(15000)
	check(not FileAccess.file_exists(fixture.save_dir.path_join("save.json")), "확인 전 저장 금지")
	check(panel.is_visible_in_tree(), "확인 전 묻는 화면 유지")
	if not fixture.press("NewGameButton"):
		return
	check(not panel.is_visible_in_tree(), "확인하면 묻는 화면 닫힘")
	near(float(fixture.state.get("starlight")), 0.0)


func test_f6_5_save_error_label() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f6_5_save_error_label", _save_error.bind(fixture),
			{"starlight": 120.0})


func _save_error(fixture: SceneCase) -> void:
	var label: CanvasItem = fixture.find("SaveErrorLabel") as CanvasItem
	if label == null:
		return
	check(not label.is_visible_in_tree(), "저장 실패 전 경고 숨김")
	var old_path: String = fixture.save_dir.path_join("save.json")
	if not FileAccess.file_exists(old_path):
		check(false, "저장 실패 시험용 원본 없음")
		return
	var old: PackedByteArray = FileAccess.get_file_as_bytes(old_path)
	if not fixture.write_file("save.bak", JSON.stringify(fixture.snapshot({"starlight": 110.0}))):
		return
	var backup_path: String = fixture.save_dir.path_join("save.bak")
	var backup: PackedByteArray = FileAccess.get_file_as_bytes(backup_path)
	var temporary: String = fixture.save_dir.path_join("save.tmp")
	if DirAccess.make_dir_absolute(temporary) != OK:
		check(false, "save.tmp 시험 폴더 생성 실패")
		return
	if not fixture.press("OnTopButton"):
		return
	var expected: String = str(TranslationServer.translate("UI_SAVE_FAILED"))
	check(expected.contains("저장하지 못했어요"), "저장 실패 번역")
	check(label.is_visible_in_tree() and fixture.text_of(label).contains(expected), "저장 경고 표시")
	near(float(fixture.state.get("starlight")), 120.0)
	check(FileAccess.file_exists(old_path) and FileAccess.get_file_as_bytes(old_path) == old, "원본 보존")
	check(FileAccess.file_exists(backup_path) and FileAccess.get_file_as_bytes(backup_path) == backup, "백업 보존")
	if DirAccess.remove_absolute(temporary) != OK:
		check(false, "save.tmp 시험 폴더 삭제 실패")
		return
	check(fixture.state.call("equip_lens", 0, &"") == true, "복구 뒤 렌즈 제거")
	check(not label.is_visible_in_tree(), "저장 성공 후 경고 숨김")
	var restored: Dictionary = fixture.read_snapshot()
	var equipped: Array = restored.get("equipped_lens_ids", [])
	check(equipped.size() == 3 and str(equipped[0]).is_empty(), "복구 후 새 변경 저장")


func test_f13_1_island_cost_label() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f13_1_island_cost_label", _island_cost.bind(fixture),
			{"starlight": 120.0}, {"ursa_major": 300})


func _island_cost(fixture: SceneCase) -> void:
	var label: CanvasItem = fixture.find("IslandCostLabel") as CanvasItem
	if label == null:
		return
	check(label.is_visible_in_tree() and fixture.text_of(label).contains("120 / 300"), "점등 진행 표시")
	for index: int in range(200):
		if float(fixture.state.get("starlight")) >= 300.0:
			break
		fixture.step(2000)
	if fixture.press("LightButton"):
		check(not label.is_visible_in_tree(), "점등 뒤 비용 문구 숨김")


func test_f13_2_lighthouse_hint() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f13_2_lighthouse_hint", _lighthouse_hint.bind(fixture),
			{"starlight": 10.0}, {"polish": 10})


func _lighthouse_hint(fixture: SceneCase) -> void:
	var lighthouse: Node = fixture.find("Lighthouse")
	var panel: CanvasItem = fixture.find("LensPanel") as CanvasItem
	var upgrades: CanvasItem = fixture.find("UpgradePanel") as CanvasItem
	var prompt: CanvasItem = fixture.find("NewGamePanel") as CanvasItem
	if lighthouse == null or panel == null or upgrades == null or prompt == null:
		return
	equal(lighthouse.get("blinking"), false)
	check(fixture.state.call("buy_upgrade", &"polish") == true, "연마 구매로 증폭 해금")
	equal(lighthouse.get("blinking"), true, "새 렌즈 안내")
	check(not panel.is_visible_in_tree() and not upgrades.is_visible_in_tree()
			and not prompt.is_visible_in_tree(), "패널 자동 열림 없음")
	for node: Node in fixture.main.find_children("*", "Window", true, false):
		var popup: Window = node as Window
		check(not popup.visible, "팝업 없음")
	if fixture.press("LensButton"):
		check(panel.is_visible_in_tree(), "렌즈 패널 열림")
		equal(lighthouse.get("blinking"), false, "안내 반짝임 종료")
