extends "res://tests/helpers/v2_case.gd"
# F24-1 승인된 글꼴 파일. Windows 글꼴의 도움을 끄고 검사한다.


func test_f24_1_font_has_every_letter() -> void:
	if ready_v2():
		await scene("test_f24_1", _letters)


func _letters(fixture) -> void:
	var font: Font = fixture.main.theme.default_font
	var parts: Array[FontFile] = []
	if not _collect(font, parts):
		return
	var wanted: Dictionary = {}
	for symbol: String in "●▲◆★×→":
		wanted[symbol] = true
	var rows := csv_rows()
	for key: String in rows:
		check(rows[key].en != "", "영어 문구가 아직 없음: " + key)
		for letter: String in rows[key].ko + rows[key].en:
			if letter not in ["\r", "\n", "\t"]:
				wanted[letter] = true
	var missing: Array = []
	for letter: String in wanted:
		if not parts.any(func(part: FontFile) -> bool: return part.has_char(letter.unicode_at(0))):
			missing.append(letter)
	check(missing.is_empty(), "글꼴에 없는 글자: " + " ".join(missing))


# 글꼴과 보조 글꼴이 모두 게임에 넣은 승인된 파일인지.
func _collect(font: Font, parts: Array[FontFile]) -> bool:
	var file: FontFile = (font.base_font if font is FontVariation else font) as FontFile
	if file == null:
		check(false, "아직 게임에 넣은 글꼴 파일이 아님")
		return false
	check(not file.allow_system_fallback, "Windows 글꼴의 도움을 끔")
	check(approved(file.resource_path), "legal.md 에셋 표에 승인 날짜가 없음: " + file.resource_path)
	parts.append(file)
	for extra: Font in font.fallbacks:
		if not _collect(extra, parts):
			return false
	return true
