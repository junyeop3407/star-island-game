extends Node
## 창 모드·위치·배율·클릭 통과 폴리곤·종료 요청. headless에서는 창을 건드리지 않고 계산만 한다.

signal mode_changed(mode: String)
signal quit_requested
signal layout_changed

const WINDOW_SIZE: Vector2i = Vector2i(1280, 720)
const POLL_SEC: float = 1.5
const HEADLESS_USABLE: Rect2i = Rect2i(0, 0, 1920, 1032)
const MIN_WINDOW: Vector2i = Vector2i(640, 360)
const SIZES: Array[String] = ["small", "medium", "large"]

var mode: String = "strip"
var always_on_top: bool = true
var strip_size: String = "small"
var ui_scale: float = 1.0
var extra_height: int = 0

var _window: Window
var _headless: bool = false
var _usable: Rect2i = HEADLESS_USABLE
var _screen_count: int = 1
var _saved_screen: int = -1
var _shape_set: bool = false
var _sea_top: int = 0
var _towers: Array[Rect2] = []
var _polygon: PackedVector2Array = PackedVector2Array()
var _timer: Timer
var _applied_mode: String = ""
var _applied_rect: Rect2i = Rect2i()
var _remembered: Rect2i = Rect2i()  # 이번 실행 동안만 기억하는 일반 창 위치·크기
var _remembered_screens: Array[Rect2i] = []  # 기억할 때의 모니터 구성. 달라지면 기억을 버린다
var _was_maximized: bool = false
var _front_ok: bool = false  # 띠가 앞 창이 될 수 있는 잠깐(항상 위가 꺼진 직후, 다른 창으로 옮겨 갈 때까지)


func initialize(window: Window) -> void:
	if _window != null and _window != window and _window.size_changed.is_connected(_on_window_resized):
		_window.size_changed.disconnect(_on_window_resized)
		_window.focus_exited.disconnect(_on_focus_exited)
	_window = window
	if not _window.size_changed.is_connected(_on_window_resized):
		_window.size_changed.connect(_on_window_resized)
		_window.focus_exited.connect(_on_focus_exited)
	_headless = DisplayServer.get_name() == "headless"
	# 이전 값이 남지 않게 기본값부터.
	extra_height = 0
	strip_size = "small"
	always_on_top = true
	mode = "strip"
	_saved_screen = -1
	_shape_set = false
	_applied_mode = ""
	_applied_rect = Rect2i()
	_remembered = Rect2i()
	_was_maximized = false
	_front_ok = false
	_polygon = PackedVector2Array()
	_remembered_screens = []
	if not _headless:
		_window.mouse_passthrough_polygon = _polygon
	var settings: Variant = GameState.get("settings")
	if settings is Dictionary:
		var saved_size: String = str(settings.get("size", strip_size))
		if saved_size in SIZES:
			strip_size = saved_size
		always_on_top = bool(settings.get("always_on_top", always_on_top))
		var saved_mode: String = str(settings.get("mode", mode))
		if saved_mode == "strip" or saved_mode == "window":
			mode = saved_mode
		_saved_screen = int(settings.get("screen", -1))
	# 저장된 설정은 바꾸지 않고 이번 실행만 일반 창으로 시작한다.
	if "--windowed" in OS.get_cmdline_user_args():
		mode = "window"
	_read_display()
	if _timer == null:
		_timer = Timer.new()
		_timer.wait_time = POLL_SEC
		_timer.timeout.connect(_poll)
		add_child(_timer)
		_timer.start()
	_apply()


func layout_rect() -> Rect2i:
	if mode == "window":
		var screens: Array[Rect2i] = _all_usable()
		if screens == _remembered_screens:
			var kept: Rect2i = WindowLayout.pick_window_rect(_remembered, screens)
			if kept.size.x > 0:
				return kept
		var size: Vector2i = Vector2i(mini(WINDOW_SIZE.x, _usable.size.x), mini(WINDOW_SIZE.y, _usable.size.y))
		return Rect2i(_usable.position + (_usable.size - size) / 2, size)
	return WindowLayout.expand(WindowLayout.strip_rect(_usable, ui_scale, strip_size), extra_height)


## 화면이 그릴 때 쓰는 크기. 일반 창은 사용자가 바꾼 실제 창 크기를 따른다.
func content_size() -> Vector2i:
	if mode == "window" and not _headless and _window != null:
		return _window.size
	return layout_rect().size


## 일반 창의 가장 작은 크기. 배율이 150%를 넘으면 아래 버튼 한 줄(배율 전 426px)이 들어갈 만큼 넓어진다.
func min_window() -> Vector2i:
	return Vector2i(maxi(MIN_WINDOW.x, roundi(426.0 * ui_scale)), roundi(MIN_WINDOW.y * ui_scale))


func _all_usable() -> Array[Rect2i]:
	var list: Array[Rect2i] = []
	if _headless:
		list.append(_usable)
		return list
	for i: int in DisplayServer.get_screen_count():
		list.append(DisplayServer.screen_get_usable_rect(i))
	return list


func set_mode(new_mode: String) -> void:
	if new_mode != "strip" and new_mode != "window":
		return
	if new_mode == mode:
		return
	mode = new_mode
	_record("mode", mode)
	_read_display()  # 돌아온 모드의 모니터 배율을 바로 반영
	_apply()
	mode_changed.emit(mode)


func set_always_on_top(on: bool) -> void:
	always_on_top = on
	_record("always_on_top", on)
	_apply()


