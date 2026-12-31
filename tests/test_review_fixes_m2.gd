extends "res://tests/helpers/v2_case.gd"
# M2 리뷰에서 나온 문제의 회귀 테스트(승인 목록과 별개).


# Codex 리뷰 2: 처녀자리 연출 끝에 컴퓨터가 잠깐 멈춰도 봄의 대곡선을 건너뛰지 않는다.
func test_review_finale_survives_a_pause() -> void:
	if not ready_v2():
		return
	override(db.get_island(&"virgo"), "light_cost", 100.0)
	await scene("test_review_finale_survives_a_pause", _finale_pause,
			{"starlight": 100.0, "island_states": lit([&"ursa_major", &"bootes"])})


func _finale_pause(fixture) -> void:
	check(game.light_island(&"virgo"), "처녀자리 점등")
	for i in 49:
		fixture.step(100)
	fixture.step(3200)
	var sky: Node = fixture.find("Constellation")
	check(sky.get("finale_open"), "3.2초 멈춘 뒤에도 대곡선이 시작됨")
	for i in 31:
		fixture.step(100)
	check(not sky.get("finale_open") and not sky.get("open"), "3초 뒤 접힘")


# Codex 리뷰 1: 배율이 커서 버튼이 수면 위로 올라와도 띠에서 전부 눌린다.
func test_review_light_button_clickable_above_sea() -> void:
	if not ready_v2():
		return
	await scene("test_review_light_button_clickable_above_sea", _button_clickable, {"starlight": 99999.0})


func _button_clickable(fixture) -> void:
	var wm: Node = fixture.window_manager
	var old: Array = [wm.get("ui_scale"), wm.get("_usable")]
	wm.set("ui_scale", 2.5)
	wm.set("_usable", Rect2i(0, 0, 1366, 720))
	fixture.main.call("_relayout")
	_check_button(fixture)
	wm.set("ui_scale", old[0])
	wm.set("_usable", old[1])
	fixture.main.call("_relayout")


func _check_button(fixture) -> void:
	var geo: Object = fixture.main.get("_geo")
	var button: Control = fixture.find("LightButton") as Control
	var rect := Rect2(button.position, button.size)
	check(rect.position.y < float(geo.get("sea_top")), "이 배율에서는 버튼이 수면 위로 나옴(시험 조건)")
	var polygon: PackedVector2Array = fixture.main.call("click_polygon")
	for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.get_center()]:
		var inside: Vector2 = corner.move_toward(rect.get_center(), 2.0)
		check(Geometry2D.is_point_in_polygon(inside, polygon), "버튼의 %s 눌림" % inside)


# Codex 리뷰(4번 단계) 2: 절전에서 깨어나면 한 번만 저장한다. 두 번 저장하면 백업까지 보상 뒤 상태로 바뀐다.
func test_review_wake_keeps_backup_before_reward() -> void:
	if not ready_v2():
		return
	two_per_second()
	await scene("test_review_wake_backup", _wake_backup, _asleep_save())


func _asleep_save() -> Dictionary:
	return {"starlight": 50.0, "equipped_lens_ids": NO_LENS, "island_states": lit(SPRING), "saved_at_utc": now}


# 2시간 잠든 것처럼 두 시계를 함께 옮긴다.
func _sleep_two_hours(fixture) -> void:
	now += 2 * HOUR
	fixture.main.set("_last_ms", Time.get_ticks_msec() - 2 * HOUR * 1000)


func _wake_backup(fixture) -> void:
	_sleep_two_hours(fixture)
	fixture.main.call("_process", 0.0)
	near(game.starlight, 7250.0, 0.001, "절전 보상")
	near(fixture.read_snapshot().get("starlight", -1.0), 7250.0, 0.001, "바로 저장됨")
	var backup: Variant = JSON.parse_string(FileAccess.get_file_as_string(fixture.save_dir.path_join("save.bak")))
	near(backup.starlight if backup is Dictionary else -1.0, 50.0, 0.001, "백업은 보상 전 상태")
	fixture.main.call("_process", 0.0)
	near(game.starlight, 7250.0, 0.001, "다음 화면에서 또 주지 않음")


# Codex 리뷰(4번 단계) 3: 깨어난 뒤 첫 화면을 그리기 전에 종료해도 절전 보상을 잃지 않는다.
func test_review_quit_right_after_wake_keeps_reward() -> void:
	if not ready_v2():
		return
	two_per_second()
	await scene("test_review_quit_after_wake", _quit_after_wake, _asleep_save())


func _quit_after_wake(fixture) -> void:
	fixture.main.set_process(true)   # 실제 게임처럼 시계가 도는 상태
	_sleep_two_hours(fixture)
	fixture.window_manager.call("request_quit")
	equal(fixture.quit_count, 1, "종료됨")
	near(fixture.quit_snapshot.get("starlight", -1.0), 7250.0, 0.001, "보상까지 저장하고 종료")


# 5번 단계(Claude 리뷰): 섬 단계는 저장 파일을 거쳐도 남고, 점등하면 남은 별빛으로 다음 섬이 깨어난다.
func test_review_stage_survives_save_file() -> void:
	if not ready_v2(["island_stage"]):
		return
	override(db.get_island(&"ursa_major"), "light_cost", 900.0)
	override(db.get_island(&"bootes"), "light_cost", 900.0)
	await scene("test_review_stage_file", _stage_file, {"starlight": 1500.0})


func _stage_file(fixture) -> void:
	var changed: Array = []
	var listen := func(id: StringName) -> void: changed.append(id)
	game.stage_changed.connect(listen)
	check(game.light_island(&"ursa_major"), "점등")
	game.stage_changed.disconnect(listen)
	equal(game.island_stage(&"bootes"), 2, "남은 600으로 목동자리 2단계")
	check(changed.count(&"ursa_major") == 1 and changed.count(&"bootes") == 1, "두 섬이 한 번씩 알림: %s" % [changed])
	game.starlight = 100.0
	check(saves.commit(game.make_snapshot()), "저장")
	fixture.stop_main()
	if fixture.start_main():
		equal(game.island_stage(&"bootes"), 2, "파일로 다시 켜도 2단계")
		equal(game.island_stage(&"ursa_major"), 3, "밝힌 섬은 3단계")


# 5번 단계(Claude 리뷰): 저장된 단계 값이 이상해도 0~2로 정리한다.
func test_review_broken_stage_values() -> void:
	if not ready_v2(["island_stage"]):
		return
	for item: Array in [["2", 0], [-3, 0], [NAN, 0], [INF, 0], [1e300, 2], [1.7, 1], [null, 0], [[], 0], [true, 0]]:
		game.initialize({"island_states": {"ursa_major": {"lit": false, "stage": item[0]}}}, 1)
		equal(game.island_stage(&"ursa_major"), item[1], "저장된 단계 %s" % [item[0]])
		check(saves.call("_matches", game.make_snapshot(), PlayerState.normalize(game.make_snapshot(), db.get_catalog())),
				"정리한 상태는 다시 저장됨: %s" % [item[0]])


# 5번 단계(Claude 리뷰): 창문은 1/3, 2/3, 전부로 늘고 1단계에도 하나는 켜진다.
func test_review_window_counts() -> void:
	var view: GDScript = load("res://scripts/world/island_view.gd")
	for total: int in range(3, 16):
		var one: int = view.lit_window_count(1, total)
		var two: int = view.lit_window_count(2, total)
		check(view.lit_window_count(0, total) == 0 and one >= 1 and two > one and two < total \
				and view.lit_window_count(3, total) == total, "창문 %d개: %d, %d" % [total, one, two])


# 6번 단계(준엽님 결정 2026-12-27): 처녀자리는 은색 별빛을 세지 않는다. 분광을 지나 청색이 된 갈래도 마찬가지다.
func test_review_virgo_ignores_silver() -> void:
	if not ready_v2(["quest"]):
		return
	override(db.get_rules(), "rare_probability", 1.0)
	start(lenses(["amplify", "split", "filter_blue"]))
	game.collect_packet(spawn_one())   # 은색 하나, 청색 갈래 30 × 클릭 2배
	near(game.quest(&"virgo").progress, 0.0, 0.0001, "처녀자리는 은색을 안 셈")
	near(game.quest(&"ursa_major").progress, 60.0, 0.0001, "큰곰자리는 은색도 셈")
	restore()


# 6번 단계: 셋째 섬을 밝힐 때쯤(밀도 19단계) 알맞은 렌즈면 끝나고, 평소 렌즈는 최고 단계에서 클릭해도 안 끝난다.
func test_review_virgo_needs_other_lenses() -> void:
	if not ready_v2(["quest"]):
		return
	no_silver()
	for item: Array in [[["gather", "amplify", "filter_blue"], 19, false, true], [["amplify", "split", "filter_blue"], 20, true, false]]:
		var data := lenses(item[0])
		data["upgrade_levels"]["density"] = item[1]
		start(data)
		for i in 40:
			var id: int = spawn_one()
			if item[2]:
				game.collect_packet(id)
		arrive()
		equal(game.quest(&"virgo").done, item[3], "밀도 %d단계 %s" % [item[1], item[0]])
	restore()


