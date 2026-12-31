class_name UiTheme
extends RefCounted
## 글꼴(Neo둥근모 16px)과 버튼·패널 모양. 배율이 바뀔 때만 한 번 만든다(매 프레임·창 크기 조절 중에는 만들지 않는다).

const FONT_PX: float = 16.0  # Neo둥근모의 원래 크기
const PAD_PX: float = 8.0  # 버튼 좌우 여백
const TIGHT_PX: float = 2.0
const TIGHT_GAP_PX: float = 2.0  # 좁힐 때 버튼 사이(평소 6)


static func build(ui: float) -> Theme:
	var theme: Theme = Theme.new()
	var font: FontFile = load("res://assets/fonts/neodgm.ttf")
	font.fallbacks = [load("res://assets/fonts/Pretendard-Regular.otf")]  # 없는 글자(★, →)
	theme.default_font = font
	theme.default_font_size = roundi(FONT_PX * ui)
	_button(theme, "Button", Palette.SEA_MID, Palette.BTN_HOVER, Palette.FOAM, Palette.TEXT, ui)
	_variation(theme, "ToggleOn", "Button")
	_button(theme, "ToggleOn", Palette.CREAM, Color("FFF5E0"), Palette.FOAM, Palette.EDGE, ui)
	_variation(theme, "GlowButton", "Button")
	_button(theme, "GlowButton", Palette.GOLD, Color("FFE27A"), Palette.LIGHT, Palette.EDGE, ui)
	_variation(theme, "SelectedButton", "Button")
	_button(theme, "SelectedButton", Palette.BTN_HOVER, Palette.BTN_HOVER, Palette.GOLD, Palette.TEXT, ui)
	theme.set_color("font_color", "Label", Palette.TEXT)
	for label_type: String in ["GoldLabel", "WarnLabel", "DimLabel", "TimeLabel"]:
		_variation(theme, label_type, "Label")
	theme.set_color("font_color", "TimeLabel", Palette.LIGHT)
	theme.set_font_size("font_size", "TimeLabel", roundi(FONT_PX * 2.0 * ui))
	theme.set_color("font_color", "GoldLabel", Palette.GOLD)
	theme.set_font_size("font_size", "GoldLabel", roundi(FONT_PX * ui))
	theme.set_color("font_color", "WarnLabel", Palette.PINK)
	theme.set_color("font_color", "DimLabel", Palette.TEXT_DIM)
	var margin: float = 8.0 * ui
	theme.set_stylebox("panel", "PanelContainer", _panel(Palette.PANEL, Palette.FOAM, margin, margin))
	_variation(theme, "BarPanel", "PanelContainer")
	theme.set_stylebox("panel", "BarPanel", _panel(Palette.EDGE, Palette.EDGE, 6.0 * ui, 3.0 * ui, 0))
	_variation(theme, "InnerPanel", "PanelContainer")
	theme.set_stylebox("panel", "InnerPanel",
			_panel(Color(0.04, 0.06, 0.13, 1.0), Palette.SEA_LIGHT, 4.0 * ui, 4.0 * ui))
	_variation(theme, "CostPanel", "PanelContainer")
	theme.set_stylebox("panel", "CostPanel", _panel(Palette.EDGE, Palette.SEA_LIGHT, 4.0 * ui, 1.0 * ui))
	_variation(theme, "CostLabel", "Label")  # 섬 글자: 물결·광선 위에서도 읽히게 어두운 외곽선
	theme.set_color("font_outline_color", "CostLabel", Palette.EDGE)
	theme.set_constant("outline_size", "CostLabel", roundi(4.0 * ui))
	theme.set_constant("separation", "HBoxContainer", roundi(6.0 * ui))
	theme.set_constant("separation", "VBoxContainer", roundi(5.0 * ui))
	return theme


## 가장 좁은 창에서 버튼 줄이 넘칠 때만 덧씌우는 좌우 여백이 좁은 버튼.
static func tight_buttons(ui: float) -> Theme:
	var theme := Theme.new()
	_button(theme, "Button", Palette.SEA_MID, Palette.BTN_HOVER, Palette.FOAM, Palette.TEXT, ui, TIGHT_PX)
	_button(theme, "ToggleOn", Palette.CREAM, Color("FFF5E0"), Palette.FOAM, Palette.EDGE, ui, TIGHT_PX)
	_button(theme, "GlowButton", Palette.GOLD, Color("FFE27A"), Palette.LIGHT, Palette.EDGE, ui, TIGHT_PX)
	return theme


static func _variation(theme: Theme, variation: String, base: String) -> void:
	theme.set_type_variation(variation, base)


static func _button(theme: Theme, type: String, bg: Color, hover: Color, border: Color,
		text: Color, ui: float, pad: float = PAD_PX) -> void:
	theme.set_stylebox("normal", type, _panel(bg, border, pad * ui, 2.0 * ui))
	theme.set_stylebox("hover", type, _panel(hover, border, pad * ui, 2.0 * ui))
	theme.set_stylebox("pressed", type, _panel(hover, border, pad * ui, 2.0 * ui))
	theme.set_stylebox("disabled", type, _panel(Palette.BTN_DISABLED, Palette.SEA_LIGHT, pad * ui, 2.0 * ui))
	theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(color_name, type, text)
	theme.set_color("font_disabled_color", type, Palette.TEXT_DISABLED)


static func _panel(bg: Color, border: Color, margin_x: float, margin_y: float, border_width: int = 1) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_width)
	box.content_margin_left = margin_x
	box.content_margin_right = margin_x
	box.content_margin_top = margin_y
	box.content_margin_bottom = margin_y
	return box
