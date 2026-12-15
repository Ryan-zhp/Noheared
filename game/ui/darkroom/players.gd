extends Node2D
## 两种画风共用一套骨架。平面位置是落脚点，各关节的离地高度投影到画面上方。

const INK := Color("10131c")
const IVORY := Color("fff0ce")
const RED := Color("ff6445")
const CLOTH := [Color("405665"), Color("394039"), Color("753f32")]
const EDGE := Color("e2c49a")
const SKIN := Color("d8af84")

var game: Game
var graphic := false
var masked := true
var rise := 0.0
var hovered: ActorDot
var _forward := Vector2.RIGHT
var _side := Vector2.DOWN
var _origin := Vector2.ZERO


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var dots: Array[ActorDot] = []
	for dot: ActorDot in game.actors.dots.values():
		if not dot.visible:
			continue
		if local_actor(dot):
			dots.append(dot)
		elif not dot.assigned_name.is_empty():
			_trace(dot)
	dots.sort_custom(func(a: ActorDot, b: ActorDot) -> bool: return a.position.y < b.position.y)
	for dot: ActorDot in dots:
		_ground(dot)
	for dot: ActorDot in dots:
		_person(dot)
	for dot: ActorDot in dots:
		_badge(dot)
	if game.listener.floor_index == game.map.current_floor:
		_ear(game.listener.position)


# 远室仅画玩家亲自贴的名牌。行动、说话状态和真实姓名均不参与绘制。
func local_actor(dot: ActorDot) -> bool:
	return not masked or game.actors.get_room(dot.character.id) == game.listener.room