func set_strip_size(size: String) -> void:
	if size not in SIZES or size == strip_size:
		return
	strip_size = size
	_record("size", size)
	_apply()


func set_extra_height(px: int) -> void:
	var value: int = maxi(px, 0)
	if value == extra_height:
		return
	extra_height = value
	_apply()


## 화면이 알려 주는 클릭 영역: 바다 윗선과 솟은 사각형들(창 픽셀 좌표).
func set_click_shape(sea_top: int, towers: Array[Rect2]) -> void:
	_sea_top = sea_top
	_towers = towers
	_shape_set = true
	_apply_polygon()


func request_quit() -> void:
	quit_requested.emit()


func _record(key: String, value: Variant) -> void:
	if GameState.has_method("update_setting"):  # T4 뒤 제거: GameState가 채워지면 직접 호출
		GameState.call("update_setting", key, value)


func _read_display() -> bool:
	var old_usable: Rect2i = _usable
	var old_count: int = _screen_count
	var old_scale: float = ui_scale
	if _headless:
		_usable = HEADLESS_USABLE
		_screen_count = 1
		ui_scale = 1.0
	else:
		_screen_count = DisplayServer.get_screen_count()
		var screen: int = WindowLayout.pick_screen(
				_saved_screen, _screen_count, DisplayServer.get_primary_screen())
		_usable = DisplayServer.screen_get_usable_rect(screen)
		# 일반 창의 글자 배율은 창이 실제로 있는 모니터를 따른다.
		var scale_screen: int = screen
		if mode == "window" and _window != null:
			scale_screen = _window.current_screen
		var scale: float = DisplayServer.screen_get_scale(scale_screen)
		ui_scale = scale if scale > 0.0 else 1.0
	return old_usable != _usable or old_count != _screen_count or not is_equal_approx(old_scale, ui_scale)


func _poll() -> void:
	if _read_display():
		_apply()


func _on_window_resized() -> void:
	if mode == "window" and not _headless:
		layout_changed.emit()


func _apply() -> void:
	if not _headless and _window != null:
		var strip: bool = mode == "strip"
		if strip and _applied_mode == "window":
			# 띠로 떠나기 전에 최대화를 풀고 창 위치·크기를 기억한다(최대화가 남으면 띠가 화면을 덮는다).
			_was_maximized = _window.mode == Window.MODE_MAXIMIZED
		if strip and _window.mode in [Window.MODE_MAXIMIZED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
			_window.mode = Window.MODE_WINDOWED  # 최소화는 건드리지 않는다
		if strip and _applied_mode == "window":
			_remembered = Rect2i(_window.position, _window.size)
			_remembered_screens = _all_usable()
		var rect: Rect2i = layout_rect()
		if _window.mouse_passthrough:
			_window.mouse_passthrough = false
		if _window.borderless != strip:
			_window.borderless = strip
		if _window.unresizable != strip:
			_window.unresizable = strip
		if _window.transparent != strip:
			_window.transparent = strip
		if _window.transparent_bg != strip:
			_window.transparent_bg = strip
		# 일반 창은 항상 위가 꺼진다(design 2.2). 저장된 값은 띠로 돌아오면 다시 적용된다.
		var on_top: bool = strip and always_on_top
		if not strip or on_top:
			_front_ok = false
		elif _applied_mode != mode or _window.always_on_top:
			_front_ok = true
		if _window.always_on_top != on_top:
			_window.always_on_top = on_top
		_apply_focus()
		# 일반 창의 크기·위치는 모드로 들어갈 때만 넣어, 사용자가 옮긴 창이 튀지 않게 한다.
		var minimum: Vector2i = Vector2i.ZERO if strip else min_window()
		if _window.min_size != minimum:
			_window.min_size = minimum
		if _applied_mode != mode or (strip and rect != _applied_rect):
			_window.size = rect.size
			_window.position = rect.position
			if not strip and _was_maximized:
				_window.mode = Window.MODE_MAXIMIZED
				_was_maximized = false
		_applied_rect = rect
		_applied_mode = mode
	# 띠의 클릭 영역은 layout_changed 뒤 화면이 set_click_shape로 한 번만 넣는다(옛 값은 접을 때 자기 교차).
	if mode != "strip":
		_apply_polygon()
	layout_changed.emit()


# 띠를 눌러도 쓰던 창에 글이 계속 써지게 띠는 앞 창이 되지 않는다.
# 항상 위를 끄거나 창으로 바꾸는 순간에는 한 번 앞 창이 된다. 그래야 쓰던 창을 눌렀을 때 Windows가 그 창을 위로 올린다.
func _apply_focus() -> void:
	var no_focus: bool = mode == "strip" and not _front_ok
	if _window.unfocusable == no_focus:
		return
	_window.unfocusable = no_focus
	if not no_focus and _applied_mode != "":  # 켤 때는 스스로 가져오지 않는다
		_window.grab_focus()


func _on_focus_exited() -> void:
	if _front_ok:
		_front_ok = false
		_apply_focus.call_deferred()


func _apply_polygon() -> void:
	var polygon: PackedVector2Array = PackedVector2Array()
	if mode == "strip" and _shape_set:
		polygon = WindowLayout.click_polygon(content_size(), _sea_top, _towers)
	if polygon == _polygon:
		return
	_polygon = polygon
	if not _headless and _window != null:
		_window.mouse_passthrough_polygon = polygon
