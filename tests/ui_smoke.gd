extends SceneTree
## 실제 화면을 띄워 첫 번째로 누를 수 있는 버튼을 계속 눌러 엔딩까지 가는 UI 스모크 테스트.
## 화면마다 스크린샷을 남긴다 (헤드리스가 아닌 환경에서 실행).
## 실행: godot --path . -s res://tests/ui_smoke.gd -- <스크린샷 폴더>

var _main: Control
var _step := 0
var _out_dir := "user://ui_smoke"
var _wait := 0.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(delta: float) -> bool:
	_wait += delta
	if _wait < 0.5:
		return false
	_wait = 0.0
	var img := root.get_texture().get_image()
	img.save_png("%s/%02d.png" % [_out_dir, _step])
	_step += 1
	if _step > 60:
		printerr("UI 스모크: 60단계 안에 엔딩에 도달하지 못함")
		quit(1)
		return true
	var buttons := _main.find_children("*", "Button", true, false)
	for b in buttons:
		if not b.disabled and b.is_visible_in_tree():
			if b.text.begins_with("다시 하기"):
				print("UI 스모크: 엔딩 도달 (%d단계) - %s" % [_step, root.get_node("/root/GameState").ending.get("title", "?")])
				quit(0)
				return true
			b.emit_signal("pressed")
			return false
	printerr("UI 스모크: 누를 버튼이 없음 (%d단계)" % _step)
	quit(1)
	return true
