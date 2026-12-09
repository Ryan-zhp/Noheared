class_name ReelIndex
extends RefCounted
## Pure shelf ordering; internal layer keys are distinct from user-supplied series names.

const COLLECTION := "0"
const UNFILED := "2"
const REJECTED := "3"


static func layer(pack: CasePack) -> String:
	if pack.rejected():
		return REJECTED
	if pack.source.builtin():
		return COLLECTION
	var series := str(pack.json.get("series", "")).strip_edges()
	if series.is_empty():
		series = str(pack.json.get("author", "")).strip_edges()
	return "1" + series if series else UNFILED


static func layers(packs: Array[CasePack], saves: Dictionary, filter: int, sort: int, query: String) -> Dictionary:
	var rows := {}
	for pack in packs:
		var save: SaveGame = saves.get(pack)
		var solved := save != null and save.solved
		if (filter == 1 and solved) or (filter == 2 and not solved):
			continue
		var searchable := "%s %s %s" % [pack.summary.title, pack.json.get("author", ""), pack.json.get("series", "")]
		if not query.strip_edges().is_empty() and searchable.findn(query.strip_edges()) < 0:
			continue
		var key := layer(pack)
		if not rows.has(key):
			rows[key] = []
		rows[key].append(pack)
	rows.sort()
	for row: Array in rows.values():
		row.sort_custom(
			func(a: CasePack, b: CasePack) -> bool:
				if sort == 1 and a.summary.duration != b.summary.duration:
					return a.summary.duration < b.summary.duration
				if sort == 2 and a.summary.characters.size() != b.summary.characters.size():
					return a.summary.characters.size() < b.summary.characters.size()
				return String(a.summary.id).naturalnocasecmp_to(String(b.summary.id)) < 0
		)
	return rows
