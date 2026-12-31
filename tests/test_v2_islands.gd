extends "res://tests/helpers/v2_case.gd"
# F7 봄 섬 3개와 피날레 (F7-5는 test_v2_save.gd, F7-6은 test_v2_balance.gd)

const SPRING_ART := "res://scripts/world/spring_island_art.gd"
const WORLD_ART := "res://scripts/world/world_art.gd"
# [화면 크기, 창 모드, M1에서 큰곰자리의 자리]
const SCREENS := [
	[Vector2i(1920, 120), false, Rect2(1060, 0, 296, 80)],
	[Vector2i(1366, 120), false, Rect2(783, 0, 296, 80)],
	[Vector2i(1280, 720), true, Rect2(745.6, 532.8, 488.4, 132)],
]


func test_f7_1_islands_in_order() -> void:
	if not ready_v2(["next_island", "can_light"]):
		return
	for id: StringName in SPRING:
		override(db.get_island(id), "light_cost", 100.0)
	start({"starlight": 99999.0})
	equal(game.next_island(), &"ursa_major", "처음 차례")
	for id: StringName in [&"bootes", &"virgo"]:
		check(not game.can_light(id) and not game.light_island(id), "큰곰자리가 어두우면 거절: " + id)
	near(game.starlight, 99999.0, 0.001, "거절하면 별빛 그대로")
	start({"starlight": 99999.0, "island_states": lit([&"ursa_major"])})
	equal(game.next_island(), &"bootes", "둘째 차례")
	check(not game.can_light(&"virgo") and not game.light_island(&"virgo"), "목동자리가 어두우면 처녀자리 거절")
	near(game.starlight, 99999.0, 0.001, "거절하면 별빛 그대로")
	check(game.light_island(&"bootes"), "차례가 되면 목동자리 점등")
	equal(game.next_island(), &"virgo", "셋째 차례")
	check(game.light_island(&"virgo"), "차례가 되면 처녀자리 점등")
	equal(game.next_island(), &"", "다 밝히면 다음 섬 없음")
	restore()


func test_f7_2_second_island_lights_and_folds() -> void:
	if not ready_v2():
		return
	override(db.get_island(&"bootes"), "light_cost", 3000.0)
	await scene("test_f7_2", _second_island, {"starlight": 3200.0, "island_states": lit([&"ursa_major"])})


func _second_island(fixture) -> void:
	var sky: Node = fixture.find("Constellation")
	var restored: Node = fixture.find("RestoredSky")
	if sky == null or restored == null:
		return
	if not fixture.press("LightButton_bootes"):
		return
	near(game.starlight, 200.0, 0.001, "비용 3,000을 뺌")
	check(sky.get("open") == true, "별자리 연출이 열림")
	var most := 0
	for i in 49:
		fixture.step(100)
		most = maxi(most, sky.get("drawn_edges"))
	equal(most, db.get_island(&"bootes").star_edges.size(), "목동자리 선이 모두 이어짐")
	check(most > 0, "목동자리에 별자리 선이 있음")
	fixture.step(200)
	check(sky.get("open") == false, "5초 뒤 접힘")
	equal(fixture.window_manager.get("extra_height"), 0, "띠 높이가 돌아옴")
	fixture.window_manager.call("set_mode", "window")
	await fixture.tree.process_frame
	check(restored.call("completed_ids").has(&"bootes"), "창 모드 하늘에 목동자리가 남음")


func test_f7_3_spring_finale_once() -> void:
	if not ready_v2():
		return
	override(db.get_island(&"virgo"), "light_cost", 100.0)
	await scene("test_f7_3", _finale, {"starlight": 100.0, "island_states": lit([&"ursa_major", &"bootes"]),
			"settings": {"mode": "window", "size": "small", "always_on_top": true, "screen": 0}})


