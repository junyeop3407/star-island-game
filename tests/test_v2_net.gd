extends "res://tests/helpers/v2_case.gd"
# F4-5 수확 그물(도착하는 별빛 1 + 0.5 × 단계배), F22-8 의뢰는 그물을 적용하기 전 값.

const FACTORS := {0: 1.0, 1: 1.5, 2: 2.0, 5: 3.5}


func _ready_net(names: Array = []) -> bool:
	if not ready_v2(names):
		return false
	if db.get_upgrade(&"net") == null:
		check(false, "수확 그물 데이터가 아직 없음")
		return false
	two_per_second()   # 렌즈 없는 별빛 하나가 정확히 4
	return true


func _levels(net: int) -> Dictionary:
	return {"rotation": 0, "density": 0, "polish": 2, "net": net}


func _start_net(level: int, changes: Dictionary = {}) -> void:
	var data := {"equipped_lens_ids": NO_LENS, "island_states": lit(SPRING), "upgrade_levels": _levels(level)}
	data.merge(changes, true)
	start(data)


func test_f4_5_net_adds_half_per_level() -> void:
	if not _ready_net():
		return
	var net: UpgradeDef = db.get_upgrade(&"net")
	equal(net.max_level, 5, "5단계")
	for level: int in FACTORS:
		_start_net(level)
		near(game.rate_per_min(), 120.0 * FACTORS[level], 0.0001, "%d단계 예상 수확" % level)
		var packet := spawn_one()
		near(game.packets[packet].value, 4.0, 0.0001, "%d단계 날아가는 별빛은 그물 전 값" % level)
		arrive()
		near(game.starlight, 4.0 * FACTORS[level], 0.0001, "%d단계 자동 도착" % level)
		_start_net(level)
		game.collect_packet(spawn_one())
		near(game.starlight, 8.0 * FACTORS[level], 0.0001, "%d단계 클릭은 그 2배" % level)
	restore()


func test_f4_5_buy_and_keep() -> void:
	if not _ready_net():
		return
	var cost: float = db.get_upgrade(&"net").base_cost
	_start_net(0, {"starlight": cost})
	var packet := spawn_one()
	check(game.packets.has(packet) and game.buy_upgrade(&"net"), "별빛이 충분하면 삼")
	near(game.starlight, 0.0, 0.0001, "비용을 냄")
	near(game.rate_per_min(), 180.0, 0.0001, "예상 수확에 바로 적용")
	arrive()
	near(game.starlight, 6.0, 0.0001, "산 뒤 도착하는 별빛부터 적용")
	game.initialize(JSON.parse_string(JSON.stringify(game.make_snapshot())), 1)
	equal(game.upgrade_level(&"net"), 1, "다시 켜도 1단계")
	near(game.rate_per_min(), 180.0, 0.0001, "다시 켜도 같은 예상 수확")
	start_m1()
	equal(game.upgrade_level(&"net"), 0, "M1 저장은 0단계")
	restore()


func test_f4_5_net_in_offline_reward() -> void:
	if not _ready_net(["grant_offline"]):
		return
	for level: int in FACTORS:
		_start_net(level)
		near(game.grant_offline(HOUR), 3600.0 * FACTORS[level], 0.001, "%d단계 1시간 보상" % level)
	restore()


func test_f4_5_net_in_sleep_reward() -> void:
	if not _ready_net(["grant_offline"]):
		return
	await scene("test_f4_5_sleep", func(fixture) -> void:
		if has_all(fixture.main, ["wake"], "main"):
			now += HOUR
			fixture.main.call("wake", HOUR * 1000)
			near(game.starlight, 12600.0, 0.001, "5단계 1시간 절전 보상 3,600 × 3.5"),
			{"equipped_lens_ids": NO_LENS, "island_states": lit(SPRING), "upgrade_levels": _levels(5), "saved_at_utc": now})


func test_f22_8_quests_ignore_the_net() -> void:
	if not _ready_net(["quest"]):
		return
	for id: StringName in SPRING:
		if not has_all(db.get_island(id), ["quest_target", "quest_reward"], "섬 데이터"):
			restore()
			return
		override(db.get_island(id), "quest_target", 1000000.0)
	# 분광→집광은 큰곰자리와 목동자리 조건에 모두 맞는다.
	var counted: Array = []
	for level: int in [0, 5]:
		_start_net(level, {"equipped_lens_ids": ["split", "gather", ""], "unlocked_lens_ids": ["gather", "amplify", "filter_blue", "split"]})
		spawn_one()
		arrive()
		game.collect_packet(spawn_one())   # 클릭한 별빛도 그물 전 값의 2배로만 센다
		counted.append([game.quest(&"ursa_major").progress, game.quest(&"bootes").progress])
	check(counted[0][0] > 0.0 and counted[0][1] > 0.0, "의뢰가 쌓임")
	for index: int in 2:
		near(counted[1][index], counted[0][index], 0.0001, "그물 5단계여도 같은 양 (%d)" % index)
	# 값 4인 별빛은 그물 5단계에서 14로 도착하지만 목표 5에는 못 미친다.
	override(db.get_island(&"virgo"), "quest_target", 5.0)
	_start_net(5)
	spawn_one()
	arrive()
	equal(game.quest(&"virgo").done, false, "처녀자리 목표도 그물 전 값으로 봄")
	override(db.get_island(&"virgo"), "quest_target", 4.0)
	_start_net(5)
	spawn_one()
	arrive()
	equal(game.quest(&"virgo").done, true, "그물 전 값이 목표에 닿으면 끝남")
	restore()
