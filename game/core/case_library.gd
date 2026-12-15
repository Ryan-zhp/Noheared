@tool
class_name CaseLibrary
extends RefCounted

const ROOT := "res://cases"
const USER_ROOT := "user://cases"
static var _packs: Array[CasePack] = []
static var _by_id := {}


## 私有目录先于额外目录认领 ID；同一路径只读一次，不把普通子目录当成坏包。
static func scan(user_root := USER_ROOT, extra := "") -> Array[CasePack]:
	var sources: Array[CaseSource] = []
	if not OS.has_feature("external_cases_only"):
		sources.append_array(_sources(ROOT, false))
	sources.append_array(_sources(user_root, false))
	if extra:
		sources.append_array(_sources(extra, true))
	var packs: Array[CasePack] = []
	var claimed := {}
	var seen := {}
	for source in sources:
		var key := source.describe().simplify_path()
		if OS.has_feature("windows"):
			key = key.to_lower()
		if seen.has(key):
			continue
		seen[key] = true
		var pack := CasePack.new(source)
		packs.append(pack)
		var id := pack.summary.id
		if not pack.rejected():
			if id in claimed:
				pack.issues.append("ERROR: 案件 ID 与 %s 重复" % claimed[id].source.describe())
			else:
				claimed[id] = pack
	return packs


static func readable(path: String) -> bool:
	if path.begins_with("content://"):
		return AndroidCaseTree.open(path) != null
	return path.is_absolute_path() and not path.contains("://") and DirAccess.open(path) != null


static func _sources(base: String, extra: bool) -> Array[CaseSource]:
	if base.begins_with("content://"):
		return _documents(base)
	var found: Array[CaseSource] = []
	var dir := DirAccess.open(base)
	if not dir:
		return found
	if extra and dir.file_exists("case.json"):
		found.append(CaseSource.new(base))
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
		found.append(CaseSource.new(base.path_join(entry)))
	return found


static func _documents(base: String) -> Array[CaseSource]:
	var found: Array[CaseSource] = []
	var tree := AndroidCaseTree.open(base)
	if tree:
		if tree.find("case.json"):
			found.append(CaseSource.new(base.path_join(tree.name), tree))
		else:
			var names := tree.children().keys()
			names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
			for name: String in names:
				var doc: AndroidCaseTree = tree.children()[name]
				if (
					(doc.directory and doc.find("case.json"))
					or (not doc.directory and name.get_extension().to_lower() == "zip")
				):
					found.append(CaseSource.new(base.path_join(name), doc))
	return found


static func list_packs(refresh := false) -> Array[CasePack]:
	if refresh or _packs.is_empty():
		_packs = scan(USER_ROOT, AppSettings.current.case_directory())
		_by_id.clear()
		for p in _packs:
			if not p.rejected():
				_by_id[p.summary.id] = p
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
