extends "res://tests/helpers/game_case.gd"
# M2(2차) 테스트 공용. 아직 없는 이름은 부르기 전에 확인해, 오류 없이 "아직 없음"으로 실패하게 한다.
# 시각은 now로 정해 실제 시계와 상관없이 같은 결과가 나온다.

const SCENE_CASE = preload("res://tests/helpers/scene_case.gd")
const SPRING: Array[StringName] = [&"ursa_major", &"bootes", &"virgo"]
const NO_LENS: Array = ["", "", ""]
const HOUR := 3600
const M1_FILE := "res://tests/fixtures/m1_save.json"   # M1 게임이 실제로 저장한 파일

var now: int = 1800000000


# 이름(함수·변수·시그널)이 모두 있으면 true. 없으면 빠진 이름을 적고 실패.
func has_all(target: Object, names: Array, label: String) -> bool:
	if target == null:
		check(false, label + "이(가) 아직 없음")
		return false
	var missing: Array = []
	for item: String in names:
		if not target.has_method(item) and not (item in target) and not target.has_signal(item):
			missing.append(item)
	check(missing.is_empty(), "%s에 아직 없음: %s" % [label, ", ".join(missing)])
	return missing.is_empty()


# setup() + 봄 섬 3개 + GameState의 이름 확인.
func ready_v2(game_names: Array = []) -> bool:
	if not setup():
		return false
	for id: StringName in SPRING:
		if db.get_island(id) == null:
			check(false, "섬 데이터가 아직 없음: " + id)
			return false
	return has_all(game, game_names, "GameState")


func lit(ids: Array) -> Dictionary:
	var states: Dictionary = {}
	for id: StringName in ids:
		states[str(id)] = {"lit": true}
	return states


# 렌즈를 모두 가진 상태(연마 2단계, 큰곰자리 점등)에서 정한 렌즈를 끼운다.
func lenses(ids: Array, lit_ids: Array = SPRING, light := 0.0) -> Dictionary:
	var slots: Array = ids.duplicate()
	while slots.size() < 3:
		slots.append("")
	return {"starlight": light, "island_states": lit(lit_ids), "equipped_lens_ids": slots,
			"unlocked_lens_ids": ["gather", "amplify", "filter_blue", "split"],
			"upgrade_levels": {"rotation": 0, "density": 0, "polish": 2}}


# 렌즈 없이 자동 수입이 정확히 초당 2가 되게(2초마다 4).
func two_per_second() -> void:
	no_silver()
	override(db.get_rules(), "base_light_value", 4.0)


# M1 저장 내용으로 시작한다. 새 항목의 처음 값은 그 기능의 테스트가 본다.
func start_m1() -> void:
	game.initialize(JSON.parse_string(FileAccess.get_file_as_string(M1_FILE)), 1)


func set_lenses(ids: Array) -> void:
	for slot in 3:
		game.equip_lens(slot, &"")
	for slot in ids.size():
		check(game.equip_lens(slot, StringName(ids[slot])), "렌즈 장착: " + str(ids[slot]))


# 별빛 하나를 새로 만들고 id를 돌려준다(아직 날아가는 중).
func spawn_one() -> int:
	var ids: Array = []
	var listen := func(id: int) -> void: ids.append(id)
	game.packet_spawned.connect(listen)
	for i in 100:
		game.advance(100)
		if not ids.is_empty():
			break
	game.packet_spawned.disconnect(listen)
	check(ids.size() == 1, "별빛 하나가 생김")
	return ids[0] if not ids.is_empty() else -1


func arrive() -> void:
	run_ms(db.get_rules().packet_travel_ms)


# 자동·클릭으로 도착한 별빛의 합 [자동, 클릭]을 세면서 진행한다.
func tally(total_ms: int, click_every := 0) -> Array:
	var sums: Array = [0.0, 0.0]
	var seen: Array = []
	var on_collect := func(_id: int, amount: float, manual: bool) -> void:
		sums[1 if manual else 0] += amount
	var on_spawn := func(id: int) -> void: seen.append(id)
	game.packet_collected.connect(on_collect)
	game.packet_spawned.connect(on_spawn)
	var count := 0
	for i in total_ms / 100:
		game.advance(100)
		for id: int in seen:
			count += 1
			if click_every > 0 and count % click_every == 0:
				game.collect_packet(id)
		seen.clear()
	game.packet_collected.disconnect(on_collect)
	game.packet_spawned.disconnect(on_spawn)
	return sums


# 화면 테스트. 저장 시각을 now로 고정하고, 끝나면 시험용 값과 시계를 되돌린다.
func scene(test_name: String, action: Callable, initial: Dictionary = {}) -> void:
	var fixture = SCENE_CASE.new(self)
	var clocked: bool = "now_utc" in saves
	var old_clock: Variant = saves.get("now_utc")
	if clocked:
		saves.set("now_utc", func() -> int: return now)
	await fixture.run(test_name, action.bind(fixture), initial)
	if clocked:
		saves.set("now_utc", old_clock)
	restore()


# 화면 노드가 있고 보이는지. 없으면 실패로 적지 않고 false.
func shown(fixture, node_name: String) -> bool:
	var node: CanvasItem = fixture.main.find_child(node_name, true, false) as CanvasItem
	return node != null and node.is_visible_in_tree()


func label_text(fixture, node_name: String) -> String:
	return fixture.text_of(fixture.find(node_name))


# strings.csv: 키 → {ko, en}. 열이 없으면 빈 글.
func csv_rows() -> Dictionary:
	var rows: Dictionary = {}
	var file: FileAccess = FileAccess.open("res://i18n/strings.csv", FileAccess.READ)
	if file == null:
		return rows
	var header: PackedStringArray = file.get_csv_line()
	var ko: int = header.find("ko")
	var en: int = header.find("en")
	while file.get_position() < file.get_length():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() > 1:
			rows[row[0].trim_prefix("\ufeff")] = {"ko": row[ko] if ko >= 0 and ko < row.size() else "",
					"en": row[en] if en >= 0 and en < row.size() else ""}
	return rows


# 문구 키의 번역. 키가 없으면 실패.
func phrase(key: String) -> String:
	var value: String = TranslationServer.translate(key)
	check(value != key and value.strip_edges() != "", "문구가 아직 없음: " + key)
	return value


func find_files(folder: String, endings: Array) -> PackedStringArray:
	var found := PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() in endings:
			found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		if not sub.begins_with("."):
			found.append_array(find_files(folder.path_join(sub), endings))
	return found


# legal.md "에셋 표"에 파일 이름과 승인 날짜가 있는 줄이 있는지.
func approved(path: String) -> bool:
	if path == "":
		return false
	var date := RegEx.create_from_string("\\d{4}-\\d{2}-\\d{2}")
	var in_table := false
	for line: String in FileAccess.get_file_as_string("res://docs/legal.md").split("\n"):
		if line.begins_with("## "):
			in_table = line.begins_with("## 에셋 표")
		elif in_table and line.begins_with("|") and line.contains(path.get_file()):
			var cells := line.strip_edges().trim_suffix("|").split("|")
			return date.search(cells[-1]) != null
	return false
