extends Node2D
## 教学案的勘测底片。外墙、设备井和窗龛只向可行走范围外生长。

const DARK := Color("0e161a")
const PLAN := Color("142329")
const STEEL := Color("394e4d")
const EDGE := Color("839b91")
const PALE := Color("b9c3a9")
const NEGATIVE := preload("negative.gdshader")
const BRASS := Color("c0a06a")

var game: Game
var rear := 0.
var masks: Dictionary[Room,Node2D] = {}
var _fade: Tween
var _prints: Dictionary[Room,Node2D] = {}


func setup(session: Game) -> void:
	game = session
	for room in game.map.get_rooms():
		var plate := Node2D.new()
		var sheet := Node2D.new()
		var mat := ShaderMaterial.new()
		var door := game.map.get_doors()[0]
		mat.shader = NEGATIVE
		mat.set_shader_parameter("threshold", door.end_a if room.room_name == door.room_a else door.end_b)
		mat.set_shader_parameter("half_width", door.half_width)
		sheet.material = mat
		sheet.show_behind_parent = true
		sheet.draw.connect(_print_floor.bind(sheet, room))
		plate.add_child(sheet)
		_prints[room] = sheet
		plate.draw.connect(_negative.bind(plate, room))
		add_child(plate)
		masks[room] = plate
	var structure := Node2D.new()
	structure.draw.connect(_shell.bind(structure))
	add_child(structure)
	AppSettings.current.changed.connect(_grain)
	_grain()
	game.listener.moved.connect(develop)
	develop(game.listener.room, false)


func project(height: float) -> void:
	rear = height
	for sheet: Node2D in _prints.values():
		sheet.material.set_shader_parameter("wall_height", height)
		sheet.queue_redraw()
	for layer: Node2D in get_children():
		layer.queue_redraw()


func develop(current: Room, animate := true) -> void:
	if _fade:
		_fade.kill()
	if animate:
		_fade = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for room: Room in masks:
		var target := 0. if current == room else 1.
		if animate:
			_fade.tween_property(masks[room], "modulate:a", target, .30)
		else:
			masks[room].modulate.a = target


func _grain() -> void:
	for sheet: Node2D in _prints.values():
		sheet.material.set_shader_parameter(
			"grain", AppSettings.current.config.get_value("settings", "film_grain", true)
		)


func _print_floor(sheet: Node2D, room: Room) -> void:
	sheet.draw_rect(room.get_bounds().grow_side(SIDE_TOP, rear), Color.WHITE)


func _negative(n: Node2D, room: Room) -> void:
	# 仅保留固定的建筑轮廓。门口以外不再叠加网格、准星和房号。
	var r := room.get_bounds()
	var x := r.position.x
	var y := r.position.y - rear
	var seam := Color("354548")
	var reflection := Color("596969")
	var shadow := Color("0c151b")
	n.draw_line(Vector2(x, 60), Vector2(r.end.x, 60), shadow, 4.)
	n.draw_line(Vector2(x, 58), Vector2(r.end.x, 58), seam, .85)
	var window := Rect2(x + 29, y + rear * .17, 113, rear * .61)
	if x > 440:
		window = Rect2(x + 180, y + rear * .18, 46, rear * .6)
		for i in range(0, 380, 19):
			n.draw_line(Vector2(x + i, y), Vector2(x + i, 58), Color(shadow, .55), .85)
	else:
		n.draw_line(Vector2(x, y + rear * .54), Vector2(r.end.x, y + rear * .54), seam, 1.)
	n.draw_rect(window, shadow)
	n.draw_rect(window, reflection, false, .85)
	n.draw_rect(window.grow(-2.), seam, false, .85)
	for k in 3:
		var pane := Rect2(
			window.position + Vector2(3 + k * window.size.x / 3., 3), Vector2(window.size.x / 3. - 6, window.size.y - 6)
		)
		n.draw_rect(pane, Color("223338"))
		n.draw_line(
			pane.position + Vector2(0, pane.size.y * .78), pane.position + Vector2(pane.size.x * .55, 0), seam, .9, true
		)
	n.draw_line(Vector2(window.position.x - 3, window.end.y), window.end + Vector2(3, 0), reflection, 1.45)
	n.draw_rect(r.grow_side(SIDE_TOP, rear).grow(-1.), shadow, false, 2.)


