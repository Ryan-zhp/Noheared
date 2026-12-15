extends "stage.gd"
## 案件包投影：仅使用地图已经解析的几何和资源。可行走范围和音场仍归 CaseMap。

## 保留外墙、门线和边缘人物的余量，避免图纸与取景框重复留白。
const PLAN_MARGIN := 20.
const NIGHT := preload("floor_negative.gdshader")
const STEEL := Color("637873")
const SLATE := Color("112127")
var _sheets: Dictionary[Room,Polygon2D] = {}
var _lines := Node2D.new()
var _paper := Rect2()
var _fade: Tween
var _pixels := 1.


func setup(session: Game) -> void:
	game = session
	fixtures.free()
	survey.free()
	elevation = 75.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	for room in game.map.get_rooms():
		var mask := Polygon2D.new()
		mask.polygon = room.polygon
		mask.position = room.position
		var mat := ShaderMaterial.new()
		mat.shader = NIGHT
		var rect := room.get_bounds()
		mat.set_shader_parameter("origin", rect.position - room.position)
		mat.set_shader_parameter("span", rect.size)
		mask.material = mat
		_sheets[room] = mask
		add_child(mask)
	_lines.draw.connect(_architecture)
	add_child(_lines)
	cast.game = game
	add_child(cast)
	game.listener.moved.connect(_develop)
	game.map.floor_changed.connect(_floor)
	AppSettings.current.changed.connect(_grain)
	_grain()
	_floor(game.map.current_floor)
	_develop(game.listener.room, false)


func paper() -> Rect2:
	return _paper


func _floor(index: int) -> void:
	bounds = game.map.get_bounds(index)
	if not bounds.has_area():
		bounds = game.map.get_bounds()
	for room: Room in _sheets:
		_sheets[room].visible = room.floor_index == index
	_project()


func _project() -> void:
	scale.y = sin(deg_to_rad(elevation))
	cast.rise = 1. / tan(deg_to_rad(elevation))
	_paper = Rect2(bounds.position * scale, bounds.size * scale).grow(PLAN_MARGIN)
	queue_redraw()
	_lines.queue_redraw()


func set_zoom(z: float) -> void:
	if absf(_pixels - z) > .005:
		_pixels = z
		_lines.queue_redraw()


func set_graphic(enabled: bool) -> void:
	graphic = enabled
	cast.graphic = enabled


func _grain() -> void:
	for sheet: Polygon2D in _sheets.values():
		sheet.material.set_shader_parameter(
			"grain", AppSettings.current.config.get_value("settings", "film_grain", true)
		)


func _develop(current: Room, animate := true) -> void:
	if _fade:
		_fade.kill()
	if animate:
		_fade = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for room: Room in _sheets:
		var sheet := _sheets[room]
		var target := 0. if current == room else 1.
		if animate:
			_fade.tween_property(sheet, "modulate:a", target, .3)
		else:
			sheet.modulate.a = target
		# 暖光只从当前房间相连的敞开门洞泄出，方向来自门的真实轴线。
		var direction := Vector2.ZERO
		var mouth := Vector2.ZERO
		var width := 1.
		for door in game.map.get_doors():
			if not current or not door.open:
				continue
			if door.room_a == current.room_name and door.room_b == room.room_name:
				direction = door.axis
				mouth = door.end_b
			elif door.room_b == current.room_name and door.room_a == room.room_name:
				direction = -door.axis
				mouth = door.end_a
			else:
				continue
			width = door.half_width
			break
		sheet.material.set_shader_parameter("mouth", mouth - room.position)
		sheet.material.set_shader_parameter("axis", direction)
		sheet.material.set_shader_parameter("half_width", width)
	_lines.queue_redraw()


func _draw() -> void:
	draw_rect(bounds.grow(3000.), Color("10191c"))
	for room in game.map.get_rooms():
		if room.floor_index != game.map.current_floor or room.polygon.size() < 3:
			continue
		draw_set_transform(room.position)
		var p := room.polygon
		draw_colored_polygon(p, Color("938675"))
		if room.floor_texture:
			var uv := PackedVector2Array()
			for vertex in p:
				uv.append(vertex / MapStyle.FLOOR_TILE)
			draw_colored_polygon(p, Color(1., .96, .87, .8), uv, room.floor_texture)
		draw_colored_polygon(p, Color(.49, .42, .31, .23))
	draw_set_transform(Vector2.ZERO)
	for item in game.map.get_props():
		if item.floor_index != game.map.current_floor or not item.texture:
			continue
		var rect := item.rect()
		for i in range(4, 0, -1):
			var shadow := rect.grow(i * .9)
			shadow.position += Vector2(1., 2.) * i
			draw_texture_rect(item.texture, shadow, false, Color(0, 0, 0, .17))
		if item.flip_h:
			rect.size.x *= -1.
		draw_texture_rect(item.texture, rect, false, Color("f7e4c7"))