func _trace_label(dot: ActorDot) -> Rect2:
	var width := UiTheme.serif_font().get_string_size(dot.assigned_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 18.
	var room := game.actors.get_room(dot.character.id)
	var bounds := room.get_bounds() if room else Rect2(40, 60, 800, 300)
	var x := clampf(dot.display_center.x - width * .5, bounds.position.x + 4, bounds.end.x - width - 4)
	var y := dot.display_center.y + 16 if dot.display_center.y < bounds.position.y + 38 else dot.display_center.y - 39
	return Rect2(x, y, width, 22.)


func _trace(dot: ActorDot) -> void:
	var at := dot.display_center
	var tint := IVORY if hovered == dot else Color("b4c5ae")
	draw_arc(at, 9., 0, TAU, 32, tint, 1.5, true)
	for i in 4:
		var dir := Vector2.from_angle(i * PI / 2.)
		draw_line(at + dir * 6, at + dir * 13, tint, 1., true)
	var tag := _trace_label(dot)
	draw_rect(tag, Color("101b21"))
	draw_rect(tag, tint, false, .72)
	draw_string(
		UiTheme.serif_font(),
		tag.position + Vector2(0, 16),
		dot.assigned_name,
		HORIZONTAL_ALIGNMENT_CENTER,
		tag.size.x,
		14,
		tint
	)


func _oval(at: Vector2, radius: Vector2, color: Color, angle := 0.) -> void:
	draw_set_transform(at, angle, radius / 10.)
	draw_circle(Vector2.ZERO, 10., color, true, -1, true)
	draw_set_transform(Vector2.ZERO)


func _ground(dot: ActorDot) -> void:
	var at := dot.display_center
	var direction := -1 if at.x > game.map.sheet_bounds.get_center().x else 1
	for i in 5:
		_oval(at + Vector2(direction * 4, 7), Vector2(17 + i, 24 + i), Color(0, 0, 0, .13), -.47 * direction)
	if dot.speaking == Acoustics.Clarity.CLEAR:
		for k in 3:
			var phase := fposmod(game.clock.time * .66 + k / 3., 1.)
			var radius := 23. + phase * 40.
			draw_arc(at, radius, 0, TAU, 96, Color(INK, .52 * (1. - phase)), 2., true)
			draw_arc(at, radius, 0, TAU, 96, Color(IVORY, .94 * (1. - phase)), 1., true)


func _joint(f: float, s: float, h: float) -> Vector2:
	return _origin + _forward * f + _side * s + Vector2.UP * h * rise


func _limb(a: Vector2, b: Vector2, r: float, color: Color) -> void:
	draw_line(a, b, color, r * 2., true)
	draw_circle(a, r, color, true, -1, true)
	draw_circle(b, r, color, true, -1, true)


func _person(dot: ActorDot) -> void:
	var i := posmod(int(dot.character.label) - 1, 3)
	var pose := game.actors.get_pose(dot.character.id)
	_origin = dot.display_center
	var facing := [Vector2(1, .28), Vector2(-1, .12), Vector2(-1, -.25)][i] as Vector2
	if pose.moving:
		facing = dot.character.track[pose.key_index + 1].position - dot.position
	elif i == 1 and _origin.x > game.map.get_bounds(game.map.current_floor).get_center().x:
		facing = Vector2(1, .85)
	_forward = facing.normalized()
	_side = _forward.rotated(PI / 2.)
	var stride := sin(game.clock.time * 17.) if pose.moving else 0.
	var coat: Color = CLOTH[i].darkened(.28) if graphic else CLOTH[i]
	var light := IVORY if dot == hovered or dot.selected else EDGE
	var angle := _forward.angle()
	for sign_s: float in [-1., 1.]:
		var offset := sign_s * stride * 10.
		var foot := _joint(offset, sign_s * 6., 1.)
		_oval(foot + _forward * 3., Vector2(8, 4.4), INK, angle)
		_limb(foot, _joint(0, sign_s * 5., 26), 4.8, INK)
		_limb(foot + Vector2.UP * 3, _joint(0, sign_s * 5., 26), 3.4, coat.darkened(.47))
	_limb(_joint(-1, 0, 24), _joint(0, 0, 43), 12., INK)
	_limb(_joint(-1, 0, 25), _joint(0, 0, 43), 10., coat.darkened(.35))
	for s: float in [-1., 1.]:
		var elbow := _joint(2. - s * stride * 6., s * 14., 34)
		var hand := _joint(13. - s * stride * 9., s * 10., 32.)
		var shoulder := _joint(0, s * 11., 45.)
		_limb(shoulder, elbow, 5.7, INK)
		_limb(elbow, hand, 4.5, INK)
		_limb(elbow, hand, 3.45, coat.darkened(.1))
		_limb(shoulder, elbow, 4.6, coat)
		_limb(shoulder + Vector2(-2, -2), elbow + Vector2(-2, -2), 1., coat.lightened(.26))
		_oval(hand, Vector2(3.5, 2.7), SKIN, angle)
	var back := _joint(-1, 0, 46.)
	_oval(back, Vector2(11, 18), light, angle)
	_oval(back + Vector2(.8, 1), Vector2(10.6, 17.3), INK, angle)
	_oval(back, Vector2(9, 15.7), coat.lightened(.09), angle)
	_oval(back + _forward, Vector2(8.3, 12), coat, angle)
	var head := _joint(1, 0, 56. + absf(stride))
	_oval(head + _forward * 3, Vector2(9, 7.8), SKIN, angle)
	_oval(head + _forward * 11, Vector2(2.8, 2.), SKIN, angle)
	var hair := Color("151a1c") if i != 2 else Color("4b392f")
	if i == 0:
		_oval(head - _forward * 8., Vector2(5.8, 6.), INK)
	if i == 1:
		_oval(head + _forward * 5, Vector2(11, 9.8), INK, angle)
		_oval(head + _forward * 6, Vector2(10, 8.3), Color("71634f"), angle)
	_oval(head, Vector2(9.7, 9.1), light, angle)
	_oval(head + Vector2(.8, .7), Vector2(9.3, 8.7), hair, angle)
	_oval(head + Vector2(-1, -1.6), Vector2(7.4, 6.9), hair.lightened(.12), angle)
	for k in 3:
		draw_arc(head, 5. + k, -2.95, -1.56, 12, Color(IVORY, .20), .65, true)


func _tag(dot: ActorDot) -> Rect2:
	var w := 25. if dot.assigned_name.is_empty() else 36. + dot.assigned_name.length() * 13.
	var dx := -w - 17. if dot.character.label == "2" else 17.
	return Rect2(dot.display_center + Vector2(dx, -27. - rise * 48.), Vector2(w, 18.))


func _badge(dot: ActorDot) -> void:
	var tag := _tag(dot)
	var hot := dot.speaking == Acoustics.Clarity.CLEAR or hovered == dot or dot.selected
	var text := ("%02d" % int(dot.character.label)) if dot.character.label.is_valid_int() else dot.character.label
	if dot.assigned_name:
		text += "  " + dot.assigned_name
	draw_rect(tag, RED if hot else INK)
	var font := UiTheme.serif_font() if dot.assigned_name else UiTheme.mono_font()
	draw_string(
		font, tag.position + Vector2(0, 14), text, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 13, INK if hot else IVORY
	)


func person_at(point: Vector2, padding := 0.) -> ActorDot:
	var nearest: ActorDot
	var best := INF
	for dot: ActorDot in game.actors.dots.values():
		if not dot.visible:
			continue
		var local := local_actor(dot)
		if not local and dot.assigned_name.is_empty():
			continue
		var tag := _tag(dot) if local else _trace_label(dot)
		var body := Rect2(dot.display_center - Vector2(19, 19 + rise * 58.), Vector2(38, 38 + rise * 58.))
		var inside := (
			body.grow(padding).has_point(point) if local else point.distance_to(dot.display_center) <= 13. + padding
		)
		var label_hit := tag.grow(padding * .55).has_point(point)
		if not inside and not label_hit:
			continue
		var distance := point.distance_to(body.get_center() if local else dot.display_center)
		if label_hit:
			distance = minf(distance, point.distance_to(tag.get_center()))
		if tag.has_point(point):
			distance -= 100.
		if distance < best:
			best = distance
			nearest = dot
	return nearest


func _ear(at: Vector2) -> void:
	draw_circle(at, 12, INK, true, -1, true)
	draw_arc(at, 12, 0, TAU, 64, IVORY, 1, true)
	draw_arc(at, 6, PI, TAU, 28, IVORY, 1.45, true)
	for dx in [-6, 6]:
		draw_rect(Rect2(at + Vector2(dx - 1.5, -.4), Vector2(3, 5)), IVORY, false, 1.3, true)
