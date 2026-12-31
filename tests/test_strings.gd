extends "res://tests/helpers/test_case.gd"

const SceneCase = preload("res://tests/helpers/scene_case.gd")


func _strings() -> Dictionary:
	var result: Dictionary = {}
	var file: FileAccess = FileAccess.open("res://i18n/strings.csv", FileAccess.READ)
	if file == null:
		check(false, "strings.csv가 없음")
		return result
	var header: PackedStringArray = file.get_csv_line()
	if not header.is_empty():
		header[0] = header[0].trim_prefix("\ufeff")
	var key_column: int = header.find("keys")
	var ko_column: int = header.find("ko")
	if key_column < 0 or ko_column < 0:
		check(false, "strings.csv에 keys, ko 열 필요")
		return result
	while file.get_position() < file.get_length():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() == 1 and row[0].strip_edges().is_empty():
			continue
		if row.size() <= maxi(key_column, ko_column):
			check(false, "CSV 열이 모자람")
			continue
		var key: String = row[key_column]
		var value: String = row[ko_column]
		check(not key.strip_edges().is_empty(), "빈 문구 키")
		check(not result.has(key), "중복 문구 키: " + key)
		check(not value.strip_edges().is_empty(), "빈 문구: " + key)
		result[key] = value
	check(not result.is_empty(), "CSV에 문구가 없음")
	return result


func test_f14_1_all_string_glyphs() -> void:
	var strings: Dictionary = _strings()
	if strings.is_empty():
		return
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f14_1_all_string_glyphs", _check_fonts.bind(fixture, strings))


func _check_fonts(fixture: SceneCase, strings: Dictionary) -> void:
	var fonts: Dictionary = {}
	_collect_fonts(fixture, fonts)
	if fixture.press("LensButton"):
		_collect_fonts(fixture, fonts)
		fixture.press("LensButton")
	if fixture.press("UpgradeButton"):
		_collect_fonts(fixture, fonts)
		fixture.press("UpgradeButton")
	if fonts.is_empty():
		check(false, "화면에서 사용되는 글꼴이 없음")
		return
	var characters: Dictionary = {}
	for value: String in strings.values():
		for character: String in value:
			# 줄바꿈과 탭은 글리프가 아닌 조판 제어 문자다.
			if character not in ["\r", "\n", "\t"]:
				characters[character] = true
	for font: Font in fonts:
		for character: String in characters:
			check(_has_glyph(font, character), "%s 글꼴에 '%s' 없음" % [fonts[font], character])


func _collect_fonts(fixture: SceneCase, fonts: Dictionary) -> void:
	for node: Node in fixture.main.find_children("*", "Control", true, false):
		var control: Control = node as Control
		var font: Font
		if control is RichTextLabel:
			font = control.get_theme_font("normal_font")
		elif control is Label or control is Button or control is LinkButton or control is LineEdit or control is TextEdit:
			font = control.get_theme_font("font")
		else:
			continue
		check(font != null, "화면 글꼴 없음: " + str(control.name))
		if font != null:
			fonts[font] = str(control.name)


func _has_glyph(font: Font, character: String) -> bool:
	if font.has_char(character.unicode_at(0)):
		return true
	# 시스템 대체 글꼴까지 실제로 조판해 본다.
	var server: TextServer = TextServerManager.get_primary_interface()
	var shaped: RID = server.create_shaped_text()
	var added: bool = server.shaped_text_add_string(shaped, character, font.get_rids(), 16, {}, "ko")
	var valid: bool = false
	if added and server.shaped_text_shape(shaped):
		var glyphs: Array = server.shaped_text_get_glyphs(shaped)
		valid = not glyphs.is_empty()
		for glyph: Dictionary in glyphs:
			var font_rid: RID = glyph.get("font_rid", RID())
			if int(glyph.get("index", 0)) == 0 or not font_rid.is_valid():
				valid = false
	server.free_rid(shaped)
	return valid


func test_f14_3_translation_keys_and_source() -> void:
	var strings: Dictionary = _strings()
	var keys: RegEx = RegEx.new()
	keys.compile("['\"]((?:UI|LENS|UPGRADE|ISLAND)_[A-Z0-9_]+)['\"]")
	var hangul: RegEx = RegEx.new()
	hangul.compile("[\u1100-\u11FF\u3130-\u318F\uA960-\uA97F\uAC00-\uD7FF\uFFA0-\uFFDC]")
	var found: Dictionary = {}
	for folder: String in ["res://scripts", "res://scenes", "res://data"]:
		_scan_folder(folder, strings, keys, hangul, found)
	check(not found.is_empty(), "소스에서 문구 키를 찾지 못함")
	for required: String in ["UI_MAX_LEVEL", "UI_SAVE_FAILED"]:
		check(strings.has(required), "필수 문구 키 없음: " + required)


