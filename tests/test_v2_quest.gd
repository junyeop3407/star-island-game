extends "res://tests/helpers/v2_case.gd"
# F22 렌즈 의뢰. 밀도 0단계(기본값 1), 은색 없음.

const BIG := 1000000.0


func _ready_quest(target := BIG, reward := 0.0) -> bool:
	if not ready_v2(["quest", "spica_on", "grant_offline"]):
		return false
	for id: StringName in SPRING:
		if not has_all(db.get_island(id), ["quest_target", "quest_reward"], "섬 데이터"):
			return false
		override(db.get_island(id), "quest_target", target)
		if id != &"virgo":
			override(db.get_island(id), "quest_reward", reward)
	no_silver()
	return true


func _progress(id: StringName) -> float:
	return game.quest(id).progress


func test_f22_1_what_each_quest_counts() -> void:
	if not _ready_quest():
		return
	# [렌즈, 큰곰자리에 더할 값, 목동자리에 더할 값]
	for item: Array in [
			[["split", "gather", "filter_blue"], 7.5, 0.0],
			[["split", "gather"], 2.5, 7.5],
			[["gather", "amplify"], 0.0, 6.0],
			[["gather"], 0.0, 0.0],
			[["gather", "amplify", "filter_blue"], 0.0, 0.0],
			[[], 0.0, 0.0]]:
		start(lenses(item[0]))
		spawn_one()
		arrive()
		near(_progress(&"ursa_major"), item[1], 0.0001, "큰곰자리 %s" % [item[0]])
		near(_progress(&"bootes"), item[2], 0.0001, "목동자리 %s" % [item[0]])
		equal(game.quest(&"ursa_major").active, item[0].has("split"), "큰곰자리 조건 %s" % [item[0]])
		equal(game.quest(&"bootes").active, item[0].size() == 2, "목동자리 조건 %s" % [item[0]])
	restore()


func test_f22_1_starts_after_lighting() -> void:
	if not _ready_quest():
		return
	start(lenses(["split", "gather"], [&"ursa_major"]))
	spawn_one()
	arrive()
	near(_progress(&"ursa_major"), 2.5, 0.0001, "밝힌 섬은 셈")
	near(_progress(&"bootes"), 0.0, 0.0001, "어두운 섬은 안 셈")
	restore()


func test_f22_1_virgo_needs_one_strong_beam() -> void:
	if not _ready_quest():
		return
	for item: Array in [[["gather"], 3.1, false], [["gather"], 3.0, true], [["split", "gather"], 5.0, false]]:
		override(db.get_island(&"virgo"), "quest_target", item[1])
		start(lenses(item[0]))
		spawn_one()
		arrive()
		equal(game.quest(&"virgo").done, item[2], "목표 %s, 렌즈 %s" % [item[1], item[0]])
	restore()


func test_f22_1_click_counts_double() -> void:
	if not _ready_quest():
		return
	start(lenses(["split", "gather"]))
	check(game.collect_packet(spawn_one()), "클릭 수집")
	near(_progress(&"ursa_major"), 5.0, 0.0001, "큰곰자리 2배")
	near(_progress(&"bootes"), 15.0, 0.0001, "목동자리 2배")
	restore()


# 별똥별과 상자는 test_v2_meteor.gd와 test_v2_voyage.gd에서 본다.
func test_f22_1_other_income_not_counted() -> void:
	if not _ready_quest():
		return
	start(lenses(["split", "gather"]))
	check(game.grant_offline(HOUR) > 0.0, "꺼둔·절전 보상")
	for id: StringName in SPRING:
		near(_progress(id), 0.0, 0.0001, "꺼둔·절전 보상은 안 셈 " + id)
	restore()


func test_f7_5_m1_save_quests() -> void:
	if not _ready_quest():
		return
	start_m1()
	for id: StringName in SPRING:
		near(_progress(id), 0.0, 0.0001, "M1 저장을 열면 의뢰는 0부터 " + id)
		equal(game.quest(id).done, false, "의뢰 안 끝남 " + id)
	equal(game.settings.get("spica_light"), true, "스피카 등불의 처음 값")
	restore()


func test_f22_2_progress_survives_lens_change() -> void:
	if not _ready_quest(100.0):
		return
	var data := lenses(["split", "gather"])
	data["quests"] = {"ursa_major": {"progress": 40.0, "done": false}, "bootes": {"progress": 40.0, "done": false}}
	start(data)
	set_lenses(["gather"])
	near(_progress(&"ursa_major"), 40.0, 0.0001, "렌즈를 바꿔도 그대로")
	near(_progress(&"bootes"), 40.0, 0.0001, "렌즈를 바꿔도 그대로")
	set_lenses(["split", "gather"])
	spawn_one()
	arrive()
	near(_progress(&"ursa_major"), 42.5, 0.0001, "40부터 이어짐")
	near(_progress(&"bootes"), 47.5, 0.0001, "40부터 이어짐")
	restore()