# 6번 단계: 진행 때마다 저장하지 않고, 끝났을 때 한 번만 저장한다.
func test_review_quest_saves_only_when_done() -> void:
	if not ready_v2(["quest"]):
		return
	no_silver()
	override(db.get_island(&"ursa_major"), "quest_target", 5.0)
	await scene("test_review_quest_saves", func(fixture) -> void:
		var count: Array = [0]
		var listen := func() -> void: count[0] += 1
		saves.save_succeeded.connect(listen)
		for i in 28:
			fixture.step(100)
		check(game.quest(&"ursa_major").progress > 0.0 and count[0] == 0, "진행 중에는 저장 안 함: %d번" % count[0])
		for i in 60:
			fixture.step(100)
		saves.save_succeeded.disconnect(listen)
		check(game.quest(&"ursa_major").done and count[0] == 1, "끝날 때 한 번 저장: %d번" % count[0]),
		lenses(["split", "gather"], [&"ursa_major"]))


# 6번 단계: 저장된 의뢰 값이 이상해도 안전하게 정리하고, 어두운 섬의 의뢰는 0이다.
func test_review_broken_quest_values() -> void:
	if not ready_v2(["quest"]):
		return
	for bad: Variant in ["9", -5, NAN, INF, null, [], true]:
		game.initialize({"island_states": lit([&"ursa_major"]), "quests": {"ursa_major": {"progress": bad, "done": "yes"}}}, 1)
		near(game.quest(&"ursa_major").progress, 0.0, 0.0001, "진행 %s" % [bad])
		equal(game.quest(&"ursa_major").done, false, "끝남 값이 이상하면 안 끝남")
	for bad: Variant in [[], "x", 3, {"virgo": 7}, {"virgo": {"progress": 99.0, "done": true}}]:
		game.initialize({"quests": bad}, 1)
		equal(game.quest(&"virgo").done, false, "어두운 섬 %s" % [bad])
		near(game.quest(&"virgo").progress, 0.0, 0.0001, "어두운 섬 %s" % [bad])


# 6번 단계 Codex 리뷰 1: 의뢰 칸의 모양이 깨진 저장은 다른 칸처럼 백업으로 이어 간다(F6-2). 칸이 없는 예전 저장은 정상.
func test_review_broken_quests_use_backup() -> void:
	if not ready_v2(["quest"]):
		return
	var data := lenses(["split", "gather"], [&"ursa_major"])
	for item: Array in [["x", false], [[], false], [{"ursa_major": 7}, false], [{"ursa_major": {"done": "yes"}}, false],
			[{"ursa_major": {"progress": "9"}}, false], [{"ursa_major": {"progress": 9.0, "done": true}}, true], [{}, true]]:
		data["quests"] = item[0]
		equal(saves._valid_snapshot(_full(data)), item[1], "의뢰 칸 %s" % [item[0]])
	data.erase("quests")
	equal(saves._valid_snapshot(_full(data)), true, "의뢰 칸이 없는 예전 저장")


func _full(data: Dictionary) -> Dictionary:
	var full := {"schema_version": 1, "starlight": 0.0, "unlocked_lens_ids": [], "equipped_lens_ids": [],
			"upgrade_levels": {}, "island_states": {}, "settings": {}}
	full.merge(data, true)
	return full


# F22-9: 의뢰가 시작되면 "의뢰", 끝나면 "완료"를 칸을 열 때까지 보여 주고, 본 것은 다시 켜도 안 나온다.
func test_review_quest_mark_until_opened() -> void:
	if not ready_v2(["quest_mark", "see_quest", "quest_seen"]):
		return
	no_silver()
	override(db.get_island(&"ursa_major"), "light_cost", 10.0)
	override(db.get_island(&"ursa_major"), "quest_target", 5.0)
	var data := lenses(NO_LENS, [], 10.0)
	await scene("test_review_quest_mark", _quest_mark, data)


func _mark(fixture, wanted: String, label: String) -> void:
	equal(shown(fixture, "QuestMark"), wanted != "", label + " 표시")
	if wanted != "":
		equal(label_text(fixture, "QuestMark"), phrase(wanted), label + " 글")


func _quest_mark(fixture) -> void:
	_mark(fixture, "", "어두운 섬")
	check(game.light_island(&"ursa_major"), "점등")
	_mark(fixture, "", "점등 연출 중")
	set_lenses(["split", "gather"])   # 분광은 큰곰자리를 밝혀야 생긴다
	for i in 80:   # 5초 연출이 끝날 때까지. 의뢰가 먼저 끝나지 않게 별빛은 버린다.
		game.packets.clear()
		fixture.step(100)
	_mark(fixture, "UI_QUEST_MARK_NEW", "시작")
	fixture.main.show_island(&"ursa_major")
	_mark(fixture, "", "칸을 연 뒤")
	fixture.main.show_island(&"")
	_mark(fixture, "", "칸을 닫은 뒤")
	if not await fixture.reload_main():   # 종료 저장 없이 꺼진 경우
		return
	_mark(fixture, "", "다시 켠 뒤")
	for i in 200:
		fixture.step(100)
	check(game.quest(&"ursa_major").done, "의뢰 끝남")
	_mark(fixture, "UI_QUEST_MARK_DONE", "완료")
	if not await fixture.reload_main():
		return
	_mark(fixture, "UI_QUEST_MARK_DONE", "안 보고 다시 켠 뒤 완료")
	fixture.main.show_island(&"ursa_major")
	_mark(fixture, "", "완료 칸을 연 뒤")
	if await fixture.reload_main():
		_mark(fixture, "", "완료를 보고 다시 켠 뒤")


# F22-9: 칸을 열어 둔 채 의뢰가 끝나면 이미 본 것이다.
func test_review_quest_done_while_open() -> void:
	if not ready_v2(["quest_mark"]):
		return
	no_silver()
	override(db.get_island(&"ursa_major"), "quest_target", 5.0)
	await scene("test_review_quest_done_open", func(fixture) -> void:
		fixture.main.show_island(&"ursa_major")
		for i in 200:
			fixture.step(100)
		check(game.quest(&"ursa_major").done, "의뢰 끝남")
		equal(game.quest_mark(&"ursa_major"), "", "열어 둔 칸에서 이미 봄"), lenses(["split", "gather"], [&"ursa_major"]))


# F22-9: 표시가 없던 예전 저장도 정상으로 열리고, 이상한 값은 안 본 것으로 친다.
func test_review_quest_seen_values() -> void:
	if not ready_v2(["quest_mark", "see_quest"]):
		return
	start_m1()
	equal(game.quest_mark(&"ursa_major"), "new", "M1 저장은 한 번 보임")
	equal(game.quest_mark(&"bootes"), "", "어두운 섬")
	game.see_quest(&"bootes")
	game.see_quest(&"no_such")
	equal(game.quest_mark(&"ursa_major"), "new", "다른 섬을 봐도 그대로")
	for item: Array in [[1, false, ""], [2, false, ""], [1, true, "done"], [2, true, ""], [0, true, "done"], ["1", false, "new"],
			[-1, false, "new"], [NAN, false, "new"], [1.5, false, "new"], [true, false, "new"], [null, false, "new"], [[], false, "new"]]:
		var quests := {"ursa_major": {"progress": 1.0, "done": item[1], "seen": item[0]}}
		var data := lenses(["split", "gather"], [&"ursa_major"])
		data["quests"] = quests
		check(saves._valid_snapshot(_full(data)), "저장은 정상: %s" % [item])
		start(data)
		equal(game.quest_mark(&"ursa_major"), item[2], "본 표시 %s" % [item])
		check(saves.call("_matches", game.make_snapshot(), PlayerState.normalize(game.make_snapshot(), db.get_catalog())),
				"다시 저장됨: %s" % [item])


# F22-10: 렌즈 패널에 가장 최근에 밝힌 섬의 진행 중인 의뢰 한 줄이 나오고 렌즈를 바꾸면 바로 바뀐다.
func test_review_lens_panel_quest_line() -> void:
	if not ready_v2(["current_quest"]):
		return
	var data := lenses(["split", "gather", "amplify"], [&"ursa_major", &"bootes"])
	await scene("test_review_lens_quest", _lens_quest, data)


func _lens_quest(fixture) -> void:
	equal(game.current_quest(), &"bootes", "가장 최근에 밝힌 섬")
	if not fixture.press("LensButton"):
		return
	var line: String = label_text(fixture, "LensQuestLabel")
	check(line.contains(phrase("ISLAND_BOOTES_NAME")) and line.contains(phrase("UI_QUEST_BOOTES")), "섬 이름과 조건: " + line)
	check(not line.contains(phrase("ISLAND_URSA_MAJOR_NAME")), "하나만")
	check(line.contains(phrase("UI_QUEST_INACTIVE")), "렌즈 3개면 안 모임: " + line)
	game.equip_lens(2, &"")
	line = label_text(fixture, "LensQuestLabel")
	check(not line.contains(phrase("UI_QUEST_INACTIVE")) and line.contains("75,000"), "하나를 빼면 바로 진행: " + line)
	game._quests[&"bootes"].done = true
	equal(game.current_quest(), &"ursa_major", "끝난 것은 빼고 그 전 섬")
	game._quests[&"ursa_major"].done = true
	equal(game.current_quest(), &"", "진행 중인 것이 없음")
	game.quest_changed.emit(&"ursa_major")
	check(not shown(fixture, "LensQuestLabel"), "없으면 숨김")


# Codex 리뷰: 칸을 열어 둔 채 의뢰가 끝나도 한 번만 저장한다(두 번이면 백업까지 끝난 뒤 상태가 된다).
func test_review_quest_done_while_open_saves_once() -> void:
	if not ready_v2(["quest_mark"]):
		return
	no_silver()
	override(db.get_island(&"ursa_major"), "quest_target", 5.0)
	await scene("test_review_quest_open_save", func(fixture) -> void:
		fixture.main.show_island(&"ursa_major")
		var count: Array = [0]
		var listen := func() -> void: count[0] += 1
		saves.save_succeeded.connect(listen)
		for i in 60:
			fixture.step(100)
		saves.save_succeeded.disconnect(listen)
		check(game.quest(&"ursa_major").done, "의뢰 끝남")
		equal(count[0], 1, "저장 횟수")
		if await fixture.reload_main():
			equal(game.quest_mark(&"ursa_major"), "", "본 것도 그 저장에 들어 있음"),
		lenses(["split", "gather"], [&"ursa_major"]))