func _scan_folder(folder: String, strings: Dictionary, keys: RegEx,
		hangul: RegEx, found: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		check(false, "검사 폴더 없음: " + folder)
		return
	for filename: String in DirAccess.get_files_at(folder):
		if filename.get_extension() not in ["gd", "tscn", "tres", "json", "csv", "cfg", "txt",
				"gdshader", "gdshaderinc", "tsv", "ini", "xml", "yaml", "yml"]:
			continue
		var path: String = folder.path_join(filename)
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null:
			check(false, "소스 읽기 실패: " + path)
			continue
		var source: String = file.get_as_text()
		var lines: PackedStringArray = source.split("\n")
		if filename.ends_with(".gd"):
			lines = _without_comments_and_logs(lines)
		for index: int in range(lines.size()):
			var line: String = lines[index]
			check(hangul.search(line) == null, "%s:%d 직접 적힌 한글" % [path, index + 1])
			for hit: RegExMatch in keys.search_all(line):
				var key: String = hit.get_string(1)
				found[key] = true
				check(strings.has(key), "%s:%d CSV에 없는 키 %s" % [path, index + 1, key])
	for subdir: String in DirAccess.get_directories_at(folder):
		_scan_folder(folder.path_join(subdir), strings, keys, hangul, found)


func _without_comments_and_logs(lines: PackedStringArray) -> PackedStringArray:
	var result: PackedStringArray = []
	var quote: String = ""
	var log_call: RegEx = RegEx.new()
	log_call.compile("(^|[^A-Za-z0-9_])(?:print|push_error|push_warning|printerr)\\s*\\(")
	for line: String in lines:
		var content: String = ""
		var code: String = ""
		var index: int = 0
		while index < line.length():
			var ch: String = line[index]
			if not quote.is_empty():
				if ch == "\\" and index + 1 < line.length():
					content += line.substr(index, 2)
					index += 2
					continue
				if line.substr(index, quote.length()) == quote:
					content += quote
					index += quote.length()
					quote = ""
					continue
				content += ch
			elif ch == "#":
				break
			elif ch == "'" or ch == "\"":
				quote = ch.repeat(3) if line.substr(index, 3) == ch.repeat(3) else ch
				content += quote
				code += " "
				index += quote.length()
				continue
			else:
				content += ch
				code += ch
			index += 1
		result.append("" if log_call.search(code) != null else content)
	return result


func test_f14_3_translation_change_updates_screen() -> void:
	var strings: Dictionary = _strings()
	if not strings.has("UI_MAX_LEVEL"):
		check(false, "UI_MAX_LEVEL 번역 없음")
		return
	var fixture: SceneCase = SceneCase.new(self)
	await fixture.run("test_f14_3_translation_change_updates_screen",
			_translation_change.bind(fixture, strings),
			{"unlocked_lens_ids": ["gather", "amplify", "filter_blue"],
			"upgrade_levels": {"rotation": 10, "density": 10, "polish": 2}})


func _translation_change(fixture: SceneCase, strings: Dictionary) -> void:
	for key: String in strings:
		equal(str(TranslationServer.translate(key)), str(strings[key]), "CSV 번역 등록: " + key)
	var original: String = strings["UI_MAX_LEVEL"]
	if not fixture.press("UpgradeButton"):
		return
	var button: BaseButton = fixture.find("BuyPolish") as BaseButton
	if button == null:
		return
	check(not original.is_empty() and fixture.text_of(button).contains(original), "기존 CSV 번역 표시")
	var replacement: Translation = Translation.new()
	replacement.locale = "ko_KR"
	var changed: String = "시험용 다른 최고 문구"
	replacement.add_message("UI_MAX_LEVEL", changed)
	TranslationServer.add_translation(replacement)
	TranslationServer.set_locale("ko_KR")
	await fixture.tree.process_frame
	check(button.is_visible_in_tree() and fixture.text_of(button).contains(changed), "바뀐 번역 표시")
	TranslationServer.remove_translation(replacement)
	TranslationServer.set_locale("ko")
	await fixture.tree.process_frame
	check(fixture.text_of(button).contains(original), "기존 번역 복원")
