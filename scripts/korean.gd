class_name Korean
extends RefCounted
## 한국어 조사 처리. "윤연구원이(가)" 대신 "윤연구원이" / "오매니저가".


## word 마지막 글자에 받침이 있으면 with_final, 없으면 without_final을 붙인다.
static func josa(word: String, with_final: String, without_final: String) -> String:
	if word.is_empty():
		return word
	var c := word.unicode_at(word.length() - 1)
	if c >= 0xAC00 and c <= 0xD7A3:
		return word + (with_final if (c - 0xAC00) % 28 != 0 else without_final)
	return word + with_final