func test_f22_2_lenses_at_birth_decide() -> void:
	if not _ready_quest():
		return
	start(lenses(["split", "gather"]))
	spawn_one()
	set_lenses(["gather"])   # 날아가는 중에 조건을 깸
	arrive()
	near(_progress(&"ursa_major"), 2.5, 0.0001, "분광이 있을 때 생긴 별빛은 셈")
	near(_progress(&"bootes"), 7.5, 0.0001, "렌즈 2개일 때 생긴 별빛은 셈")
	start(lenses(["gather"]))
	spawn_one()
	set_lenses(["split", "gather"])   # 날아가는 중에 조건을 맞춤
	arrive()
	near(_progress(&"ursa_major"), 0.0, 0.0001, "분광 없이 생긴 별빛은 안 셈")
	near(_progress(&"bootes"), 0.0, 0.0001, "렌즈 1개일 때 생긴 별빛은 안 셈")
	restore()


func test_f22_3_starlight_reward_once() -> void:
	if not _ready_quest(2.0, 500.0):
		return
	start(lenses(["split", "gather"], [&"ursa_major", &"bootes"]))
	var sums := tally(9000)
	check(game.quest(&"ursa_major").done and game.quest(&"bootes").done, "두 의뢰를 끝냄")
	near(game.starlight, 1000.0 + sums[0], 0.001, "보상 500씩 한 번")
	game.initialize(game.make_snapshot(), 1)
	var before: float = game.starlight
	sums = tally(9000)
	check(game.quest(&"ursa_major").done, "다시 켜도 끝난 상태")
	near(game.starlight, before + sums[0], 0.001, "다시 켜도 +0")
	restore()


func test_f22_3_reward_saved_at_once() -> void:
	if _ready_quest(2.0, 500.0):
		await scene("test_f22_3_saved", _saved_at_once, lenses(["split", "gather"], [&"ursa_major"]))


# 끝나자마자 종료 처리 없이 꺼져도 보상과 완료가 함께 남는다.
func _saved_at_once(fixture) -> void:
	for i in 40:
		fixture.step(100)
		if game.quest(&"ursa_major").done:
			break
	var light: float = game.starlight
	check(light >= 500.0, "보상을 받음")
	if await fixture.reload_main():
		near(game.starlight, light, 0.001, "보상이 남음")
		check(game.quest(&"ursa_major").done, "완료가 남음")


func test_f22_3_spica_lamp() -> void:
	if not _ready_quest():
		return
	override(db.get_island(&"virgo"), "quest_target", 3.0)
	await scene("test_f22_3_spica", _spica, lenses(["gather"]))


func _spica(fixture) -> void:
	if not has_all(fixture.main, ["show_island"], "main"):
		return
	fixture.main.call("show_island", &"virgo")
	check(not game.spica_on() and not shown(fixture, "SpicaButton"), "끝내기 전에는 없음")
	var got: Array = [0.0]
	var listen := func(_id: int, amount: float, _manual: bool) -> void: got[0] += amount
	game.packet_collected.connect(listen)
	for i in 30:
		fixture.step(100)
	game.packet_collected.disconnect(listen)
	check(game.quest(&"virgo").done and game.spica_on(), "끝내면 스피카 등불이 켜짐")
	near(game.starlight, got[0], 0.001, "별빛 보상은 없음")
	if not fixture.press("SpicaButton"):
		return
	check(not game.spica_on(), "버튼으로 끔")
	if not await fixture.reload_main():
		return
	check(not game.spica_on(), "끈 것도 기억함")
	fixture.main.call("show_island", &"virgo")
	if fixture.press("SpicaButton"):
		check(game.spica_on(), "버튼으로 다시 켬")
	if await fixture.reload_main():
		check(game.spica_on(), "켠 것도 기억함")


func test_f22_4_quest_is_optional() -> void:
	if not _ready_quest(100.0):
		return
	override(db.get_island(&"bootes"), "light_cost", 300.0)
	start(lenses(["gather"], [&"ursa_major"], 300.0))
	near(_progress(&"ursa_major"), 0.0, 0.0001, "의뢰 0")
	check(game.light_island(&"bootes"), "의뢰를 안 해도 목동자리 점등")
	restore()


