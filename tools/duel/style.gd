extends RefCounted
## 对战界面使用 640 × 360 的原生画框。字体和九宫格边框复用皇城界面。
const UI := preload("res://tools/harbor_ui.gd")
const Art := preload("res://tools/tide_art.gd")
const Book := preload("res://tools/duel/book.gd")
const Brush := preload("res://tools/pixel/brush.gd")
const INK := Color("0c1d2c")
const DARK := Color("112a3c")
const PANEL := Color("19394a")
const EDGE := Color("426170")
const SEA := Color("81ecd7")
const RED := Color("ff9d88")
const GOLD := Color("ffcf7c")
const IVORY := Color("fff1d3")
const TEXT := Color("e5eff2")
const MUTED := Color("adc6cd")
const MID := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const COLORS := {"":Color("e2e9ff"),"fire":Color("ff9874"),"water":Color("78dffa"),
	"rock":Color("f7c879"),"grass":Color("a5e682")}
static var _marks := {}


static func layer(parent: Node) -> Control:
	var panel := Control.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size = Vector2(640,360)
	parent.add_child(panel)
	return panel


static func text(parent: Node, x: int, y: int, w: int, h: int, value: String, fs := 12,
		tint := TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lab := UI.label(parent,Rect2(x,y,w,h),value,fs,tint,align)
	lab.clip_text = true
	return lab


static func panel(parent: Node, x: int, y: int, w: int, h: int, fill := DARK, edge := EDGE) -> Panel:
	return UI.card(parent,Rect2(x,y,w,h),fill,edge)


static func button(parent: Node, x: int, y: int, w: int, h: int, title: String,
		call: Callable, on := false, fs := 12) -> Button:
	var b := UI.button(parent,Rect2(x,y,w,h),title,call,on,fs)
	b.clip_text = true
	if not on:
		b.add_theme_stylebox_override("normal",UI.box(PANEL,EDGE))
	return b


static func action(parent: Node, x: int, y: int, w: int, h: int, title: String, call: Callable) -> Button:
	var b := button(parent,x,y,w,h,title,call,true,14)
	b.add_theme_stylebox_override("normal",UI.box(Color("e6aa57"),Color("ffeab0"),5))
	b.add_theme_stylebox_override("hover",UI.box(Color("ffcc76"),IVORY,5))
	b.add_theme_stylebox_override("pressed",UI.box(Color("ba833e"),GOLD))
	for key in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color"]:
		b.add_theme_color_override(key,INK)
	return b


static func area(parent: Node, x: int, y: int, w: int, h: int, call: Callable) -> Button:
	var b := button(parent,x,y,w,h,"",call)
	for state in ["normal","hover","pressed","disabled"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	return b


static func line(parent: Node, x: int, y: int, w: int, h := 1, color := EDGE) -> void:
	UI.rect(parent,Rect2(x,y,w,h),color)


static func header(parent: Node, title: String) -> void:
	line(parent,0,0,640,35,INK)
	line(parent,0,34,640,1,Color("bc8a54"))
	UI.icon(parent,Rect2(10,6,22,22),seal("ultimate",GOLD))
	text(parent,37,1,131,31,title,16,IVORY)


static func side_name(side: int, two: bool) -> String:
	if two: return "甲方" if side==0 else "乙方"
	return "我方" if side==0 else "对手"


static func bar(parent: Node, x: int, y: int, w: int, h: int, value: int, maximum: int, tint: Color) -> void:
	line(parent,x,y,w,h,Color("071622"))
	var filled := clampi(roundi(float(value)*w/maxi(1,maximum)),0,w)
	if filled>0:
		line(parent,x,y,filled,h,tint)
		line(parent,x,y,filled,1,tint.lightened(.36))


static func skill_icon(parent: Node, x: int, y: int, size: int, id: String, family: String) -> void:
	var skill := Book.move(id)
	var kind: String = skill.effect
	if skill.get("all",false) and kind=="hit": kind = "sweep"
	var color: Color = COLORS[Book.element(id,family)]
	if skill.get("special",false):
		kind = "ultimate"
		color = GOLD
	UI.icon(parent,Rect2(x,y,size,size),seal(kind,color))


static func seal(kind: String, color: Color) -> Texture2D:
	var key := kind + color.to_html()
	if _marks.has(key): return _marks[key]
	var p := Brush.new(22,22)
	var hi := color.lightened(.53)
	var dim := color.darkened(.46)
	p.oval(11,11,10,10,INK)
	p.oval(11,11,9,9,dim)
	p.oval(11,11,8,8,INK.lerp(color,.12))
	match kind:
		"first":
			for i in 3:
				p.path([5+i*4,16-i,9+i*4,6+i],color,2)
		"guard","wall":
			p.poly([11,4,17,7,16,13,11,18,6,13,5,7],color)
			p.poly([11,6,15,8,14,13,11,16],dim)
			p.line(8,8,8,12,hi)
		"charge":
			p.poly([12,3,5,12,10,12,8,19,17,9,12,9,15,3],color)
			p.line(9,10,12,6,hi)
		"mark","execute":
			p.path([6,7,15,16],color,2)
			p.line(6,16,16,6,color,3)
			p.line(8,14,16,6,hi)
			if kind=="mark": p.oval(11,11,2,2,GOLD)
		"bloom","drain":
			p.poly([11,4,11,10,16,7,17,13,11,17,5,13,5,8,8,10],color)
			p.line(11,7,11,14,hi)
			p.line(8,11,14,11,hi)
		"pierce":
			p.line(5,17,15,7,color,2)
			p.poly([17,4,9,7,14,12],hi)
			p.path([5,10,12,17],color,2)
		"ultimate":
			p.poly([3,6,8,7,11,11,14,7,19,6,15,12,12,13,11,18,9,13,6,12],color)
			p.path([4,7,11,12,18,7],hi)
			p.oval(11,6,1,2,hi)
		"sweep","tide":
			p.path([4,15,7,15,10,11,11,7,14,5,17,7,14,8,13,13,9,16,6,16],color,2)
			p.line(8,13,12,7,hi)
		_:
			p.poly([6,13,15,4,18,4,17,8,9,16],color)
			p.line(8,13,16,5,hi)
			p.line(5,12,10,17,color,2)
			p.line(5,17,7,15,GOLD,2)
	_marks[key] = ImageTexture.create_from_image(p.image)
	return _marks[key]
