extends "res://tests/helpers/test_case.gd"

const SceneCase = preload("res://tests/helpers/scene_case.gd")


func _layout() -> GDScript:
	var path: String = "res://scripts/platform/window_layout.gd"
	if not ResourceLoader.exists(path):
		check(false, "window_layout.gd가 없음")
		return null
	var script: GDScript = load(path) as GDScript
	check(script != null, "창 배치 스크립트 로드 실패")
	return script


func test_f1_1_strip_position() -> void:
	var layout: GDScript = _layout()
	if layout == null:
		return
	equal(layout.strip_rect(Rect2i(0, 0, 1920, 1032), 1.0, "small"),
			Rect2i(0, 912, 1920, 120))


func test_f1_2_dpi_scaled_strip() -> void:
	var layout: GDScript = _layout()
	if layout == null:
		return
	equal(layout.strip_rect(Rect2i(0, 0, 1920, 1008), 1.5, "small"),
			Rect2i(0, 828, 1920, 180))


func test_f1_3_click_polygon() -> void:
	var layout: GDScript = _layout()
	if layout == null:
		return
	# 바다와 연결된 광선, 별자리, 패널의 시험 경계.
	var towers: Array[Rect2] = [
		Rect2(80, 180, 120, 120),
		Rect2(350, 20, 200, 280),
		Rect2(650, 100, 180, 200),
	]
	var polygon: PackedVector2Array = layout.click_polygon(Vector2i(960, 420), 300, towers)
	if polygon.size() < 3:
		check(false, "유효한 클릭 다각형")
		return
	for point: Vector2 in [Vector2(1, 301), Vector2(959, 419), Vector2(940, 380),
			Vector2(140, 200), Vector2(450, 40), Vector2(740, 120)]:
		check(Geometry2D.is_point_in_polygon(point, polygon), "클릭 영역 안: %s" % point)
	for point: Vector2 in [Vector2(20, 20), Vector2(280, 150), Vector2(600, 50), Vector2(900, 200)]:
		check(not Geometry2D.is_point_in_polygon(point, polygon), "빈 하늘: %s" % point)


func test_f1_5_missing_monitor() -> void:
	var layout: GDScript = _layout()
	if layout == null:
		return
	var screen: int = layout.pick_screen(2, 1, 0)
	equal(screen, 0, "없는 모니터는 주 모니터")
	if screen != 0:
		return
	equal(layout.strip_rect(Rect2i(0, 0, 1920, 1032), 1.0, "small"),
			Rect2i(0, 912, 1920, 120))


func test_f1_9_medium_size_persisted() -> void:
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f1_9_medium_size_persisted", _medium_size.bind(fixture))


func _medium_size(fixture: SceneCase) -> void:
	var before: Rect2i = fixture.window_manager.call("layout_rect")
	if not fixture.press("SizeButton"):
		return
	var after: Rect2i = fixture.window_manager.call("layout_rect")
	equal(after, Rect2i(0, 852, 1920, 180))
	equal(after.end.y, before.end.y, "하단 고정")
	if not await fixture.reload_main():
		return
	var settings: Dictionary = fixture.state.get("settings")
	equal(str(settings.get("size")), "medium", "크기 복원")
	equal(fixture.window_manager.call("layout_rect"), Rect2i(0, 852, 1920, 180))


func test_f1_10_height_cap() -> void:
	var layout: GDScript = _layout()
	if layout == null:
		return
	equal(layout.strip_rect(Rect2i(0, 0, 1366, 720), 1.0, "large"),
			Rect2i(0, 504, 1366, 216))
	equal(layout.strip_rect(Rect2i(0, 0, 1920, 1008), 1.5, "large"),
			Rect2i(0, 706, 1920, 302))
