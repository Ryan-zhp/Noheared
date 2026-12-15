@tool
class_name CaseLibrary
extends RefCounted

const ROOT := "res://cases"
const USER_ROOT := "user://cases"
static var _packs: Array[CasePack] = []
static var _by_id := {}
static var _published := false
static var _folder := ""


## 只收集位置。打开 ZIP、读取摘要与校验都留到对应条目的处理步骤。
class Entry:
	var path: String
	var document: AndroidCaseTree

	func _init(location: String, doc: AndroidCaseTree = null) -> void:
		path = location
		document = doc


## 同步导入与档案室分步扫描共用顺序及冲突规则；完成之前不改当前馆藏。
class Scan:
	var entries: Array[Entry] = []
	var packs: Array[CasePack] = []
	var _claimed := {}

	func step() -> void:
		var entry := entries[packs.size()]
		var pack := CasePack.new(CaseSource.new(entry.path, entry.document))
		packs.append(pack)
		var id := pack.summary.id
		if not pack.rejected():
			if id in _claimed:
				pack.issues.append("ERROR: 案件 ID 与 %s 重复" % _claimed[id].source.describe())
			else:
				_claimed[id] = pack


static func begin_scan(user_root := USER_ROOT, extra := "") -> Scan:
	var sources: Array[Entry] = []
	if not OS.has_feature("external_cases_only"):
		sources.append_array(_sources(ROOT, false))
	sources.append_array(_sources(user_root, false))
	if extra:
		sources.append_array(_sources(extra, true))
	var job := Scan.new()
	var seen := {}
	for entry in sources:
		var key := entry.path if entry.document else ProjectSettings.globalize_path(entry.path).simplify_path()
		if OS.has_feature("windows"):
			key = key.to_lower()
		if not seen.has(key):
			seen[key] = true
			job.entries.append(entry)
	return job


static func scan(user_root := USER_ROOT, extra := "") -> Array[CasePack]:
	var job := begin_scan(user_root, extra)
	for entry in job.entries:
		job.step()
	return job.packs


static func readable(path: String) -> bool:
	if path.begins_with("content://"):
		return AndroidCaseTree.open(path) != null
	return path.is_absolute_path() and not path.contains("://") and DirAccess.open(path) != null


static func _sources(base: String, extra: bool) -> Array[Entry]:
	if base.begins_with("content://"):
		return _documents(base)
	var found: Array[Entry] = []
	var dir := DirAccess.open(base)
	if not dir:
		return found
	if extra and dir.file_exists("case.json"):
		found.append(Entry.new(base))
		return found
	var names := Array(dir.get_directories())
	if extra:
		names = names.filter(
			func(n: String) -> bool: return not dir.is_link(n) and dir.file_exists(n.path_join("case.json"))
		)
	if base != ROOT:
		for file in dir.get_files():
			if file.get_extension().to_lower() == "zip":
				names.append(file)
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	for entry: String in names:
		found.append(Entry.new(base.path_join(entry)))
	return found


static func _documents(base: String) -> Array[Entry]:
	var found: Array[Entry] = []
	var tree := AndroidCaseTree.open(base)
	if tree:
		if tree.find("case.json"):
			found.append(Entry.new(base.path_join(tree.name), tree))
		else:
			var names := tree.children().keys()
			names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
			for name: String in names:
				var doc: AndroidCaseTree = tree.children()[name]
				if (
					(doc.directory and doc.find("case.json"))
					or (not doc.directory and name.get_extension().to_lower() == "zip")
				):
					found.append(Entry.new(base.path_join(name), doc))
	return found


static func ready_for_shelf() -> bool:
	var path := AppSettings.current.case_directory()
	if _published and _folder == path:
		return true
	if not OS.has_feature("android") and path.is_empty():
		list_packs(true)
		return true
	if OS.has_feature("android"):
		var cached: Variant = ShelfCache.restore(path)
		if cached != null:
			publish(cached)
			return true
	return false


static func publish(packs: Array[CasePack]) -> void:
	_published = true
	_folder = AppSettings.current.case_directory()
	_packs = packs
	_by_id.clear()
	for p in _packs:
		if not p.rejected():
			_by_id[p.summary.id] = p


static func replace_pack(old: CasePack, live: CasePack) -> void:
	var index := _packs.find(old)
	if index >= 0:
		_packs[index] = live
		_by_id[live.summary.id] = live


static func list_packs(refresh := false) -> Array[CasePack]:
	if refresh or not _published:
		publish(scan(USER_ROOT, AppSettings.current.case_directory()))
	return _packs


static func by_id(id: StringName) -> CasePack:
	list_packs()
	return _by_id.get(id)


static func poster(id: StringName) -> Texture2D:
	return by_id(id).art("poster") if by_id(id) else null


static func screen(id: StringName) -> Texture2D:
	return by_id(id).art("screen") if by_id(id) else null


static func portrait(id: StringName, person: StringName) -> Texture2D:
	return by_id(id).art("portraits/" + String(person)) if by_id(id) else null


static func portrait_for_name(data: CaseData, display_name: String) -> Texture2D:
	for c in data.characters:
		if c.display_name == display_name:
			return portrait(data.id, c.id)
	return null


static func folder_label(path: String) -> String:
	if path.begins_with("content://"):
		return path.get_file().uri_decode()
	return path
