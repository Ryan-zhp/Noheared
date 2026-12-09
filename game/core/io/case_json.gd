@tool
class_name CaseJson
extends RefCounted
## case.json <-> CaseData + 地图场景 的互相转换。
## 运行时与编辑器共用构造器；仅编辑器持久化场景。

const FORMAT := 1
const MOVEMENT_NAMES := {"idle": TrackKey.Movement.IDLE, "walk": TrackKey.Movement.WALK, "run": TrackKey.Movement.RUN}
const KIND_NAMES := {"choice": Question.Kind.CHOICE, "character": Question.Kind.CHARACTER}


## 读取 `<case_dir>/case.json`，生成并保存 `map.tscn` 和 `case.tres`。返回生成的 CaseData。
static func import_dir(case_dir: String) -> CaseData:
	var json_path := case_dir.path_join("case.json")
	var source := CaseSource.new(case_dir)
	var text := source.text("case.json")
	if text == "":
		push_error("读不到 %s" % json_path)
		return null
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("%s 不是合法的 JSON 对象" % json_path)
		return null
	var data: Dictionary = parsed

	var map_path := case_dir.path_join("map.tscn")
	var map := build_map(data.get("map", {}), source)
	var packed := PackedScene.new()
	var err := packed.pack(map)
	map.free()
	if err != OK:
		push_error("打包地图失败：%s" % error_string(err))
		return null
	if FileAccess.file_exists(map_path):
		var previous := ResourceLoader.load(map_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		if not previous:
			push_error("读不到旧地图：%s" % map_path)
			return null
		_keep_node_ids(packed, previous)
	err = ResourceSaver.save(packed, map_path)
	if err != OK:
		push_error("保存地图失败：%s" % error_string(err))
		return null

	var case_data := build_case(data, source)
	case_data.map_scene = ResourceLoader.load(map_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	err = ResourceSaver.save(case_data, case_dir.path_join("case.tres"))
	if err != OK:
		push_error("保存 case.tres 失败：%s" % error_string(err))
		return null
	return case_data


## PackedScene 的 node_ids 和 SceneState 的节点顺序相同。按路径匹配，不能按下标匹配：
## 在房间列表中间插入一个房间，不应改变随后所有房间、门和家具的编号。
static func _keep_node_ids(packed: PackedScene, previous: PackedScene) -> void:
	var old_ids: PackedInt32Array = previous._bundled.node_ids
	var old_state := previous.get_state()
	var by_path := {}
	var used := {}
	for i in old_ids.size():
		if old_ids[i] > 0 and not used.has(old_ids[i]):
			by_path[old_state.get_node_path(i)] = old_ids[i]
			used[old_ids[i]] = true
	var state := packed.get_state()
	var bundle := packed._bundled
	var ids := PackedInt32Array()
	for i in state.get_node_count():
		var path := state.get_node_path(i)
		var id: int = by_path.get(path, 0)
		if id == 0:
			id = maxi(1, path.hash() & 0x7fffffff)
			while used.has(id):
				id = maxi(1, (id + 1) & 0x7fffffff)
			used[id] = true
		ids.append(id)
	bundle.node_ids = ids
	packed._bundled = bundle


static func build_map(m: Dictionary, source: CaseSource = null, summary := false) -> CaseMap:
	var catalog := PropCatalog.new(source, summary)
	var map := CaseMap.new()
	map.name = "CaseMap"
	map.floor_names = PackedStringArray(m.get("floors", ["一层"]))
	map.stair_style = m.get("stair_style", "")
	var stair_texture := catalog.image("stairs", "stairs", map.stair_style)
	map.backdrop = catalog.image("materials/exterior", "exterior", m.get("backdrop", ""))
	var rooms := _group(map, "Rooms")
	var doors := _group(map, "Doors")
	var stairs := _group(map, "Stairs")
	for r: Dictionary in m.get("rooms", []):
		var room := Room.new()
		room.name = _node_name(r.name)
		room.room_name = r.name
		room.floor_index = int(r.get("floor", 0))
		var poly := PackedVector2Array()
		for p: Array in r.polygon:
			poly.append(_vec(p))
		room.polygon = poly
		room.floor_material = r.get("floor_material", "")
		room.floor_texture = catalog.image("materials/floors", "floors", room.floor_material)
		room.wall_material = r.get("wall_material", "")
		room.wall_texture = catalog.image("materials/walls", "walls", room.wall_material)
		room.outdoor = bool(r.get("outdoor", false))
		_attach(rooms, room, map)
	for d: Dictionary in m.get("doors", []):
		var door := Door.new()
		door.name = _node_name(d.get("name", "Door"))
		door.room_a = d.room_a
		door.room_b = d.room_b
		door.position = _vec(d.position)
		door.size = _vec(d.get("size", [24, 10]))
		door.style = d.get("style", "")
		if door.style:
			door.open_texture = catalog.image("doors", "doors", door.style + "_open")
			door.closed_texture = catalog.image("doors", "doors", door.style + "_closed")
		door.open = bool(d.get("open", true))
		_attach(doors, door, map)
	for s: Dictionary in m.get("stairs", []):
		var stair := Stair.new()
		stair.name = _node_name(s.get("name", "Stair"))
		stair.room_a = s.room_a
		stair.room_b = s.room_b
		stair.position = _vec(s.end_a)
		stair.style_texture = stair_texture
		stair.end_b = _vec(s.end_b)
		_attach(stairs, stair, map)
	var props := _group(map, "Props")
	for i in m.get("props", []).size():
		var p: Dictionary = m.props[i]
		var prop := Prop.new()
		prop.name = "%s_%d" % [p.type, i]
		catalog.apply(prop, p.type)
		prop.position = _vec(p.position)
		prop.room_name = p.get("room", "")
		prop.wall = int(p.get("wall", -1))
		prop.snap(map.get_room(prop.room_name))
		prop.flip_h = bool(p.get("flip", false))
		_attach(props, prop, map)
	return map


static func build_case(data: Dictionary, source: CaseSource, with_audio := true) -> CaseData:
	var c := CaseData.new()
	c.id = StringName(data.get("id", source.root.get_file()))
	c.title = data.get("title", "")
	c.description = data.get("description", "")
	c.duration = float(data.get("duration", 60.0))
	c.truth = data.get("truth", "")
	for entry: Dictionary in data.get("truth_beats", []):
		var beat := TruthBeat.new()
		beat.time = float(entry.get("t", -1.0))
		beat.text = entry.get("text", "")
		c.truth_beats.append(beat)
	c.cover = data.get("cover", "")

	for ch: Dictionary in data.get("characters", []):
		var cd := CharacterData.new()
		cd.id = StringName(ch.id)
		cd.description = ch.get("description", "")
		cd.display_name = ch.get("name", "")
		cd.label = ch.get("label", String(ch.id))
		cd.color = Color.from_string(ch.get("color", "#ffffff"), Color.WHITE)
		for k: Dictionary in ch.get("track", []):
			var key := TrackKey.make(
				float(k.t), _vec(k.p), MOVEMENT_NAMES.get(k.get("m", "idle"), TrackKey.Movement.IDLE)
			)
			key.room = StringName(k.get("room", ""))
			cd.track.append(key)
		TrackMath.sort_track(cd.track)
		c.characters.append(cd)

	for l: Dictionary in data.get("voice_lines", []):
		var line := VoiceLine.new()
		line.speaker = StringName(l.speaker)
		line.start = float(l.start)
		line.duration = float(l.get("duration", 1.0))
		line.text = l.get("text", "")
		line.volume_db = float(l.get("volume_db", 0.0))
		line.loudness = float(l.get("loudness", 0.5))
		line.audio_path = l.get("audio", "")
		if with_audio and line.audio_path:
			line.stream = source.audio(line.audio_path)
		c.voice_lines.append(line)
	c.sort_voice_lines()

	for s: Dictionary in data.get("sfx", []):
		var ev := SfxEvent.new()
		ev.time = float(s.time)
		ev.duration = float(s.get("duration", 1.0))
		ev.position = _vec(s.get("position", [0, 0]))
		ev.attach_to = StringName(s.get("attach_to", ""))
		ev.loudness = float(s.get("loudness", 0.5))
		ev.volume_db = float(s.get("volume_db", 0.0))
		ev.label = s.get("label", "")
		if s.get("audio", "") and with_audio:
			ev.stream = source.audio(s.audio)
		c.sfx_events.append(ev)

	for q: Dictionary in data.get("questions", []):
		var question := Question.new()
		question.id = StringName(q.id)
		question.kind = KIND_NAMES.get(q.get("kind", "choice"), Question.Kind.CHOICE)
		question.prompt = q.get("prompt", "")
		question.options = PackedStringArray(q.get("options", []))
		question.answer = q.get("answer", "")
		c.questions.append(question)
	return c


## CaseData（+ 可选地图）导出为 JSON 字典。音频路径相对于 `case_dir`。
static func export_case(c: CaseData, case_dir: String) -> Dictionary:
	var out := {
		"format": FORMAT,
		"id": String(c.id),
		"title": c.title,
		"description": c.description,
		"duration": c.duration,
		"truth": c.truth,
		"cover": c.cover,
		"characters": [],
		"voice_lines": [],
		"sfx": [],
		"questions": [],
	}
	if not c.truth_beats.is_empty():
		var beats := []
		for beat in c.truth_beats:
			beats.append({"t": beat.time, "text": beat.text})
		out["truth_beats"] = beats
	if c.map_scene:
		var map := c.map_scene.instantiate() as CaseMap
		out["map"] = export_map(map)
		map.free()
	var movement_keys := _invert(MOVEMENT_NAMES)
	for ch in c.characters:
		var track := []
		for k in ch.track:
			var kd := {"t": k.time, "p": [k.position.x, k.position.y], "m": movement_keys[k.movement]}
			if k.room != &"":
				kd["room"] = String(k.room)
			track.append(kd)
		out.characters.append(
			{
				"id": String(ch.id),
				"name": ch.display_name,
				"description": ch.description,
				"label": ch.label,
				"color": "#" + ch.color.to_html(false),
				"track": track
			}
		)
	for l in c.voice_lines:
		var ld := {"speaker": String(l.speaker), "start": l.start, "duration": l.duration, "text": l.text}
		if l.loudness != 0.5:
			ld["loudness"] = l.loudness
		if l.volume_db != 0.0:
			ld["volume_db"] = l.volume_db
		if l.stream:
			ld["audio"] = _relative(case_dir, l.stream.resource_path)
		out.voice_lines.append(ld)
	for s in c.sfx_events:
		var sd := {
			"time": s.time,
			"duration": s.duration,
			"position": [s.position.x, s.position.y],
			"loudness": s.loudness,
			"label": s.label,
		}
		if s.attach_to != &"":
			sd["attach_to"] = String(s.attach_to)
		if s.stream:
			sd["audio"] = _relative(case_dir, s.stream.resource_path)
		out.sfx.append(sd)
	var kind_keys := _invert(KIND_NAMES)
	for q in c.questions:
		out.questions.append(
			{
				"id": String(q.id),
				"kind": kind_keys[q.kind],
				"prompt": q.prompt,
				"options": Array(q.options),
				"answer": q.answer
			}
		)
	return out


static func export_map(map: CaseMap) -> Dictionary:
	var m := {"floors": Array(map.floor_names), "rooms": [], "doors": [], "stairs": [], "props": []}
	if map.stair_style:
		m["stair_style"] = map.stair_style
	if map.backdrop:
		m["backdrop"] = PropCatalog.floor_id(map.backdrop)
	for r in map.get_rooms():
		var poly := []
		for p in r.polygon:
			var g := p + r.position
			poly.append([g.x, g.y])
		var room := {"name": r.room_name, "floor": r.floor_index, "polygon": poly}
		if r.floor_material:
			room["floor_material"] = r.floor_material
		if r.wall_material:
			room["wall_material"] = r.wall_material
		if r.outdoor:
			room["outdoor"] = true
		m.rooms.append(room)
	for p in map.get_props():
		var prop := {"type": p.prop_type, "position": [p.position.x, p.position.y], "room": p.room_name}
		if p.wall >= 0:
			prop["wall"] = p.wall
		if p.flip_h:
			prop["flip"] = true
		m.props.append(prop)
	for d in map.get_doors():
		(
			m
			. doors
			. append(
				{
					"name": String(d.name),
					"room_a": d.room_a,
					"room_b": d.room_b,
					"position": [d.position.x, d.position.y],
					"size": [d.size.x, d.size.y],
					"open": d.open,
				}
			)
		)
		if d.style:
			m.doors[-1]["style"] = d.style
	for s in map.get_stairs():
		(
			m
			. stairs
			. append(
				{
					"name": String(s.name),
					"room_a": s.room_a,
					"room_b": s.room_b,
					"end_a": [s.position.x, s.position.y],
					"end_b": [s.end_b.x, s.end_b.y],
				}
			)
		)
	return m


static func write_json(path: String, data: Dictionary) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, " ", false))
	return OK


