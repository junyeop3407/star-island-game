extends "res://tests/helpers/v2_case.gd"
# F21 섬이 3단계로 깨어나기


func _ready_stage() -> bool:
	if not ready_v2(["island_stage"]):
		return false
	override(db.get_island(&"ursa_major"), "light_cost", 900.0)
	override(db.get_island(&"bootes"), "light_cost", 900.0)
	return true


func test_f21_1_f21_3_stages_follow_starlight() -> void:
	if not _ready_stage():
		return
	for item: Array in [[299.0, 0], [300.0, 1], [599.0, 1], [600.0, 2], [899.0, 2], [900.0, 2]]:
		start({"starlight": item[0]})
		game.advance(100)
		equal(game.island_stage(&"ursa_major"), item[1], "별빛 %s" % item[0])
		equal(game.island_stage(&"bootes"), 0, "다음 섬만 바뀜")
		near(game.starlight, item[0], 0.0001, "단계가 별빛을 쓰지 않음")
	check(game.light_island(&"ursa_major"), "점등")
	equal(game.island_stage(&"ursa_major"), 3, "점등하면 3단계")
	start({"starlight": 600.0, "island_states": lit([&"ursa_major"])})
	game.advance(100)
	equal(game.island_stage(&"bootes"), 2, "이제 목동자리가 깨어남")
	equal(game.island_stage(&"virgo"), 0, "처녀자리는 아직")
	restore()


func test_f7_5_m1_save_island_stage() -> void:
	if not ready_v2(["island_stage"]):
		return
	start_m1()
	equal(game.island_stage(&"ursa_major"), 3, "M1에서 밝힌 섬은 3단계")


func test_f21_1_rises_while_collecting() -> void:
	if not _ready_stage():
		return
	no_silver()
	start({"starlight": 299.5, "equipped_lens_ids": NO_LENS})
	equal(game.island_stage(&"ursa_major"), 0, "299.5")
	run_ms(3000)   # 별빛 1 도착
	equal(game.island_stage(&"ursa_major"), 1, "300을 넘으면 1단계")
	restore()


func test_f21_2_never_goes_down() -> void:
	if not _ready_stage():
		return
	override(db.get_upgrade(&"rotation"), "base_cost", 500.0)
	start({"starlight": 600.0})
	game.advance(100)
	equal(game.island_stage(&"ursa_major"), 2, "600에서 2단계")
	check(game.buy_upgrade(&"rotation"), "500을 씀")
	near(game.starlight, 100.0, 0.0001, "남은 별빛")
	equal(game.island_stage(&"ursa_major"), 2, "써도 2단계")
	game.initialize(game.make_snapshot(), 1)
	equal(game.island_stage(&"ursa_major"), 2, "다시 켜도 2단계")
	restore()