const WINDOW_SETTINGS := {"mode": "window", "size": "small", "always_on_top": true, "screen": 0}


# F10-3: 점등 연출이 시작되면 항해도가 닫히고, 끝날 때까지 버튼이 잠긴다. 봄의 대곡선까지 기다린다.
func test_review_atlas_closes_for_cinematic() -> void:
	if not ready_v2():
		return
	override(db.get_island(&"virgo"), "light_cost", 100.0)
	await scene("test_review_atlas_cinematic", _atlas_cinematic, {"starlight": 100.0,
			"island_states": lit([&"ursa_major", &"bootes"]), "settings": WINDOW_SETTINGS})


func _atlas_cinematic(fixture) -> void:
	if not fixture.press("AtlasButton"):
		return
	check(shown(fixture, "AtlasPanel"), "항해도가 열림")
	check(game.light_island(&"virgo"), "처녀자리 점등")
	check(not shown(fixture, "AtlasPanel"), "연출이 시작되면 닫힘")
	var button: Button = fixture.find("AtlasButton")
	var sky: Node = fixture.find("Constellation")
	var finale: bool = false
	for i in 150:
		if not sky.get("open"):
			break
		finale = finale or sky.get("finale_open")
		check(button.disabled, "연출 중 버튼 잠김 %d" % i)
		fixture.main.call("_toggle_atlas")
		check(not shown(fixture, "AtlasPanel"), "연출 중에는 안 열림 %d" % i)
		fixture.step(100)
	check(finale, "봄의 대곡선까지 봄")
	check(not sky.get("open"), "연출이 끝남")
	check(not button.disabled, "끝나면 풀림")
	if fixture.press("AtlasButton"):
		check(shown(fixture, "AtlasPanel"), "다시 열림")


# F10-4: 항해도가 열린 동안 섬 글자가 숨는다.
func test_review_atlas_hides_island_labels() -> void:
	if not ready_v2():
		return
	await scene("test_review_atlas_labels", _atlas_labels, {"starlight": 50.0,
			"island_states": lit([&"ursa_major"]), "settings": WINDOW_SETTINGS})


func _atlas_labels(fixture) -> void:
	var names: Array = ["IslandCostPanel_bootes", "LightButton_bootes", "QuestMark"]
	for item: String in names:
		check(shown(fixture, item), "처음에는 보임 " + item)
	if not fixture.press("AtlasButton"):
		return
	fixture.main.hover_island(&"ursa_major")
	fixture.step(100)   # 별빛이 바뀌어도 다시 나오지 않는다
	game.balance_changed.emit(game.starlight)
	for item: String in names + ["IslandNameLabel"]:
		check(not shown(fixture, item), "항해도가 열리면 숨김 " + item)
	fixture.main.hover_island(&"")
	if fixture.press("AtlasButton"):
		for item: String in names:
			check(shown(fixture, item), "닫으면 다시 보임 " + item)


# F10-5: "의뢰:"를 붙이고, 봄은 크게, 잠긴 세 계절은 작은 한 줄.
func test_review_atlas_layout() -> void:
	if not ready_v2():
		return
	await scene("test_review_atlas_layout", _atlas_layout, {"island_states": lit([&"ursa_major"]), "settings": WINDOW_SETTINGS})


func _atlas_layout(fixture) -> void:
	if not fixture.press("AtlasButton") or not fixture.press("AtlasEntry_ursa_major"):
		return
	await fixture.tree.process_frame
	await fixture.tree.process_frame
	equal(label_text(fixture, "AtlasQuestLabel"), "의뢰: " + phrase("UI_QUEST_URSA_MAJOR"), "의뢰 조건")
	var spring: Rect2 = fixture.find("AtlasSeason_spring").get_global_rect()
	var summer: Rect2 = fixture.find("AtlasSeason_summer").get_global_rect()
	for season: String in ["summer", "autumn", "winter"]:
		var cell: Rect2 = fixture.find("AtlasSeason_" + season).get_global_rect()
		check(cell.has_area() and absf(cell.position.y - summer.position.y) < 1.0, "같은 줄 " + season)
		check(cell.position.y >= spring.end.y - 1.0, "봄 아래 " + season)
		check(spring.get_area() > cell.get_area() * 4.0, "봄이 훨씬 큼 " + season)


# F18-5: 가장 좁은 창과 1366 띠에서 두 언어의 모든 칸이 화면 안에 있고 버튼 글이 안 잘린다.
func test_review_everything_fits_when_narrow() -> void:
	if not ready_v2(["current_quest"]):
		return
	var data := lenses(["split", "gather", "amplify"], SPRING, 9999999.0)
	data["upgrade_levels"] = {"rotation": 15, "density": 15, "polish": 2, "net": 1}
	for mode: String in ["window", "strip"]:
		data["settings"] = {"mode": mode, "size": "small", "always_on_top": true, "screen": 0}
		await scene("test_review_fits_" + mode, _fits.bind(mode), data)


func _fits(fixture, mode: String) -> void:
	var wm: Node = fixture.window_manager
	var old: Array = [wm.get("ui_scale"), wm.get("_usable")]
	var narrow: bool = mode == "window"
	wm.get("_timer").stop()   # 1.5초마다 화면 크기를 되돌린다
	for ui: float in ([1.0, 1.25, 1.5, 2.0] if narrow else [1.0, 1.25, 1.5]):   # 200%는 창의 가장 작은 폭도 넓어진다
		for language: String in ["ko", "en"]:
			TranslationServer.set_locale(language)
			wm.set("ui_scale", ui)
			wm.set("_usable", Rect2i(Vector2i.ZERO, wm.call("min_window")) if narrow else Rect2i(0, 0, 1366, 728))
			wm.call("_apply")
			await fixture.tree.process_frame
			var label := "%s %s %s" % [mode, ui, language]
			await _check_inside(fixture, "Bar", label)
			saves.save_failed.emit()
			await _check_inside(fixture, "Bar", label + " 저장 오류")
			saves.save_succeeded.emit()
			var openers: Array = [["LensPanel", "LensButton"], ["UpgradePanel", "UpgradeButton"], ["VoyagePanel", "VoyageButton"]]
			if narrow:
				openers.append(["AtlasPanel", "AtlasButton"])
			for item: Array in openers:
				if fixture.press(item[1]):
					await _check_inside(fixture, item[0], label)
					fixture.press(item[1])
			for id: StringName in SPRING:
				fixture.main.show_island(id)
				await _check_inside(fixture, "IslandPanel", "%s %s" % [label, id])
				fixture.main.show_island(&"")
			for item: Array in [["ReturnCard", "_return_card"], ["NewGamePanel", "_new_game_panel"]]:
				var panel: Control = fixture.main.get(item[1])
				if item[0] == "ReturnCard":
					panel.show_reward(9999999.0, true)
				panel.visible = true
				fixture.main.call("_relayout")
				await _check_inside(fixture, item[0], label)
				panel.visible = false
				fixture.main.call("_relayout")
	wm.set("ui_scale", old[0])
	wm.set("_usable", old[1])
	wm.get("_timer").start()


func _check_inside(fixture, panel_name: String, label: String) -> void:
	for i in 3:
		await fixture.tree.process_frame
	var geo: SceneGeometry = fixture.main.get("_geo")
	equal(geo.width, 1366 if label.begins_with("strip") else (852 if label.begins_with("window 2") else 640), "화면 너비 " + label)
	var panel: Control = fixture.find(panel_name)
	check(panel.is_visible_in_tree(), "%s 열림 (%s)" % [panel_name, label])
	var area := Rect2(0, 0, geo.width, geo.height if panel_name == "Bar" else geo.bar_top).grow(0.6)
	var place: Rect2 = panel.get_global_rect()
	check(area.encloses(place), "%s가 화면 안 %s / %s (%s)" % [panel_name, place, area, label])
	for node: Node in panel.find_children("*", "Control", true, false):
		if not (node is Button or node is Label) or not node.is_visible_in_tree():
			continue
		var rect: Rect2 = node.get_global_rect()
		check(rect.position.x >= place.position.x - 0.6 and rect.end.x <= place.end.x + 0.6,
				"%s.%s가 옆으로 안 넘침 %s / %s (%s)" % [panel_name, node.name, rect, place, label])
		if panel_name != "AtlasPanel":   # 항해도는 모자라면 세로로 넘겨 본다
			check(rect.end.y <= place.end.y + 0.6, "%s.%s가 아래로 안 넘침 (%s)" % [panel_name, node.name, label])
		if node is Button:
			check(rect.size.x + 0.6 >= node.get_combined_minimum_size().x, "%s 버튼 글이 안 잘림 (%s)" % [node.name, label])


# F18-1: 이상한 언어 값은 저장하지 않은 것으로 보고 저장 파일은 그대로 연다.
func test_review_language_values() -> void:
	if not ready_v2():
		return
	for item: Array in [["ko", "ko"], ["en", "en"], ["", ""], ["fr", ""], [1, ""], [null, ""], [["en"], ""], ["EN", ""]]:
		var data := lenses(["split"], [&"ursa_major"], 12.0)
		data["settings"] = {"mode": "strip", "size": "small", "always_on_top": true, "screen": 0, "language": item[0]}
		check(saves._valid_snapshot(_full(data)), "저장은 정상: %s" % [item])
		start(data)
		equal(game.settings.get("language"), item[1], "언어 %s" % [item])
		equal(game.starlight, 12.0, "별빛 그대로")


