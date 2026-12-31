extends "res://tests/helpers/v2_case.gd"
# F19 별똥별 (일정이 밀리면 두 번째로 뺌). 항해와 만나는 F19-3은 test_v2_voyage.gd에 있다.


func _ready_meteor(every_ms := 0) -> bool:
	if not ready_v2(["catch_meteor", "meteor_ms"]) \
			or not has_all(db.get_rules(), ["meteor_min_ms", "meteor_max_ms"], "GameRules"):
		return false
	no_silver()
	if every_ms > 0:
		override(db.get_rules(), "meteor_min_ms", every_ms)
		override(db.get_rules(), "meteor_max_ms", every_ms)
	return true


# 나타날 때까지 진행하고 걸린 ms. 안 나타나면 -1.
func _until_meteor(limit_ms: int) -> int:
	for elapsed in range(100, limit_ms + 1, 100):
		var before: int = game.meteor_ms
		game.advance(100)
		if before <= 0 and game.meteor_ms > 0:
			return elapsed
	return -1


func test_f19_1_every_three_to_five_minutes() -> void:
	if not _ready_meteor():
		return
	for rng_seed in [1, 2, 3, 4, 5]:
		start({"island_states": lit([&"ursa_major"])}, rng_seed)
		for i in 4:
			var gap := _until_meteor(400000)
			check(gap >= 180000 and gap <= 300000, "시드 %d, %d번째 간격 %d ms" % [rng_seed, i + 1, gap])
	start()
	equal(_until_meteor(1200000), -1, "첫 점등 전에는 없음")
	restore()


func test_f19_2_catch_gives_two_minutes_once() -> void:
	if not _ready_meteor(20000):
		return
	start(lenses(["gather"], [&"ursa_major"]))
	var rate: float = game.rate_per_min()
	equal(_until_meteor(20000), 20000, "나타남")
	check(game.meteor_ms > 9000 and game.meteor_ms <= 10000, "10초 동안 보임")
	check(game.equip_lens(1, &"amplify"), "나타난 뒤 렌즈를 바꿈")
	var before: float = game.starlight
	near(game.catch_meteor(), rate * 2.0, 0.001, "나타난 순간의 2분치")
	near(game.starlight, before + rate * 2.0, 0.001, "별빛에 더함")
	equal(game.meteor_ms, 0, "누르면 사라짐")
	near(game.catch_meteor(), 0.0, 0.001, "두 번째는 0")
	near(game.starlight, before + rate * 2.0, 0.001, "한 번만")
	restore()


func test_f19_2_missed_gives_one_minute() -> void:
	if not _ready_meteor(20000):
		return
	start(lenses(["gather"], [&"ursa_major"]))
	var rate: float = game.rate_per_min()
	_until_meteor(20000)
	var before: float = game.starlight
	var sums := tally(11000)
	near(game.starlight - before - sums[0], rate, 0.001, "지나가면 1분치")
	equal(game.meteor_ms, 0, "10초 뒤 사라짐")
	restore()


func test_f19_2_quit_while_passing_gives_nothing() -> void:
	if not _ready_meteor(20000):
		return
	start(lenses(["gather"], [&"ursa_major"]))
	_until_meteor(20000)
	var before: float = game.starlight
	game.initialize(game.make_snapshot(), 1)
	equal(game.meteor_ms, 0, "다시 켜면 없음")
	near(game.starlight, before, 0.001, "+0")
	restore()


func test_f19_2_click_area_only_while_visible() -> void:
	if _ready_meteor(20000):
		await scene("test_f19_2", _click_area, {"island_states": lit([&"ursa_major"])})


func _click_area(fixture) -> void:
	var view: Node = fixture.find("MeteorView")
	if not has_all(view, ["region"], "MeteorView"):
		return
	check(not view.call("region").has_area(), "없을 때는 빈 칸")
	var before: PackedVector2Array = fixture.main.call("click_polygon")
	for i in 210:
		fixture.step(100)
		if game.meteor_ms > 0:
			break
	var place: Rect2 = view.call("region")
	var sea_top: float = fixture.main.get("_geo").get("sea_top")
	if not fixture.check(place.has_area() and place.end.y <= sea_top, "하늘에 나타남 %s" % place):
		return
	var during: PackedVector2Array = fixture.main.call("click_polygon")
	check(Geometry2D.is_point_in_polygon(place.get_center(), during), "별똥별 자리가 클릭됨")
	# 별똥별 세로 칸 밖의 하늘은 그대로다.
	for x in range(5, int(fixture.main.get("_geo").get("width")), 40):
		if x < place.position.x - 45.0 or x > place.end.x + 45.0:
			var point := Vector2(x, 2.0)
			equal(Geometry2D.is_point_in_polygon(point, during), Geometry2D.is_point_in_polygon(point, before), "하늘 x=%d" % x)
	game.catch_meteor()
	fixture.step(100)
	check(not view.call("region").has_area(), "잡으면 빈 칸")
	equal(fixture.main.call("click_polygon"), before, "클릭 영역이 돌아옴")


# 별똥별로 받은 별빛은 의뢰에 세지 않는다.
func test_f22_1_meteor_not_counted() -> void:
	if not _ready_meteor(1000):
		return
	if not has_all(game, ["quest"], "GameState"):
		return restore()
	for id: StringName in SPRING:
		override(db.get_island(id), "quest_target", 1000000.0)
	start(lenses(["split", "gather"]))
	run_ms(1500)   # 첫 별빛이 생기기 전
	check(game.catch_meteor() > 0.0, "별똥별")
	for id: StringName in SPRING:
		near(game.quest(id).progress, 0.0, 0.0001, "별똥별은 안 셈 " + id)
	restore()
