class_name ShelfCache
extends RefCounted
## Android 冷启动只还原卷标、简介和海报。索引不含可执行对象，也不作为进入调查的凭证。

const PATH := "user://shelf-v1.dat"
const LIMIT := 32 * 1024 * 1024


static func save(packs: Array[CasePack], folder: String, path := PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var rows := []
	var size := 0
	for pack in packs:
		var data := pack.summary
		var info := {
			"id": String(data.id),
			"title": data.title,
			"description": data.description,
			"duration": data.duration,
			"cover": data.cover,
			"characters": []
		}
		for field in ["author", "series", "version"]:
			info[field] = str(pack.json.get(field, ""))
		for c in data.characters:
			info.characters.append({"id": String(c.id), "name": c.display_name, "description": c.description})
		var poster := "" if pack.rejected() else pack.art_path("poster")
		var image := pack.source.read_bytes(poster) if poster else PackedByteArray()
		size += image.size()
		if size > LIMIT:
			return
		rows.append([pack.source.root, info, pack.issues, poster, image])
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_var([folder, rows], false)


static func restore(folder: String, path := PATH) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > LIMIT or file.get_length() < 4:
		return null
	if file.get_32() != file.get_length() - 4:
		return null
	file.seek(0)
	var value: Variant = file.get_var(false)
	if not value is Array or value.size() != 2 or value[0] != folder or not value[1] is Array:
		return null
	var packs: Array[CasePack] = []
	for row: Variant in value[1]:
		if not row is Array or row.size() != 5 or not row[0] is String or not row[1] is Dictionary:
			return null
		if not row[2] is PackedStringArray or not row[3] is String or not row[4] is PackedByteArray:
			return null
		var root: String = row[0]
		if not CaseSource.safe_id(root.get_file()) or root.get_base_dir() not in [CaseLibrary.USER_ROOT, folder]:
			return null
		var info: Dictionary = row[1]
		var schema := PackSchema.CASE.duplicate()
		schema.erase("!map")
		schema.erase("!id")
		schema["!id"] = "optional_id"
		if PackSchema.check(info, schema) or (not info.id and row[2].is_empty()):
			return null
		var pack := CasePack.new(CaseSource.new(root, null, true), true)
		pack.json = row[1]
		pack.summary = CaseJson.build_case(pack.json, pack.source, false)
		pack.issues = row[2]
		pack._art["poster"] = CaseSource.decode_texture(row[3], row[4]) if row[3] else null
		if not pack.rejected() and not pack.summary.id:
			return null
		packs.append(pack)
	return packs
