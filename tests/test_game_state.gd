extends "res://tests/helpers/game_case.gd"
# F2 별빛, F3-4, F4 업그레이드, F5 점등


func test_f2_1_spawns_and_arrives() -> void:
	if not setup():
		return
	no_silver()
	start()
	var spawned: Array = []
	var listen := func(id: int) -> void: spawned.append(id)
	game.packet_spawned.connect(listen)
	run_ms(2700)
	near(game.starlight, 0.0, 0.0001, "도착 전")
	game.advance(100)
	near(game.starlight, 3.0, 0.0001, "0.8초 뒤 도착")
	run_ms(17200)
	game.packet_spawned.disconnect(listen)
	equal(spawned.size(), 10, "20초에 10개 생성")
	near(game.starlight, 27.0, 0.0001, "9개 도착, 1개는 날아가는 중")
	restore()


func test_f2_2_click_pays_double_once() -> void:
	if not setup():
		return
	no_silver()
	start()
	run_ms(2000)
	equal(game.packets.size(), 1, "날아가는 별빛")
	if game.packets.size() == 1:
		var id: int = game.packets.keys()[0]
		near(game.packets[id].value, 3.0, 0.0001, "별빛 값")
		check(game.collect_packet(id), "클릭 수집")
		near(game.starlight, 6.0, 0.0001, "바로 2배")
		check(not game.collect_packet(id), "다시 클릭은 거절")
		run_ms(1500)
		near(game.starlight, 6.0, 0.0001, "도착 시간이 지나도 +0")
	restore()


func test_f2_3_big_step_equals_small_steps() -> void:
	if not setup():
		return
	for rng_seed in [1, 2, 3]:
		start({}, rng_seed)
		game.advance(20000)
		var once: float = game.starlight
		start({}, rng_seed)
		run_ms(20000)
		check(once > 0.0, "별빛이 들어옴")
		near(game.starlight, once, 0.0001, "한 번에 = 나눠서")
		start({}, rng_seed)
		run_ms(19995, 33)   # 프레임 간격이 100ms의 배수가 아닐 때
		game.advance(20000 - 19995 / 33 * 33)
		near(game.starlight, once, 0.0001, "33ms씩")


func test_f2_4_long_gap_is_skipped() -> void:
	if not setup():
		return
	no_silver()
	start({"starlight": 50.0})
	run_ms(2400)   # 별빛 1개가 0.4초 뒤 도착할 참
	game.advance(2 * 60 * 60 * 1000)
	near(game.starlight, 50.0, 0.0001, "2시간 절전")
	game.advance(30000)
	near(game.starlight, 50.0, 0.0001, "30초")
	run_ms(400)
	near(game.starlight, 53.0, 0.0001, "날아가던 별빛이 이어서 도착")
	run_ms(2000)
	near(game.starlight, 56.0, 0.0001, "생성도 이어짐")
	start({"starlight": 50.0})
	game.advance(29999)
	check(game.starlight > 50.0, "30초 미만은 그대로 줌")
	restore()


func test_f3_4_flying_light_keeps_old_value() -> void:
	if not setup():
		return
	no_silver()
	start({"unlocked_lens_ids": ["gather", "amplify"],
			"upgrade_levels": {"rotation": 0, "density": 0, "polish": 1}})
	run_ms(2000)
	check(game.equip_lens(1, &"amplify"), "증폭을 끼움")
	run_ms(800)
	near(game.starlight, 3.0, 0.0001, "바꾸기 전 값")
	run_ms(2000)
	near(game.starlight, 9.0, 0.0001, "다음 별빛부터 새 값 6")
	restore()


func test_f4_1_buy() -> void:
	if not setup():
		return
	for id: StringName in [&"rotation", &"density", &"polish"]:
		override(db.get_upgrade(id), "base_cost", 10.0)
		start({"starlight": 25.0})
		check(game.buy_upgrade(id), "%s 구매" % id)
		near(game.starlight, 15.0, 0.0001, "%s 남은 별빛" % id)
		equal(game.upgrade_level(id), 1, "%s 단계" % id)
		near(game.upgrade_cost(id), 16.0, 0.0001, "%s 다음 비용" % id)
	restore()


