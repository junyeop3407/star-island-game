extends Control
## 조립만 한다: 저장 불러오기 → GameState → WindowManager → SaveService.watch, step, 종료, 배치.
## 그림은 scripts/world, 패널과 아래쪽 바는 scripts/ui. 재화·도착 판정은 GameState만 정한다.

var save_dir: String = default_save_dir(OS.has_feature("demo"))
var single: bool = OS.has_feature("template")  # 두 번 실행 막기. 내보낸 게임에서만(개발 실행과 테스트는 막지 않음)
var rng_seed: int = -1
var run_clock: bool = true
var quit_action: Callable

var _geo: SceneGeometry = SceneGeometry.new()
var _links: Links = Links.new()
var _scale: float = 0.0
var _corrupt: bool = false
var _quitting: bool = false
var _instance: SingleInstance = SingleInstance.new()
var _sky_was_open: bool = false
var _known_unlocked: int = 0
var _last_ms: int = 0
var _towers: Array[Rect2] = []
var _base_towers: Array[Rect2] = []  # 이름표를 뺀 클릭 영역
var _island_regions: Dictionary = {}  # id → Array[Rect2]
var _huds: Dictionary = {}  # id → IslandHud
var _hovered: StringName = &""
var _mouse: Variant = null  # 마지막 마우스 자리(x, 창 아래에서의 높이). 창 밖이면 null
var _views: Array[Control] = []
const RestoredSky = preload("res://scripts/world/restored_sky.gd")
const SingleInstance = preload("res://scripts/platform/single_instance.gd")
const WorldArt = preload("res://scripts/world/world_art.gd")
const IslandPanel = preload("res://scripts/ui/island_panel.gd")
const AtlasPanel = preload("res://scripts/ui/atlas_panel.gd")
const VoyagePanel = preload("res://scripts/ui/voyage_panel.gd")
const ShipView = preload("res://scripts/world/ship_view.gd")
const MeteorView = preload("res://scripts/world/meteor_view.gd")
const SMALL_ISLAND_REACH: float = 4.0  # 작은 섬을 누를 때 더 봐주는 도트 수
var _meteor: MeteorView
var _restored: Control
var _sea: SeaView
var _constellation: Constellation
var _beam: Beam
var _lighthouse: Lighthouse
var _packets: PacketLayer
var _bar: BottomBar
var _lens_panel: LensPanel
var _upgrade_panel: UpgradePanel
var _new_game_panel: NewGamePanel
var _return_card: ReturnCard
var _island_panel: IslandPanel
var _atlas_panel: AtlasPanel
var _voyage_panel: VoyagePanel
var _ship: ShipView
var _manual_clicks: int = 0  # 별빛을 모은 클릭은 섬 칸을 열지 않는다


static func default_save_dir(demo: bool) -> String:
	return "user://demo" if demo else "user://full"


func _ready() -> void:
	set_process(false)
	# 저장을 읽기 전에. 이미 켜져 있으면 저장도 화면도 건드리지 않고 끝낸다.
	if single and not _instance.acquire(save_dir):
		_quit_now()
		return
	if not ContentDB.initialize():
		push_error("ContentDB failed to initialize")
		return
	SaveService.base_dir = save_dir
	var loaded: Dictionary = SaveService.load_snapshot()
	_corrupt = loaded.status == "corrupt" or loaded.status == "locked"
	GameState.initialize(loaded.snapshot, rng_seed)
	_known_unlocked = GameState.unlocked.size()
	_geo.ids = ContentDB.season_islands()
	_apply_language()  # 화면을 만들기 전에
	WindowManager.initialize(get_tree().root)
	SaveService.watch()
	_build(loaded.status == "locked")
	_links.add(WindowManager.layout_changed, _relayout)
	_links.add(WindowManager.quit_requested, _on_quit_requested)
	_links.add(GameState.upgrade_changed, _on_unlock_source)
	_links.add(GameState.island_changed, _on_island_changed)
	# 비용 글자가 길어지면 버튼이 밀린다(IslandHud가 먼저 다시 놓은 뒤에 불린다).
	_links.add(GameState.balance_changed, _on_balance_changed)
	_links.add(GameState.packet_collected, _on_packet_collected)
	_links.add(GameState.settings_changed, _apply_mute)
	_apply_mute()
	_build_sounds()
	get_tree().root.title = tr("UI_TITLE")
	# 화면과 저장 실패 안내가 연결된 뒤에 준다. 깨진 저장이면 새로 시작을 확인하기 전이라 주지 않는다.
	if not _corrupt:
		_reward(OfflineReward.elapsed_seconds(SaveService.now_utc.call(), loaded.snapshot.get("saved_at_utc")))
	_last_ms = Time.get_ticks_msec()
	set_process(run_clock)
	_relayout()


