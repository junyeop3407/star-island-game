extends "res://tests/helpers/v2_case.gd"
# F13-4 큰 숫자의 쉼표와 1366×768 화면(작업 영역 1366×720)에서의 자리.

const USABLE := Rect2i(0, 0, 1366, 720)


func _on_1366(test_name: String, mode: String, light: float, action: Callable) -> void:
	if not ready_v2():
		return
	# 자동 테스트의 화면은 1920×1032라, 시작한 뒤 작업 영역을 바꿔 다시 배치한다.
	await scene(test_name + "_" + mode, func(fixture) -> void:
		fixture.window_manager.set("_usable", USABLE)
		fixture.window_manager.call("_apply")
		@warning_ignore("redundant_await")
		await action.call(fixture), {"starlight": light,
			"island_states": lit([&"ursa_major", &"bootes"]),
			"upgrade_levels": {"rotation": 19, "density": 19, "polish": 2, "net": 4},
			"settings": {"mode": mode, "size": "small", "always_on_top": true, "screen": 0}})


func _rect(fixture, node_name: String) -> Rect2:
	var node: Control = fixture.find(node_name) as Control
	return node.get_global_rect() if node != null else Rect2()


# 화면 안에 있고, 글자가 칸보다 길지 않고, 등대·렌즈·아래 바·다른 섬과 겹치지 않는지.
func _check_fits(fixture, cost_text: String, light_text: String) -> void:
	await fixture.tree.process_frame
	var geo: SceneGeometry = fixture.main.get("_geo")
	var screen := Rect2(0, 0, geo.width, geo.height)
	equal(label_text(fixture, "IslandCostLabel_virgo"), cost_text, "섬 비용 글자")
	check(label_text(fixture, "StarlightLabel").contains(light_text), "아래 바 별빛: " + label_text(fixture, "StarlightLabel"))
	_check_commas(label_text(fixture, "RateLabel"), "예상 수확")
	var bar: Control = fixture.find("Bar") as Control
	check(bar.get_combined_minimum_size().x <= geo.width, "아래 바 %d가 화면 %d 안" % [bar.get_combined_minimum_size().x, geo.width])
	var cost := _rect(fixture, "IslandCostPanel_virgo")
	var button := _rect(fixture, "LightButton_virgo")
	check(cost.has_area() and button.has_area(), "비용과 버튼이 보임")
	check(not cost.intersects(button), "비용과 [밝히기]가 안 겹침")
	for item: Array in [["비용", cost], ["[밝히기]", button]]:
		check(screen.encloses(item[1]), "%s %s가 화면 안" % item)
		check(not item[1].intersects(_rect(fixture, "Bar")), item[0] + "가 아래 바와 안 겹침")
		check(not item[1].intersects(geo.lighthouse), item[0] + "가 등대와 안 겹침")
		for slot: Rect2 in geo.slots:
			check(not item[1].intersects(slot), item[0] + "가 렌즈와 안 겹침")
		for id: StringName in [&"ursa_major", &"bootes"]:
			check(not item[1].intersects(geo.place(id)), "%s가 %s와 안 겹침" % [item[0], id])


func _check_commas(text: String, label: String) -> void:
	check(text.contains(",") and RegEx.create_from_string("\\d{4}").search(text) == null, "%s에 세 자리마다 쉼표: %s" % [label, text])


func test_f13_4_six_digits() -> void:
	for mode: String in ["strip", "window"]:
		await _on_1366("test_f13_4_six", mode, 599999.0, _check_fits.bind("599,999 / 880,000", "599,999"))


func test_f13_4_seven_digits() -> void:
	for mode: String in ["strip", "window"]:
		await _on_1366("test_f13_4_seven", mode, 9999999.0, _check_fits.bind("9,999,999 / 880,000", "9,999,999"))


func test_f13_4_small_numbers_unchanged() -> void:
	if ready_v2():
		await scene("test_f13_4_small", func(fixture) -> void:
			equal(label_text(fixture, "IslandCostLabel"), "120 / 875", "천보다 작으면 쉼표 없음"), {"starlight": 120.0})


func test_f13_4_upgrade_panel_fits() -> void:
	for mode: String in ["strip", "window"]:
		await _on_1366("test_f13_4_panel", mode, 9999999.0, _panel_fits)


func _panel_fits(fixture) -> void:
	if not fixture.press("UpgradeButton"):
		return
	await fixture.tree.process_frame
	var geo: SceneGeometry = fixture.main.get("_geo")
	var panel := _rect(fixture, "UpgradePanel")
	check(geo.height <= USABLE.size.y, "창 높이 %d가 작업 영역 안" % geo.height)
	check(Rect2(0, 0, geo.width, geo.sea_top).encloses(panel), "패널 %s가 하늘 자리 %d×%d 안" % [panel, geo.width, geo.sea_top])
	var last := Rect2()
	for button_name: String in ["BuyRotation", "BuyDensity", "BuyPolish", "BuyNet"]:
		var button := _rect(fixture, button_name)
		check(button.has_area() and panel.encloses(button), button_name + "이 패널 안")
		check(not button.intersects(last), button_name + "이 다른 버튼과 안 겹침")
		if button_name != "BuyPolish":   # 연마는 최고 단계라 숫자가 없다
			_check_commas(fixture.text_of(fixture.find(button_name)), button_name)
		last = button
