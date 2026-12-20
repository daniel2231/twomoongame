extends PanelContainer
## 상단 HUD: 날짜, 기온, 생존 주민 수, 메터 4개 (막대 + 숫자).
## 메터가 바뀌면 숫자와 막대가 부드럽게 증감한다 (스펙 8장).

const UI := preload("res://scripts/ui/ui_style.gd")

var _day_label: Label
var _temp_label: Label
var _pop_label: Label
var _bars: Dictionary = {}
var _values: Dictionary = {}
var _shown: Dictionary = {}


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.panel_style(UI.COLOR_HUD, 0, 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	add_child(row)

	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 28)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	_day_label = UI.label("", 34, UI.COLOR_TEXT, true)
	_temp_label = UI.label("", 30, UI.COLOR_COLD)
	_pop_label = UI.label("", 30, UI.COLOR_DIM)
	info.add_child(_day_label)
	info.add_child(_temp_label)
	info.add_child(_pop_label)

	for m in GameData.balance["meter_order"]:
		var box := VBoxContainer.new()
		box.custom_minimum_size = Vector2(230, 0)
		box.add_theme_constant_override("separation", 4)
		var top := HBoxContainer.new()
		var name_l := UI.label(GameData.meter_name(m), 24, UI.COLOR_DIM)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val_l := UI.label("0", 26, UI.COLOR_TEXT, true)
		top.add_child(name_l)
		top.add_child(val_l)
		var bar := ProgressBar.new()
		bar.max_value = GameData.balance["meter_max"]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 14)
		bar.add_theme_stylebox_override("background", UI.panel_style(Color(1, 1, 1, 0.08), 4, 0))
		bar.add_theme_stylebox_override("fill", UI.panel_style(UI.METER_COLORS[m], 4, 0))
		box.add_child(top)
		box.add_child(bar)
		row.add_child(box)
		_bars[m] = bar
		_values[m] = val_l
		_shown[m] = -1.0

	GameState.meters_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var gs := GameState
	_day_label.text = "%d일차" % gs.day
	_temp_label.text = "외부 기온 %d℃" % gs.temperature()
	_pop_label.text = "생존 주민 %d명" % gs.population
	for m in _bars:
		var target := float(gs.meters[m])
		if _shown[m] < 0.0:
			_set_meter(target, m)
		elif not is_equal_approx(_shown[m], target):
			var tw := create_tween()
			tw.tween_method(_set_meter.bind(m), _shown[m], target, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_meter(v: float, m: String) -> void:
	_shown[m] = v
	_bars[m].value = v
	_values[m].text = str(roundi(v))
	var danger := v < float(GameData.balance["cascade_threshold"])
	_values[m].add_theme_color_override("font_color", UI.COLOR_DANGER if danger else UI.COLOR_TEXT)