# 캡처에서 찾음: 배율이 바뀐 뒤 [밝히기]가 비용 숫자를 덮고, 좁은 창에서 두 섬의 표시가 붙어 보였다.
func test_review_island_labels_apart_when_scaled() -> void:
	if not ready_v2(["quest_mark"]):
		return
	for mode: String in ["window", "strip"]:
		await scene("test_review_labels_apart_" + mode, _labels_apart.bind(mode), {"starlight": 123456.0,
				"island_states": lit([&"ursa_major", &"bootes"]),
				"settings": {"mode": mode, "size": "small", "always_on_top": true, "screen": 0}})


func _labels_apart(fixture, mode: String) -> void:
	var wm: Node = fixture.window_manager
	var old: Array = [wm.get("ui_scale"), wm.get("_usable")]
	wm.get("_timer").stop()
	for ui: float in [1.5, 1.25, 1.0]:
		for language: String in ["ko", "en"]:
			TranslationServer.set_locale(language)
			wm.set("ui_scale", ui)
			wm.set("_usable", Rect2i(Vector2i.ZERO, wm.call("min_window")) if mode == "window" else Rect2i(0, 0, 1366, 728))
			wm.call("_apply")
			for i in 3:
				await fixture.tree.process_frame
			var label := "%s %s %s" % [mode, ui, language]
			var cost: Rect2 = fixture.find("IslandCostPanel_virgo").get_global_rect()
			var light: Rect2 = fixture.find("LightButton_virgo").get_global_rect()
			check(not cost.intersects(light), "비용과 [밝히기]가 안 겹침 %s / %s (%s)" % [cost, light, label])
			var marks: Array[Rect2] = []
			for item: String in ["QuestMark", "QuestMark_bootes"]:
				check(shown(fixture, item), "표시가 보임 %s (%s)" % [item, label])
				marks.append(fixture.find(item).get_global_rect())
				check(not marks[-1].intersects(cost) and not marks[-1].intersects(light), "표시가 비용 줄에 안 가림 %s %s / %s (%s)" % [item, marks[-1], cost, label])
			check(not marks[0].grow_individual(4, 0, 4, 0).intersects(marks[1]), "두 표시가 떨어져 있음 %s (%s)" % [marks, label])
	wm.set("ui_scale", old[0])
	wm.set("_usable", old[1])
	wm.get("_timer").start()


# 준엽님 8번 화면 확인: 작은 섬의 수면 바로 윗줄(양 끝)을 누르면 의뢰 칸이 안 열렸다. 그림보다 조금 넓게 눌린다.
func test_review_small_island_click_margin() -> void:
	if not ready_v2(["current_quest"]):
		return
	for mode: String in ["strip", "window"]:
		for size: String in ["small", "medium"]:
			await scene("test_review_island_click_%s_%s" % [mode, size], _small_island_click.bind(mode + " " + size),
					{"island_states": lit([&"ursa_major", &"bootes"]),
					"settings": {"mode": mode, "size": size, "always_on_top": true, "screen": 0}})


func _small_island_click(fixture, label: String) -> void:
	var geo: SceneGeometry = fixture.main.get("_geo")
	var polygon: PackedVector2Array = fixture.main.call("click_polygon")
	var small: Array[StringName] = []
	for id: StringName in geo.ids:
		if id != geo.focus_id:
			small.append(id)
	if not fixture.check(small.size() == 2, "작은 섬이 둘(시험 조건)"):
		return
	for id: StringName in small:
		for part: float in [0.01, 0.5, 0.99]:
			for y: int in [-2, -1, 0, 1]:
				equal(_open_by_click(fixture, id, part, 0.0, y), id, "%s를 누름 (%s, 수면%+d) %s" % [id, part, y, label])
	# 그림 바깥쪽 옆 조금은 열리고, 멀면 안 열린다. 두 섬 사이는 가까운 섬이 열린다.
	for item: Array in [[small[0], 0.0, -1.0], [small[1], 1.0, 1.0]]:
		var id: StringName = item[0]
		var side: float = item[2]
		equal(_open_by_click(fixture, id, item[1], side * 2.0, 1), id, "%s 바로 옆 %s" % [id, label])
		equal(_open_by_click(fixture, id, item[1], side * 8.0, 1), &"", "%s에서 먼 바다 %s" % [id, label])
		# 넓어진 만큼 바탕화면 클릭을 막지는 않는다(수면 위, 그림 옆).
		fixture.main.show_island(&"")
		if label.begins_with("strip") and side < 0.0:   # 오른쪽 옆은 금빛 별 자리라 원래 막혀 있다
			var place: Rect2 = geo.place(id)
			check(not Geometry2D.is_point_in_polygon(Vector2(place.position.x - geo.dot * 2.0, geo.sea_top - geo.dot * 3.0), polygon),
					"%s 옆 하늘은 바탕화면 %s" % [id, label])
	# 그 클릭으로 별빛을 모았으면 의뢰 칸을 열지 않는다.
	fixture.main.show_island(&"")
	var top := Vector2(geo.place(small[0]).get_center().x, geo.sea_top - 1.0)
	fixture.main.call("_click_island", top, int(fixture.main.get("_manual_clicks")) - 1)
	check(not fixture.main.get("_island_panel").visible, "별빛을 모은 클릭은 별빛만 " + label)


# 칸이 닫힌 상태의 자리로 누른다(띠는 칸이 열리면 위로 커져 수면의 y가 달라진다).
func _open_by_click(fixture, id: StringName, part: float, dots: float, y: int) -> StringName:
	fixture.main.show_island(&"")
	var geo: SceneGeometry = fixture.main.get("_geo")
	var place: Rect2 = geo.place(id)
	var point := Vector2(place.position.x + place.size.x * part + dots * geo.dot, geo.sea_top + y)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = point + Vector2(0, fixture.window_manager.get("extra_height"))
	event.global_position = event.position
	fixture.tree.root.push_input(event, true)
	var panel: Control = fixture.main.get("_island_panel")
	return panel.get("island_id") if panel.visible else &""


# 준엽님 확인(10번): 별똥별이 금빛 별 옆을 지나 헷갈리고 작았다. 지나는 내내 떨어져 있고 하늘 안에만 그린다.
func test_review_meteor_clear_of_gold_star() -> void:
	if not ready_v2(["meteor_ms"]):
		return
	for ids: Array in [[&"ursa_major"], [&"ursa_major", &"bootes"], SPRING]:
		for size: String in ["small", "large"]:
			no_silver()  # scene()이 끝날 때마다 규칙이 되돌아간다
			override(db.get_rules(), "meteor_min_ms", 1000)
			override(db.get_rules(), "meteor_max_ms", 1000)
			await scene("test_review_meteor_clear_%d_%s" % [ids.size(), size], _meteor_clear, {"island_states": lit(ids),
					"settings": {"mode": "strip", "size": size, "always_on_top": true, "screen": 0}})
	restore()


func _meteor_clear(fixture) -> void:
	var geo: SceneGeometry = fixture.main.get("_geo")
	var star: Rect2 = fixture.main.get("_restored").marker_rect()
	var view: Control = fixture.find("MeteorView")
	var seen := 0
	for i in 100:
		fixture.step(100)
		var place: Rect2 = view.call("region")
		if not place.has_area():
			continue
		seen += 1
		check(not place.grow(3.0 * geo.dot).intersects(star), "금빛 별과 떨어짐 %s / %s" % [place, star])
		check(Rect2(0, 0, geo.width, geo.sea_top).encloses(place), "하늘 안 %s" % place)
	check(seen > 80, "별똥별이 보였음(시험 조건) %d" % seen)


# 11번: 띠에서 배와 상자는 바탕화면 클릭을 더 막지 않는다. 배는 늘 바다 안에 있다.
func test_review_ship_blocks_nothing() -> void:
	if not ready_v2(["voyage"]):
		return
	for mode: String in ["strip", "window"]:
		await scene("test_review_ship_" + mode, _ship_blocks_nothing, {"island_states": lit(SPRING),
				"settings": {"mode": mode, "size": "small", "always_on_top": true, "screen": 0}})
	restore()


func _ship_blocks_nothing(fixture) -> void:
	var main: Node = fixture.main
	var ship: Control = main.get("_ship")
	main.call("_relayout")
	var before: PackedVector2Array = main.click_polygon()
	check(not ship.get("_rect").has_area(), "쉬는 중에는 배가 없음")
	check(game.start_voyage(15), "출항")
	var spots := {}
	for left: int in [900000, 700000, 450000, 200000, 100]:
		game.voyage.remaining_ms = left
		ship.call("refresh")
		_ship_inside(main, ship, before, "남은 %d" % left)
		spots[ship.get("_rect").position.x] = true
	check(spots.size() >= 3, "배가 움직임 %s" % [spots.keys()])
	game.advance(100)
	equal(game.voyage.status, "box", "상자")
	main.call("_relayout")
	_ship_inside(main, ship, before, "상자")
	equal(ship.mouse_filter, Control.MOUSE_FILTER_IGNORE, "배는 클릭을 먹지 않음")


