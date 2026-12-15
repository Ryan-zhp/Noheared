extends Node2D
## 教学案专用的双机位 正交投影。局部坐标始终等于原地图的地面坐标。

const EMULSION := preload("emulsion.gdshader")
const INK := Color("10131c")
const EDGE := Color("897e6e")
const IVORY := Color("ffe7bc")
const PAPER := Rect2(-48., -11., 976., 366.)
const HEIGHTS := {"desk": 28., "map_table": 26., "filing_cabinet": 48., "crates": 18., "drawers": 24., "bench": 14.}

var game: Game
var bounds := Rect2()
var cast := preload("players.gd").new()
var graphic := false
var survey := preload("survey.gd").new()
var elevation := 55.0
var masked := true
var fixtures := preload("fixtures.gd").new()
var _prints: Dictionary[Room, Array] = {}
var _exposure: Tween
var _sprites: Dictionary[Prop, Sprite2D] = {}


func paper() -> Rect2:
	return PAPER


func set_zoom(_z: float) -> void:
	pass


func setup(session: Game) -> void:
	game = session
	for room in game.map.get_rooms():
		var area := room.get_bounds()
		bounds = bounds.merge(area) if bounds.has_area() else area
		_prints[room] = []
		_print(room, room.floor_texture, area, false)
	for item in game.map.get_props():
		if item.prop_type == "map_table":
			continue
		var sprite := _print(game.map.get_room(item.room_name), item.texture, item.rect(), true)
		sprite.flip_h = item.flip_h
		_sprites[item] = sprite
	fixtures.game = game
	add_child(fixtures)
	add_child(survey)
	survey.setup(game)
	cast.game = game
	add_child(cast)
	game.listener.moved.connect(_relight)
	AppSettings.current.changed.connect(_grain)
	_grain()
	_relight(game.listener.room, false)
	_project()


func toggle_mask() -> void:
	masked = not masked
	cast.masked = masked
	for plate: Node2D in survey.masks.values():
		plate.visible = masked


func toggle_view() -> void:
	elevation = 75. if elevation == 55. else 55.
	_project()


func set_graphic(enabled: bool) -> void:
	graphic = enabled
	fixtures.graphic = enabled
	cast.graphic = enabled
	for room: Room in _prints:
		for mat: ShaderMaterial in _prints[room]:
			mat.set_shader_parameter("graphic", enabled)
	queue_redraw()
	fixtures.queue_redraw()


func _project() -> void:
	var angle := deg_to_rad(elevation)
	scale.y = sin(angle)
	position.y = PAPER.get_center().y - bounds.get_center().y * scale.y + 46. * cos(angle)
	cast.rise = cos(angle) / scale.y
	fixtures.rise = cast.rise
	fixtures.queue_redraw()
	survey.project(92. * cast.rise)
	for item: Prop in _sprites:
		var top := _surface(item)
		var sprite := _sprites[item]
		sprite.position = top.get_center()
		sprite.scale = top.size / item.texture.get_size()
	queue_redraw()


func _surface(item: Prop) -> Rect2:
	var rect := item.rect()
	rect.position.y -= float(HEIGHTS[item.prop_type]) * cast.rise
	return rect


func _print(room: Room, texture: Texture2D, rect: Rect2, prop: bool) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.position = rect.get_center()
	s.scale = rect.size / texture.get_size()
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	var mat := ShaderMaterial.new()
	mat.shader = EMULSION
	mat.set_shader_parameter("exposure", 1.0)
	mat.set_shader_parameter("right_room", room == game.map.get_rooms()[1])
	mat.set_shader_parameter("furniture", prop)
	s.material = mat
	_prints[room].append(mat)
	if not prop:
		s.show_behind_parent = true
	add_child(s)
	return s


func _grain() -> void:
	for room: Room in _prints:
		for mat: ShaderMaterial in _prints[room]:
			mat.set_shader_parameter("grain", AppSettings.current.config.get_value("settings", "film_grain", true))


func _relight(current: Room, animate := true) -> void:
	fixtures.queue_redraw()
	if _exposure:
		_exposure.kill()
	_exposure = create_tween().set_parallel()
	for room: Room in _prints:
		var value := 1.0 if room == current else 0.66
		for mat: ShaderMaterial in _prints[room]:
			_exposure.tween_property(mat, "shader_parameter/exposure", value, 0.28 if animate else 0.0)


