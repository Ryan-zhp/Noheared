@tool
class_name Door
extends Node2D
## 连接两个房间的门洞。节点位置即门的中心。
## 通道几何（`end_a` / `end_b` / `axis` / `half_width`）由 CaseMap.refresh() 根据两侧房间算出：
## 相邻房间共用一面墙时两端重合，房间之间有空隙时是一段走道。

@export var style := ""
@export var open_texture: Texture2D
@export var closed_texture: Texture2D
@export var room_a: String = ""
@export var room_b: String = ""
@export var size: Vector2 = Vector2(24, 10):
	set(value):
		size = value
		queue_redraw()
## 关着的门让声音更难穿过。
@export var open: bool = true:
	set(value):
		open = value
		queue_redraw()

var floor_index: int = 0
## room_a 一侧墙上的门口（地图坐标）。
var end_a: Vector2 = Vector2.ZERO
## room_b 一侧墙上的门口（地图坐标）。
var end_b: Vector2 = Vector2.ZERO
## 从 room_a 指向 room_b 的单位向量（水平或竖直）。
var axis: Vector2 = Vector2.DOWN
var half_width: float = 10.0


func _ready() -> void:
	z_index = 1
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	var mat := ShaderMaterial.new()
	mat.shader = Prop.LIT_SHADER
	material = mat


func set_light(light: float, warm: float) -> void:
	var mat := material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("light", light)
		mat.set_shader_parameter("warm", warm)


func set_passage(a: Vector2, b: Vector2, direction: Vector2, half: float) -> void:
	end_a = a
	end_b = b
	axis = direction
	half_width = half
	queue_redraw()


func passage_length() -> float:
	return maxf((end_b - end_a).dot(axis), 0.0)


## 点在门洞通道内（含伸进两侧房间的 `reach`），且离门框至少 `margin`。
func passage_contains(map_point: Vector2, margin: float, reach: float) -> bool:
	var rel := map_point - end_a
	var s := rel.dot(axis)
	var perp := absf(rel.dot(axis.orthogonal()))
	return s >= -reach and s <= passage_length() + reach and perp <= maxf(half_width - margin, 3.0)


## 门在 `room` 一侧、往房间里退 `depth` 的点。
func mouth(room: String, depth: float) -> Vector2:
	if room == room_a:
		return end_a - axis * depth
	return end_b + axis * depth


## 相对门洞中线的横向偏移（正负表示在哪一侧）与沿通道的位置。
func lateral(map_point: Vector2) -> Vector2:
	var rel := map_point - end_a
	return Vector2(rel.dot(axis), rel.dot(axis.orthogonal()))


func _draw() -> void:
	var a := end_a - position
	var b := end_b - position
	var n := axis.orthogonal()
	# 只擦开墙笔画；非共墙的两室之间保留暗走道，不用一块亮色填满门洞。
	var span := n * half_width
	var passage := MapStyle.PASSAGE_INK
	if passage_length() > MapStyle.WALL_WIDTH:
		draw_line(
			a + axis * MapStyle.WALL_WIDTH * 0.5,
			b - axis * MapStyle.WALL_WIDTH * 0.5,
			MapStyle.WALL.lerp(passage, 0.48),
			2 * half_width
		)
	draw_line(a - span, a + span, passage, MapStyle.WALL_WIDTH)
	if not a.is_equal_approx(b):
		draw_line(b - span, b + span, passage, MapStyle.WALL_WIDTH)
	var tex := open_texture if open else closed_texture
	if tex:
		var extent := Vector2(2 * half_width, 2 * half_width * tex.get_height() / maxf(tex.get_width(), 1))
		draw_set_transform(a, n.angle())
		draw_texture_rect(tex, Rect2(-extent * 0.5, extent), false)
		draw_set_transform(Vector2.ZERO)
		return
	var hinge := a + span
	var leaf := -n if not open else (-n * 0.5 - axis * 0.866)
	draw_line(hinge, hinge + leaf * 2.0 * half_width, MapStyle.INK, 1.5, true)
