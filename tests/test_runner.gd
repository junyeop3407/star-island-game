extends Node
# 외부 플러그인 없는 테스트 실행기. tests/ 아래 test_*.gd의 test_로 시작하는 함수를 모두 돌린다.
# 마지막 줄은 pytest 형식: graph.sh가 이 줄에서 개수를 읽는다.

const TestCase := preload("res://tests/helpers/test_case.gd")


# GDScript 실행 오류는 함수만 조용히 끝내므로, 오류를 세어 실패로 바꾼다.
class ErrorCounter extends Logger:
	var _mutex := Mutex.new()
	var _errors: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		_errors.append("%s (%s:%d)" % [rationale if rationale != "" else code, file, line])
		_mutex.unlock()

	func take() -> Array[String]:
		_mutex.lock()
		var out := _errors.duplicate()
		_errors.clear()
		_mutex.unlock()
		return out


func _ready() -> void:
	var started := Time.get_ticks_msec()
	var logger := ErrorCounter.new()
	OS.add_logger(logger)
	var passed := 0
	var failed := 0
	for path in _find_tests("res://tests"):
		var script := load(path) as GDScript
		var load_errors := logger.take()
		if script == null or not script.can_instantiate() or not load_errors.is_empty():
			failed += 1
			print("FAILED %s — 불러오지 못함: %s" % [path, ", ".join(load_errors)])
			continue
		for method in script.get_script_method_list():
			var method_name: String = method.name
			if not method_name.begins_with("test_"):
				continue
			var test: Object = script.new()
			if not test is TestCase:
				failed += 1
				print("FAILED %s::%s — tests/helpers/test_case.gd를 상속하지 않음" % [path, method_name])
				continue
			@warning_ignore("redundant_await")
			await test.call(method_name)
			var problems: Array[String] = test.failures
			problems.append_array(logger.take())
			if test.checks == 0 and problems.is_empty():
				problems.append("아무것도 검사하지 않음")
			if problems.is_empty():
				passed += 1
			else:
				failed += 1
				print("FAILED %s::%s — %s" % [path, method_name, " / ".join(problems)])
	OS.remove_logger(logger)
	if passed + failed == 0:
		failed = 1
		print("FAILED 테스트를 하나도 찾지 못함")
	var seconds := (Time.get_ticks_msec() - started) / 1000.0
	if failed > 0:
		print("=== %d failed, %d passed in %.2fs ===" % [failed, passed, seconds])
	else:
		print("=== %d passed, 0 skipped in %.2fs ===" % [passed, seconds])
	get_tree().quit(1 if failed > 0 else 0)


func _find_tests(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.begins_with("test_") and file.ends_with(".gd") and file != "test_runner.gd":
			out.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		if sub != "helpers" and sub != "fixtures":
			out.append_array(_find_tests(folder.path_join(sub)))
	out.sort()
	return out