func test_f4_2_not_enough() -> void:
	if not setup():
		return
	for id: StringName in [&"rotation", &"density", &"polish"]:
		override(db.get_upgrade(id), "base_cost", 10.0)
		start({"starlight": 9.0})
		check(not game.buy_upgrade(id), "%s 거절" % id)
		near(game.starlight, 9.0, 0.0001, "%s 별빛 그대로" % id)
		equal(game.upgrade_level(id), 0, "%s 단계 그대로" % id)
	restore()


func test_f4_3_effects_apply_at_once() -> void:
	if not setup():
		return
	no_silver()
	start({"starlight": 1000000.0})
	near(game.spawn_interval_ms(), 2000.0, 0.001, "처음 간격")
	game.buy_upgrade(&"rotation")
	near(game.spawn_interval_ms(), 1800.0, 0.001, "회전 1단계")
	check(not game.unlocked.has(&"amplify"), "연마 전에는 증폭 없음")
	game.buy_upgrade(&"polish")
	check(game.unlocked.has(&"amplify"), "연마 1단계 = 증폭")
	check(not game.unlocked.has(&"filter_blue"), "청색 필터는 아직")
	game.buy_upgrade(&"polish")
	check(game.unlocked.has(&"filter_blue"), "연마 2단계 = 청색 필터")
	start({"starlight": 1000000.0, "equipped_lens_ids": ["", "", ""]})
	game.buy_upgrade(&"density")
	run_ms(2000)
	equal(game.packets.size(), 1, "새 별빛")
	for packet: Dictionary in game.packets.values():
		near(packet.value, 2.0, 0.0001, "밀도 1단계 기본값")
	restore()


func test_f4_4_max_level() -> void:
	if not setup():
		return
	var tops := {&"rotation": 20, &"density": 20, &"polish": 2, &"net": 5}
	for id: StringName in tops:
		start({"starlight": 1.0e12})
		for i in tops[id]:
			check(game.buy_upgrade(id), "%s %d단계 구매" % [id, i + 1])
		var before: float = game.starlight
		check(not game.buy_upgrade(id), "%s 최고 단계에서 거절" % id)
		near(game.starlight, before, 0.0001, "%s 별빛 그대로" % id)
		equal(game.upgrade_level(id), tops[id], "%s 단계 그대로" % id)


func test_f5_1_light_island() -> void:
	if not setup():
		return
	override(db.get_island(&"ursa_major"), "light_cost", 300.0)
	start({"starlight": 320.0})
	check(not game.is_lit(&"ursa_major"), "처음은 어두움")
	check(not game.unlocked.has(&"split"), "점등 전에는 분광 없음")
	check(game.light_island(&"ursa_major"), "점등")
	near(game.starlight, 20.0, 0.0001, "남은 별빛")
	check(game.is_lit(&"ursa_major"), "섬이 밝음")
	check(game.unlocked.has(&"split"), "분광을 얻음")
	check(not game.equipped.has(&"split"), "자동으로 끼우지 않음")
	restore()


func test_f5_2_light_refused() -> void:
	if not setup():
		return
	override(db.get_island(&"ursa_major"), "light_cost", 300.0)
	start({"starlight": 299.0})
	var before: Dictionary = game.make_snapshot()
	check(not game.light_island(&"ursa_major"), "모자라면 거절")
	equal(game.make_snapshot(), before, "별빛·점등·렌즈 모두 그대로")
	start({"starlight": 1000.0})
	check(game.light_island(&"ursa_major"), "첫 점등")
	before = game.make_snapshot()
	check(not game.light_island(&"ursa_major"), "밝힌 섬은 거절")
	equal(game.make_snapshot(), before, "다시 눌러도 모두 그대로")
	near(game.starlight, 700.0, 0.0001, "한 번만 냄")
	equal(game.unlocked.count(&"split"), 1, "분광은 하나")
	restore()