func _cross(n: Node2D, at: Vector2, length: float, color: Color) -> void:
	n.draw_line(at - Vector2(length, 0), at + Vector2(length, 0), color, .75)
	n.draw_line(at - Vector2(0, length), at + Vector2(0, length), color, .75)


func _wall(n: Node2D, r: Rect2) -> void:
	n.draw_rect(r.grow(1), DARK)
	n.draw_rect(r, Color("273436"))
	n.draw_rect(r, EDGE, false, .85)
	var along := Vector2.RIGHT if r.size.x > r.size.y else Vector2.DOWN
	var across := Vector2(along.y, along.x)
	var width := r.size.dot(across)
	for i in range(2, int(r.size.dot(along) - width), 6):
		var p := r.position + along * i + across * 1.5
		n.draw_line(p, p + Vector2.ONE * (width - 3.), Color("55625c"), .63, true)
	n.draw_rect(r.grow(-2), STEEL, false, .65)


func _shell(n: Node2D) -> void:
	var top := 60. - rear
	var bottom := 360.
	var h := bottom - top
	# 铸铁立管、检修井、凸出的窗台和排气道形成不规则建筑外沿。
	for x in [40, 460]:
		_wall(n, Rect2(x, top - 10, 380, 10))
		_wall(n, Rect2(x, bottom, 380, 10))
	_wall(n, Rect2(28, top - 10, 12, h + 20))
	_wall(n, Rect2(840, top - 10, 14, h + 20))
	_wall(n, Rect2(420, top - 13, 40, 13))
	_wall(n, Rect2(420, bottom, 40, 13))
	_wall(n, Rect2(63, top - 17, 126, 7))
	_wall(n, Rect2(606, top - 18, 114, 8))
	_wall(n, Rect2(146, 370, 156, 7))
	_wall(n, Rect2(697, 370, 101, 7))
	for y in [top + 15, top + 102, 292.]:
		_wall(n, Rect2(10, y, 18, 38))
	for i in [0, 1]:
		var x := float(16 + i * 6)
		n.draw_line(Vector2(x, top + 32), Vector2(x, 316), DARK, 5.)
		n.draw_line(Vector2(x, top + 32), Vector2(x, 316), STEEL, 3.)
		n.draw_line(Vector2(x - 1, top + 32), Vector2(x - 1, 316), EDGE, .6)
	for y in [top + 46, top + 129, 297.]:
		n.draw_rect(Rect2(12, y, 15, 5), BRASS)
	for y in [top + 7, 245.]:
		var duct := Rect2(854, y, 33, 90)
		n.draw_rect(duct, PLAN)
		n.draw_rect(duct, EDGE, false, 1.)
		for j in 2:
			var c := duct.position + Vector2(16, 24 + j * 42)
			n.draw_circle(c, 13, DARK)
			n.draw_arc(c, 13, 0, TAU, 36, EDGE, .85, true)
			for k in 6:
				n.draw_arc(c, 7, k * PI / 3., k * PI / 3. + .65, 8, STEEL, 7., true)
			n.draw_circle(c, 2.6, BRASS)
	for x in [40., 420., 460., 840.]:
		for y in [top - 5, bottom + 5]:
			n.draw_rect(Rect2(x - 6, y - 6, 12, 12), DARK)
			n.draw_rect(Rect2(x - 5, y - 5, 10, 10), EDGE, false, 1.)
			_cross(n, Vector2(x, y), 3., EDGE)
	_door(n)


func _door(n: Node2D) -> void:
	var door := game.map.get_doors()[0]
	var width := door.half_width * 2.
	var hinge := door.end_a - Vector2(0, door.half_width)
	var tip := hinge - Vector2(width, 0)
	n.draw_arc(hinge, width, PI * .5, PI, 32, Color(DARK, .65), 1.8, true)
	n.draw_arc(hinge, width, PI * .5, PI, 32, PALE, .68, true)
	n.draw_line(hinge, tip, DARK, 5., true)
	n.draw_line(hinge, tip, BRASS, 2., true)
	n.draw_circle(hinge, 2.7, PALE)
	for x in [door.end_a.x, door.end_b.x]:
		for y in [hinge.y, hinge.y + width]:
			n.draw_rect(Rect2(x - 3, y - 2, 6, 4), BRASS)
	for i in 8:
		var p := hinge + Vector2(4. + i * 4.6, 4.)
		n.draw_line(p, p + Vector2(0, width - 8.), Color(DARK, .55), .9)
