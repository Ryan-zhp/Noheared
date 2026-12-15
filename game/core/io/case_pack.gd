@tool
class_name CasePack
extends RefCounted

var source: CaseSource
var json: Dictionary
var summary: CaseData
var issues := PackedStringArray()
var _deferred := false
var _art := {}


func _init(reader: CaseSource, cached := false) -> void:
	_deferred = cached
	source = reader
	summary = CaseData.new()
	summary.title = source.root.get_file()
	if not cached and source.issues.is_empty():
		_inspect()
	issues.append_array(source.issues)


func _inspect() -> void:
	var parser := JSON.new()
	if parser.parse(source.text("case.json")) != OK or not parser.data is Dictionary:
		issues.append("ERROR: case.json 缺失或 JSON 解析失败")
		return
	json = parser.data
	var reason := PackSchema.check(json, PackSchema.CASE)
	if reason:
		issues.append("ERROR: " + reason)
		return
	if json.get("format", 1) > CaseJson.FORMAT:
		issues.append("ERROR: format 太新，需要更新游戏")
		return
	for room: Dictionary in json.map.get("rooms", []):
		if room.polygon.size() < 3:
			issues.append("ERROR: 房间轮廓至少需要三个点")
			return
	summary = CaseJson.build_case(json, source, false)
	var map := CaseJson.build_map(json.map, source, true)
	if map.get_rooms().is_empty():
		issues.append("ERROR: 地图没有房间")
	issues.append_array(CaseValidator.validate(summary, map, source))
	map.free()
	for s: Dictionary in json.get("sfx", []):
		if s.get("audio", "") and not source.exists(s.audio):
			issues.append("WARN: 找不到音效 " + str(s.audio))
	for key in ["poster", "screen"]:
		if not art_path(key):
			issues.append("WARN: 找不到" + ("海报" if key == "poster" else "幕布"))
	for ch in summary.characters:
		if not art_path("portraits/" + String(ch.id)):
			issues.append("WARN: 找不到头像 " + String(ch.id))


func rejected() -> bool:
	return Array(issues).any(func(s: String) -> bool: return s.begins_with("ERROR"))


func build_case() -> CaseData:
	return CaseJson.build_case(json, source)


func build_map() -> CaseMap:
	return CaseJson.build_map(json.map, source)


func art_path(key: String) -> String:
	for ext in [".jpg", ".png"]:
		var path: String = "art/" + key + ext
		if source.exists(path):
			return path
	return ""


## 缓存只用于陈列；按需重新取得授权目录中的这一份原件，不枚举所有案件包。
func reopen() -> CaseSource:
	var path := source.root
	if not path.begins_with("content://"):
		return CaseSource.new(path)
	var tree := AndroidCaseTree.open(AppSettings.current.case_directory())
	if not tree:
		return null
	var doc := tree if tree.name == path.get_file() and tree.find("case.json") else tree.find(path.get_file())
	return CaseSource.new(path, doc) if doc else null


func art(key: String) -> Texture2D:
	if _deferred and not _art.has(key):
		var reader := reopen()
		if not reader:
			return null
		source = reader
		_deferred = false
	if not _art.has(key):
		var path := art_path(key)
		_art[key] = source.texture(path) if path else null
	return _art[key]
