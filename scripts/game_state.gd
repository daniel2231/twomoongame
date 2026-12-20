extends Node
## 한 판의 진행 상태와 규칙(MVP 스펙 v0.1 3~4장, 7장).
## UI와 분리되어 있어서 테스트 스크립트에서 그대로 돌릴 수 있다.

signal meters_changed

const NPC_IDS := ["kang", "oh", "yoon", "park"]
const DEFAULT_LOCK_TEXT := "주민 비협조: 주민들이 따르지 않는다"

var day: int = 1
var population: int = 0
var meters: Dictionary = {}
var flags: Dictionary = {}
var trust: Dictionary = {}
var choices: Dictionary = {}
var crisis_count: Dictionary = {}
var pending_crises: Array = []
var last_night: Dictionary = {}
var game_over: bool = false
var collapse: bool = false
var ending: Dictionary = {}


func _ready() -> void:
	new_game()


func new_game() -> void:
	var b: Dictionary = GameData.balance
	day = 1
	population = int(b["population"])
	meters.clear()
	crisis_count.clear()
	for m in b["meter_order"]:
		meters[m] = int(b["meters"][m]["initial"])
		crisis_count[m] = 0
	flags = {
		"heating_facility": "정상",
		"deserter_clues": 0,
		"deserter_revealed": false,
		"deserter_fate": "없음",
		"military_deal": false,
	}
	trust.clear()
	for n in NPC_IDS:
		trust[n] = 0
	choices.clear()
	pending_crises.clear()
	last_night = {}
	game_over = false
	collapse = false
	ending = {}
	meters_changed.emit()


# ---------------------------------------------------------------- 하루 흐름

func temperature() -> int:
	return int(GameData.balance["temperature"][clampi(day - 1, 0, 4)])


func max_days() -> int:
	return int(GameData.balance["days"])


## 오늘 처리할 사건 목록. 위기 사건이 일반 사건보다 먼저 온다 (스펙 3.4).
func build_day_queue() -> Array:
	var q: Array = []
	for m in pending_crises:
		var c := GameData.crisis_for_meter(m)
		if not c.is_empty():
			q.append(c)
	pending_crises.clear()
	q.append_array(GameData.events_for_day(day))
	return q


func report_line(npc_id: String) -> String:
	var r: Dictionary = GameData.reports.get(npc_id, {})
	for cb in r.get("callbacks", []):
		if check(cb.get("if", {})):
			return cb["text"]
	var meter: String = GameData.npcs[npc_id]["meter"]
	return r.get("bands", {}).get(band_for(meters[meter]), "")


func band_for(value: int) -> String:
	for b in GameData.balance["report_bands"]:
		if value < int(b["below"]):
			return b["id"]
	return "high"


# ---------------------------------------------------------------- 사건

func enter_event(ev: Dictionary) -> void:
	if ev.has("on_enter"):
		_apply_effects(ev["on_enter"], [])


func event_text(ev: Dictionary) -> String:
	var t: String = ev.get("text", "")
	for v in ev.get("text_variants", []):
		if check(v.get("if", {})):
			t += v.get("append", "")
	return t


func event_opinions(ev: Dictionary) -> Array:
	var out: Array = []
	for o in ev.get("opinions", []):
		if check(o.get("if", {})):
			out.append(o)
	return out


## 선택지마다 {choice, locked, lock_text}. 모든 선택지가 잠기는 일은 없게 한다.
func choice_states(ev: Dictionary) -> Array:
	var out: Array = []
	var noncoop: bool = _noncooperation_active() and not String(ev.get("id", "")).begins_with("C")
	for c in ev.get("choices", []):
		var locked := false
		if c.get("lockable", false) and noncoop:
			locked = true
		if c.has("locked_if") and c["locked_if"] != null and check(c["locked_if"]):
			locked = true
		out.append({ "choice": c, "locked": locked, "lock_text": c.get("lock_text", DEFAULT_LOCK_TEXT) })
	var any_open := false
	for s in out:
		if not s["locked"]:
			any_open = true
	if not any_open and not out.is_empty():
		out[0]["locked"] = false
	return out


