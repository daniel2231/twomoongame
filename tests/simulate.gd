extends SceneTree
## 헤드리스 시뮬레이션 테스트.
## 실행: godot --headless --path . -s res://tests/simulate.gd
## - 무작위 선택으로 수천 판을 돌려 오류 없이 엔딩까지 가는지
## - 모든 엔딩에 도달할 수 있는지, 엔딩 분포는 어떤지
## - 데이터의 모든 글자가 번들 폰트에 있는지 (웹에서는 시스템 폰트가 없다)

const RUNS := 4000

var _failures: Array = []
var _started := false


func _process(_delta: float) -> bool:
	if _started:
		return true
	_started = true
	_run()
	return true


func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	var gd: Node = root.get_node("/root/GameData")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2231

	var ending_counts := {}
	var crisis_seen := {}
	var locked_seen := 0
	var morale_at_e8 := []
	for i in RUNS:
		gs.new_game()
		var guard := 0
		while not gs.game_over:
			guard += 1
			if guard > 20:
				_fail("하루 루프가 끝나지 않음")
				break
			for n in gs.NPC_IDS:
				if gs.report_line(n).is_empty():
					_fail("%d일차 %s 보고 대사가 비어 있음" % [gs.day, n])
			var q: Array = gs.build_day_queue()
			for ev in q:
				if String(ev["id"]).begins_with("C"):
					crisis_seen[ev["id"]] = true
				gs.enter_event(ev)
				if gs.event_text(ev).is_empty():
					_fail("%s 본문이 비어 있음" % ev["id"])
				var open: Array = []
				for st in gs.choice_states(ev):
					if st["locked"]:
						locked_seen += 1
					else:
						open.append(st["choice"])
				if open.is_empty():
					_fail("%s 선택지가 모두 잠김" % ev["id"])
					continue
				if ev["id"] == "E8":
					morale_at_e8.append(gs.meters["morale"])
				gs.apply_choice(ev, open[rng.randi_range(0, open.size() - 1)])
				for m in gs.meters:
					if gs.meters[m] < 0 or gs.meters[m] > 100:
						_fail("메터 범위 벗어남 %s=%d" % [m, gs.meters[m]])
			gs.resolve_night()
			if not gs.game_over:
				gs.advance_day()
		if gs.ending.is_empty():
			_fail("엔딩이 정해지지 않음")
		else:
			var id: String = gs.ending["id"]
			ending_counts[id] = ending_counts.get(id, 0) + 1
			if gs.epilogue_lines(gs.ending).size() != 4:
				_fail("후일담 줄 수가 4가 아님 (%s)" % id)

	print("== %d판 무작위 시뮬레이션 ==" % RUNS)
	for e in gd.endings["endings"]:
		var c: int = ending_counts.get(e["id"], 0)
		print("  %-14s %5d판 (%.1f%%)" % [e["title"], c, 100.0 * c / RUNS])
		if c == 0:
			print("  [경고] 무작위 플레이로 도달하지 못한 엔딩: %s (밸런스 확인 필요)" % e["id"])
	print("  발생한 위기 사건: %s" % [crisis_seen.keys()])
	for cid in gd.crises_by_id:
		if not crisis_seen.has(cid):
			print("  [경고] 무작위 플레이로 발생하지 않은 위기 사건: %s" % cid)
	print("  잠긴 선택지 등장 횟수: %d" % locked_seen)
	var avg := 0.0
	for v in morale_at_e8:
		avg += v
	if not morale_at_e8.is_empty():
		print("  E8 직전 평균 민심: %.1f" % (avg / morale_at_e8.size()))

	_check_font_coverage(gd)

	if _failures.is_empty():
		print("결과: 통과")
		quit(0)
	else:
		for f in _failures.slice(0, 30):
			printerr("실패: " + f)
		printerr("결과: 실패 %d건" % _failures.size())
		quit(1)


func _check_font_coverage(_gd: Node) -> void:
	var fonts := [load("res://assets/fonts/Pretendard-Regular-KR.ttf"), load("res://assets/fonts/Pretendard-Bold-KR.ttf")]
	var files := ["balance.json", "npcs.json", "reports.json", "events.json", "endings.json"]
	var text := ""
	for f in files:
		text += FileAccess.get_file_as_string("res://data/" + f)
	for script_path in ["res://scripts/main.gd", "res://scripts/ui/hud.gd", "res://scripts/game_state.gd"]:
		text += FileAccess.get_file_as_string(script_path)
	var missing := {}
	for i in text.length():
		var ch := text.unicode_at(i)
		if ch < 0x20:
			continue
		for font in fonts:
			if not font.has_char(ch):
				missing[String.chr(ch)] = true
	if missing.is_empty():
		print("  폰트 글자 누락: 없음")
	else:
		_fail("폰트에 없는 글자: %s" % "".join(missing.keys()))


func _fail(msg: String) -> void:
	_failures.append(msg)