func _ship_inside(main: Node, ship: Control, before: PackedVector2Array, label: String) -> void:
	var geo: SceneGeometry = main.get("_geo")
	var place: Rect2 = ship.get("_rect")
	check(place.has_area(), "배가 보임 " + label)
	check(Rect2(0, geo.sea_top, geo.width, geo.bar_top - geo.sea_top).encloses(place), "바다 안 %s %s" % [label, place])
	equal(main.click_polygon(), before, "클릭 영역 그대로 " + label)


# F9-3: 한 번 누르고 그냥 두거나 칸을 닫으면 처음부터 다시 물어본다.
func test_review_voyage_cancel_forgets() -> void:
	if not ready_v2(["voyage"]):
		return
	await scene("test_review_voyage_cancel", func(fixture) -> void:
		fixture.press("VoyageButton")
		fixture.press("VoyageStart15")
		fixture.press("VoyageCancelButton")
		for i in 60:
			fixture.step(100)
		fixture.press("VoyageCancelButton")
		equal(game.voyage.status, "sailing", "6초 뒤 누름은 첫 번째")
		fixture.press("VoyageButton")
		fixture.press("VoyageButton")
		fixture.press("VoyageCancelButton")
		equal(game.voyage.status, "sailing", "닫았다 열면 첫 번째")
		fixture.press("VoyageCancelButton")
		equal(game.voyage.status, "idle", "이어 누르면 취소"))


# F9-4·F6-2: 깨진 항해 기록은 백업으로 이어 가고, 항해가 없던 예전 저장은 정상이다.
func test_review_broken_voyage_uses_backup() -> void:
	if not ready_v2(["voyage"]):
		return
	var good := {"status": "sailing", "duration_ms": 900000, "remaining_ms": 1000, "earned": 10.0, "box": 0.0,
			"today": "2027-01-05", "today_seconds": 0.0, "total_seconds": 0.0}
	var data := lenses(["split", "gather"], [&"ursa_major"])
	equal(saves._valid_snapshot(_full(data)), true, "항해가 없는 예전 저장")
	data["voyage"] = good
	equal(saves._valid_snapshot(_full(data)), true, "정상 항해")
	for bad: Variant in ["x", [], {}, good.merged({"status": "lost"}, true), good.merged({"remaining_ms": -1}, true),
			good.merged({"remaining_ms": 900001}, true), good.merged({"duration_ms": 60000}, true),
			good.merged({"earned": NAN}, true), good.merged({"status": "box", "remaining_ms": 0, "box": 999.0}, true)]:
		data["voyage"] = bad
		equal(saves._valid_snapshot(_full(data)), false, "깨진 항해 %s" % [bad])


# 출항·도착·받기마다 저장은 한 번씩이고, 항해하는 동안에는 저장하지 않는다.
func test_review_voyage_saves_once() -> void:
	if not ready_v2(["voyage"]):
		return
	no_silver()
	await scene("test_review_voyage_saves", func(fixture) -> void:
		var count: Array = [0]
		var listen := func() -> void: count[0] += 1
		saves.save_succeeded.connect(listen)
		game.start_voyage(15)
		equal(count[0], 1, "출항")
		for i in 50:
			fixture.step(100)
		equal(count[0], 1, "항해 중")
		game.voyage.remaining_ms = 100
		fixture.step(100)
		equal([game.voyage.status, count[0]], ["box", 2], "도착")
		game.claim_box()
		game.claim_box()
		equal(count[0], 3, "받기")
		saves.save_succeeded.disconnect(listen))


# 11번 리뷰: 소수로 모인 별빛은 저장했다 읽으면 끝자리가 달라져 상자가 든 저장이 거절됐다.
func test_review_box_with_fractions_is_saved() -> void:
	if not ready_v2(["voyage"]):
		return
	no_silver()
	for earned: float in [175.50900000000001, 150.11599999999999, 196.27399999999997]:
		await scene("test_review_box_fractions", func(fixture) -> void:
			game.start_voyage(15)
			game.voyage.earned = earned
			game.voyage.remaining_ms = 100
			fixture.step(100)
			equal(game.voyage.status, "box", "상자")
			var box: float = game.voyage.box
			if await fixture.reload_main():
				equal(game.voyage.status, "box", "다시 켜도 상자 %s" % earned)
				near(game.voyage.box, box, 0.001, "상자 별빛 %s" % earned),
			{"equipped_lens_ids": NO_LENS})


# 11번 리뷰: "그만둘까요?"에서 절전하면 깨어난 뒤 한 번에 취소되면 안 된다. 칸을 열어 둔 채 날짜가 바뀌면 오늘이 0부터다.
func test_review_voyage_panel_after_sleep_and_midnight() -> void:
	if not ready_v2(["voyage", "today"]):
		return
	var old: Callable = game.today
	var day: Array = ["2027-01-05"]
	game.today = func() -> String: return day[0]
	await scene("test_review_voyage_sleep", func(fixture) -> void:
		fixture.press("VoyageButton")
		game.voyage.today_seconds = 1500.0
		fixture.main.get("_voyage_panel").refresh()
		check(label_text(fixture, "VoyageTodayLabel").contains("25"), "오늘 25분")
		day[0] = "2027-01-06"
		fixture.step(100)
		check(not label_text(fixture, "VoyageTodayLabel").contains("25"), "날이 바뀌면 0분")
		fixture.press("VoyageStart15")
		fixture.press("VoyageCancelButton")
		fixture.main.wake(60000)
		if not fixture.main.get("_voyage_panel").visible:
			fixture.press("VoyageButton")
		fixture.press("VoyageCancelButton")
		equal(game.voyage.status, "sailing", "깨어난 뒤 첫 누름은 다시 물어봄"))
	game.today = old


# ---- 12번 리뷰(2026-12-27) ----

# 화면 배율과 크기를 바꿔 action(이름)을 부르고 되돌린다. sizes: [배율, 화면 크기]
func _on_screens(fixture, screens: Array, action: Callable) -> void:
	var wm: Node = fixture.window_manager
	var old: Array = [wm.get("ui_scale"), wm.get("_usable")]
	wm.get("_timer").stop()
	for screen: Array in screens:
		for language: String in ["ko", "en"]:
			TranslationServer.set_locale(language)
			wm.set("ui_scale", screen[0])
			wm.set("_usable", Rect2i(Vector2i.ZERO, screen[1]))
			wm.call("_apply")
			for i in 3:
				await fixture.tree.process_frame
			action.call("%s %s %s" % [screen[0], screen[1], language])
	wm.set("ui_scale", old[0])
	wm.set("_usable", old[1])
	wm.get("_timer").start()


func _settings(mode: String) -> Dictionary:
	return {"mode": mode, "size": "small", "always_on_top": true, "screen": 0}


# 준엽님이 미뤄 둔 것: 1366 띠 150%에서 다음 목표가 안 보이거나 잘렸다. 가장 긴 글도 다 보인다.
func test_review_goal_fits_when_scaled() -> void:
	if not ready_v2(["next_goal"]):
		return
	for item: Array in [["strip", [[1.0, Vector2i(1366, 728)], [1.25, Vector2i(1366, 728)], [1.5, Vector2i(1366, 728)], [1.5, Vector2i(1920, 1032)]]],
			["window", [[1.0, Vector2i(640, 480)], [1.5, Vector2i(640, 540)], [1.0, Vector2i(960, 600)], [1.25, Vector2i(1280, 720)], [1.5, Vector2i(1280, 720)]]]]:
		for light: float in [1.0, 9999999.0]:
			var data := lenses(["split"], [&"ursa_major"], light)
			data["upgrade_levels"] = {"rotation": 20, "density": 19, "polish": 2, "net": 5}
			data["settings"] = _settings(item[0])
			await scene("test_review_goal_" + item[0], func(fixture) -> void:
				await _on_screens(fixture, item[1], _goal_fits.bind(fixture, item[0])), data)


func _goal_fits(label: String, fixture, mode: String) -> void:
	var goal: Label = fixture.main.get("_bar").get("_goal")
	var wide: float = goal.get_theme_font("font").get_string_size(goal.text, HORIZONTAL_ALIGNMENT_LEFT, -1, goal.get_theme_font_size("font_size")).x
	check(goal.text != "", "목표가 있음(시험 조건) " + label)
	check(goal.is_visible_in_tree() and goal.size.x >= wide, "목표 글이 다 보임 %s %s '%s' %d / %d" % [mode, label, goal.text, goal.size.x, wide])


# 준엽님이 미뤄 둔 것: 좁은 창 150%에서 "의뢰"·"완료"가 비용 줄 위로 올라가 섬에서 떨어져 보였다.
func test_review_mark_stays_by_island() -> void:
	if not ready_v2(["quest_mark"]):
		return
	for ids: Array in [[&"ursa_major"], [&"ursa_major", &"bootes"]]:
		await scene("test_review_mark_near_%d" % ids.size(), func(fixture) -> void:
			await _on_screens(fixture, [[1.0, Vector2i(640, 360)], [1.5, Vector2i(640, 540)], [1.5, Vector2i(800, 600)], [1.5, Vector2i(1280, 720)]],
					_mark_near.bind(fixture, ids)), {"starlight": 123456.0, "island_states": lit(ids), "settings": _settings("window")})


func _mark_near(label: String, fixture, ids: Array) -> void:
	var geo: SceneGeometry = fixture.main.get("_geo")
	for id: StringName in ids:
		var mark: Rect2 = fixture.main.get("_huds")[id].mark_rect()
		var home: Rect2 = geo.place(id)
		var away := Vector2(maxf(maxf(home.position.x - mark.end.x, mark.position.x - home.end.x), 0.0), maxf(home.position.y - mark.end.y, 0.0))
		check(mark.has_area() and away.length() <= mark.size.y + 4.0, "%s 표시가 섬 곁에 있음 %s / %s (%s)" % [id, mark, home, label])


