extends "res://tests/helpers/v2_case.gd"
# F18 한국어·영어, F24-2 영어 제목


func _has_hangul(text: String) -> bool:
	for letter: String in text:
		var code := letter.unicode_at(0)
		if (code >= 0xAC00 and code <= 0xD7A3) or (code >= 0x3131 and code <= 0x318E):
			return true
	return false


func test_f18_1_switch_and_remember() -> void:
	if ready_v2():
		await scene("test_f18_1", _switch)


func _switch(fixture) -> void:
	var korean: String = label_text(fixture, "LensButton")
	check(_has_hangul(korean), "처음에는 한국어")
	if not fixture.press("LanguageButton"):
		return
	await fixture.tree.process_frame
	_check_english(fixture, korean)
	TranslationServer.set_locale("ko")   # 저장된 언어를 따르는지 보려고 일부러 되돌림
	if await fixture.reload_main():
		_check_english(fixture, korean)


func _check_english(fixture, korean: String) -> void:
	check(label_text(fixture, "LensButton") != korean, "렌즈 버튼이 바뀜")
	for node: Node in fixture.main.find_children("*", "Control", true, false):
		if (node is Label or node is Button) and node.is_visible_in_tree() and node.name != "LanguageButton":
			var text: String = fixture.text_of(node)
			check(not _has_hangul(text), "영어 화면에 한글이 남음: %s '%s'" % [node.name, text])


func test_f7_5_m1_save_language() -> void:
	if ready_v2():
		start_m1()
		equal(game.settings.get("language"), "", "M1 저장에는 언어가 없음")


func test_f18_2_both_languages_filled() -> void:
	var rows := csv_rows()
	check(not rows.is_empty(), "strings.csv에 문구가 있음")
	var slot := RegEx.create_from_string("\\{[A-Za-z0-9_]+\\}")
	var empty: Array = []
	for key: String in rows:
		if rows[key].en.strip_edges() == "":
			empty.append(key)
			continue
		var found: Array = [[], []]
		for i in 2:
			for hit: RegExMatch in slot.search_all(rows[key].ko if i == 0 else rows[key].en):
				found[i].append(hit.get_string())
			found[i].sort()
		equal(found[1], found[0], "숫자 자리 " + key)
	check(empty.is_empty(), "빈 영어 칸 %d개" % empty.size())


func test_f18_3_follows_windows_language() -> void:
	if ready_v2():
		await scene("test_f18_3", _follow)


func _follow(fixture) -> void:
	var rows := csv_rows()
	if not check_key(rows, "UI_MAX_LEVEL"):
		return
	for item: Array in [["ko_KR", "ko"], ["ja_JP", "en"], ["de_DE", "en"], ["en_US", "en"]]:
		TranslationServer.set_locale(item[0])
		if not await fixture.reload_main():
			return
		equal(TranslationServer.get_locale(), item[0], "저장된 언어가 없으면 게임이 언어를 바꾸지 않음")
		equal(str(TranslationServer.translate("UI_MAX_LEVEL")), rows["UI_MAX_LEVEL"][item[1]], "Windows 언어 " + item[0])


func check_key(rows: Dictionary, key: String) -> bool:
	var ok: bool = rows.has(key) and rows[key].en != ""
	check(ok, "영어 문구가 아직 없음: " + key)
	return ok


func test_f18_4_english_fits_smallest_screen() -> void:
	if ready_v2():
		await scene("test_f18_4", _fits, {"settings": {"mode": "strip", "size": "small", "always_on_top": true,
				"screen": 0, "language": "en"}})


func _fits(fixture) -> void:
	var bar: Control = fixture.find("Bar") as Control
	if bar == null or not fixture.check(fixture.main.find_child("LanguageButton", true, false) != null, "언어 버튼이 아직 없음"):
		return
	check(not _has_hangul(label_text(fixture, "LensButton")), "저장된 영어로 시작")
	bar.size = Vector2(1366, bar.size.y)
	for i in 3:
		await fixture.tree.process_frame
	check(bar.get_combined_minimum_size().x <= 1366.0, "1366에 들어감: 필요한 너비 %s" % bar.get_combined_minimum_size().x)
	var shown_items: Array[Control] = []
	for node: Node in bar.find_children("*", "Control", true, false):
		if (node is Button or node is Label) and node.is_visible_in_tree():
			shown_items.append(node)
	for i in shown_items.size():
		var place: Rect2 = shown_items[i].get_global_rect()
		check(place.position.x >= 0.0 and place.end.x <= 1366.5, "%s가 화면 안 %s" % [shown_items[i].name, place])
		check(place.size.x + 0.5 >= shown_items[i].get_combined_minimum_size().x, "%s 글이 안 잘림" % shown_items[i].name)
		for j in range(i + 1, shown_items.size()):
			var both: Rect2 = place.intersection(shown_items[j].get_global_rect())
			check(both.size.x < 1.0 or both.size.y < 1.0, "%s와 %s가 안 겹침" % [shown_items[i].name, shown_items[j].name])


func test_f24_2_title_in_both_languages() -> void:
	if ready_v2():
		await scene("test_f24_2", _title)


func _title(fixture) -> void:
	var rows := csv_rows()
	if not check_key(rows, "UI_TITLE"):
		return
	equal(rows["UI_TITLE"].ko, "별을 품은 섬", "한국어 제목")
	equal(fixture.tree.root.title, "별을 품은 섬", "한국어 창 제목")
	if fixture.press("LanguageButton"):
		await fixture.tree.process_frame
		equal(fixture.tree.root.title, rows["UI_TITLE"].en, "영어 창 제목")
		fixture.press("LanguageButton")
		await fixture.tree.process_frame
		equal(fixture.tree.root.title, "별을 품은 섬", "다시 한국어")
