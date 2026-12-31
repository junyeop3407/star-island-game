extends "res://tests/helpers/game_case.gd"
# F5-6 점등한 별자리 남기기(2026-12-21 변경, 2026-12-22 준엽님 승인으로 목록에 추가). 띠: 접힌 뒤 섬 위 작은 별, 창: 하늘 모서리 12칸.

const SCENE_CASE = preload("res://tests/helpers/scene_case.gd")

# 플레이테스트(F5-6 변경 2026-12-21): 띠가 접힌 뒤에는 별자리를 그리지 않고, 밝힌 섬 위에 작은 금빛 별 하나만 가끔 반짝인다.
func test_strip_marker_above_island() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_strip_marker_above_island", _strip_marker_above_island.bind(fixture),
			{"island_states": {"ursa_major": {"lit": true}}})


func _strip_marker_above_island(fixture) -> void:
	var sky: Node = fixture.find("RestoredSky")
	if sky == null or not fixture.check(sky.has_method("marker_level"), "RestoredSky에 marker_level()이 있음"):
		return
	var wm: Node = fixture.window_manager
	for size: String in ["small", "medium", "large"]:
		wm.call("set_strip_size", size)
		await fixture.tree.process_frame
		var geo: Object = fixture.main.get("_geo")
		var island: Rect2 = geo.get("island")
		var regions: Array = sky.call("sky_regions")
		if not fixture.check(regions.size() == 1, size + " 띠의 하늘 영역은 작은 별 하나뿐(별자리 없음): %d개" % regions.size()):
			continue
		var rect: Rect2 = regions[0]
		check(rect.size.x <= 48.0 and rect.size.y <= 48.0, size + " 작은 별(%s)" % rect.size)
		check(rect.get_center().x > island.position.x and rect.get_center().x < island.end.x, size + " 별이 섬 위")
		check(rect.position.y >= 0.0 and rect.end.y <= float(geo.get("sea_top")), size + " 창 안, 바다 위")
	var low: float = 1.0
	var high: float = 0.0
	for i: int in range(250):  # 25초
		fixture.step(100)
		var level: float = sky.call("marker_level")
		low = minf(low, level)
		high = maxf(high, level)
	check(low <= 0.35 and high >= 0.8, "가끔 반짝임(최저 %s, 최고 %s)" % [low, high])


# 띠에서 아직 밝히지 않았으면 작은 별도 없다.
func test_strip_no_marker_before_lighting() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_strip_no_marker_before_lighting", _strip_no_marker.bind(fixture))


func _strip_no_marker(fixture) -> void:
	var sky: Node = fixture.find("RestoredSky")
	if sky != null:
		equal(sky.call("sky_regions").size(), 0, "밝히기 전 띠 하늘 영역 없음")


# F5-6: 창 모드 배치는 그대로 — 첫 섬은 왼쪽 위 모서리 칸, 12칸.
func test_window_constellation_slots_kept() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_window_constellation_slots_kept", _window_constellation_slots_kept.bind(fixture),
			{"island_states": {"ursa_major": {"lit": true}}})


func _window_constellation_slots_kept(fixture) -> void:
	var sky: Node = fixture.find("RestoredSky")
	if sky == null:
		return
	fixture.window_manager.call("set_mode", "window")
	await fixture.tree.process_frame
	var geo: Object = fixture.main.get("_geo")
	var rect: Rect2 = sky.call("window_region", &"ursa_major")
	check(rect.position.x < float(geo.get("width")) / 4.0 and rect.position.y < float(geo.get("sea_top")) / 3.0, "첫 섬은 왼쪽 위 칸")
	equal(sky.get("WINDOW_SLOTS").size(), 12, "창 모드 12칸")


# 캡처 확인(2026-12-21): 띠 작게에서는 작은 별이 섬 그림과 겹치므로 섬보다 위에 그려야 보인다.
func test_strip_marker_drawn_over_island() -> void:
	var fixture = SCENE_CASE.new(self)
	await fixture.run("test_strip_marker_drawn_over_island", _marker_over_island.bind(fixture),
			{"island_states": {"ursa_major": {"lit": true}}})


func _marker_over_island(fixture) -> void:
	var sky: CanvasItem = fixture.find("RestoredSky") as CanvasItem
	var island: CanvasItem = fixture.find("IslandView") as CanvasItem
	if sky == null or island == null:
		return
	var above: bool = sky.z_index > island.z_index or (sky.z_index == island.z_index
			and sky.get_parent() == island.get_parent() and sky.get_index() > island.get_index())