# Codex 12번 4: 의뢰가 끝날 때 별빛 신호가 먼저 와서 "완료"의 자리와 클릭 영역을 다시 잡지 않았다.
func test_review_done_mark_is_placed() -> void:
	if not ready_v2(["quest_mark", "see_quest"]):
		return
	no_silver()
	override(db.get_island(&"ursa_major"), "quest_target", 5.0)
	var data := lenses(["split", "gather"], [&"ursa_major"])
	data["quests"] = {"ursa_major": {"progress": 0.0, "done": false, "seen": 1}}
	await scene("test_review_done_mark_placed", _done_mark_placed, data)


func _done_mark_placed(fixture) -> void:
	for i in 200:
		fixture.step(100)
	check(game.quest(&"ursa_major").done and shown(fixture, "QuestMark"), "완료가 보임(시험 조건)")
	var mark: Rect2 = fixture.main.get("_huds")[&"ursa_major"].mark_rect()
	var polygon: PackedVector2Array = fixture.main.click_polygon()
	for corner: Vector2 in [mark.position + Vector2(2, 2), mark.end - Vector2(2, 2), mark.get_center()]:
		check(mark.has_area() and Geometry2D.is_point_in_polygon(corner, polygon), "완료 표시가 보이고 눌림 %s / %s" % [corner, mark])
	fixture.main.call("_relayout")
	equal(fixture.main.get("_huds")[&"ursa_major"].mark_rect(), mark, "이미 제자리")


# Codex 12번 5: 넓고 낮은 창에서 아래 바가 광선·별빛·배를 가렸다.
func test_review_low_window_shows_sea() -> void:
	if not ready_v2(["voyage"]):
		return
	await scene("test_review_low_window", func(fixture) -> void:
		check(game.start_voyage(15), "출항")
		await _on_screens(fixture, [[1.0, Vector2i(1280, 360)], [1.0, Vector2i(960, 400)], [1.0, Vector2i(1280, 720)], [1.5, Vector2i(1920, 540)]],
				_sea_shows.bind(fixture)), {"island_states": lit(SPRING), "settings": _settings("window")})


func _sea_shows(label: String, fixture) -> void:
	var geo: SceneGeometry = fixture.main.get("_geo")
	check(geo.slots[0].end.y <= geo.bar_top, "렌즈가 바에 안 가림 %s / %s (%s)" % [geo.slots[0], geo.bar_top, label])
	check(fixture.main.get("_ship").get("_rect").has_area(), "배가 보임 " + label)


# Codex 12번 6: 열어 둔 칸 뒤로 별똥별이 지나가 누를 수 없었다. 자리가 있으면 칸을 피한다.
func test_review_meteor_beside_open_panel() -> void:
	if not ready_v2(["meteor_ms"]):
		return
	for mode: String in ["strip", "window"]:
		no_silver()
		override(db.get_rules(), "meteor_min_ms", 1000)
		override(db.get_rules(), "meteor_max_ms", 1000)
		await scene("test_review_meteor_panel_" + mode, _meteor_beside_panel, {"island_states": lit(SPRING), "settings": _settings(mode)})


func _meteor_beside_panel(fixture) -> void:
	for button: String in ["LensButton", "UpgradeButton", "VoyageButton"]:
		check(fixture.press(button), "칸을 염 " + button)
		var panel: Control = fixture.main.get({"LensButton": "_lens_panel", "UpgradeButton": "_upgrade_panel", "VoyageButton": "_voyage_panel"}[button])
		var seen := 0
		for i in 30:
			fixture.step(100)
			var place: Rect2 = fixture.find("MeteorView").call("region")
			if place.has_area():
				seen += 1
				check(not place.intersects(panel.get_global_rect()), "칸과 안 겹침 %s %s / %s" % [button, place, panel.get_global_rect()])
		check(seen > 5, "별똥별이 보였음(시험 조건) %d" % seen)
		fixture.press(button)


# Codex 12번 11: 클릭 영역 계산이 별빛이 올 때마다 10ms 넘게 걸렸다. 빠르게 고친 뒤에도 모양은 그대로다.
func test_review_click_polygon_shape_and_speed() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for round_index in 20:
		var towers: Array[Rect2] = []
		for i in 30:
			towers.append(Rect2(rng.randi_range(-50, 1000), rng.randi_range(0, 60), rng.randi_range(0, 120), 60))
		var polygon := WindowLayout.click_polygon(Vector2i(1000, 120), 48, towers)
		for x in range(0, 1000, 7):
			var top := 48.0
			for tower: Rect2 in towers:
				if tower.position.x < x + 0.5 and tower.end.x > x + 0.5:
					top = minf(top, tower.position.y)
			check(Geometry2D.is_point_in_polygon(Vector2(x + 0.5, top + 0.5), polygon), "윗선 바로 아래는 안 %d" % x)
			check(not Geometry2D.is_point_in_polygon(Vector2(x + 0.5, top - 0.5), polygon), "윗선 바로 위는 밖 %d" % x)
	var many: Array[Rect2] = []
	for i in 600:
		many.append(Rect2(i * 2, 40 - i % 30, 2, 60))
	var fastest := 1 << 30   # PC가 바빠도 흔들리지 않게 여러 번 가운데 가장 빠른 값
	for i in 10:
		var started := Time.get_ticks_usec()
		WindowLayout.click_polygon(Vector2i(1920, 120), 48, many)
		fastest = mini(fastest, Time.get_ticks_usec() - started)
	check(fastest < 15000, "사각형 600개에 15ms 안쪽: %dus" % fastest)


# Claude 리뷰 12번 1·레드팀 1, 2(심각): 백신·백업 프로그램이 저장 파일을 잠깐 잡고 있으면 "깨짐"으로 보고
# 옛 백업으로 덮거나 새로 시작하게 했다.
class LockedSave extends "res://scripts/autoload/save_service.gd":
	var locked: Dictionary = {}   # 파일 이름 → 못 읽는 횟수

	func _read_bytes(path: String) -> Variant:
		var left: int = locked.get(path.get_file(), 0)
		if left > 0:
			locked[path.get_file()] = left - 1
			return null
		return super(path)


func _save_folder(service: Node, name: String) -> String:
	service.set("base_dir", "user://test/" + name)
	DirAccess.make_dir_recursive_absolute(service.get("base_dir"))
	for file: String in DirAccess.get_files_at(service.get("base_dir")):
		DirAccess.remove_absolute(service.get("base_dir").path_join(file))
	return service.get("base_dir")


func _snapshot_with(light: float, lit_ids: Array = []) -> Dictionary:
	start(lenses(["split"], lit_ids, light))
	return game.make_snapshot()


func test_review_locked_save_is_not_broken() -> void:
	if not ready_v2():
		return
	var newer: Dictionary = _snapshot_with(25.0, [&"ursa_major"])
	var older: Dictionary = _snapshot_with(900.0)
	for with_backup: bool in [true, false]:
		var service := LockedSave.new()
		var path: String = _save_folder(service, "test_review_locked").path_join("save.json")
		if with_backup:
			check(service.commit(older), "옛 저장")
		check(service.commit(newer), "새 저장")
		var before: String = FileAccess.get_file_as_string(path)
		service.locked = {"save.json": 5}
		var loaded: Dictionary = service.load_snapshot()
		equal(loaded.status, "ok", "잠깐 잠겼으면 기다렸다 읽음")
		equal(loaded.snapshot.get("starlight"), 25.0, "새 저장으로 이어 함")
		service.locked = {"save.json": 1000000}
		equal(service.load_snapshot().status, "locked", "계속 잠겨 있으면 백업이나 새 게임으로 넘어가지 않음")
		check(not service.commit(older), "그동안 저장하지 않음")
		service.locked = {}
		equal(service.load_snapshot().snapshot.get("starlight"), 25.0, "풀리면 새 저장으로 이어 함")
		equal(FileAccess.get_file_as_string(path), before, "저장 파일 그대로")
		service.free()


func test_review_locked_save_panel() -> void:
	if not ready_v2():
		return
	await scene("test_review_locked_panel", func(fixture) -> void:
		var panel: Control = fixture.main.get("_new_game_panel")
		if not has_all(panel, ["locked"], "NewGamePanel"):
			return
		fixture.main.set("_corrupt", true)
		panel.set("locked", true)
		panel.visible = true
		equal(fixture.text_of(panel.get("_body")), phrase("UI_LOCKED_BODY"), "안내 글")
		var button: Button = panel.get("_button")
		equal(button.text, phrase("UI_QUIT"), "버튼은 종료")
		button.pressed.emit()
		equal(fixture.quit_count, 1, "누르면 종료")
		check(panel.visible, "새 게임을 시작하지 않음"))


# 레드팀 3(심각): 읽지 못한 저장(더 새 버전 등)을 백업으로 이은 뒤 첫 저장이 보관 없이 덮었다.
func test_review_rejected_save_is_kept() -> void:
	if not ready_v2():
		return
	var service := LockedSave.new()
	var folder: String = _save_folder(service, "test_review_rejected")
	check(service.commit(_snapshot_with(100.0)) and service.commit(_snapshot_with(110.0)), "저장 두 번")
	var future := JSON.stringify({"schema_version": 2, "starlight": 999999.0})
	FileAccess.open(folder.path_join("save.json"), FileAccess.WRITE).store_string(future)
	equal(service.load_snapshot().status, "backup", "백업으로 이어 감")
	check(service.commit(_snapshot_with(120.0)) and service.commit(_snapshot_with(130.0)), "이어서 저장")
	var kept := 0
	for file: String in DirAccess.get_files_at(folder):
		if FileAccess.get_file_as_string(folder.path_join(file)) == future:
			kept += 1
	equal(kept, 1, "읽지 못한 저장이 한 번 보관됨")
	service.free()


