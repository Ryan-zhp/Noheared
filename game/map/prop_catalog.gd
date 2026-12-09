@tool
class_name PropCatalog
extends RefCounted
## A pack-local view; overrides never change the shared furniture catalogue.

var source: CaseSource
var entries: Dictionary
var shared := CaseSource.new("res://art")
var metadata_only := false


func _init(pack_source: CaseSource = null, summary := false) -> void:
	source = pack_source
	metadata_only = summary
	entries = JSON.parse_string(shared.text("props/catalog.json"))
	if source and source.exists("props/catalog.json"):
		var parser := JSON.new()
		if parser.parse(source.text("props/catalog.json")) != OK or not parser.data is Dictionary:
			source.report("ERROR: 家具目录 JSON 解析失败")
			return
		for id: String in parser.data:
			var row: Variant = parser.data[id]
			if (
				not CaseSource.safe_id(id)
				or PackSchema.check(row, {"!size": "vec", "block": "bool", "rug": "bool", "mount": "text"})
			):
				source.report("ERROR: 家具目录条目不合法：" + id)
			else:
				entries[id] = row


func image(local: String, fallback: String, id: String) -> Texture2D:
	if id.is_empty():
		return null
	for pair in [[source, local], [shared, fallback]]:
		var reader: CaseSource = pair[0]
		if reader:
			for ext in [".jpg", ".png"]:
				var rel: String = pair[1] + "/" + id + ext
				if reader.exists(rel):
					return null if metadata_only else reader.texture(rel)
	if source:
		source.report("WARN: 找不到材质 / 家具 / 样式 " + id)
	return null


func apply(prop: Prop, id: String) -> void:
	prop.prop_type = id
	var e: Dictionary = entries.get(id, {})
	if e.is_empty():
		if source:
			source.report("WARN: 找不到家具 " + id)
		return
	prop.texture = image("props", "props", id)
	prop.size = Vector2(e.size[0], e.size[1])
	prop.wall_mount = e.get("mount", "") == "wall"
	prop.blocks = bool(e.get("block", not prop.wall_mount))
	prop.rug = bool(e.get("rug", false))


static func floor_id(texture: Texture2D) -> String:
	return texture.resource_path.get_file().get_basename() if texture else ""
