extends Node2D
## 本案的陈设插画。桌面和器材按原道具占地摆放；墙上的资料与胶片罐只是布景。

const BLACK := Color("1b1c1a")
const PAPER := Color("dbc9a1")
const STEEL := Color("66756b")
const BRASS := Color("bb9660")
const WINE := Color("773c31")
const WOOD := Color("775038")
const GLOW := Color("ffe6a0")

var game: Game
var rise := 0.
var graphic := false


func _box(x: float, y: float, w: float, h: float, fill: Color, edge := 0.) -> void:
	var r := Rect2(x, y, w, h)
	draw_rect(r, fill)
	if edge > 0.:
		draw_rect(r, BLACK, false, edge * 1.13 if graphic else edge, true)


func _stroke(a: Vector2, b: Vector2, c: Color, w := 1.) -> void:
	draw_line(a, b, c, w, true)


func _disc(at: Vector2, r: float, c: Color) -> void:
	draw_circle(at, r, c, true, -1, true)


func _draw() -> void:
	var bounds := game.map.get_rooms()[0].get_bounds().merge(game.map.get_rooms()[1].get_bounds())
	var h := 92. * rise
	rear_wall(Rect2(bounds.position - Vector2(0, h), Vector2(bounds.size.x, h)))
	for item in game.map.get_props():
		var current := game.listener.room_name() == StringName(item.room_name)
		var pos := item.position
		match item.prop_type:
			"map_table":
				draw_set_transform(pos)
				_projector(current)
			"desk":
				draw_set_transform(pos - Vector2(0, 28. * rise))
				_desk(current)
			"drawers":
				draw_set_transform(pos - Vector2(0, 24. * rise))
				_can(Vector2(-9, -2), 9., current)
				_can(Vector2(9, 1), 7., current)
	draw_set_transform(Vector2.ZERO)


func _can(at: Vector2, r: float, lit: bool) -> void:
	var body := Color("998d76") if lit else Color("635f55")
	_disc(at + Vector2(1, 2), r + 1., BLACK)
	_disc(at, r, body)
	draw_arc(at, r - 1.4, 0, TAU, 32, PAPER if lit else STEEL, .7, true)
	draw_arc(at, r - 3., 0, TAU, 32, BLACK, .55, true)
	draw_rect(Rect2(at - Vector2(4, 1.7), Vector2(8, 3.4)), PAPER if lit else STEEL)


func _desk(lit: bool) -> void:
	# 装订登记本、印台与绿玻璃台灯。光晕收在桌边。
	var page := PAPER if lit else Color("888274")
	_box(-10, -19, 28, 22, WOOD.darkened(.6), 1.)
	for x: float in [-9, 4]:
		_box(x, -18, 12, 19, page)
		for j in 5:
			_box(x + 2, -14 + j * 2.7, 8 if j != 3 else 5, .58, WOOD)
	_box(3, -18, 1, 21, WINE)
	_box(21, -11, 8, 6, WINE, 1.)
	_disc(Vector2(25, -10), 2.2, BLACK)
	var lamp := Vector2(-22, -18)
	for i in range(14, 0, -1):
		_disc(lamp + Vector2(4, 4), i * 1.55, Color(1., .75, .28, .043 if lit else .018))
	_disc(lamp, 5., BLACK)
	_disc(lamp, 3.6, BRASS)
	_stroke(lamp, lamp + Vector2(3, -12), BLACK, 3.)
	_stroke(lamp, lamp + Vector2(3, -12), BRASS, 1.)
	_box(-29, -32, 21, 9, Color("294b40"), 1.3)
	_box(-27, -31, 16, 1.5, STEEL)
	_box(-28, -24, 19, 2, GLOW if lit else BRASS)


func _reel(at: Vector2, lit: bool) -> void:
	var rim := Color("beb9a1") if lit else Color("8c8e80")
	_disc(at + Vector2(1, 2), 16., BLACK)
	_disc(at, 14.8, rim)
	_disc(at, 13., Color("515851"))
	_disc(at, 11.9, rim)
	for k in 6:
		var spoke := at + Vector2.from_angle(k * TAU / 6. + .16) * 8.
		_disc(spoke, 3.15, BLACK)
	_disc(at, 3.3, BLACK)
	_disc(at, 1.65, BRASS)