# 레드팀 4(보통): 둘 다 깨졌을 때 안내에 답하지 않고 끄면 다음에는 묻지 않고 새로 시작했다(F6-3).
func test_review_broken_save_asks_again() -> void:
	if not ready_v2():
		return
	var service := LockedSave.new()
	var folder: String = _save_folder(service, "test_review_ask_again")
	FileAccess.open(folder.path_join("save.json"), FileAccess.WRITE).store_string("{")
	FileAccess.open(folder.path_join("save.bak"), FileAccess.WRITE).store_string("{")
	equal(service.load_snapshot().status, "corrupt", "처음")
	service.free()
	service = LockedSave.new()
	service.base_dir = folder
	equal(service.load_snapshot().status, "corrupt", "답하지 않고 다시 켜면 또 묻는다")
	check(service.confirm_new_game() and service.commit(_snapshot_with(0.0)), "새로 시작")
	service.free()
	service = LockedSave.new()
	service.base_dir = folder
	equal(service.load_snapshot().status, "ok", "답한 뒤에는 묻지 않음")
	service.free()


# Codex 2차 리뷰(높음): 저장은 멀쩡하고 백업만 못 읽을 때(더 새 버전 등) 첫 저장이 그 백업을 보관 없이 덮었다.
func test_review_rejected_backup_is_kept() -> void:
	if not ready_v2():
		return
	var service := LockedSave.new()
	var folder: String = _save_folder(service, "test_review_rejected_backup")
	check(service.commit(_snapshot_with(100.0)), "저장")
	var future := JSON.stringify({"schema_version": 2, "starlight": 999999.0})
	FileAccess.open(folder.path_join("save.bak"), FileAccess.WRITE).store_string(future)
	equal(service.load_snapshot().status, "ok", "저장으로 이어 감")
	check(service.commit(_snapshot_with(120.0)) and service.commit(_snapshot_with(130.0)), "이어서 저장")
	var kept := 0
	for file: String in DirAccess.get_files_at(folder):
		if FileAccess.get_file_as_string(folder.path_join(file)) == future:
			kept += 1
	equal(kept, 1, "읽지 못한 백업이 한 번 보관됨")
	equal(DirAccess.get_files_at(folder).size(), 3, "멀쩡한 백업은 따로 보관하지 않음")
	service.free()


# 준엽님 요청(2026-12-27): 끌 때 저장이 실패하면 짧게 기다렸다 몇 번 더 저장해 보고, 그래도 안 되면 꺼진다.
func test_review_quit_retries_save() -> void:
	if not ready_v2():
		return
	for failures: int in [2, 1000]:
		await scene("test_review_quit_retry_%d" % failures, _quit_with_failures.bind(failures), {"starlight": 100.0})


func _quit_with_failures(fixture, failures: int) -> void:
	var blocker: String = fixture.save.get("base_dir").path_join("save.tmp")   # 임시 파일 자리에 폴더가 있으면 저장이 실패한다
	DirAccess.make_dir_recursive_absolute(blocker)
	var tried: Array[int] = [0]
	var on_failed := func() -> void:
		tried[0] += 1
		if tried[0] == failures:
			DirAccess.remove_absolute(blocker)
	fixture.save.connect("save_failed", on_failed)
	game.starlight = 777.0
	var started := Time.get_ticks_msec()
	fixture.window_manager.call("request_quit")
	var took := Time.get_ticks_msec() - started
	fixture.save.disconnect("save_failed", on_failed)
	DirAccess.remove_absolute(blocker)
	equal(fixture.quit_count, 1, "한 번 꺼짐")
	if failures == 2:
		equal(fixture.quit_snapshot.get("starlight"), 777.0, "세 번째에 저장하고 꺼짐")
	else:
		check(tried[0] >= 3 and tried[0] <= 10, "몇 번만 다시 해 봄: %d" % tried[0])
		check(took < 2500, "계속 실패해도 곧 꺼짐: %dms" % took)
		equal(fixture.quit_snapshot.get("starlight"), 100.0, "전 저장은 그대로")


# 깨졌거나 잠긴 저장을 알리는 중에는 저장하지 않으니 기다리지 않고 바로 꺼진다.
func test_review_quit_while_asking_is_quick() -> void:
	if not ready_v2():
		return
	var service := LockedSave.new()
	if not has_all(service, ["commit_before_quit"], "SaveService"):
		service.free()
		return
	_save_folder(service, "test_review_quit_asking")
	check(service.commit(_snapshot_with(5.0)), "저장")
	service.locked = {"save.json": 1000000}
	equal(service.load_snapshot().status, "locked", "잠김")
	var started := Time.get_ticks_msec()
	check(not service.commit_before_quit(_snapshot_with(6.0)), "저장하지 않음")
	check(Time.get_ticks_msec() - started < 150, "기다리지 않음")
	service.free()


# Codex 3차 리뷰(높음): 켜 둔 동안 바뀐 백업(동기화 프로그램 등)도 덮기 전에 보관한다.
func test_review_backup_replaced_while_running_is_kept() -> void:
	if not ready_v2():
		return
	var service := LockedSave.new()
	var folder: String = _save_folder(service, "test_review_backup_replaced")
	check(service.commit(_snapshot_with(100.0)) and service.commit(_snapshot_with(110.0)), "저장 두 번")
	var future := JSON.stringify({"schema_version": 2, "starlight": 999999.0})
	FileAccess.open(folder.path_join("save.bak"), FileAccess.WRITE).store_string(future)
	check(service.commit(_snapshot_with(120.0)), "이어서 저장")
	equal(_copies(folder, future), 1, "바뀐 백업이 보관됨")
	service.free()


# Codex 3차 리뷰(중간): 보관한 뒤 저장이 계속 실패해도 같은 보관본이 늘지 않는다.
class BlockedSave extends "res://scripts/autoload/save_service.gd":
	func _archive(path: String) -> bool:
		var done: bool = super(path)
		DirAccess.remove_absolute(base_dir.path_join("save.tmp"))   # 바로 뒤의 파일 바꾸기를 실패하게 한다
		return done


func test_review_archive_does_not_pile_up() -> void:
	if not ready_v2():
		return
	var broken := "{ 깨진 저장"
	for file: String in ["save.json", "save.bak"]:
		var service := BlockedSave.new()
		var folder: String = _save_folder(service, "test_review_archive_pile")
		var fine := JSON.stringify(_snapshot_with(100.0), "", true, true)
		FileAccess.open(folder.path_join("save.json"), FileAccess.WRITE).store_string(broken if file == "save.json" else fine)
		FileAccess.open(folder.path_join("save.bak"), FileAccess.WRITE).store_string(broken if file == "save.bak" else fine)
		check(service.load_snapshot().status in ["ok", "backup"], "이어 감")
		check(not service.commit(_snapshot_with(120.0)), "저장 실패(시험 조건)")
		for attempt in 4:
			service.commit(_snapshot_with(120.0))
		equal(_copies(folder, broken), 1, "%s 보관본 하나" % file)
		service.free()


func _copies(folder: String, content: String) -> int:
	var count := 0
	for file: String in DirAccess.get_files_at(folder):
		if FileAccess.get_file_as_string(folder.path_join(file)) == content:
			count += 1
	return count


# 플레이테스트 1번: 띠를 눌러도 쓰던 창에 글이 계속 써진다. [항상 위]가 꺼지면 다른 창으로 옮겨 갈 때까지만 앞 창이 될 수 있다.
func test_review_strip_does_not_take_focus() -> void:
	if not ready_v2():
		return
	await scene("test_review_strip_does_not_take_focus", _strip_focus)


func _strip_focus(fixture) -> void:
	var wm: Node = fixture.window_manager
	var real: Window = wm.get("_window")
	var window := Window.new()   # 시험용 창. headless라 화면에는 나오지 않는다
	window.visible = false
	fixture.main.add_child(window)
	wm.call("initialize", window)
	wm.set("_headless", false)
	wm.set("_applied_mode", "")
	wm.call("set_always_on_top", true)
	check(window.unfocusable, "띠, 항상 위 켬: 앞 창이 되지 않음")
	wm.call("set_always_on_top", false)
	check(not window.unfocusable, "끄는 순간은 앞 창이 될 수 있음")
	wm.call("_apply")
	check(not window.unfocusable, "띠를 다시 맞춰도 그대로")
	await _leave(window)
	check(window.unfocusable, "다른 창으로 옮겨 가면 다시 앞 창이 되지 않음")
	wm.call("_apply")
	check(window.unfocusable, "띠가 펼쳐지거나 접혀도 그대로")
	wm.call("set_mode", "window")
	check(not window.unfocusable, "창 모드는 보통 창")
	await _leave(window)
	check(not window.unfocusable, "창 모드는 옮겨 가도 보통 창")
	wm.call("set_mode", "strip")
	check(not window.unfocusable, "항상 위 끔으로 띠에 돌아온 직후")
	await _leave(window)
	check(window.unfocusable, "돌아온 뒤 다른 창으로 옮겨 감")
	wm.set("_applied_mode", "")
	wm.call("_apply")
	check(not window.unfocusable, "항상 위 끔으로 저장된 게임을 켠 직후")
	wm.call("set_always_on_top", true)
	check(window.unfocusable, "항상 위를 켜면 바로 앞 창이 되지 않음")
	wm.call("set_mode", "window")
	wm.call("set_mode", "strip")
	check(window.unfocusable, "항상 위 켬으로 띠에 돌아옴")
	wm.call("initialize", real)
	window.queue_free()


