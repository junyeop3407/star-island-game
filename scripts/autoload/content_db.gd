extends Node

const CATALOG_PATH: String = "res://data/catalog.tres"

var _catalog: GameCatalog
var _lenses: Dictionary = {}
var _upgrades: Dictionary = {}
var _islands: Dictionary = {}
var _seasons: Dictionary = {}


func initialize() -> bool:
	var catalog: GameCatalog = load(CATALOG_PATH) as GameCatalog
	_catalog = null
	_lenses.clear()
	_upgrades.clear()
	_islands.clear()
	_seasons.clear()
	if catalog == null:
		return _invalid("Catalog could not be loaded")
	if not _index(catalog.lenses, _lenses) or not _index(catalog.upgrades, _upgrades) \
			or not _index(catalog.islands, _islands) or not _index(catalog.seasons, _seasons):
		return _invalid("Missing definition or duplicate ID")
	if not _validate_rules(catalog.rules) or not _validate_definitions(catalog):
		return false
	_catalog = catalog
	print("ContentDB: catalog validated")
	return true


func get_lens(id: StringName) -> LensDef:
	return _lenses.get(id) as LensDef if _catalog != null else null


func get_upgrade(id: StringName) -> UpgradeDef:
	return _upgrades.get(id) as UpgradeDef if _catalog != null else null


func get_island(id: StringName) -> IslandDef:
	return _islands.get(id) as IslandDef if _catalog != null else null


## 섬 순서(봄의 island_ids).
func season_islands() -> Array[StringName]:
	var result: Array[StringName] = []
	if _catalog != null:
		result.assign(_seasons[&"spring"].island_ids)
	return result


func get_rules() -> GameRules:
	return _catalog.rules if _catalog != null else null


func get_catalog() -> GameCatalog:
	return _catalog


func _index(definitions: Array, index: Dictionary) -> bool:
	for definition: Resource in definitions:
		if definition == null:
			return false
		var id: StringName = definition.get("id")
		if id == &"" or index.has(id):
			return false
		index[id] = definition
	return true


func _validate_rules(rules: GameRules) -> bool:
	if rules == null:
		return _invalid("Missing game rules")
	if rules.min_spawn_interval_ms <= 0 or rules.base_spawn_interval_ms < rules.min_spawn_interval_ms \
			or rules.packet_travel_ms <= 0 or not _positive(rules.base_light_value) \
			or not _positive(rules.rare_multiplier) or not _positive(rules.manual_multiplier) \
			or not is_finite(rules.rare_probability) or rules.rare_probability < 0.0 \
			or rules.rare_probability > 1.0:
		return _invalid("Invalid game rules")
	var weight_sum: float = 0.0
	if rules.regular_color_weights.size() != 3:
		return _invalid("Expected three regular color weights")
	for weight: float in rules.regular_color_weights:
		if not is_finite(weight) or weight < 0.0:
			return _invalid("Invalid color weight")
		weight_sum += weight
	if weight_sum <= 0.0:
		return _invalid("Color weights sum to zero")
	if rules.initial_lens_ids.size() > 3:
		return _invalid("Too many starting lenses")
	for id: StringName in rules.initial_lens_ids:
		var lens: LensDef = _lenses.get(id)
		if lens == null or lens.unlock_kind != LensDef.UnlockKind.INITIAL \
				or rules.initial_lens_ids.count(id) != 1:
			return _invalid("Invalid starting lens: %s" % id)
	return true