func _projector(lit: bool) -> void:
	var enamel := Color("54635a") if lit else Color("37403e")
	# 放映机底座、带散热孔的机身和镜筒。
	_box(-31, -12, 62, 41, BLACK, 2.)
	_box(-29, -11, 58, 33, enamel, 1.)
	_box(-26, 23, 52, 4, STEEL)
	for i in 7:
		_box(-21 + i * 4, 11, 2, 8, BLACK)
	_box(-25, -35, 51, 43, BLACK, 2.)
	_box(-23, -34, 47, 32, enamel, 1.)
	_box(-23, -2, 47, 8, enamel.darkened(.45))
	_box(-20, -29, 30, 23, BLACK, 1.)
	_box(-18, -27, 26, 19, enamel.lightened(.1))
	for i in 5:
		_box(-15, -24 + i * 3, 19, 1.5, BLACK)
	_box(12, -29, 9, 24, BLACK)
	for i in 3:
		_disc(Vector2(16, -24 + i * 7), 2.1, BRASS if i != 1 else WINE)
	_box(-39, -21, 15, 14, BLACK, 1.)
	_box(-37, -19, 11, 4, STEEL)
	_box(-41, -23, 5, 18, BRASS.darkened(.28), 1.)
	for x: float in [-18., 18.]:
		_stroke(Vector2(x * .48, -25), Vector2(x, -45), BLACK, 5.)
		_reel(Vector2(x, -46), lit)
	_box(10, 11, 14, 6, BLACK)
	_box(12, 12, 6, 3, BRASS)
	_disc(Vector2(22, 14), 1.4, Color("cf5237"))


func rear_wall(rect: Rect2) -> void:
	var left := rect.position
	draw_set_transform(left, 0., Vector2(1., rect.size.y / 66.))
	_box(0, 0, 380, 66., Color("a1987d"))
	_box(0, 35, 380, 66. - 35, Color("526359"))
	_box(0, 32, 380, 4, Color("313d35"))
	_box(0, 32, 380, 1, PAPER)
	for x in range(0, 380, 19):
		_box(x, 36, .7, 66. - 36, Color("414f44"))
	# 嵌入墙裙的值班观察窗，外侧是旧百叶和收件槽。
	_box(26, 7, 119, 44, BLACK, 1.)
	_box(29, 10, 113, 38, STEEL)
	for i in 3:
		var x := 32 + i * 37
		_box(x, 12, 34, 33, Color("263536"), 1.)
		for j in 6:
			_box(x + 1, 14 + j * 5, 32, 1, Color("536058"))
		_stroke(Vector2(x + 4, 37), Vector2(x + 18, 15), Color(STEEL, .5), 2.)
	_box(23, 48, 125, 5, WOOD, 1.)
	_box(68, 49, 33, 2, BRASS)
	var clock_pos := Vector2(185, 22)
	_disc(clock_pos, 14, BLACK)
	_disc(clock_pos, 11.8, PAPER)
	for i in 12:
		_disc(clock_pos + Vector2.from_angle(i * TAU / 12) * 9.6, .75, BLACK)
	_stroke(clock_pos, clock_pos + Vector2(5, -4), BLACK, 1.7)
	_stroke(clock_pos, clock_pos + Vector2(-2, 8), BLACK, 1.25)
	for j in 2:
		_box(234, 12 + j * 19, 75, 18, BLACK)
		for i in 11:
			var x := 237 + i * 6
			var h := 11 + (i * 7 + j * 2) % 5
			_box(x, 28 + j * 19 - h, 5, h, [STEEL, BRASS, WINE, WOOD, PAPER][(i + j) % 5])
			_box(x + 1, 23 + j * 19, 3, 2, PAPER)
		_box(231, 28 + j * 19, 81, 3, WOOD, 1.)
	draw_set_transform(left + Vector2(420, 0), 0., Vector2(1., rect.size.y / 66.))
	_booth(66.)
	draw_set_transform(left, 0., Vector2(1., rect.size.y / 66.))
	for x: int in [0, 420]:
		_box(x, 66. - 5, 380, 5, BLACK)
		_box(x, 66. - 6, 380, 1, STEEL)
	draw_set_transform(Vector2.ZERO)


func _booth(h: float) -> void:
	_box(0, 0, 380, h, Color("353c3d"))
	for i in range(0, 380, 19):
		_box(i, 0, 1, h, BLACK)
		for y in range(8, 60, 6):
			_box(i + 3, y, 13, 1, Color("262e2f"))
	# 观察窗、走线管以及成摞的金属片罐。
	for x: int in [46, 176]:
		_box(x, 15, 54, 29, BLACK, 1.5)
		_box(x + 4, 18, 46, 20, Color("6d7773"), 1.)
		_box(x + 7, 21, 40, 15, Color("191f24"))
		_stroke(Vector2(x + 13, 34), Vector2(x + 23, 22), Color("495353"), 2.)
		_box(x - 2, 42, 58, 3, STEEL, 1.)
	_box(94, 10, 270, 3, BLACK)
	_box(94, 10, 270, 1, STEEL)
	_box(137, 18, 14, 24, STEEL, 1.)
	_box(140, 22, 8, 8, BLACK)
	_disc(Vector2(144, 26), 2, WINE.lightened(.4))
	for x: int in [234, 283, 332]:
		_box(x, 11, 48, 46, BLACK, 2.)
		for j in 2:
			_box(x + 1, 30 + j * 23, 46, 3, WOOD)
			for col in 2:
				for k: int in 2 + (j + col + x) % 3:
					var y: int = 26 + j * 23 - k * 4
					_box(x + 3 + col * 22, y, 20, 3, STEEL if k % 2 == 0 else Color("978f7c"))
					_box(x + 8 + col * 22, y, 8, 2, PAPER)