func _leave(window: Window) -> void:
	window.focus_exited.emit()
	await window.get_tree().process_frame


# 플레이테스트 9번: 별똥별이 은색 별빛과 같은 별 모양이라 알아보지 못했다. 번지는 빛과 긴 꼬리로 바꾸고 클릭 영역은 조금만 넓힌다.
func test_review_meteor_round_with_long_tail() -> void:
	if not ready_v2(["meteor_ms"]):
		return
	check(not FileAccess.get_file_as_string("res://scripts/world/meteor_view.gd").contains("draw_shape("), "별빛 알갱이 모양을 쓰지 않음")
	for mode: String in ["strip", "window"]:
		no_silver()
		override(db.get_rules(), "meteor_min_ms", 1000)
		override(db.get_rules(), "meteor_max_ms", 1000)
		await scene("test_review_meteor_round_" + mode, _meteor_round, {"island_states": lit([&"ursa_major"]), "settings": _settings(mode)})
	restore()


func _meteor_round(fixture) -> void:
	var view: Control = fixture.find("MeteorView")
	for i in 30:
		fixture.step(100)
		if game.meteor_ms > 0:
			break
	var side: float = view.call("_side")
	var place: Rect2 = view.call("region")
	var tail: float = (view.get("_head") as Vector2).distance_to(view.get("_tail"))
	check(tail > 3.4 * side, "전(2.6배)보다 긴 꼬리 %s / %s" % [tail, side])
	check(place.size.x < 4.1 * side * 1.3, "클릭 영역의 너비는 전(4.1배)보다 30%% 안 %s / %s" % [place.size.x, side])
	check(place.size.y <= 2.4 * side + 10.0 * fixture.main.get("_geo").dot, "높이는 전보다 커지지 않음 %s" % place.size.y)
	view.call("_gui_input", _click_at(view.get("_head")))
	var pop: Rect2 = view.call("region")
	check(pop.has_area() and pop.size.x < place.size.x, "눌린 자리에서 터짐 %s" % pop)
	for i in 4:
		fixture.step(100)
	check(not view.call("region").has_area(), "터진 뒤 사라짐")


func _click_at(point: Vector2) -> InputEventMouseButton:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = point
	return click


# 플레이테스트 의견: 렌즈에 커서를 올리면 한 줄 설명이 나오고, 패널 크기와 렌즈 자리는 흔들리지 않는다.
func test_review_lens_help_on_hover() -> void:
	if not ready_v2():
		return
	var data := lenses(["split"], [&"ursa_major"], 12.0)
	data["unlocked_lens_ids"] = ["gather", "amplify", "split", "filter_blue"]
	await scene("test_review_lens_help_on_hover", _lens_help, data)
	TranslationServer.set_locale("ko")


func _lens_help(fixture) -> void:
	var wm: Node = fixture.window_manager
	wm.get("_timer").stop()
	var old: Array = [wm.get("ui_scale"), wm.get("_usable"), wm.get("mode")]
	fixture.press("LensButton")
	var panel: Control = fixture.find("LensPanel")
	var line: Label = panel.get("_owned")
	for mode: String in ["strip", "window"]:
		wm.set("mode", mode)
		for ui: float in [1.0, 1.5, 2.0]:
			for language: String in ["ko", "en"]:
				var label := "%s %s %s" % [mode, ui, language]
				TranslationServer.set_locale(language)
				wm.set("ui_scale", ui)
				wm.set("_usable", Rect2i(0, 0, 1366, 728) if mode == "strip" else Rect2i(Vector2i.ZERO, wm.call("min_window")))
				wm.call("_apply")
				for i in 4:
					await fixture.tree.process_frame
				var title: String = line.text
				equal(title, tr("UI_LENS_OWNED"), "커서가 없으면 제목 " + label)
				var place: Rect2 = panel.get_global_rect()
				for id: String in ["gather", "amplify", "split", "filter_blue"]:
					var item: Control = fixture.find("LensItem_" + id)
					var spot: Rect2 = item.get_global_rect()
					item.mouse_entered.emit()
					fixture.main.call("_relayout")
					for i in 3:
						await fixture.tree.process_frame
					equal(line.text, tr("LENS_%s_HELP" % id.to_upper()), "설명 %s %s" % [id, label])
					equal(panel.get_global_rect(), place, "패널이 안 흔들림 %s %s" % [id, label])
					equal(item.get_global_rect(), spot, "렌즈 자리가 안 흔들림 %s %s" % [id, label])
					check(line.get_line_count() == line.get_visible_line_count() and line.get_minimum_size().y <= line.size.y + 0.6,
							"설명이 안 잘림 %s %s" % [id, label])
					item.mouse_exited.emit()
				equal(line.text, title, "커서를 떼면 제목으로 돌아옴 " + label)
	var slots: Array = [fixture.find("LensSlot0"), fixture.find("LensSlot1")]
	TranslationServer.set_locale("ko")
	slots[1].mouse_entered.emit()
	equal(line.text, tr("UI_LENS_OWNED"), "빈 칸에는 설명이 없음")
	slots[0].mouse_entered.emit()  # 새 자리의 신호가 먼저 와도
	slots[1].mouse_exited.emit()
	equal(line.text, tr("LENS_SPLIT_HELP"), "끼운 렌즈의 칸에서도 설명")
	game.equip_lens(0, &"gather")
	equal(line.text, tr("LENS_GATHER_HELP"), "커서 아래 렌즈가 바뀌면 설명도 바뀜")
	fixture.press("LensButton")
	fixture.press("LensButton")
	equal(line.text, tr("UI_LENS_OWNED"), "칸을 닫았다 열면 제목")
	wm.set("ui_scale", old[0])
	wm.set("_usable", old[1])
	wm.set("mode", old[2])
	wm.get("_timer").start()


# 13번: 데모 빌드는 user://demo, 정식판과 개발 실행은 user://full. 개발 실행과 테스트는 두 번 실행을 막지 않는다.
func test_review_save_dir_and_dev_run() -> void:
	if not ready_v2():
		return
	var script: Script = load("res://scripts/main.gd")
	equal(script.call("default_save_dir", true), "user://demo", "데모 저장 폴더")
	equal(script.call("default_save_dir", false), "user://full", "정식판 저장 폴더")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	equal(main.get("save_dir"), "user://full", "개발 실행의 저장 폴더")
	check(not main.get("single"), "개발 실행과 테스트는 막지 않음")
	main.free()
	var presets := ConfigFile.new()
	equal(presets.load("res://export_presets.cfg"), OK, "내보내기 설정을 읽음")
	equal(presets.get_value("preset.0", "custom_features"), "demo", "데모 표시")
	check(not presets.get_value("preset.0.options", "binary_format/embed_pck"), "PCK를 따로 둠")
	check(not presets.get_value("preset.0", "encrypt_pck") and not presets.get_value("preset.0", "encrypt_directory"), "암호화 없음")


# 13번: 두 번째로 켠 게임은 저장을 건드리지 않고 끝나고, 먼저 켠 게임이 꺼지거나 강제로 끝난 뒤에는 바로 켜진다.
func test_review_second_run_leaves_the_save_alone() -> void:
	if not ready_v2():
		return
	await scene("test_review_second_run", _second_run, {"starlight": 777.0})


func _second_run(fixture) -> void:
	var dir: String = fixture.save_dir
	fixture.stop_main()
	var before: Dictionary = {}
	for file: String in DirAccess.get_files_at(dir):
		before[file] = FileAccess.get_file_as_bytes(dir.path_join(file))
	var first: RefCounted = load("res://scripts/platform/single_instance.gd").new()
	check(first.call("acquire", dir, 0), "첫 게임은 켜짐")
	var quits: Array[int] = [0]
	var second: Node = _single_main(dir, quits)
	fixture.tree.root.add_child(second)
	equal(quits[0], 1, "두 번째 게임은 끝남")
	check(second.get("_bar") == null and not second.is_processing(), "화면을 만들지 않고 시간도 흐르지 않음")
	second.free()
	var after: Array = Array(DirAccess.get_files_at(dir))
	after.erase("running.lock")
	equal(after, before.keys(), "새 파일을 만들지 않음")
	for file: String in before:
		equal(FileAccess.get_file_as_bytes(dir.path_join(file)), before[file], "저장 그대로 " + file)
	first.call("release")
	# 강제 종료 뒤에 남은 표시 파일
	var left := FileAccess.open(dir.path_join("running.lock"), FileAccess.WRITE)
	left.store_string("left over")
	left.close()
	equal(FileAccess.set_read_only_attribute(dir.path_join("running.lock"), true), OK, "읽기 전용으로 남은 표시 파일")
	quits[0] = 0
	for i in 2:   # 껐다가 바로 켜기
		var again: Node = _single_main(dir, quits)
		fixture.tree.root.add_child(again)
		equal(quits[0], 0, "다시 켜짐 %d" % i)
		check(again.get("_bar") != null, "화면이 나옴 %d" % i)
		equal(game.starlight, 777.0, "저장을 읽음 %d" % i)
		again.free()


func _single_main(dir: String, quits: Array[int]) -> Node:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set("save_dir", dir)
	main.set("run_clock", false)
	main.set("single", true)
	main.set("quit_action", func() -> void: quits[0] += 1)
	return main