## 선택을 적용하고 변화 목록을 돌려준다.
## 변화 항목: {kind: "meter"|"population"|"trust", key, before, after}
func apply_choice(ev: Dictionary, choice: Dictionary) -> Array:
	var changes: Array = []
	var was_noncoop_next: bool = flags.get("noncooperation_next", false)
	choices[ev["id"]] = choice["id"]
	_apply_effects(choice.get("effects", {}), changes)
	# 불신임 회의(C4)로 생긴 잠금은 그다음 일반 사건 하나에만 적용된다.
	if was_noncoop_next and not ev["id"].begins_with("C"):
		flags["noncooperation_next"] = false
	meters_changed.emit()
	return changes


func _noncooperation_active() -> bool:
	return flags.get("noncooperation_next", false) or int(flags.get("noncooperation_day", 0)) == day


func _apply_effects(eff: Dictionary, changes: Array) -> void:
	# 1) 위기 회복: 메터를 지정값으로
	for m in eff.get("set_meters", {}):
		_change_meter(m, int(eff["set_meters"][m]) - meters[m], changes)
	# 2) 메터 증감
	for m in eff.get("meters", {}):
		_change_meter(m, int(eff["meters"][m]), changes)
	# 3) 인구
	if eff.has("population"):
		var before := population
		population = maxi(0, population + int(eff["population"]))
		changes.append({ "kind": "population", "key": "population", "before": before, "after": population })
	# 4) 플래그
	for f in eff.get("flags", {}):
		flags[f] = eff["flags"][f]
	for f in eff.get("add", {}):
		var v := int(flags.get(f, 0)) + int(eff["add"][f])
		if f == "deserter_clues":
			v = clampi(v, 0, 3)
		flags[f] = v
	# 5) 신뢰
	for n in eff.get("trust", {}):
		var before_t: int = trust.get(n, 0)
		trust[n] = clampi(before_t + int(eff["trust"][n]), -2, 2)
		if trust[n] != before_t:
			changes.append({ "kind": "trust", "key": n, "before": before_t, "after": trust[n] })
	# 6) 조건부 효과 (현재 상태 기준으로 판정)
	for ce in eff.get("conditional", []):
		if check(ce.get("if", {})):
			_apply_effects(ce.get("effects", {}), changes)


func _change_meter(m: String, delta: int, changes: Array) -> void:
	if delta == 0 or not meters.has(m):
		return
	var before: int = meters[m]
	meters[m] = clampi(before + delta, 0, int(GameData.balance["meter_max"]))
	# 같은 메터가 한 선택에서 여러 번 바뀌면 한 줄로 합친다.
	for c in changes:
		if c["kind"] == "meter" and c["key"] == m:
			c["after"] = meters[m]
			return
	changes.append({ "kind": "meter", "key": m, "before": before, "after": meters[m] })


# ---------------------------------------------------------------- 밤

## 밤 판정 (스펙 3.1~3.4). 결과 요약을 돌려주고 last_night에도 저장한다.
func resolve_night() -> Dictionary:
	var b: Dictionary = GameData.balance
	var changes: Array = []
	var lines: Array = []
	var temp := temperature()
	var cold := int(b["cold_wave"][clampi(day - 1, 0, 4)])

	lines.append("영하 %d도의 한파가 마을을 덮쳤다." % absi(temp))
	_change_meter("heating", -cold, changes)
	for m in b["meter_order"]:
		_change_meter(m, int(b["meters"][m]["night_change"]), changes)

	# 메터 간 파급: 감소가 끝난 값을 기준으로 동시에 판정
	var th := int(b["cascade_threshold"])
	var snapshot := meters.duplicate()
	for cas in b["cascades"]:
		if snapshot[cas["if_meter"]] < th:
			_change_meter(cas["then_meter"], int(cas["change"]), changes)
			lines.append(cas["text"])

	if meters["morale"] < int(b["low_morale_lock_threshold"]):
		flags["noncooperation_day"] = day + 1
		lines.append("민심이 바닥이다. 내일은 주민들이 촌장의 결정을 순순히 따르지 않을 것이다.")

	# 고갈 판정
	var zeros: Array = []
	for m in b["meter_order"]:
		if meters[m] <= 0:
			zeros.append(m)
	for m in zeros:
		crisis_count[m] += 1
		if crisis_count[m] >= 2:
			game_over = true
			if m != "morale":
				collapse = true
			lines.append("%s 다시 바닥났다. 더는 버틸 수 없다." % Korean.josa(GameData.meter_name(m), "이", "가"))
		else:
			pending_crises.append(m)
			lines.append("%s 바닥났다. 내일 아침 위기가 닥칠 것이다." % Korean.josa(GameData.meter_name(m), "이", "가"))
	if zeros.size() >= 2:
		game_over = true
		collapse = true

	if game_over or day >= max_days():
		game_over = true
		ending = evaluate_ending()

	last_night = { "day": day, "temperature": temp, "changes": changes, "lines": lines }
	meters_changed.emit()
	return last_night