func _validate_definitions(catalog: GameCatalog) -> bool:
	var spring: SeasonDef = _seasons.get(&"spring")
	if _seasons.size() != 1 or spring == null or spring.island_ids.is_empty() \
			or spring.island_ids[0] != &"ursa_major":
		return _invalid("Expected spring starting with ursa_major")
	var places: int = 1 + SceneGeometry.SMALL_X_DOTS.size()  # 큰 자리 1 + 작은 자리
	if spring.island_ids.size() > places:
		return _invalid("Too many spring islands: %d, the screen has places for %d"
				% [spring.island_ids.size(), places])
	for id: StringName in spring.island_ids:
		if not _islands.has(id) or spring.island_ids.count(id) != 1:
			return _invalid("Missing or duplicate spring island: %s" % id)
	for id: StringName in [&"gather", &"amplify", &"split", &"filter_blue"]:
		if not _lenses.has(id):
			return _invalid("Missing required lens: %s" % id)
	for id: StringName in [&"rotation", &"density", &"polish", &"net"]:
		if not _upgrades.has(id):
			return _invalid("Missing required upgrade: %s" % id)
	for upgrade: UpgradeDef in catalog.upgrades:
		if not _positive(upgrade.base_cost) or not _positive(upgrade.cost_growth) \
				or upgrade.max_level <= 0 or not is_finite(upgrade.value_per_level) \
				or upgrade.unlocks_by_level.size() > upgrade.max_level:
			return _invalid("Invalid upgrade: %s" % upgrade.id)
		for index: int in range(upgrade.unlocks_by_level.size()):
			var id: StringName = upgrade.unlocks_by_level[index]
			var lens: LensDef = _lenses.get(id)
			if lens == null or lens.unlock_kind != LensDef.UnlockKind.UPGRADE \
					or lens.unlock_id != upgrade.id or lens.unlock_level != index + 1:
				return _invalid("Invalid upgrade lens reference: %s" % id)
	for island: IslandDef in catalog.islands:
		var season: SeasonDef = _seasons.get(island.season_id)
		if season == null or not season.island_ids.has(island.id):
			return _invalid("Invalid island season: %s" % island.id)
		if not _positive(island.light_cost):
			return _invalid("Invalid lighting cost: %s" % island.id)
		if not _positive(island.quest_target) or not is_finite(island.quest_reward) \
				or island.quest_reward < 0.0 or island.quest_condition_key.strip_edges().is_empty():
			return _invalid("Invalid quest: %s" % island.id)
		if island.star_points.is_empty():
			return _invalid("Missing star points: %s" % island.id)
		for point: Vector2 in island.star_points:
			if not point.is_finite() or point.x < 0.0 or point.x > 1.0 \
					or point.y < 0.0 or point.y > 1.0:
				return _invalid("Invalid star point: %s" % island.id)
		if island.chart_points.size() != island.star_points.size():
			return _invalid("Invalid chart point count: %s" % island.id)
		for point: Vector2 in island.chart_points:
			if not point.is_finite() or point.x < 0.0 or point.x > 1.0 \
					or point.y < 0.0 or point.y > 1.0:
				return _invalid("Invalid chart point: %s" % island.id)
		for edge: Vector2i in island.star_edges + island.star_finale_edges:
			if edge.x < 0 or edge.y < 0 or edge.x >= island.star_points.size() \
					or edge.y >= island.star_points.size() or edge.x == edge.y:
				return _invalid("Invalid star edge: %s" % island.id)
		for id: StringName in island.unlock_lens_ids:
			var lens: LensDef = _lenses.get(id)
			if lens == null or lens.unlock_kind != LensDef.UnlockKind.ISLAND \
					or lens.unlock_id != island.id:
				return _invalid("Invalid island lens reference: %s" % id)
	for season: SeasonDef in catalog.seasons:
		for id: StringName in season.island_ids:
			var island: IslandDef = _islands.get(id)
			if island == null or island.season_id != season.id:
				return _invalid("Invalid season island reference: %s" % id)
		for point: Vector2i in season.finale_path:
			if point.x < 0 or point.x >= season.island_ids.size():
				return _invalid("Invalid finale island index: %s" % season.id)
			var island: IslandDef = _islands[season.island_ids[point.x]]
			if point.y < 0 or point.y >= island.star_points.size():
				return _invalid("Invalid finale star index: %s" % season.id)
	for lens: LensDef in catalog.lenses:
		if not _positive(lens.value) or lens.effect_kind < LensDef.EffectKind.ADD_VALUE \
				or lens.effect_kind > LensDef.EffectKind.FILTER_COLOR:
			return _invalid("Invalid lens value: %s" % lens.id)
		if not _validate_unlock(lens, catalog.rules):
			return _invalid("Invalid lens unlock: %s" % lens.id)
		if lens.effect_kind == LensDef.EffectKind.SPLIT_COLORS:
			if lens.split_colors.is_empty():
				return _invalid("Missing split colors: %s" % lens.id)
			for color: int in lens.split_colors:
				if color < 0 or color > LensDef.LightColor.SILVER:
					return _invalid("Invalid split color: %s" % lens.id)
		if lens.effect_kind == LensDef.EffectKind.FILTER_COLOR:
			if not _positive(lens.secondary_value) or lens.target_color < 0 \
					or lens.target_color > LensDef.LightColor.SILVER:
				return _invalid("Invalid filter: %s" % lens.id)
	return true


func _validate_unlock(lens: LensDef, rules: GameRules) -> bool:
	match lens.unlock_kind:
		LensDef.UnlockKind.INITIAL:
			return rules.initial_lens_ids.has(lens.id)
		LensDef.UnlockKind.UPGRADE:
			var upgrade: UpgradeDef = _upgrades.get(lens.unlock_id)
			return upgrade != null and lens.unlock_level > 0 \
					and lens.unlock_level <= upgrade.unlocks_by_level.size() \
					and upgrade.unlocks_by_level[lens.unlock_level - 1] == lens.id
		LensDef.UnlockKind.ISLAND:
			var island: IslandDef = _islands.get(lens.unlock_id)
			return island != null and island.unlock_lens_ids.has(lens.id)
	return false


func _positive(value: float) -> bool:
	return is_finite(value) and value > 0.0


func _invalid(message: String) -> bool:
	push_error("ContentDB: " + message)
	return false
