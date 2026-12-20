extends Control
## 화면 흐름 (스펙 2장, 8장): 타이틀 → [아침 → 보고 → 사건(→결과) × N → 밤] × 5 → 엔딩
## 회색 박스 단계라 모든 UI를 코드로 만든다.

const UI := preload("res://scripts/ui/ui_style.gd")
const HUD := preload("res://scripts/ui/hud.gd")
const CONTENT_WIDTH := 1360

var _hud: PanelContainer
var _scroll: ScrollContainer
var _content: VBoxContainer
var _queue: Array = []
var _choice_buttons: Array = []


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UI.COLOR_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	_hud = HUD.new()
	root.add_child(_hud)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.use_top_left = false
	_scroll.add_child(center)

	var margin := MarginContainer.new()
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	center.add_child(margin)

	_content = VBoxContainer.new()
	_content.custom_minimum_size = Vector2(CONTENT_WIDTH, 0)
	_content.add_theme_constant_override("separation", 18)
	margin.add_child(_content)

	show_title()


func _unhandled_input(event: InputEvent) -> void:
	# 숫자 키 1~4로 선택지 고르기
	if event is InputEventKey and event.pressed and not event.echo:
		var idx: int = event.keycode - KEY_1
		if idx >= 0 and idx < _choice_buttons.size():
			var b: Button = _choice_buttons[idx]
			if not b.disabled:
				b.emit_signal("pressed")
				get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- 공통

func _clear() -> void:
	_choice_buttons.clear()
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	_content.modulate.a = 0.0
	create_tween().tween_property(_content, "modulate:a", 1.0, 0.35)


func _add(node: Control) -> Control:
	_content.add_child(node)
	return node


func _spacer(h: int = 12) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	_add(c)


func _heading(text: String, sub: String = "") -> void:
	_add(UI.label(text, 54, UI.COLOR_TEXT, true))
	if sub != "":
		_add(UI.label(sub, 28, UI.COLOR_DIM))


func _next_button(text: String, cb: Callable) -> Button:
	_spacer(10)
	var b := UI.button(text + "  ▶")
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(cb, CONNECT_ONE_SHOT)
	_add(b)
	b.grab_focus.call_deferred()
	return b


func _change_lines(changes: Array) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	for c in changes:
		var text := ""
		var color := UI.COLOR_TEXT
		match c["kind"]:
			"meter":
				var d: int = c["after"] - c["before"]
				text = "%s  %d → %d  (%s%d)" % [GameData.meter_name(c["key"]), c["before"], c["after"], "+" if d > 0 else "", d]
				color = UI.COLOR_GOOD if d > 0 else UI.COLOR_DANGER
			"population":
				text = "생존 주민  %d → %d명" % [c["before"], c["after"]]
				color = UI.COLOR_DANGER
			"trust":
				var up: bool = c["after"] > c["before"]
				text = "%s 촌장을 %s" % [Korean.josa(GameData.npc_name(c["key"]), "은", "는"), "조금 더 믿게 되었다." if up else "조금 덜 믿게 되었다."]
				color = UI.COLOR_DIM
		box.add_child(UI.label(text, 28, color))
	if changes.is_empty():
		box.add_child(UI.label("눈에 띄는 변화는 없었다.", 28, UI.COLOR_DIM))
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel_style(UI.COLOR_HUD, 12, 26))
	panel.add_child(box)
	_add(panel)


# ---------------------------------------------------------------- 타이틀

