@tool
class_name Room
extends Node2D
## 一个房间。`polygon` 使用地图坐标（Room 节点本身应放在原点）。

@export var room_name: String = "":
	set(value):
		room_name = value
		queue_redraw()
@export var floor_material := ""
@export var wall_material := ""
@export var wall_texture: Texture2D
@export var floor_index: int = 0
@export var polygon: PackedVector2Array = PackedVector2Array():
	set(value):
		polygon = value
		queue_redraw()
## 地板材质（`art/floors/` 下的贴图），为空时用纯色。
@export var floor_texture: Texture2D:
	set(value):
		floor_texture = value
		queue_redraw()
## 户外区域（花园、甲板、露台）：围栏代替墙。
@export var outdoor: bool = false:
	set(value):
		outdoor = value
		queue_redraw()

var highlighted: bool = false:
	set(value):
		if highlighted != value:
			highlighted = value
			queue_redraw()

var _label: RoomLabel


func set_label_zoom(zoom: float) -> void:
	if _label:
		_label.scale = Vector2.ONE / zoom
		_label.queue_redraw()


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	var mat := ShaderMaterial.new()
	mat.shader = Prop.LIT_SHADER
	material = mat
	_label = RoomLabel.new()
	_label.z_index = 2
	add_child(_label, false, Node.INTERNAL_MODE_BACK)


func set_light(light: float, warm: float) -> void:
	var mat := material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("light", light)
		mat.set_shader_parameter("warm", warm)


func contains_point(map_point: Vector2) -> bool:
	return polygon.size() >= 3 and Geometry2D.is_point_in_polygon(map_point - position, polygon)


func get_bounds() -> Rect2:
	if polygon.is_empty():
		return Rect2(position, Vector2.ZERO)
	var r := Rect2(polygon[0], Vector2.ZERO)
	for p in polygon:
		r = r.expand(p)
	r.position += position
	return r


func get_area() -> float:
	var s := 0.0
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		s += a.x * b.y - b.x * a.y
	return absf(s) * 0.5


func get_center() -> Vector2:
	return get_bounds().get_center()


## 墙上离 `map_point` 最近的点（地图坐标）。
func closest_wall_point(map_point: Vector2) -> Vector2:
	var i := closest_wall(map_point)
	var a := polygon[i]
	var b := polygon[(i + 1) % polygon.size()]
	return position + Geometry2D.get_closest_point_to_segment(map_point - position, a, b)


## 离 `map_point` 最近那面墙的方向（单位向量）。
func closest_wall_direction(map_point: Vector2) -> Vector2:
	var i := closest_wall(map_point)
	return (polygon[(i + 1) % polygon.size()] - polygon[i]).normalized()


func closest_wall(map_point: Vector2) -> int:
	var local := map_point - position
	var best := 0
	var best_d := INF
	for i in polygon.size():
		var q := Geometry2D.get_closest_point_to_segment(local, polygon[i], polygon[(i + 1) % polygon.size()])
		var d := q.distance_squared_to(local)
		if d < best_d:
			best_d = d
			best = i
	return best


## 点在房间内且离墙至少 `margin`。
func is_walkable(map_point: Vector2, margin: float) -> bool:
	return contains_point(map_point) and closest_wall_point(map_point).distance_to(map_point) >= margin


## 房间内离 `map_point` 最近、且离墙至少 `margin` 的点（矩形房间精确，其他形状近似）。
func clamp_point(map_point: Vector2, margin: float = 10.0) -> Vector2:
	var b := get_bounds().grow(-margin)
	if b.size.x <= 0.0 or b.size.y <= 0.0:
		return get_center()
	return Vector2(clampf(map_point.x, b.position.x, b.end.x), clampf(map_point.y, b.position.y, b.end.y))


func wall_normal(index: int) -> Vector2:
	var a := polygon[index]
	var b := polygon[(index + 1) % polygon.size()]
	var n := (b - a).normalized().orthogonal()
	return n if contains_point(position + (a + b) * 0.5 + n * 0.1) else -n


func _draw_wall() -> void:
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		var inset := wall_normal(i) * MapStyle.WALL_WIDTH * 0.5
		var quad := PackedVector2Array([a, b, b + inset, a + inset])
		var uvs := PackedVector2Array()
		for v in quad:
			uvs.append(v / MapStyle.FLOOR_TILE)
		draw_colored_polygon(quad, Color.WHITE, uvs, wall_texture)


func _draw() -> void:
	if polygon.size() < 3:
		return
	if floor_texture:
		var uvs := PackedVector2Array()
		for p in polygon:
			uvs.append(p / MapStyle.FLOOR_TILE)
		draw_colored_polygon(polygon, Color.WHITE, uvs, floor_texture)
		# A translucent wash on the floor only, before walls and labels.
		draw_colored_polygon(polygon, Color(MapStyle.PLAN_PAPER, 0.48))
	else:
		draw_colored_polygon(polygon, MapStyle.ROOM_FILL)
	var outline := polygon.duplicate()
	outline.append(polygon[0])
	if outdoor:
		draw_polyline(outline, MapStyle.RAILING, MapStyle.RAILING_WIDTH, true)
	else:
		draw_polyline(outline, MapStyle.WALL_SHADE, MapStyle.WALL_SHADE_WIDTH, true)
		if wall_texture:
			_draw_wall()
		else:
			draw_polyline(outline, MapStyle.WALL, MapStyle.WALL_WIDTH, true)
	if _label:
		_label.queue_redraw()


## 房间名不受灯光影响，画在家具上面。
class RoomLabel:
	extends Node2D

	func _draw() -> void:
		var room := get_parent() as Room
		var b := room.get_bounds()
		b.position -= room.position
		var font := ThemeDB.fallback_font
		var color := MapStyle.AMBER if room.highlighted else MapStyle.LABEL
		# 锚点随地图缩放，底板和文字使用屏幕像素。
		var at := (b.position + Vector2(8, 7)) / scale
		var size_px := MapStyle.ROOM_FONT_PX
		var text_size := font.get_string_size(room.room_name, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
		draw_rect(Rect2(at, text_size + Vector2(10, 2)), MapStyle.LABEL_PLATE)
		var baseline := at + Vector2(5, 1 + font.get_ascent(size_px))
		draw_string(font, baseline, room.room_name, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