static func _group(map: CaseMap, group_name: String) -> Node2D:
	var g := Node2D.new()
	g.name = group_name
	map.add_child(g)
	g.owner = map
	return g


static func _attach(parent: Node, child: Node, owner_node: Node) -> void:
	parent.add_child(child, true)
	child.owner = owner_node


static func _vec(a: Variant) -> Vector2:
	if a is Array and a.size() >= 2:
		return Vector2(float(a[0]), float(a[1]))
	return Vector2.ZERO


static func _node_name(s: String) -> String:
	return s.validate_node_name() if s != "" else "Node"


static func _relative(case_dir: String, path: String) -> String:
	var prefix := case_dir.trim_suffix("/") + "/"
	return path.trim_prefix(prefix)


static func _invert(d: Dictionary) -> Dictionary:
	var out := {}
	for k: Variant in d:
		out[d[k]] = k
	return out


## Compare the editable projection, not the source JSON (which also holds author-only fields).
static func export_editor(c: CaseData, dir: String) -> Error:
	var source := CaseSource.new(dir)
	var original: Variant = JSON.parse_string(source.text("case.json"))
	if not original is Dictionary:
		return ERR_PARSE_ERROR
	var previous := build_case(original, source)
	var before := export_case(previous, dir)
	var map := build_map(original.map, source)
	before["map"] = export_map(map)
	map.free()
	var current := export_case(c, dir)
	if before == current:
		return OK
	return write_json(dir.path_join("case.json"), _merge_changes(original, before, current))


static func _merge_changes(original: Variant, before: Variant, current: Variant) -> Variant:
	if before == current:
		return original
	if original is Dictionary and before is Dictionary and current is Dictionary:
		var result: Dictionary = original.duplicate()
		for key: String in before:
			if not current.has(key):
				result.erase(key)
		for key: String in current:
			if not before.has(key) or before[key] != current[key]:
				result[key] = _merge_changes(original.get(key), before.get(key), current[key])
		return result
	if (
		original is Array
		and before is Array
		and current is Array
		and original.size() == before.size()
		and before.size() == current.size()
	):
		var rows := []
		for i in current.size():
			rows.append(_merge_changes(original[i], before[i], current[i]))
		return rows
	return current
