@tool
class_name PackSchema
extends RefCounted
## Check JSON types before passing untrusted data to the typed scene builders.

const KEY := {"!t": "number", "!p": "vec", "m": "text", "room": "text"}
const CHARACTER := {
	"!id": "id", "name": "text", "label": "text", "description": "text", "color": "text", "track": [KEY]
}
const LINE := {
	"!speaker": "id",
	"!start": "number",
	"duration": "number",
	"volume_db": "number",
	"loudness": "number",
	"text": "text",
	"audio": "path"
}
const SFX := {
	"!time": "number",
	"position": "vec",
	"duration": "number",
	"volume_db": "number",
	"loudness": "number",
	"attach_to": "text",
	"label": "text",
	"audio": "path"
}
const ROOM := {
	"!name": "text",
	"!polygon": ["vec"],
	"floor": "number",
	"floor_material": "optional_id",
	"wall_material": "optional_id",
	"outdoor": "bool"
}
const DOOR := {
	"name": "text",
	"!room_a": "text",
	"!room_b": "text",
	"!position": "vec",
	"size": "vec",
	"open": "bool",
	"style": "optional_id"
}
const STAIR := {"name": "text", "!room_a": "text", "!room_b": "text", "!end_a": "vec", "!end_b": "vec"}
const PROP := {"!type": "id", "!position": "vec", "room": "text", "flip": "bool", "wall": "number"}
const MAP := {
	"floors": ["text"],
	"backdrop": "optional_id",
	"rooms": [ROOM],
	"doors": [DOOR],
	"stairs": [STAIR],
	"props": [PROP],
	"stair_style": "optional_id"
}
const CASE := {
	"!id": "id",
	"format": "number",
	"title": "text",
	"author": "text",
	"series": "text",
	"version": "text",
	"cover": "optional_id",
	"description": "text",
	"truth": "text",
	"duration": "number",
	"!map": MAP,
	"truth_beats": [{"t": "number", "text": "text"}],
	"characters": [CHARACTER],
	"voice_lines": [LINE],
	"sfx": [SFX],
	"questions": [{"!id": "id", "prompt": "text", "kind": "text", "options": ["text"], "answer": "text"}]
}


static func check(value: Variant, rule: Variant, path: String = "case.json") -> String:
	if rule is Dictionary and value is Dictionary:
		for field: String in rule:
			var key := field.trim_prefix("!")
			if key in value:
				var reason := check(value[key], rule[field], path + "." + key)
				if reason:
					return reason
			elif field.begins_with("!"):
				return "缺少字段：" + path + "." + key
		return ""
	if rule is Array and value is Array:
		for i in value.size():
			var reason := check(value[i], rule[0], "%s[%d]" % [path, i])
			if reason:
				return reason
		return ""
	if rule is String and _matches(value, rule):
		return ""
	return ("路径不合法：" if rule in ["id", "optional_id", "path"] else "字段格式不正确：") + path


static func _matches(value: Variant, rule: String) -> bool:
	match rule:
		"number":
			return (value is int or value is float) and is_finite(value)
		"vec":
			return (
				value is Array and value.size() == 2 and _matches(value[0], "number") and _matches(value[1], "number")
			)
		"bool":
			return value is bool
		"text":
			return value is String
		"id", "optional_id":
			return value is String and (CaseSource.safe_id(value) or (rule == "optional_id" and not value))
		_:
			return value is String and (value.is_empty() or (CaseSource.safe_path(value) and value.ends_with(".ogg")))