func _architecture() -> void:
	for room in game.map.get_rooms():
		if room.floor_index != game.map.current_floor or room.polygon.size() < 3:
			continue
		var line := room.polygon.duplicate()
		line.append(line[0])
		_lines.draw_set_transform(room.position)
		var w := 5. if room.outdoor else 11.
		_lines.draw_polyline(line, Color("091015"), w + 4., true)
		_lines.draw_polyline(line, STEEL, w, true)
		_lines.draw_polyline(line, Color("293334"), w - 2., true)
		_lines.draw_set_transform(Vector2.ZERO)
		_label(room)
	for door in game.map.get_doors():
		if door.floor_index == game.map.current_floor:
			_door(door)
	for stair in game.map.get_stairs():
		if stair.floor_a == game.map.current_floor:
			_stairs(stair.position, stair.floor_b)
		if stair.floor_b == game.map.current_floor:
			_stairs(stair.end_b, stair.floor_a)


func _door(door: Door) -> void:
	var a := door.end_a - door.axis * 7.
	var b := door.end_b + door.axis * 7.
	var w := door.half_width
	var side := door.axis.orthogonal() * w
	_lines.draw_line(a, b, Color("383d39") if door.open else SLATE, w * 2.)
	for offset: Vector2 in [side, -side]:
		_lines.draw_line(a + offset, b + offset, EDGE, 1.6, true)
		_lines.draw_circle(a + offset, 2., IVORY)
	if door.open:
		var start := (-side).angle()
		_lines.draw_arc(a + side, w * 1.75, start, start + PI * .5, 24, Color(IVORY, .57), .85, true)
	else:
		_lines.draw_line(door.position - side, door.position + side, EDGE, 3.)


func _stairs(at: Vector2, dest: int) -> void:
	var box := Rect2(at - Vector2(17, 11), Vector2(34, 22))
	_lines.draw_rect(box, SLATE)
	_lines.draw_rect(box, IVORY, false, 1.)
	for i in 5:
		var p := box.position + Vector2(3 + i * 3, 17 - i * 3)
		_lines.draw_line(p, p + Vector2(5, 0), IVORY, 2.)
	var sign_y := -1. if dest > game.map.current_floor else 1.
	var tip := at + Vector2(8, sign_y * 6)
	_lines.draw_line(tip, tip - Vector2(0, sign_y * 12), IVORY, 2.)
	for dx: float in [-4., 4.]:
		_lines.draw_line(tip, tip + Vector2(dx, -sign_y * 5.), IVORY, 2.)


func _label(room: Room) -> void:
	var area := room.get_bounds()
	var font := UiTheme.serif_font()
	var px := clampi(roundi(19. / _pixels), 11, 30)
	var text := room.room_name
	var limit := maxf(40., area.size.x - 22.)
	while text.length() > 2 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > limit - 12:
		text = text.left(-2) + "…"
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 12.
	var at := area.position + Vector2(9, 9)
	if not room.contains_point(at + Vector2(width * .5, px * .6)):
		at = room.clamp_point(room.get_center()) - Vector2(width * .5, px * .6)
	var box := Rect2(at, Vector2(width, px * 1.45))
	for stair in game.map.get_stairs():
		if not room.room_name in [stair.room_a, stair.room_b]:
			continue
		var location := stair.position if room.room_name == stair.room_a else stair.end_b
		if box.grow(16.).has_point(location):
			var alternative := Vector2(area.end.x - width - 10, at.y)
			if room.contains_point(alternative + box.size * .5):
				at = alternative
				box.position = at
	_lines.draw_rect(box, Color("0e181deb"))
	var here := room == game.listener.room
	_lines.draw_rect(Rect2(at, Vector2(2., box.size.y)), Color("ff7556") if here else STEEL)
	_lines.draw_string(
		font, at + Vector2(6, px * 1.07), text, HORIZONTAL_ALIGNMENT_LEFT, width, px, IVORY if here else Color("cad3c8")
	)
