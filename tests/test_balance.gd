extends "res://tests/helpers/game_case.gd"
# F5-3~F5-5 가상 플레이어. 실제 게임 데이터의 비용을 쓴다. 조건은 docs/tests.md F5.

const SEEDS := [1, 2, 3, 4, 5]
const ORDER: Array[StringName] = [&"rotation", &"density", &"polish"]   # 값이 같을 때 먼저 사는 순서
const LIMIT_MS := 1200000


# 첫 점등까지 걸린 초. 20분이 넘으면 1200.
func _play(rng_seed: int, buys: bool, click_ratio: float) -> float:
	start({}, rng_seed)
	var clicks := RandomNumberGenerator.new()
	clicks.seed = rng_seed + 1000
	var fresh: Array = []
	var listen := func(id: int) -> void: fresh.append(id)
	game.packet_spawned.connect(listen)
	var now := 0
	while now < LIMIT_MS:
		game.advance(100)
		now += 100
		for id: int in fresh:
			if clicks.randf() < click_ratio:
				check(game.collect_packet(id), "클릭 수집")
		fresh.clear()
		if game.light_island(&"ursa_major"):
			break
		if buys:
			_buy_cheapest()
	game.packet_spawned.disconnect(listen)
	return now / 1000.0


func _buy_cheapest() -> void:
	while true:
		var best := &""
		for id in ORDER:
			if game.upgrade_level(id) < db.get_upgrade(id).max_level \
					and (best == &"" or game.upgrade_cost(id) < game.upgrade_cost(best)):
				best = id
		if best == &"" or not game.buy_upgrade(best):
			return
		if game.unlocked.has(&"amplify") and not game.equipped.has(&"amplify"):
			check(game.equip_lens(1, &"amplify"), "증폭 장착")


func _check_range(buys: bool, click_ratio: float, low: float, high: float) -> void:
	if not setup():
		return
	for rng_seed: int in SEEDS:
		var seconds := _play(rng_seed, buys, click_ratio)
		check(seconds >= low and seconds <= high,
				"시드 %d: %.1f초 (목표 %d~%d초)" % [rng_seed, seconds, low, high])


func test_f5_3_idle_7_to_11_minutes() -> void:
	_check_range(false, 0.0, 420, 660)


func test_f5_4_buying_4_to_8_minutes() -> void:
	_check_range(true, 0.0, 240, 480)


func test_f5_5_clicking_not_under_4_minutes() -> void:
	_check_range(true, 0.3, 240, LIMIT_MS / 1000 - 1)