func _draw() -> void:
	var door := game.map.get_doors()[0]
	var offset := 92. * cast.rise
	var top := bounds.position.y - offset
	var width := door.passage_length()
	_margin(top)
	var rear := Rect2(bounds.position.x, top, bounds.size.x, offset)
	draw_rect(rear, INK)
	var opening := door.end_a.y - door.half_width
	var sill := door.end_a.y + door.half_width + 9. * cast.rise
	var head := 9. * cast.rise
	_wall(Rect2(door.end_a.x, top, width, opening - top), head)
	_wall(Rect2(door.end_a.x, sill - head, width, bounds.end.y - sill + head), head)
	var passage := Rect2(door.end_a.x, opening, width, sill - opening - head)
	for y in ceili(passage.size.y):
		var v := (y + .5) / passage.size.y
		var color := Color("151d2c").lerp(Color("887966"), .7 * sin(v * PI))
		draw_rect(Rect2(passage.position + Vector2(0, y), Vector2(width, 1.1)), color)
	for x: float in [door.end_a.x, door.end_b.x]:
		draw_line(Vector2(x, opening), Vector2(x, sill - head), Color(IVORY, .4), .8, true)
		for y: float in [opening, sill - head]:
			draw_rect(Rect2(x - 3, y - 1.5, 6, 3), EDGE)
	for prop in game.map.get_props():
		var r := prop.footprint()
		for i in range(6, 0, -1):
			var shadow := r.grow(i * 1.5)
			shadow.position += Vector2(2., 4.)
			draw_rect(shadow, Color(.024, .019, .016, .085))
	for item: Prop in _sprites:
		_furniture(item)
	var frame := Rect2(rear.position, bounds.size + Vector2(0, offset))
	draw_rect(frame, INK, false, 10.)
	draw_rect(frame.grow(-5.), EDGE, false, .8)


# 底图四边的测线只画在地板之外，不改变寻路边界。
func _margin(top: float) -> void:
	for r: Rect2 in [
		Rect2(-60, -100, 100, 580),
		Rect2(840, -100, 100, 580),
		Rect2(40, -100, 800, 100 + top),
		Rect2(40, 360, 800, 130)
	]:
		draw_rect(r, Color("10191c"))
	for x in [-12., -6., 902., 908.]:
		draw_line(Vector2(x, top - 60), Vector2(x, 420), Color("354447"), .7)
	for y in [top - 23., 382.]:
		draw_line(Vector2(-40, y), Vector2(925, y), Color("495959"), .64)
		for x in [28., 188., 420., 460., 606., 854.]:
			draw_line(Vector2(x - 3, y + 3), Vector2(x + 3, y - 3), Color("8a9587"), 1., true)
	for x in [-9., 905.]:
		for j in 31:
			var at := Vector2(x, 60. + 10 * j)
			draw_line(at, at + Vector2(10 if j % 5 == 0 else 5, 0), Color("647572"), .67)


func _wall(rect: Rect2, front: float) -> void:
	draw_rect(rect, Color("0d131e"))
	var cap := rect
	cap.size.y -= front
	draw_rect(cap.grow(-2), Color("353b38"))
	draw_rect(cap.grow(-2), EDGE, false, .8)
	for i in range(7, int(cap.size.y) - 10, 12):
		for x in [5., cap.size.x - 9.]:
			var mark := cap.position + Vector2(x, i)
			draw_line(mark, mark + Vector2(4, 5), Color("605c56"), .7, true)
	if front > 0:
		draw_rect(Rect2(rect.position.x + 2, cap.end.y, rect.size.x - 4, front), Color("554940"))
		draw_line(cap.end - Vector2(rect.size.x, 0), cap.end, EDGE, 1.)


func _furniture(item: Prop) -> void:
	var top := _surface(item)
	var floor_rect := item.rect()
	var depth := floor_rect.end.y - top.end.y
	var direction := -1 if item.position.x > bounds.get_center().x else 1
	for i in range(1, 7):
		var shadow := floor_rect
		shadow.position += Vector2(direction * .7, 1.) * i * (1.4 + depth * .048)
		draw_texture_rect(item.texture, shadow, false, Color(0, .02, .03, .16))
	if depth == 0.:
		return
	if item.prop_type == "crates":
		for j in 7:
			var layer := top
			layer.position.y += depth * (7 - j) / 7.
			draw_texture_rect(item.texture, layer, false, Color(.30, .36, .34))
		return
	var front := Rect2(top.position.x + 3, top.end.y - 7, top.size.x - 6, depth + 5)
	if item.prop_type == "desk":
		front.position.y -= 19
		front.size.y += 8
	if item.prop_type in ["bench", "desk", "map_table"]:
		for x: float in [front.position.x + 2, front.end.x - 6]:
			draw_rect(Rect2(x, front.position.y, 4, front.size.y), INK)
			draw_rect(Rect2(x, front.position.y, 1, front.size.y), EDGE)
		front.size.y = 9
	draw_rect(front, INK)
	draw_rect(front.grow(-1.), Color("473837"))
	for i in range(7, int(front.size.y), 8):
		var start := front.position + Vector2(0, i)
		draw_line(start, start + Vector2(front.size.x, 0), INK, 1.)
		draw_line(start + Vector2(front.size.x * .5 - 4, -3), start + Vector2(front.size.x * .5 + 4, -3), EDGE, 1.)