func advance_day() -> void:
	day += 1
	meters_changed.emit()


# ---------------------------------------------------------------- 엔딩

func evaluate_ending() -> Dictionary:
	for e in GameData.endings.get("endings", []):
		if check(e.get("if", {})):
			return e
	return {}


func epilogue_lines(e: Dictionary) -> Array:
	var out: Array = []
	var defaults: Dictionary = GameData.endings.get("default_epilogues", {})
	var overrides: Dictionary = e.get("epilogues", {})
	for n in NPC_IDS:
		var set_: Dictionary = overrides.get(n, defaults.get(n, {}))
		var key := "good" if trust.get(n, 0) >= 0 else "bad"
		if set_.has(key):
			out.append({ "npc": n, "text": set_[key] })
	return out


# ---------------------------------------------------------------- 조건식

## 데이터 파일의 조건식을 판정한다. 빈 조건은 참.
## 형식은 docs/data-format.md 참고.
func check(cond: Variant) -> bool:
	if cond == null or typeof(cond) != TYPE_DICTIONARY or cond.is_empty():
		return true
	if cond.has("all"):
		for c in cond["all"]:
			if not check(c):
				return false
		return true
	if cond.has("any"):
		for c in cond["any"]:
			if check(c):
				return true
		return false
	if cond.has("not"):
		return not check(cond["not"])

	var value: Variant
	if cond.has("meter"):
		value = meters.get(cond["meter"], 0)
	elif cond.has("flag"):
		value = flags.get(cond["flag"], null)
	elif cond.has("choice"):
		value = choices.get(cond["choice"], "")
	elif cond.has("trust"):
		value = trust.get(cond["trust"], 0)
	elif cond.has("crisis"):
		value = crisis_count.get(cond["crisis"], 0)
	elif cond.has("var"):
		match String(cond["var"]):
			"day": value = day
			"population": value = population
			"collapse": value = collapse
			_:
				push_warning("알 수 없는 조건 변수: %s" % cond["var"])
				return false
	else:
		push_warning("알 수 없는 조건: %s" % [cond])
		return false
	return _compare(value, cond)


func _compare(value: Variant, cond: Dictionary) -> bool:
	if cond.has("eq") and not _eq(value, cond["eq"]):
		return false
	if cond.has("ne") and _eq(value, cond["ne"]):
		return false
	if cond.has("in") and not cond["in"].has(value):
		return false
	var num := float(value) if (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) else 0.0
	if cond.has("lt") and not num < float(cond["lt"]):
		return false
	if cond.has("lte") and not num <= float(cond["lte"]):
		return false
	if cond.has("gt") and not num > float(cond["gt"]):
		return false
	if cond.has("gte") and not num >= float(cond["gte"]):
		return false
	return true


func _eq(a: Variant, b: Variant) -> bool:
	# JSON 숫자는 float로 들어오므로 숫자끼리는 값으로 비교
	var na := typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT
	var nb := typeof(b) == TYPE_INT or typeof(b) == TYPE_FLOAT
	if na and nb:
		return is_equal_approx(float(a), float(b))
	if typeof(a) != typeof(b):
		return false
	return a == b
