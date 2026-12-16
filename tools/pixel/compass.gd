extends Control
## 与标题栏和队友箭头共用视口基向量，红针指向舆图的北方。
const Brush := preload("res://tools/pixel/brush.gd")
const UI := preload("res://tools/harbor_ui.gd")
const RADIUS := 20
var _dial: Texture2D
var _north := Vector2.UP
var _tag: Label


func _ready() -> void:
	size = Vector2(42,42)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dial := Brush.new(42,42)
	for index in 5:
		var c: Color = [Color("131824"),Color("b68a54"),Color("f4d68c"),Color("482e29"),Color("132735e6")][index]
		dial.oval(21,21,RADIUS-index,RADIUS-index,c)
	for i in 16:
		var n := Vector2.from_angle(i*PI/8.)
		var d := 3. if i%4==0 else 1.
		var start := Vector2.ONE*21+n*(17.-d)
		var end := Vector2.ONE*21+n*16.
		dial.line(roundi(start.x),roundi(start.y),roundi(end.x),roundi(end.y),Color("c4b47e"))
	_dial = ImageTexture.create_from_image(dial.image)
	DisplayConfig.adapt(self,Vector2(1,0))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tag = UI.label(self,Rect2(0,0,14,14),"北",10,Color("ffebac"),HORIZONTAL_ALIGNMENT_CENTER)
	_tag.add_theme_color_override("font_outline_color",UI.INK)
	_tag.add_theme_constant_override("outline_size",3)
	_tag.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	process_priority = 105


func _process(_dt: float) -> void:
	var dir := get_viewport().canvas_transform.basis_xform(Vector2.UP).normalized()
	if _north.is_equal_approx(dir):
		return
	_north = dir
	_tag.position = (Vector2(14,14)+dir*14.).round()
	queue_redraw()


func _draw() -> void:
	draw_texture(_dial,Vector2.ZERO)
	var center := Vector2(21,21)
	var side := _north.orthogonal()*3.5
	for sign_value in [-1,1]:
		var tip := (center+_north*int(sign_value)*(10 if sign_value>0 else 13)).round()
		var color := Color("ff8357") if sign_value>0 else Color("93e4dd")
		draw_colored_polygon(PackedVector2Array([center,tip,(center+side).round()]),color)
		draw_colored_polygon(PackedVector2Array([center,tip,(center-side).round()]),color.darkened(.34))
	draw_rect(Rect2(center-Vector2(2,2),Vector2(5,5)),Color("6a4131"))
	draw_rect(Rect2(center-Vector2.ONE,Vector2(3,3)),Color("ffe895"))
