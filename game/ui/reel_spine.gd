class_name ReelSpine
extends Button
## 架上立着的一只片盒：铁盒侧面、纸卷标（海报小图 + 竖排标题 + 卷标号）、新到纸签、结案章、退件封条。
## 海报小图只在片盒第一次画出来时才读，翻到的层才会加载。

const SIZE := Vector2(92, 200)
const CAN_HEIGHT := 188.0
const CANS: Array[Texture2D] = [
	preload("res://art/archive/can_0.png"),
	preload("res://art/archive/can_1.png"),
	preload("res://art/archive/can_2.png")
]
const TAG := preload("res://art/archive/tag.png")
const TAPE := preload("res://art/archive/tape.png")
## 纸签中间没有孔和绳子的一块，当卷标纸纹用。
const PAPER_REGION := Rect2(130, 40, 150, 100)
const TITLE_PX := 15
const TITLE_ROWS := 5

var pack: CasePack
var save: SaveGame
var fresh := false
var selected := false
var developer := false
var _photo: Texture2D
var _requested := false


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = SIZE
	size = SIZE
	tooltip_text = pack.summary.title
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var lift := 10.0 if selected else (4.0 if is_hovered() else 0.0)
	var can: Texture2D = CANS[hash(String(pack.source.root)) % CANS.size()]
	var width := CAN_HEIGHT * can.get_width() / can.get_height()
	var rect := Rect2((SIZE.x - width) * 0.5, SIZE.y - CAN_HEIGHT - lift, width, CAN_HEIGHT)
	if selected:
		draw_set_transform(Vector2(SIZE.x * 0.5, SIZE.y + 2))
		draw_circle(Vector2.ZERO, 46, Color(1.0, 0.72, 0.38, 0.10))
		draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(rect.position + Vector2(4, 6), rect.size), Color(0, 0, 0, 0.45))
	draw_texture_rect(can, rect, false, Color.WHITE if selected or is_hovered() else Color(0.86, 0.82, 0.78))
	var label := Rect2(rect.position + Vector2(rect.size.x * 0.15, rect.size.y * 0.11), rect.size * Vector2(0.7, 0.8))
	draw_texture_rect_region(TAG, label, PAPER_REGION)
	draw_rect(label.grow(-3), Color(ArchivePaper.RULE, 0.7), false, 1.0)
	_load_photo()
	var thumb := Rect2(label.position + Vector2(8, 7), Vector2(label.size.x - 16, 44))
	if _photo:
		draw_texture_rect_region(_photo, thumb, _cover(thumb.size, _photo.get_size()))
	else:
		draw_rect(thumb, Color(0.16, 0.13, 0.11))
	draw_rect(thumb, Color(ArchivePaper.INK, 0.6), false, 1.0)
	var serif := UiTheme.serif_font()
	var mono := UiTheme.mono_font()
	var title_top := thumb.end.y + 4
	_draw_title(serif, Rect2(label.position.x, title_top, label.size.x, label.end.y - title_top - 18))
	var tag := _fit(mono, ArchivePaper.file_tag(pack.summary), label.size.x - 6, 12)
	draw_string(mono, Vector2(label.position.x, label.end.y - 6), tag, HORIZONTAL_ALIGNMENT_CENTER, label.size.x, 12)
	if pack.rejected():
		draw_set_transform(rect.get_center(), -0.9)
		draw_texture_rect(TAPE, Rect2(-70, -18, 140, 36), false)
		draw_string(serif, Vector2(-70, 6), tr("REEL_REJECT"), HORIZONTAL_ALIGNMENT_CENTER, 140, 15, ArchivePaper.CARD)
		draw_set_transform(Vector2.ZERO)
	elif save and save.solved:
		_draw_stamp(serif, thumb.end - Vector2(6, 6), save.grade_label())
	elif fresh:
		draw_set_transform(Vector2(rect.position.x + 4, rect.position.y + 2), -0.18)
		draw_texture_rect_region(TAG, Rect2(0, -12, 52, 24), Rect2(40, 10, 260, 130))
		draw_string(serif, Vector2(10, 5), tr("REEL_NEW"), HORIZONTAL_ALIGNMENT_CENTER, 40, 12, ArchivePaper.INK)
		draw_set_transform(Vector2.ZERO)
	if developer and not pack.rejected() and not pack.issues.is_empty():
		draw_circle(rect.position + Vector2(rect.size.x - 8, 8), 5, Color("e0a43a"))
	if selected:
		draw_rect(rect.grow(2), Color(1.0, 0.78, 0.45, 0.8), false, 2.0)


func _load_photo() -> void:
	if _requested:
		return
	_requested = true
	_photo = pack.art("poster") if not pack.rejected() else null
	if not _photo and CaseSource.safe_id(pack.summary.cover):
		_photo = CaseSource.new("res://art/title").texture("photo_%s.png" % pack.summary.cover)


## 竖排标题：放得下一列就一列；放不下按传统竖排从右到左分两列；两列还放不下就截断加省略号。
func _draw_title(font: Font, area: Rect2) -> void:
	var text := pack.summary.title.trim_prefix(tr("CASE_TUTORIAL") + " · ").strip_edges()
	if text.is_empty():
		return
	var ink := ArchivePaper.INK
	var ascii := true
	for i in text.length():
		ascii = ascii and text.unicode_at(i) < 128
	if ascii:
		var line := _fit(font, text, area.size.x - 6, 13)
		draw_string(font, area.position + Vector2(0, 16), line, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 13, ink)
		return
	var rows := clampi(int(area.size.y / (TITLE_PX + 1)), 1, TITLE_ROWS)
	var columns := 1 if text.length() <= rows else 2
	if columns == 2:
		rows = mini(rows, ceili(text.length() / 2.0))
	if text.length() > rows * columns:
		text = text.left(rows * columns - 1) + "…"
	var column_width := float(TITLE_PX + 4)
	var left := area.get_center().x - column_width * columns * 0.5
	for i in text.length():
		var column := columns - 1 - i / rows
		var row := i % rows
		var at := Vector2(left + column * column_width, area.position.y + TITLE_PX + row * (TITLE_PX + 1))
		draw_string(font, at, text[i], HORIZONTAL_ALIGNMENT_CENTER, column_width, TITLE_PX, ink)


func _draw_stamp(font: Font, center: Vector2, grade: String) -> void:
	var red := Color(ArchivePaper.OXBLOOD, 0.88)
	draw_circle(center, 15, Color(ArchivePaper.CARD, 0.55))
	draw_arc(center, 15, 0, TAU, 32, red, 2.0)
	draw_arc(center, 11.5, 0, TAU, 32, red, 1.0)
	var word := grade if grade else tr("REEL_SOLVED")
	draw_string(font, center + Vector2(-15, 5), word, HORIZONTAL_ALIGNMENT_CENTER, 30, 13 if grade else 10, red)


## 贴图里与 `area` 同比例、居中的一块，相当于「铺满后裁掉多余部分」。
static func _cover(area: Vector2, image: Vector2) -> Rect2:
	var s := minf(image.x / area.x, image.y / area.y)
	var crop := area * s
	return Rect2((image - crop) * 0.5, crop)


func _fit(font: Font, text: String, width: float, px: int) -> String:
	var result := text
	while result.length() > 1 and font.get_string_size(result, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		result = result.left(result.length() - 2) + "…"
	return result
