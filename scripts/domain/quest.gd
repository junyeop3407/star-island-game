extends RefCounted


static func active(kind: IslandDef.QuestKind, equipped: Array[StringName]) -> bool:
	match kind:
		IslandDef.QuestKind.BLUE_SUM:
			return equipped.has(&"split")
		IslandDef.QuestKind.PAIR_SUM:
			return equipped.size() - equipped.count(&"") == 2
		IslandDef.QuestKind.STRONGEST:
			return true
	return false


static func counts_color(kind: IslandDef.QuestKind, spawn_color: int) -> bool:
	return kind != IslandDef.QuestKind.STRONGEST or spawn_color != LensDef.LightColor.SILVER


static func next_progress(kind: IslandDef.QuestKind, progress: float, parts: Array,
		packet_value: float, multiplier: float) -> float:
	match kind:
		IslandDef.QuestKind.BLUE_SUM:
			var blue: float = 0.0
			for part: Dictionary in parts:
				if part.color == LensDef.LightColor.BLUE:
					blue += float(part.value)
			return progress + blue * multiplier
		IslandDef.QuestKind.PAIR_SUM:
			return progress + packet_value * multiplier
		IslandDef.QuestKind.STRONGEST:
			for part: Dictionary in parts:
				progress = maxf(progress, float(part.value) * multiplier)
	return progress