func _finale(fixture) -> void:
	if not has_all(fixture.find("Constellation"), ["finale_open"], "Constellation") \
			or not has_all(fixture.find("RestoredSky"), ["finale_visible"], "RestoredSky"):
		return
	check(not fixture.find("RestoredSky").call("finale_visible"), "셋을 다 밝히기 전에는 대곡선 없음")
	check(game.light_island(&"virgo"), "처녀자리 점등")
	equal(_count_finales(fixture, 12000), 1, "대곡선이 한 번 이어짐")
	check(fixture.find("Constellation").get("open") == false, "연출이 끝나면 닫힘")
	check(fixture.find("RestoredSky").call("finale_visible"), "창 모드 하늘에 대곡선이 남음")
	if not await fixture.reload_main():
		return
	check(game.is_lit(&"virgo"), "다시 켜도 처녀자리 점등")
	equal(_count_finales(fixture, 3000), 0, "다시 켜면 연출 없음")
	check(fixture.find("RestoredSky").call("finale_visible"), "다시 켜도 대곡선이 남음")
	var before: float = game.starlight
	for i in 60:
		fixture.step(100)
	check(game.starlight > before, "데모가 끝나도 별빛은 계속 모임")


func _count_finales(fixture, total_ms: int) -> int:
	var sky: Node = fixture.find("Constellation")
	var count := 0
	var was := false
	for i in total_ms / 100:
		fixture.step(100)
		var open: bool = sky.get("finale_open")
		if open and not was:
			count += 1
		was = open
	return count


func test_f7_4_each_island_has_its_own_art() -> void:
	if not ready_v2():
		return
	if not ResourceLoader.exists(SPRING_ART):
		check(false, "목동자리·처녀자리 그림 파일이 아직 없음")
		return
	var seen: Array[PackedByteArray] = []
	for id: StringName in SPRING:
		var art: Script = load(WORLD_ART if id == &"ursa_major" else SPRING_ART)
		if not has_all(art, ["sprites", "windows", "beacon", "regions"], "섬 그림 " + id):
			return
		var pictures: Array = art.call("sprites", id)
		equal(pictures.size(), 2, id + " 어둠과 점등 두 장")
		for picture: ImageTexture in pictures:
			equal(Vector2i(picture.get_size()), Vector2i(444, 120), id + " 그림 크기")
			var pixels: PackedByteArray = picture.get_image().get_data()
			check(not seen.has(pixels), id + " 그림이 다른 그림과 다름")
			seen.append(pixels)
		var box := Rect2(0, 0, 444, 120)
		var lamps: Array = art.call("windows", id)
		check(lamps.size() >= 3, id + " 창문이 3개 이상(3단계로 나눠 켬)")
		for lamp: Vector3 in lamps:
			check(box.has_point(Vector2(lamp.x, lamp.y)) and lamp.z > 0.0, id + " 창문이 그림 안")
		check(box.has_point(art.call("beacon", id)), id + " 등불이 그림 안")
		var place := Rect2(100, 20, 296, 80)
		var regions: Array = art.call("regions", id, place, 68.0)
		check(not regions.is_empty(), id + " 클릭 영역이 있음")
		for region: Rect2 in regions:
			check(place.grow(1.0).encloses(region), id + " 클릭 영역이 섬 자리 안")


func test_f7_4_views_and_click_area() -> void:
	if not ready_v2():
		return
	await scene("test_f7_4", _views_and_clicks, {"island_states": lit([&"ursa_major"])})


func _views_and_clicks(fixture) -> void:
	var geo: Object = fixture.main.get("_geo")
	if not has_all(geo, ["focus_id", "islands"], "SceneGeometry"):
		return
	equal(geo.get("focus_id"), &"bootes", "큰 자리는 지금 밝힐 섬")
	var polygon: PackedVector2Array = fixture.main.call("click_polygon")
	for id: StringName in SPRING:
		var view: Node = fixture.find("IslandView" if id == &"ursa_major" else "IslandView_" + id)
		if view != null:
			equal(view.get("island_id"), id, "섬마다 제 화면")
		var place: Rect2 = geo.get("islands")[id]
		# 섬 가운데의 바다 바로 위는 어느 그림이든 땅이다.
		var ground := Vector2(place.get_center().x, float(geo.get("sea_top")) - 2.0)
		check(Geometry2D.is_point_in_polygon(ground, polygon), id + " 자리가 클릭됨")


