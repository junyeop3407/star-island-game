extends "res://tests/helpers/game_case.gd"
# F3 렌즈 계산


func _total(ids: Array, color := 0, value := 1.0) -> float:
	var pipeline: GDScript = load("res://scripts/domain/lens_pipeline.gd")
	var lenses: Array = []
	for id: String in ids:
		lenses.append(null if id == "" else db.get_lens(StringName(id)))
	var sum := 0.0
	for particle: Dictionary in pipeline.run(color, value, lenses):
		sum += particle.value
	return sum


func test_f3_1_order_changes_result() -> void:
	if not setup():
		return
	near(_total(["gather", "amplify", ""]), 6.0, 0.0001, "집광→증폭")
	near(_total(["amplify", "gather", ""]), 4.0, 0.0001, "증폭→집광")
	for color in 3:   # 분광은 어떤 색이 들어와도 청·금·홍으로 나눈다
		near(_total(["gather", "split", "filter_blue"], color), 6.0, 0.0001, "집광→분광→청색 필터")
		near(_total(["split", "gather", "filter_blue"], color), 10.0, 0.0001, "분광→집광→청색 필터")


func test_f3_1_blue_filter_by_color() -> void:
	if not setup():
		return
	near(_total(["filter_blue", "", ""], 0), 3.0, 0.0001, "청")
	for color in [1, 2, 3]:
		near(_total(["filter_blue", "", ""], color), 0.5, 0.0001, "다른 색 %d" % color)


func test_f3_1_split_makes_three_colors() -> void:
	if not setup():
		return
	var pipeline: GDScript = load("res://scripts/domain/lens_pipeline.gd")
	var parts: Array = pipeline.run(3, 1.0, [db.get_lens(&"split"), null, null])
	var colors: Array = parts.map(func(part: Dictionary) -> int: return int(part.color))
	colors.sort()
	equal(colors, [0, 1, 2], "청·금·홍 하나씩")
	for part: Dictionary in parts:
		near(part.value, 0.5, 0.0001, "갈래 값")


func test_f3_2_empty_slots_pass() -> void:
	if not setup():
		return
	near(_total(["", "gather", ""]), 3.0, 0.0001, "빈칸→집광→빈칸")
	near(_total(["", "", ""]), 1.0, 0.0001, "모두 빈칸")


func test_f3_3_rate_changes_at_once() -> void:
	if not setup():
		return
	start({"unlocked_lens_ids": ["gather", "amplify"],
			"upgrade_levels": {"rotation": 0, "density": 0, "polish": 1}})
	equal(roundi(game.rate_per_min()), 93, "집광만")
	var rates: Array = []
	var listen := func(rate: float) -> void: rates.append(rate)
	game.production_rate_changed.connect(listen)
	check(game.equip_lens(1, &"amplify"), "증폭을 끼움")
	game.production_rate_changed.disconnect(listen)
	equal(roundi(game.rate_per_min()), 185, "집광→증폭")
	check(not rates.is_empty() and roundi(rates.back()) == 185, "바뀐 값을 바로 알림")
