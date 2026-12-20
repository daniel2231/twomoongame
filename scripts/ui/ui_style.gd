extends RefCounted
## 회색 박스 단계의 공통 색과 위젯 생성 함수. 정식 아트가 들어오면 이 파일과 테마로 교체한다.

const FONT_BOLD := preload("res://assets/fonts/Pretendard-Bold-KR.ttf")

const COLOR_BG := Color("11141c")
const COLOR_HUD := Color("1a1f2b")
const COLOR_CARD := Color("212736")
const COLOR_CARD_HI := Color("2b3346")
const COLOR_TEXT := Color("e8ecf3")
const COLOR_DIM := Color("9aa3b5")
const COLOR_COLD := Color("8fc3ff")
const COLOR_DANGER := Color("ff6b5e")
const COLOR_GOOD := Color("7bd389")
const COLOR_ACCENT := Color("d9b56c")

const METER_COLORS := {
	"heating": Color("e0734f"),
	"supplies": Color("d9b56c"),
	"security": Color("5f8fd6"),
	"morale": Color("7bbf72"),
}


static func panel_style(color: Color, radius: int = 10, padding: int = 20) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = padding
	s.content_margin_right = padding
	s.content_margin_top = padding * 0.7
	s.content_margin_bottom = padding * 0.7
	return s


static func label(text: String, size: int = 28, color: Color = COLOR_TEXT, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", FONT_BOLD)
	return l


static func paragraph(text: String, size: int = 30, color: Color = COLOR_TEXT) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_constant_override("line_spacing", 10)
	return l


static func button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0, 66)
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_stylebox_override("normal", panel_style(COLOR_CARD, 10, 26))
	b.add_theme_stylebox_override("hover", panel_style(COLOR_CARD_HI, 10, 26))
	b.add_theme_stylebox_override("focus", _focus_style())
	b.add_theme_stylebox_override("pressed", panel_style(COLOR_ACCENT.darkened(0.55), 10, 26))
	b.add_theme_stylebox_override("disabled", panel_style(Color(1, 1, 1, 0.03), 10, 26))
	b.add_theme_color_override("font_color", COLOR_TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(COLOR_DIM, 0.6))
	return b


static func _focus_style() -> StyleBoxFlat:
	var s := panel_style(COLOR_CARD_HI, 10, 26)
	s.border_color = COLOR_ACCENT
	s.set_border_width_all(2)
	return s


## NPC 카드: 임시 초상(색 사각형 + 이름 첫 글자) + 이름 + 대사
static func npc_card(npc_id: String, text: String, compact: bool = false) -> PanelContainer:
	var npc: Dictionary = GameData.npcs.get(npc_id, {})
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", panel_style(COLOR_CARD, 12, 20))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	card.add_child(row)

	var portrait := ColorRect.new()
	var side := 72 if compact else 120
	portrait.custom_minimum_size = Vector2(side, side)
	portrait.color = Color(npc.get("color", "#555555"))
	var initial := label(String(npc.get("name", "?")).left(1), 40 if compact else 52, Color(1, 1, 1, 0.85), true)
	initial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait.add_child(initial)
	var pwrap := VBoxContainer.new()
	pwrap.add_child(portrait)
	row.add_child(pwrap)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(label(npc.get("name", npc_id), 28, COLOR_ACCENT, true))
	if String(npc.get("role", "")) != "":
		head.add_child(label(npc["role"], 22, COLOR_DIM))
	col.add_child(head)
	col.add_child(paragraph(text, 26 if compact else 29))
	row.add_child(col)
	return card