func show_title() -> void:
	_hud.visible = false
	_clear()
	_spacer(160)
	var t := UI.label("두 개의 달", 96, UI.COLOR_TEXT, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add(t)
	var s := UI.label("MVP 플레이테스트 빌드 · 임시 그래픽", 28, UI.COLOR_DIM)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add(s)
	_spacer(60)
	_add(UI.paragraph("하늘에 달이 두 개 뜬 뒤로, 밤마다 기온이 곤두박질친다.\n당신은 이 작은 시골 마을의 촌장이다. 앞으로 닷새, 주민 120명이 이 겨울을 버티게 해야 한다.", 32, UI.COLOR_DIM))
	_spacer(40)
	_next_button("시작하기", _start_game)


func _start_game() -> void:
	GameState.new_game()
	_hud.visible = true
	_hud.refresh()
	show_morning()


# ---------------------------------------------------------------- 1. 아침

func show_morning() -> void:
	var gs := GameState
	_clear()
	_heading("%d일차 아침" % gs.day, "외부 기온 %d℃ · 생존 주민 %d명" % [gs.temperature(), gs.population])
	_spacer(8)
	if gs.day == 1:
		_add(UI.paragraph("마을회관 촌장실. 난로 위 주전자가 끓고 있다. 오늘부터 매일 아침 네 사람이 보고를 올린다."))
	elif not gs.last_night.is_empty():
		_add(UI.label("간밤의 일", 30, UI.COLOR_ACCENT, true))
		for line in gs.last_night["lines"]:
			_add(UI.paragraph("· " + line, 28, UI.COLOR_DIM))
	if not gs.pending_crises.is_empty():
		_spacer(6)
		_add(UI.paragraph("오늘은 위기 대응이 먼저다.", 30, UI.COLOR_DANGER))
	_queue = gs.build_day_queue()
	_next_button("보고 듣기", show_report)


# ---------------------------------------------------------------- 2. 보고

func show_report() -> void:
	_clear()
	_heading("아침 보고", "각자 맡은 일의 상황을 한 줄씩 전한다.")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	for n in GameState.NPC_IDS:
		var card := UI.npc_card(n, "“%s”" % GameState.report_line(n))
		card.custom_minimum_size = Vector2(CONTENT_WIDTH / 2 - 10, 0)
		grid.add_child(card)
	_add(grid)
	_next_button("오늘의 사건", _next_event)


# ---------------------------------------------------------------- 3. 사건 / 4. 결과

func _next_event() -> void:
	if _queue.is_empty():
		show_night()
	else:
		show_event(_queue.pop_front())


func show_event(ev: Dictionary) -> void:
	var gs := GameState
	gs.enter_event(ev)
	_clear()
	var is_crisis := String(ev["id"]).begins_with("C")
	var t := UI.label(ev["title"], 46, UI.COLOR_DANGER if is_crisis else UI.COLOR_TEXT, true)
	_add(t)
	_add(UI.paragraph(gs.event_text(ev), 31))
	_spacer(4)
	var ops := gs.event_opinions(ev)
	# 의견이 많으면 2열로 배치해 한 화면에 들어오게 한다.
	var holder: Container
	if ops.size() > 3:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 14)
		holder = grid
	else:
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 14)
		holder = vb
	for o in ops:
		var card := UI.npc_card(o["npc"], "“%s”" % o["text"], true)
		if ops.size() > 3:
			card.custom_minimum_size = Vector2(CONTENT_WIDTH / 2 - 8, 0)
		holder.add_child(card)
	_add(holder)
	_spacer(8)
	_add(UI.label(ev.get("prompt", "어떻게 할 것인가?"), 30, UI.COLOR_ACCENT, true))
	var i := 0
	for st in gs.choice_states(ev):
		i += 1
		var c: Dictionary = st["choice"]
		var b := UI.button("%d.  %s" % [i, c["text"]])
		if st["locked"]:
			b.disabled = true
			b.text += "   — 잠김 (%s)" % st["lock_text"]
		b.pressed.connect(_on_choice.bind(ev, c), CONNECT_ONE_SHOT)
		_add(b)
		_choice_buttons.append(b)
	for b in _choice_buttons:
		if not b.disabled:
			b.grab_focus.call_deferred()
			break


func _on_choice(ev: Dictionary, choice: Dictionary) -> void:
	for b in _choice_buttons:
		b.disabled = true
	var changes := GameState.apply_choice(ev, choice)
	show_result(ev, choice, changes)


func show_result(ev: Dictionary, choice: Dictionary, changes: Array) -> void:
	_clear()
	_heading("결과", "%s — %s" % [ev["title"], choice["text"]])
	_spacer(4)
	_add(UI.paragraph(choice.get("aftermath", ""), 31))
	_spacer(4)
	_change_lines(changes)
	_next_button("다음 사건" if not _queue.is_empty() else "밤이 된다", _next_event)


# ---------------------------------------------------------------- 5. 밤

func show_night() -> void:
	var gs := GameState
	var night := gs.resolve_night()
	_clear()
	_heading("%d일차 밤" % night["day"], "외부 기온 %d℃" % night["temperature"])
	_spacer(4)
	for line in night["lines"]:
		_add(UI.paragraph("· " + line, 30, UI.COLOR_DIM))
	_spacer(4)
	_change_lines(night["changes"])
	if gs.game_over:
		_next_button("결말 보기", show_ending)
	else:
		_next_button("다음 날 아침", func():
			gs.advance_day()
			show_morning())


# ---------------------------------------------------------------- 엔딩

func show_ending() -> void:
	var gs := GameState
	var e: Dictionary = gs.ending
	_clear()
	var fail := String(e.get("id", "")).begins_with("fail")
	_add(UI.label("엔딩", 28, UI.COLOR_DIM))
	_add(UI.label(e.get("title", "끝"), 60, UI.COLOR_DANGER if fail else UI.COLOR_ACCENT, true))
	_spacer(8)
	for p in e.get("paragraphs", []):
		_add(UI.paragraph(p, 31))
	_spacer(10)
	_add(UI.label("그 후", 30, UI.COLOR_ACCENT, true))
	for ep in gs.epilogue_lines(e):
		_add(UI.npc_card(ep["npc"], ep["text"], true))
	if e.has("mystery"):
		_spacer(14)
		_add(UI.paragraph(e["mystery"], 29, UI.COLOR_COLD))
	_spacer(10)
	_add(UI.label("생존 주민 %d명 · %d일차에 종료" % [gs.population, gs.day], 26, UI.COLOR_DIM))
	_next_button("다시 하기", show_title)
