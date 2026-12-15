class_name SaveGame
extends RefCounted
## 每个案件一个存档文件：user://saves/<case_id>.json

const DIR := "user://saves"

var case_id: StringName
var time: float = 0.0
var floor_index: int = 0
var listener_position: Vector2 = Vector2.ZERO
var has_listener_position: bool = false
## 角色 id -> 玩家指认的名字
var identities: Dictionary = {}
## 问题 id -> 玩家选择的答案
var answers: Dictionary = {}
var transcript: Dictionary = {}
var annotations: Array[Dictionary] = []
var best_score: float = 0.0
var solved: bool = false
var submissions: int = 0
## 只在首次破案时记录；旧的已结案存档没有历史次数，保留未评级状态。
var grade: String = ""


func add_annotation(t: float, raw: String) -> bool:
	var text := raw.strip_edges().left(120)
	if text.is_empty() or not is_finite(t) or t < 0:
		return false
	annotations.append({"time": t, "text": text})
	return true


func edit_annotation(index: int, raw: String) -> bool:
	var text := raw.strip_edges().left(120)
	if index < 0 or index >= annotations.size() or text.is_empty():
		return false
	annotations[index].text = text
	return true


func delete_annotation(index: int) -> bool:
	if index < 0 or index >= annotations.size():
		return false
	annotations.remove_at(index)
	return true


func record_submission(result: Scoring.Result) -> void:
	submissions += 1
	best_score = maxf(best_score, result.score())
	if result.solved() and not solved:
		solved = true
		grade = "S" if submissions == 1 else ("A" if submissions <= 3 else "B")


func grade_label() -> String:
	return grade if grade != "" else tr("UNGRADED")


static func path_for(id: StringName) -> String:
	return "%s/%s.json" % [DIR, id]


## 旧版项目名决定旧存档目录。只在新目录还没有 JSON 存档时迁移一次。
static func migrate_legacy_saves(new_dir: String = "", old_dir: String = "") -> int:
	var target_dir := new_dir
	if target_dir.is_empty():
		target_dir = ProjectSettings.globalize_path(DIR)
	var source_dir := old_dir
	if source_dir.is_empty():
		var current_data := ProjectSettings.globalize_path("user://").trim_suffix("/")
		source_dir = current_data.get_base_dir().path_join("疑案追声").path_join("saves")
	var marker := target_dir.get_base_dir().path_join(".legacy_saves_migrated")
	if FileAccess.file_exists(marker):
		return 0
	if not _json_files(target_dir).is_empty():
		_write_migration_marker(marker)
		return 0
	var old_files := _json_files(source_dir)
	if old_files.is_empty():
		return 0
	var dir_error := DirAccess.make_dir_recursive_absolute(target_dir)
	if dir_error != OK:
		push_warning("无法创建新存档目录 %s（错误 %d）" % [target_dir, dir_error])
		return 0
	var copied := 0
	var failed := false
	for file: String in old_files:
		var copy_error := DirAccess.copy_absolute(source_dir.path_join(file), target_dir.path_join(file))
		if copy_error == OK:
			copied += 1
		else:
			failed = true
			push_warning("无法迁移旧存档 %s（错误 %d）" % [file, copy_error])
	if not failed:
		_write_migration_marker(marker)
	return copied


static func _json_files(dir_path: String) -> PackedStringArray:
	var files := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir_path):
		return files
	for file: String in DirAccess.get_files_at(dir_path):
		if file.get_extension().to_lower() == "json":
			files.append(file)
	return files


static func _write_migration_marker(path: String) -> void:
	var dir_error := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if dir_error != OK:
		push_warning("无法创建存档迁移标记目录（错误 %d）" % dir_error)
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("无法写入存档迁移标记（错误 %d）" % FileAccess.get_open_error())
		return
	file.close()


## 冷启动只读本地存档，等玩家点继续后再确认外部案件是否仍然可用。
static func has_local_save(dir: String = DIR) -> bool:
	var ids := PackedStringArray()
	for file in _json_files(dir):
		ids.append(file.get_basename())
	return not latest_case_id(ids, dir).is_empty()


## 只检查可进入案件的存档；跳过损坏文件，时间相同时保持档案顺序。
static func latest_case_id(ids: PackedStringArray, dir: String = DIR) -> String:
	var latest := ""
	var timestamp := -1
	for id in ids:
		var file := dir.path_join(id + ".json")
		if not FileAccess.file_exists(file):
			continue
		var modified := FileAccess.get_modified_time(file)
		if modified <= timestamp:
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(file)) == OK and json.data is Dictionary:
			timestamp = modified
			latest = id
	return latest


static func load_for(id: StringName) -> SaveGame:
	var save := SaveGame.new()
	save.case_id = id
	var path := path_for(id)
	if not FileAccess.file_exists(path):
		return save
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		save.from_dict(parsed)
	return save


func write() -> Error:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(path_for(case_id), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict(), "\t"))
	return OK


func to_dict() -> Dictionary:
	var d := {
		"time": time,
		"floor": floor_index,
		"identities": identities,
		"answers": answers,
		"transcript": transcript,
		"annotations": annotations,
		"best_score": best_score,
		"solved": solved,
		"submissions": submissions,
		"grade": grade,
	}
	if has_listener_position:
		d["listener"] = [listener_position.x, listener_position.y]
	return d


func from_dict(d: Dictionary) -> void:
	time = float(d.get("time", 0.0))
	floor_index = int(d.get("floor", 0))
	identities = d.get("identities", {})
	answers = d.get("answers", {})
	transcript = d.get("transcript", {})
	annotations.clear()
	var notes: Variant = d.get("annotations", [])
	if notes is Array:
		for note: Variant in notes:
			if (
				note is Dictionary
				and (note.get("time") is float or note.get("time") is int)
				and note.get("text") is String
			):
				add_annotation(note.time, note.text)
	best_score = float(d.get("best_score", 0.0))
	submissions = maxi(0, int(d.get("submissions", 0)))
	grade = d.get("grade", "")
	solved = bool(d.get("solved", false))
	var l: Variant = d.get("listener")
	if l is Array and l.size() == 2:
		listener_position = Vector2(l[0], l[1])
		has_listener_position = true
