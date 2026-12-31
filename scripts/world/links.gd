class_name Links
extends RefCounted
## 시그널 연결을 모아 두었다가 화면을 떠날 때 한꺼번에 끊는다.

var _items: Array = []


func add(source: Signal, target: Callable) -> void:
	source.connect(target)
	_items.append([source, target])


func clear() -> void:
	for item: Array in _items:
		var source: Signal = item[0]
		var target: Callable = item[1]
		if source.is_connected(target):
			source.disconnect(target)
	_items.clear()
