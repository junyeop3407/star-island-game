class_name LensPipeline
extends RefCounted


static func run(color: int, value: float, lenses: Array) -> Array:
	var particles: Array = [{"color": color, "value": value}]
	for lens: LensDef in lenses:
		if lens == null:
			continue
		var next_particles: Array = []
		for particle: Dictionary in particles:
			var part_color: int = particle.color
			var part_value: float = particle.value
			match lens.effect_kind:
				LensDef.EffectKind.ADD_VALUE:
					next_particles.append({"color": part_color, "value": part_value + lens.value})
				LensDef.EffectKind.MULTIPLY_VALUE:
					next_particles.append({"color": part_color, "value": part_value * lens.value})
				LensDef.EffectKind.SPLIT_COLORS:
					for split_color: int in lens.split_colors:
						next_particles.append({"color": split_color, "value": part_value * lens.value})
				LensDef.EffectKind.FILTER_COLOR:
					var multiplier: float = lens.value if part_color == lens.target_color else lens.secondary_value
					next_particles.append({"color": part_color, "value": part_value * multiplier})
		particles = next_particles
	return particles


static func total(color: int, value: float, lenses: Array) -> float:
	var result: float = 0.0
	for particle: Dictionary in run(color, value, lenses):
		result += float(particle.value)
	return result
