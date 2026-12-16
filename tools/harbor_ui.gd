extends RefCounted
## 鲸阙皇城的行囊、仓库、商店共用像素尺寸与配色。

const Enamel := preload("res://tools/pixel/enamel.gd")
const INK := Color("102730")
const CARD := Color("183944")
const EDGE := Color("48676e")
const TEXT := Color("f0f5f4")
const MUTED := Color("a6c2cd")
const SEA := Color("77e3cd")
const GOLD := Color("f7cf83")
const CORAL := Color("ff9b91")

static var _font: Font


static func font() -> Font:
	if not _font:
		var face := SystemFont.new()
		face.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
		_font = face
	return _font


static func box(fill: Color, border: Color, weight := 4) -> StyleBoxTexture:
	return Enamel.frame(fill,border,weight)


static func rect(parent: Node, area: Rect2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = area.position
	r.size = area.size
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


static func card(parent: Node, area: Rect2, fill := CARD, edge := EDGE) -> Panel:
	var panel := Panel.new()
	panel.position = area.position
	panel.size = area.size
	panel.add_theme_stylebox_override("panel", box(fill, edge))
	parent.add_child(panel)
	return panel


static func modal(layer: CanvasLayer, size: Vector2) -> Panel:
	layer.layer = 20
	var pos := ((Vector2(640, 360) - size) / 2.0).floor()
	# 遮罩独立覆盖整幅画面，只有内容面板围绕中心缩放。
	var dim := rect(layer, Rect2(0, 0, 640, 360), Color(0.02, 0.06, 0.11, 0.65))
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := card(layer, Rect2(pos, size), INK, EDGE)
	panel.add_theme_stylebox_override("panel",box(INK,Color("b28a55"),5))
	DisplayConfig.adapt(panel)
	panel.visibility_changed.connect(func(): dim.visible = panel.visible)
	panel.hide()
	return panel


static func label(parent: Node, area: Rect2, text: String, fs := 12, color := TEXT,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.position = area.position
	l.size = area.size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = text
	parent.add_child(l)
	return l


static func button(parent: Node, area: Rect2, text: String, callback: Callable,
		active := false, fs := 12) -> Button:
	var b := Button.new()
	b.position = area.position
	b.size = area.size
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", SEA if active else TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color("91a7b2"))
	b.add_theme_stylebox_override("normal", box(Color("17494e"), SEA) if active else box(CARD, EDGE))
	b.add_theme_stylebox_override("hover", box(Color("275961"), GOLD,5))
	b.add_theme_stylebox_override("pressed", box(Color("173f4a"), SEA))
	b.add_theme_stylebox_override("disabled", box(Color("152939"), Color("283f50")))
	b.pressed.connect(Combat.cue.bind("ui"))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


static func icon(parent: Node, area: Rect2, texture: Texture2D) -> void:
	var picture := TextureRect.new()
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture = texture
	picture.position = area.position
	picture.size = area.size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(picture)


static func clear(parent: Node) -> void:
	for child in parent.get_children():
		child.hide()
		child.queue_free()


static func pet_text(inst: Dictionary) -> String:
	return "%s   Lv.%d   %s" % [inst.get("form_name", "未知"), int(inst.get("level", 1)), inst.get("nature_name", "")]
