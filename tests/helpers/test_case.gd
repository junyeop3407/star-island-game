extends RefCounted
# 테스트 파일이 상속하는 검사 함수. 테스트마다 새 객체를 쓴다.

var checks := 0
var failures: Array[String] = []


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func equal(actual: Variant, expected: Variant, message := "") -> void:
	check(typeof(actual) == typeof(expected) and actual == expected,
			"%s 기대 %s, 실제 %s" % [message, expected, actual])


func near(actual: float, expected: float, tolerance := 0.0001, message := "") -> void:
	check(absf(actual - expected) <= tolerance, "%s 기대 %s, 실제 %s" % [message, expected, actual])
