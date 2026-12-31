extends RefCounted
## 화면의 큰 숫자를 세 자리마다 쉼표로 끊는다. 0 이상의 정수만.


static func group(value: int) -> String:
	var text: String = str(value)
	for i in range(text.length() - 3, 0, -3):
		text = text.insert(i, ",")
	return text
