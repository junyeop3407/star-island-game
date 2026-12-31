class_name WindowLayout
extends RefCounted
## 창 배치 순수 계산. 창·화면을 직접 만지지 않는다.

const BASE_HEIGHT: Dictionary = {"small": 120, "medium": 180, "large": 240}
const MAX_RATIO: float = 0.3


static func strip_rect(usable: Rect2i, dpi: float, size: String) -> Rect2i:
	var scale: float = dpi if dpi > 0.0 else 1.0
	var wanted: int = int(float(BASE_HEIGHT.get(size, 120)) * scale)
	var cap: int = int(float(usable.size.y) * MAX_RATIO)
	var height: int = mini(wanted, cap)
	return Rect2i(usable.position.x, usable.end.y - height, usable.size.x, height)


## 띠 도트 배율: 높이÷60(240 이상은 ÷80), 너비÷400 이하, 최소 1.
static func strip_dot(base_height: int, width: int) -> int:
	return maxi(mini(base_height / (80 if base_height >= 240 else 60), width / 400), 1)


## 띠에서 보이는 바다 높이: 평소 띠 높이의 60%를 도트 배율의 배수로 반올림.
static func sea_height(base_height: int, dot: int) -> int:
	return maxi(roundi(float(base_height) * 0.6 / float(dot)), 1) * dot


## 일반 창 도트 배율: 36도트 바다 + 400도트 묶음이 들어가는 만큼.
static func window_dot(size: Vector2i) -> int:
	return maxi(mini(size.x / 426, size.y / 240), 1)


## 기억한 창 자리의 중심이 어느 작업 영역 안에 있으면 그대로, 아니면 빈 Rect2i(기본값 사용).
static func pick_window_rect(remembered: Rect2i, usables: Array[Rect2i]) -> Rect2i:
	if remembered.size.x <= 0 or remembered.size.y <= 0:
		return Rect2i()
	var center: Vector2i = remembered.position + remembered.size / 2
	for usable: Rect2i in usables:
		if usable.has_point(center):
			return remembered
	return Rect2i()


static func pick_screen(saved: int, count: int, primary: int) -> int:
	if saved >= 0 and saved < count:
		return saved
	return primary


static func expand(strip: Rect2i, extra: int) -> Rect2i:
	var more: int = maxi(extra, 0)
	return Rect2i(strip.position.x, strip.position.y - more, strip.size.x, strip.size.y + more)


## 바다 띠 전체 + 바다에서 솟은 사각형들의 윗선을 잇는 다각형 하나(왼쪽 아래에서 시계 방향).
static func click_polygon(window_size: Vector2i, sea_top: int, towers: Array[Rect2]) -> PackedVector2Array:
	var width: float = float(window_size.x)
	var xs: Array[float] = [0.0, width]
	for tower: Rect2 in towers:
		xs.append(clampf(tower.position.x, 0.0, width))
		xs.append(clampf(tower.end.x, 0.0, width))
	xs.sort()
	# 구간마다 가장 높은 윗선. 별빛이 올 때마다 불리므로 사각형마다 걸친 구간만 본다.
	var tops: PackedFloat32Array = PackedFloat32Array()
	tops.resize(xs.size())
	tops.fill(float(sea_top))
	for tower: Rect2 in towers:
		for i: int in range(xs.bsearch(clampf(tower.position.x, 0.0, width)), xs.bsearch(clampf(tower.end.x, 0.0, width))):
			tops[i] = minf(tops[i], tower.position.y)
	# 같은 높이로 이어지는 구간은 합친다.
	var runs: Array = []  # [x0, x1, top]
	for i: int in range(xs.size() - 1):
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x1 <= x0:
			continue
		var top: float = tops[i]
		if not runs.is_empty() and is_equal_approx(runs[-1][2], top):
			runs[-1][1] = x1
		else:
			runs.append([x0, x1, top])
	var polygon: PackedVector2Array = PackedVector2Array()
	polygon.append(Vector2(0, window_size.y))
	for run: Array in runs:
		polygon.append(Vector2(run[0], run[2]))
		polygon.append(Vector2(run[1], run[2]))
	polygon.append(Vector2(width, window_size.y))
	return polygon
