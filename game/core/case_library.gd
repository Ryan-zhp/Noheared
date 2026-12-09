@tool
class_name CaseLibrary
extends RefCounted

const ROOT := "res://cases"
const USER_ROOT := "user://cases"
static var _packs: Array[CasePack] = []
static var _by_id := {}


static func scan(user_root := USER_ROOT) -> Array[CasePack]:
	var packs: Array[CasePack] = []
	var claimed := {}
	for base: String in [ROOT, user_root]:
		var dir := DirAccess.open(base)
		if not dir:
			continue
		var names := Array(dir.get_directories())
		if base == user_root:
			for file in dir.get_files():
				if file.get_extension().to_lower() == "zip":
					names.append(file)
		names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
		for name: String in names:
			var pack := CasePack.new(CaseSource.new(base.path_join(name)))
			packs.append(pack)
			var id := pack.summary.id
			if not pack.rejected():
				if id in claimed:
					pack.issues.append("ERROR: 案件 ID 与 %s 重复" % claimed[id].source.describe())
				else:
					claimed[id] = pack
	return packs


static func list_packs(refresh := false) -> Array[CasePack]:
	if refresh or _packs.is_empty():
		_packs = scan()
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
