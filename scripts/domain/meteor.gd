extends RefCounted

const VISIBLE_MS: int = 10000

var remaining_ms: int = 0

var _next_ms: int = -1
var _arrival_rate: float = 0.0
var _rng := RandomNumberGenerator.new()


func reset(seed: int) -> void:
	remaining_ms = 0
	_next_ms = -1
	_arrival_rate = 0.0
	if seed == -1:
		_rng.randomize()
	else:
		_rng.seed = seed


func schedule(min_ms: int, max_ms: int, tick_ms: int) -> void:
	var min_ticks: int = maxi(1, ceili(float(min_ms) / tick_ms))
	var max_ticks: int = maxi(min_ticks, floori(float(max_ms) / tick_ms))
	_next_ms = _rng.randi_range(min_ticks, max_ticks) * tick_ms


func advance(tick_ms: int, min_ms: int, max_ms: int, rate: float) -> float:
	if _next_ms < 0:
		return 0.0
	_next_ms = maxi(0, _next_ms - tick_ms)
	if remaining_ms > 0:
		if remaining_ms <= tick_ms:
			return take_reward(1.0)
		remaining_ms -= tick_ms
	elif _next_ms == 0:
		remaining_ms = VISIBLE_MS
		_arrival_rate = rate
		schedule(min_ms, max_ms, tick_ms)
	return 0.0


func take_reward(minutes: float) -> float:
	remaining_ms = 0
	var reward: float = _arrival_rate * minutes
	_arrival_rate = 0.0
	return reward
