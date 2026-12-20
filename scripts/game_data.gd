extends Node
## res://data/ 의 JSON 파일을 읽어 두는 오토로드.
## 사건·대사·엔딩·밸런스 수치는 전부 데이터 파일에서 고친다. 코드 수정은 필요 없다.

const DATA_DIR := "res://data/"

var balance: Dictionary = {}
var npcs: Dictionary = {}
var reports: Dictionary = {}
var events: Array = []
var crises_by_id: Dictionary = {}
var endings: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	balance = _load_json("balance.json")
	npcs = _load_json("npcs.json")
	reports = _load_json("reports.json")
	var ev: Dictionary = _load_json("events.json")
	events = ev.get("events", [])
	crises_by_id.clear()
	for c in ev.get("crises", []):
		crises_by_id[c["id"]] = c
	endings = _load_json("endings.json")


func events_for_day(day: int) -> Array:
	var out: Array = []
	for e in events:
		if int(e.get("day", 0)) == day:
			out.append(e)
	return out


func crisis_for_meter(meter: String) -> Dictionary:
	var id: String = balance["crisis_events"].get(meter, "")
	return crises_by_id.get(id, {})


func meter_name(meter: String) -> String:
	return balance["meters"][meter]["name"]


func npc_name(npc_id: String) -> String:
	return npcs.get(npc_id, {}).get("name", npc_id)


func _load_json(file: String) -> Dictionary:
	var path := DATA_DIR + file
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("데이터 파일을 읽지 못했습니다: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("JSON 형식 오류: %s" % path)
		return {}
	return parsed