# 저장된 언어가 없으면("") 건드리지 않는다: Windows 언어를 따른다.
func _apply_language() -> void:
	var language: String = String(GameState.settings.get("language", ""))
	if language != "" and TranslationServer.get_locale() != language:
		TranslationServer.set_locale(language)


func _apply_mute() -> void:
	AudioServer.set_bus_mute(0, GameState.settings.get("muted", false))


func _build_sounds() -> void:
	var wave: AudioStreamPlayer = _sound("WaveSound", preload("res://assets/sounds/oceanwaves-9_loop.ogg"), -24.0)
	wave.play()
	var lens: AudioStreamPlayer = _sound("LensSound", preload("res://assets/sounds/drop_002.ogg"), -12.0)
	_links.add(GameState.loadout_changed, lens.play)
	var light: AudioStreamPlayer = _sound("LightSound", preload("res://assets/sounds/bell_ding2.wav"), -10.0)
	_links.add(GameState.island_changed, func(_id: StringName) -> void: light.play())


func _sound(node_name: String, stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player


func _exit_tree() -> void:
	_links.clear()
	SaveService.stop()
	_instance.release()


func _process(_delta: float) -> void:
	_pass_time()


# 지난번부터 흐른 시간을 한 번만 쓴다. 절전 구간은 wake만: step의 SaveService.tick까지 부르면
# 한 번 더 저장해 save.bak까지 보상 뒤 상태가 된다.
func _pass_time() -> void:
	var now: int = Time.get_ticks_msec()
	var gap: int = now - _last_ms
	_last_ms = now
	if gap >= GameState.GAP_MS:
		wake(gap)
	else:
		step(gap)


## 켜 둔 채 잠들었다 깨어난 시간의 보상. _process()에서만 부른다(step에는 넣지 않는다).
func wake(gap_ms: int) -> void:
	if _corrupt or gap_ms < GameState.GAP_MS:
		return
	_voyage_panel.forget_cancel()
	_reward(gap_ms / 1000)


# 꺼둔·절전 보상 공통: 주고 바로 저장한다. 저장에 성공했고 5분 이상 비웠으면 "모인 별빛"을 보여 준다.
func _reward(seconds: int) -> void:
	if seconds < 30:
		return
	var amount: float = GameState.grant_offline(seconds)
	if not SaveService.commit(GameState.make_snapshot()) or seconds < 300:
		return
	_close_panels()
	_return_card.show_reward(amount, GameState.offline_capped())
	_relayout()


## 모델 시간(GameState·SaveService)과 화면 시간(접힘·선 이어짐·반짝임)을 함께 진행한다.
func step(elapsed_ms: int) -> void:
	if _corrupt:
		return  # 새로 시작을 확인하기 전에는 시간이 멈춘다
	GameState.advance(elapsed_ms)
	SaveService.tick(elapsed_ms)
	_sea.tick(elapsed_ms)
	_beam.tick(elapsed_ms)
	_lighthouse.tick(elapsed_ms)
	_packets.tick(elapsed_ms)
	_meteor.tick(elapsed_ms)
	_constellation.tick(elapsed_ms)
	_restored.tick(elapsed_ms)
	_ship.tick(elapsed_ms)
	_bar.tick()
	_voyage_panel.tick(elapsed_ms)
	if _sky_was_open and _geo.window_mode:
		var settled: float = _constellation.settled_fraction()
		if settled != _restored.active_opacity:
			_restored.active_opacity = settled
			_restored.queue_redraw()
	for hud: IslandHud in _huds.values():
		hud.tick(elapsed_ms)
	if _sky_was_open and not _constellation.open:
		_sky_was_open = false
		_restored.active_id = &""
		_restored.active_opacity = 0.0
		_relayout()


func click_polygon() -> PackedVector2Array:
	return WindowLayout.click_polygon(WindowManager.content_size(), _geo.sea_top, _towers)


## 그 섬의 이름표만 보인다. &""면 모두 숨긴다.
func hover_island(id: StringName) -> void:
	if id == _hovered:
		return
	_hovered = id
	for hud: IslandHud in _huds.values():
		hud.set_hovered(hud.island_id == id)
	_apply_click_shape()


## 그 섬의 칸을 연다. &""면 닫는다.
func show_island(id: StringName) -> void:
	if _corrupt:
		return
	if id != &"":
		_close_panels(_island_panel)
	_island_panel.open_island(id)
	_relayout()


# 버튼·패널이 먹지 않고 별빛도 못 잡은 클릭만 온다.
func _on_sea_clicked(point: Vector2) -> void:
	_click_island(point, _manual_clicks)


func _click_island(point: Vector2, clicks_before: int) -> void:
	if clicks_before != _manual_clicks:
		return
	var id: StringName = _island_at(point)
	for hud: IslandHud in _huds.values():
		if hud.visible and hud.mark_rect().has_point(point):
			id = hud.island_id
	if id == &"" and point.y >= _geo.sea_top:  # 섬 그림의 수면 아래 부분
		for other: StringName in _geo.ids:
			if _geo.place(other).has_point(point):
				id = other
	if id == &"":
		id = _small_island_near(point)
	if id != &"":
		show_island(&"" if _island_panel.visible and _island_panel.island_id == id else id)


# 작은 섬은 누르기 어려워 둘레를 조금 봐준다(클릭 다각형은 넓히지 않는다). 큰 섬 자리는 큰 섬의 것.
func _small_island_near(point: Vector2) -> StringName:
	var found: StringName = &""
	if _geo.place(_geo.focus_id).has_point(point):
		return found
	var best: float = INF
	for id: StringName in _geo.ids:
		var spot: Rect2 = _geo.place(id)
		var distance: float = point.distance_to(spot.get_center())
		if id != _geo.focus_id and spot.grow(SMALL_ISLAND_REACH * _geo.dot).has_point(point) and distance < best:
			found = id
			best = distance
	return found


func _on_packet_collected(_id: int, _amount: float, manual: bool) -> void:
	if manual:
		_manual_clicks += 1


# 마지막으로 배치한 크기와 정말 다를 때만. 맞추느라 잠깐 바뀌었다 돌아온 신호는 되풀이하지 않는다.
func _on_panel_resized(panel: Control) -> void:
	if panel.visible and panel.get_combined_minimum_size() != panel.get_meta("laid", Vector2.ZERO):
		_relayout()  # 글이 늘면 자리와 클릭 영역도 따라간다


# 입력을 먹지 않고 보기만 한다(별빛·버튼 클릭은 그대로).
func _input(event: InputEvent) -> void:
	if not event is InputEventMouseMotion:
		return
	var point: Vector2 = (make_input_local(event) as InputEventMouseMotion).position
	# 띠는 위로 펼쳐지고 접혀도 아래가 고정이라, 아래에서의 높이로 기억한다.
	_mouse = Vector2(point.x, _geo.height - point.y)
	hover_island(_island_at(point))


func _island_at(point: Vector2) -> StringName:
	var found: StringName = &""
	for id: StringName in _island_regions:
		for region: Rect2 in _island_regions[id]:
			if region.has_point(point):
				found = id
	return found


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _bar != null:
		get_tree().root.title = tr("UI_TITLE")
		_relayout.call_deferred()  # 칸과 바가 글을 바꾼 뒤 길이에 맞춰 다시 놓는다
	elif what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse = null
		hover_island(&"")
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _bar == null:
			# Initialization may fail before the WindowManager signal is connected.
			_quit_now()
		else:
			WindowManager.request_quit()


func _build(locked: bool) -> void:
	_sea = SeaView.new()
	_restored = RestoredSky.new()
	_constellation = Constellation.new()
	_beam = Beam.new()
	_lighthouse = Lighthouse.new()
	_packets = PacketLayer.new()
	_ship = ShipView.new()
	_views = [_sea, _constellation]
	for id: StringName in _geo.ids:
		var island_view := IslandView.new()
		island_view.island_id = id
		island_view.name = "IslandView" + IslandHud.suffix(id)
		_views.append(island_view)
	_meteor = MeteorView.new()
	_meteor.region_changed.connect(_apply_click_shape)
	_views.append_array([_restored, _beam, _lighthouse, _ship, _packets, _meteor])
	for id: StringName in _geo.ids:
		var hud := IslandHud.new()
		hud.island_id = id
		hud.name = "IslandHud" + IslandHud.suffix(id)
		hud.mark_changed.connect(_relayout)
		_huds[id] = hud
		_views.append(hud)
	for view: Control in _views:
		view.set("geo", _geo)
		add_child(view)
	_bar = BottomBar.new()
	_lens_panel = LensPanel.new()
	_upgrade_panel = UpgradePanel.new()
	_new_game_panel = NewGamePanel.new()
	_return_card = ReturnCard.new()
	_island_panel = IslandPanel.new()
	_atlas_panel = AtlasPanel.new()
	_voyage_panel = VoyagePanel.new()
	for node: Control in [_bar, _atlas_panel, _lens_panel, _upgrade_panel, _new_game_panel, _return_card, _island_panel, _voyage_panel]:
		add_child(node)
	_packets.missed.connect(_on_sea_clicked)
	for panel: Control in [_lens_panel, _upgrade_panel, _new_game_panel, _return_card, _island_panel, _voyage_panel]:
		panel.minimum_size_changed.connect(_on_panel_resized.bind(panel))
	_new_game_panel.visible = _corrupt
	_new_game_panel.locked = locked
	_bar.lens_pressed.connect(_toggle.bind(_lens_panel))
	_bar.upgrade_pressed.connect(_toggle.bind(_upgrade_panel))
	_bar.atlas_pressed.connect(_toggle_atlas)
	_bar.voyage_pressed.connect(_toggle.bind(_voyage_panel))
	_atlas_panel.closed.connect(_toggle_atlas)
	_new_game_panel.confirmed.connect(_on_new_game_confirmed)
	_return_card.closed.connect(_on_return_card_closed)


func _close_panels(keep: Control = null) -> void:
	for panel: Control in [_lens_panel, _upgrade_panel, _return_card, _island_panel, _atlas_panel, _voyage_panel]:
		if panel != keep:
			panel.visible = false


func _toggle_atlas() -> void:
	if _corrupt or _constellation.open:
		return
	_close_panels(_atlas_panel)
	if _atlas_panel.visible:
		_atlas_panel.visible = false
	else:
		_atlas_panel.open()
	_relayout()


func _toggle(panel: Control) -> void:
	if _corrupt:
		return  # 새로 시작을 확인하기 전에는 패널을 열지 않는다
	_close_panels(panel)
	panel.visible = not panel.visible
	if panel == _lens_panel and panel.visible:
		_lighthouse.blinking = false
	_relayout()


func _on_new_game_confirmed() -> void:
	if _new_game_panel.locked:
		_on_quit_requested()
		return
	if not SaveService.confirm_new_game():
		return  # 보관 실패: 패널을 그대로 두어 다시 누를 수 있게
	_corrupt = false
	_new_game_panel.visible = false
	SaveService.commit(GameState.make_snapshot())
	_relayout()


func _on_return_card_closed() -> void:
	_return_card.visible = false
	_relayout()


func _on_balance_changed(_total: float) -> void:
	_apply_click_shape()  # 다각형이 같으면 WindowManager가 아무것도 하지 않는다


func _on_unlock_source(_id: StringName) -> void:
	_note_new_lens()


func _on_island_changed(id: StringName) -> void:
	_restored.active_id = id
	_restored.active_opacity = 0.0
	_constellation.begin(id)
	_sky_was_open = _constellation.open
	for hud: IslandHud in _huds.values():
		hud.set_mark_blocked(_constellation.open)
	_note_new_lens()
	_relayout()


func _note_new_lens() -> void:
	if GameState.unlocked.size() > _known_unlocked:
		_lighthouse.blinking = not _lens_panel.visible
	_known_unlocked = GameState.unlocked.size()


func _on_quit_requested() -> void:
	if _quitting:
		return
	_quitting = true
	if is_processing():
		_pass_time()  # 깨어난 뒤 첫 _process 전에 종료해도 절전 보상을 먼저 받는다
	SaveService.commit_before_quit(GameState.make_snapshot())  # 실패해도 종료는 된다
	_quit_now()


func _quit_now() -> void:
	if quit_action.is_valid():
		quit_action.call()
		return
	SaveService.stop()  # 끌 때의 저장이 마지막이다. 기다리는 동안 누른 것은 받지 않는다
	# 소리를 재생하는 채로 끝내면 엔진이 "자원이 남았다"는 오류를 남긴다. 멈추고 소리 쪽이 놓을 때까지 잠깐 기다린다.
	var players: Array[Node] = find_children("*", "AudioStreamPlayer", false, false)
	for player: AudioStreamPlayer in players:
		player.stop()
	get_tree().paused = true
	if not players.is_empty():
		await get_tree().create_timer(0.15).timeout
	get_tree().quit()


func _apply_scale(ui: float) -> void:
	if is_equal_approx(ui, _scale):
		return
	_scale = ui
	theme = UiTheme.build(ui)
	for panel: Control in [_lens_panel, _upgrade_panel, _new_game_panel, _return_card, _island_panel, _voyage_panel]:
		panel.remove_meta("fit_key")  # 배율에 따른 최소 크기를 다시 넣으므로 다시 맞춘다
	_bar.set_scale_factor(ui)
	_lens_panel.set_scale_factor(ui)
	_upgrade_panel.set_scale_factor(ui)
	_island_panel.set_scale_factor(ui)
	_atlas_panel.set_scale_factor(ui)
	_voyage_panel.set_scale_factor(ui)
	for hud: IslandHud in _huds.values():
		hud.set_scale_factor(ui)


## 순서에서 아직 어두운 첫 섬, 다 밝으면 마지막 섬.
func _next_focus() -> StringName:
	var next: StringName = GameState.next_island()
	return _geo.ids[-1] if next == &"" else next


func _relayout() -> void:
	var window_mode: bool = WindowManager.mode == "window"
	_apply_scale(WindowManager.ui_scale)
	if not window_mode or _constellation.open:
		_atlas_panel.visible = false  # 창에만 있고, 점등 연출이 시작되면 닫는다
	(_bar.find_child("AtlasButton", true, false) as Button).disabled = _constellation.open
	if not _constellation.open:
		_geo.focus_id = _next_focus()  # 점등 연출이 접힌 뒤에 다음 섬이 큰 자리로 온다
	_geo.bar_rows = _bar.fit(WindowManager.content_size().x)
	_geo.compute(WindowManager.content_size(), window_mode, WindowManager.extra_height, WindowManager.ui_scale)
	var panels: Array[Control] = [_lens_panel, _upgrade_panel, _new_game_panel, _return_card, _island_panel, _voyage_panel]
	for panel: Control in panels:
		if panel.visible:
			_fit_panel(panel)
	if not window_mode:
		var needed: int = _geo.sky_wanted() if _constellation.open else 0
		for panel: Control in panels:
			if panel.visible:
				panel.update_minimum_size()
				var tall: float = panel.get_combined_minimum_size().y
				if panel == _island_panel:  # 섬 위에 뜬다
					tall += maxf(_geo.sea_top - _geo.place(_island_panel.island_id).position.y, 0.0)
				needed = maxi(needed, ceili(tall))
		var wanted: int = maxi(needed - _geo.free_top, 0)
		if wanted != WindowManager.extra_height:
			WindowManager.set_extra_height(wanted)  # layout_changed가 이 함수를 다시 부른다
			return
	_constellation.prepare()
	var size_now: Vector2 = Vector2(_geo.width, _geo.height)
	for view: Control in _views:
		view.position = Vector2.ZERO
		view.size = size_now
		view.queue_redraw()
	_bar.position = Vector2(0, _geo.bar_top)
	_bar.size = Vector2(_geo.width, _geo.bar_h)
	_bar.set_panel_state(_lens_panel.visible, _upgrade_panel.visible, _atlas_panel.visible, _voyage_panel.visible)
	_ship.refresh()
	for hud: IslandHud in _huds.values():
		hud.set_mark_blocked(_constellation.open)
		hud.refresh()
		hud.visible = not _atlas_panel.visible  # 항해도 아래로 섬 글자가 삐져나오지 않게
	_base_towers.clear()
	var d: float = float(_geo.dot)
	_base_towers.append_array(WorldArt.lighthouse_regions(_geo.lighthouse,_geo.sea_top))
	# A short optical cone exits the lantern towards the first lens. Windows clips
	# outside the window region, so keep only the small area occupied by this ray.
	var lantern: Vector2 = _geo.lighthouse_beacon()
	var lens: Vector2 = _geo.slots[0].get_center()
	var glow_top: float = maxf(lantern.y-10.0*d,0.0)
	_base_towers.append(Rect2(lantern.x-10.0*d,glow_top,20.0*d,maxf(_geo.sea_top-glow_top,0.0)))
	for id: StringName in _geo.ids:
		var regions: Array[Rect2] = IslandArt.regions(id,_geo.place(id),_geo.sea_top)
		if GameState.is_lit(id):
			var glow: float = 8.0*d*_geo.island_scale(id)
			var beacon: Vector2 = _geo.island_beacon(id)
			var island_glow_top: float = maxf(beacon.y-glow,0.0)
			regions.append(Rect2(beacon.x-glow,island_glow_top,2.0*glow,maxf(_geo.sea_top-island_glow_top,0.0)))
		_island_regions[id] = regions
		_base_towers.append_array(regions)
	var star := Rect2()  # 띠 모드의 금빛 별
	if not window_mode and not _restored.completed_ids().is_empty():
		star = _restored.marker_rect()
	var last_mark := Rect2()
	var in_the_way: Array[Rect2] = []
	for hud: IslandHud in _huds.values():
		in_the_way.append_array(hud.rects_above_sea())
	if window_mode:  # 큰 섬의 비용 줄에 가까운 쪽부터 옆으로 비켜야 두 표시가 섬 순서대로 나란히 선다
		var taken: Array[Rect2] = in_the_way + ([_geo.lighthouse] as Array[Rect2])
		var from_right: Array[StringName] = _geo.ids.duplicate()
		from_right.sort_custom(func(a: StringName, b: StringName) -> bool: return _geo.place(a).position.x > _geo.place(b).position.x)
		for id: StringName in from_right:
			_huds[id].place_mark(_island_regions[id], star)
			_huds[id].slide_mark(taken)
			if _huds[id].mark_rect().has_area():
				taken.append(_huds[id].mark_rect())
	for id: StringName in ([] as Array[StringName]) if window_mode else _geo.ids:
		_huds[id].place_mark(_island_regions[id], star)
		# 다음 섬의 비용 줄 뒤로 숨지 않게. 옆 표시를 피하다 비용 줄에 다시 닿을 수 있어 앞뒤로 본다.
		for other: Rect2 in in_the_way + ([last_mark] as Array[Rect2]) + in_the_way:
			_huds[id].lift_mark(other)
		if _huds[id].mark_rect().has_area():
			last_mark = _huds[id].mark_rect()
			_base_towers.append(_huds[id].mark_rect())
	for band: int in range(4):
		var a: Vector2 = lantern.lerp(lens,float(band)/4.0)
		var b: Vector2 = lantern.lerp(lens,float(band+1)/4.0)
		var y: float = minf(a.y,b.y)-4.0*d
		if y < _geo.sea_top:
			_base_towers.append(Rect2(a.x,y,maxf(b.x-a.x,1.0),_geo.sea_top-y))
	for region: Rect2 in _restored.sky_regions():
		_base_towers.append(region)
	if _constellation.open:
		_base_towers.append(_geo.sky)
	var center: float = _geo.slots[1].get_center().x
	for panel: Control in panels:
		if panel.visible:
			var panel_size: Vector2 = panel.get_combined_minimum_size()
			var panel_center: float = float(_geo.width) / 2.0 if panel == _new_game_panel or panel == _return_card else center
			var bottom: float = float(_geo.sea_top)
			if panel == _island_panel:
				# 섬을 가리지 않게 바로 위에(다시 눌러 닫을 수 있게). 창 모드의 비용 줄보다도 위.
				var spot: Rect2 = _geo.place(_island_panel.island_id)
				panel_center = spot.get_center().x
				bottom = minf(bottom, spot.position.y)
				if _geo.window_mode:
					for row: Rect2 in _huds[_island_panel.island_id].rects_above_sea():
						bottom = minf(bottom, row.position.y)
			panel.set_meta("laid", panel_size)
			panel.size = panel_size
			panel.position = Vector2(clampf(panel_center - panel_size.x / 2.0, 0.0, maxf(_geo.width - panel_size.x, 0.0)),
					maxf(bottom - panel_size.y, 0.0))
			_base_towers.append(Rect2(panel.position, panel.size))
	if _atlas_panel.visible:  # 하늘만 덮고 등대 꼭대기 아래는 그대로. 좁은 창은 자리가 모자라 바 위까지
		var narrow: bool = _geo.width / _geo.ui < 560.0
		_atlas_panel.set_narrow(narrow)
		_atlas_panel.position = Vector2.ZERO
		_atlas_panel.size = Vector2(_geo.width, float(_geo.bar_top) if narrow \
				else maxf(_geo.lighthouse.position.y - 4.0 * _geo.ui, 0.0))
	# 섬 자리가 바뀌었을 수 있다. 마우스를 모르면 직접 부른 이름표를 그대로 둔다.
	if _mouse != null:
		hover_island(_island_at(Vector2(_mouse.x, _geo.height - _mouse.y)))
	_meteor.blocked.clear()
	for hud: IslandHud in _huds.values():
		_meteor.blocked.append_array(hud.rects_above_sea())
		if hud.mark_rect().has_area():
			_meteor.blocked.append(hud.mark_rect())
	for panel: Control in panels:
		if panel.visible:
			_meteor.blocked.append(Rect2(panel.position, panel.size))
	_meteor.blocked.append_array(_restored.sky_regions())  # 띠의 금빛 별, 창의 별자리
	_meteor.refresh()
	_apply_click_shape()


## 칸이 화면보다 넓어지지 않게: 자리가 있으면 한 줄, 모자라면 글을 줄바꿈한다. 창이 낮으면 렌즈 안내를 숨긴다.
## 섬 칸은 등대를 가리지 않게 좁게 둔다. 폭·배율·글이 그대로면 다시 재지 않는다(크기 신호가 되돌아 부르며 돌지 않게).
func _fit_panel(panel: Control) -> void:
	var limit: float = float(_geo.width)
	if panel == _island_panel:
		limit = minf(limit, 400.0 * _geo.ui)
	var key: Array = [limit, _geo.ui, _geo.window_mode, _geo.bar_top if panel == _lens_panel and _geo.window_mode else 0]
	for node: Node in panel.find_children("*", "Control", true, false):
		if node is Label:
			key.append((node as Label).text)
		elif node is Button:
			key.append([(node as Button).text, (node as Button).visible])
	if panel.get_meta("fit_key", []) != key:
		panel.set_meta("fit_key", key)
		if panel == _lens_panel:
			_lens_panel.set_compact(false)
		_fit_width(panel, limit)
	if panel == _lens_panel and _geo.window_mode and panel.get_combined_minimum_size().y > _geo.bar_top:
		_lens_panel.set_compact(true)


func _fit_width(panel: Control, limit: float) -> void:
	_set_wrap(panel, 0.0)
	if panel.get_combined_minimum_size().x <= limit:
		return
	_set_wrap(panel, limit)
	# 줄바꿈한 글의 높이는 폭이 정해진 뒤에 나온다: 엔진이 나중에 할 배치를 지금 한다.
	panel.size = Vector2(limit, panel.size.y)
	for pass_index: int in range(3):
		_sort_now(panel)


# width가 0이면 한 줄, 아니면 그 폭에서 줄바꿈.
func _set_wrap(panel: Control, width: float) -> void:
	var wrap: bool = width > 0.0
	panel.custom_minimum_size.x = width if wrap else \
			(roundf(IslandPanel.BASE_WIDTH * _geo.ui) if panel == _island_panel else 0.0)
	for label: Label in panel.find_children("*", "Label", true, false):
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	if panel == _lens_panel:
		var margins: float = panel.get_theme_stylebox("panel").get_minimum_size().x
		_lens_panel.set_wrap(width - margins if wrap else 0.0)


func _sort_now(node: Control) -> void:
	if node is Label:
		node.update_minimum_size()
	if node is Container:
		node.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for child: Node in node.get_children():
		if child is Control and child.visible:
			_sort_now(child)


func _apply_click_shape() -> void:
	_towers.assign(_base_towers)
	if not _geo.window_mode:
		for hud: IslandHud in _huds.values():
			_towers.append_array(hud.rects_above_sea())
		if _meteor.region().has_area():
			_towers.append(_meteor.region())
	if _huds.has(_hovered):
		var name_rect: Rect2 = _huds[_hovered].name_rect()
		if name_rect.has_area():
			_towers.append(name_rect)
	WindowManager.set_click_shape(_geo.sea_top, _towers)