# 네 렌즈의 모든 배치를 밀도 0~20단계마다 계산한다. 값이 같은 배치는 모두 1등.
func test_f22_5_best_setups_never_overlap() -> void:
	if not setup():
		return
	var ids: Array = [&"", &"gather", &"amplify", &"filter_blue", &"split"]
	var setups: Dictionary = {}   # 이름 → 렌즈 id 목록(빈칸 제외, 순서대로)
	for a: StringName in ids:
		for b: StringName in ids:
			for c: StringName in ids:
				var worn: Array = [a, b, c].filter(func(id: StringName) -> bool: return id != &"")
				var unique: Dictionary = {}
				for id: StringName in worn:
					unique[id] = true
				if unique.size() == worn.size():
					setups[">".join(worn)] = worn
	for level in 21:
		var base: float = ProductionModel.base_light_value(db.get_rules(), db.get_upgrade(&"density"), level)
		var scores: Array = [{}, {}, {}, {}]   # 큰곰자리, 목동자리, 처녀자리, 평소 수확
		for label: String in setups:
			var worn: Array = setups[label]
			var defs: Array = worn.map(func(id: StringName) -> LensDef: return db.get_lens(id))
			var blue := 0.0
			var total := 0.0
			var strongest := 0.0
			for color in 3:
				for part: Dictionary in LensPipeline.run(color, base, defs):
					total += part.value
					strongest = maxf(strongest, part.value)
					if part.color == LensDef.LightColor.BLUE:
						blue += part.value
			scores[0][label] = blue if worn.has(&"split") else 0.0
			scores[1][label] = total if worn.size() == 2 else 0.0
			scores[2][label] = strongest
			scores[3][label] = total
		var best: Array = scores.map(_winners)
		for pair: Array in [[0, 1], [0, 2], [1, 2], [1, 3]]:
			var both: Array = best[pair[0]].filter(func(label: String) -> bool: return best[pair[1]].has(label))
			check(both.is_empty(), "밀도 %d단계 1등이 겹침: %s" % [level, both])


func _winners(score: Dictionary) -> Array:
	var top: float = score.values().max()
	return score.keys().filter(func(label: String) -> bool: return score[label] > top - 0.000001)


func test_f22_6_condition_on_screen() -> void:
	if _ready_quest():
		await scene("test_f22_6", _condition, lenses(["gather"]))


func _condition(fixture) -> void:
	if not has_all(fixture.main, ["show_island"], "main"):
		return
	check(not shown(fixture, "IslandPanel"), "처음에는 닫혀 있음")
	for item: Array in [[&"ursa_major", "UI_QUEST_URSA_MAJOR"], [&"bootes", "UI_QUEST_BOOTES"], [&"virgo", "UI_QUEST_VIRGO"]]:
		fixture.main.call("show_island", item[0])
		check(shown(fixture, "IslandPanel") and shown(fixture, "QuestConditionLabel"), "섬 칸이 열림")
		equal(label_text(fixture, "QuestConditionLabel"), phrase(item[1]), "의뢰 조건 " + item[0])
	fixture.main.call("show_island", &"")
	check(not shown(fixture, "IslandPanel"), "닫힘")


func test_f22_7_not_counting_now() -> void:
	if not _ready_quest():
		return
	var data := lenses(["split", "gather", "amplify"])
	data["quests"] = {"ursa_major": {"progress": 0.0, "done": false}}
	await scene("test_f22_7", _hint, data)


func _hint(fixture) -> void:
	if not has_all(fixture.main, ["show_island"], "main"):
		return
	fixture.main.call("show_island", &"bootes")
	check(shown(fixture, "QuestHintLabel"), "렌즈 3개면 보임")
	equal(label_text(fixture, "QuestHintLabel"), phrase("UI_QUEST_INACTIVE"), "안내 글")
	var hint: Label = fixture.find("QuestHintLabel") as Label
	var condition: Label = fixture.find("QuestConditionLabel") as Label
	if hint != null and condition != null:
		check(hint.get_theme_font_size("font_size") <= condition.get_theme_font_size("font_size"), "작은 글자")
	set_lenses(["split", "gather"])
	check(not shown(fixture, "QuestHintLabel"), "하나를 빼면 바로 사라짐")
	fixture.main.call("show_island", &"ursa_major")
	check(not shown(fixture, "QuestHintLabel"), "분광이 있으면 큰곰자리에 안 보임")
	set_lenses(["gather"])
	check(shown(fixture, "QuestHintLabel"), "분광을 빼면 보임")
	fixture.main.call("show_island", &"virgo")
	check(shown(fixture, "IslandPanel") and not shown(fixture, "QuestHintLabel"), "처녀자리에는 안 보임")
	fixture.main.call("show_island", &"")
	set_lenses(["split", "gather", "amplify"])
	fixture.step(100)
	check(not shown(fixture, "IslandPanel"), "닫아 두면 저절로 열리지 않음")


func test_f22_7_no_hint_when_done() -> void:
	if not _ready_quest():
		return
	var data := lenses(["gather"])
	data["quests"] = {"ursa_major": {"progress": BIG, "done": true}}
	await scene("test_f22_7_done", func(fixture) -> void:
		if has_all(fixture.main, ["show_island"], "main"):
			fixture.main.call("show_island", &"ursa_major")
			check(shown(fixture, "IslandPanel") and not shown(fixture, "QuestHintLabel"), "끝난 의뢰에는 안 보임"), data)