func test_f7_4_first_island_same_as_m1() -> void:
	if not ready_v2():
		return
	for screen: Array in SCREENS:
		var geo := _geometry(screen, &"ursa_major")
		if geo == null:
			return
		var place: Rect2 = geo.get("islands")[&"ursa_major"]
		check(place.is_equal_approx(screen[2]), "%s 큰곰자리 자리: M1 %s, 지금 %s" % [screen[0], screen[2], place])
		check(geo.island.is_equal_approx(place), "geo.island는 큰곰자리")


func _geometry(screen: Array, focus: StringName) -> SceneGeometry:
	var geo := SceneGeometry.new()
	if not has_all(geo, ["focus_id", "islands"], "SceneGeometry"):
		return null
	geo.set("focus_id", focus)
	geo.compute(screen[0], screen[1], 0, 1.0)
	return geo


func test_f7_7_islands_do_not_overlap() -> void:
	if not ready_v2():
		return
	for screen: Array in SCREENS:
		for focus: StringName in SPRING:
			var geo := _geometry(screen, focus)
			if geo == null:
				return
			var places: Dictionary = geo.get("islands")
			var label := "%s 큰 섬 %s:" % [screen[0], focus]
			equal(places.size(), 3, label + " 섬 3개")
			var area := Rect2(Vector2.ZERO, Vector2(screen[0]))
			for i in 3:
				var place: Rect2 = places[SPRING[i]]
				check(place.has_area() and area.encloses(place), "%s %s가 화면 안 %s" % [label, SPRING[i], place])
				for j in range(i + 1, 3):
					check(not place.intersects(places[SPRING[j]]), "%s %s와 %s가 안 겹침" % [label, SPRING[i], SPRING[j]])


func test_f7_9_small_islands_between_lenses() -> void:
	if not ready_v2():
		return
	for screen: Array in SCREENS:
		for focus: StringName in SPRING:
			var geo := _geometry(screen, focus)
			if geo == null:
				return
			var gap := 0
			for id: StringName in SPRING:
				if id == focus:
					continue
				var middle: float = (geo.slots[gap].get_center().x + geo.slots[gap + 1].get_center().x) / 2.0
				var place: Rect2 = geo.get("islands")[id]
				near(place.get_center().x, middle, geo.dot, "%s 큰 섬 %s, %s 가운데" % [screen[0], focus, id])
				gap += 1


func test_f7_8_name_only_on_hover() -> void:
	if not ready_v2():
		return
	await scene("test_f7_8", _hover, {"island_states": lit([&"ursa_major"])})


func _hover(fixture) -> void:
	if not has_all(fixture.main, ["hover_island"], "main"):
		return
	_check_names(fixture, &"")
	fixture.main.call("hover_island", &"bootes")
	_check_names(fixture, &"bootes")
	fixture.main.call("hover_island", &"ursa_major")
	_check_names(fixture, &"ursa_major")
	fixture.main.call("hover_island", &"")
	_check_names(fixture, &"")


func _check_names(fixture, visible_id: StringName) -> void:
	for id: StringName in SPRING:
		var node_name: String = "IslandNameLabel" if id == &"ursa_major" else "IslandNameLabel_" + id
		var label: CanvasItem = fixture.find(node_name) as CanvasItem
		if label == null:
			continue
		equal(label.is_visible_in_tree(), id == visible_id, node_name + " 보임")
		if id == visible_id:
			equal(fixture.text_of(label), phrase(db.get_island(id).name_key), "섬 이름")
