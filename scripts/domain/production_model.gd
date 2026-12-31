class_name ProductionModel
extends RefCounted


static func spawn_interval_ms(rules: GameRules, rotation: UpgradeDef, level: int) -> float:
	return maxf(rules.min_spawn_interval_ms,
			rules.base_spawn_interval_ms * pow(rotation.value_per_level, level))


static func base_light_value(rules: GameRules, density: UpgradeDef, level: int) -> float:
	return rules.base_light_value + density.value_per_level * level


static func net_multiplier(net: UpgradeDef, level: int) -> float:
	return 1.0 + net.value_per_level * level


static func packet_parts(rules: GameRules, base_value: float, color: int, lenses: Array) -> Array:
	var value: float = base_value
	if color == LensDef.LightColor.SILVER:
		value *= rules.rare_multiplier
	return LensPipeline.run(color, value, lenses)


static func parts_value(parts: Array) -> float:
	var total: float = 0.0
	for part: Dictionary in parts:
		total += float(part.value)
	return total


static func packet_value(rules: GameRules, base_value: float, color: int, lenses: Array) -> float:
	return parts_value(packet_parts(rules, base_value, color, lenses))


static func rate_per_min(rules: GameRules, interval_ms: float, base_value: float, lenses: Array) -> float:
	var values: Array[float] = []
	for color: int in range(LensDef.LightColor.SILVER + 1):
		values.append(packet_value(rules, base_value, color, lenses))
	return rate_from_values(rules, interval_ms, values)


static func rate_from_values(rules: GameRules, interval_ms: float, values: Array[float]) -> float:
	var weight_sum: float = 0.0
	var regular_total: float = 0.0
	for color: int in range(rules.regular_color_weights.size()):
		var weight: float = rules.regular_color_weights[color]
		weight_sum += weight
		regular_total += weight * values[color]
	var rare_total: float = values[LensDef.LightColor.SILVER]
	var expected: float = regular_total / weight_sum * (1.0 - rules.rare_probability)
	expected += rare_total * rules.rare_probability
	return expected * 60000.0 / interval_ms
