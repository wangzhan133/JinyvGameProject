extends RefCounted
## 九宫格留住四角的像素。只拉伸单色中心和边线，框内的字由原生字体绘制。
const Brush := preload("res://tools/pixel/brush.gd")
const SIZE := 17
static var _swatches := {}
static var _thumbs := {}


static func _plate(brush, inset: int, cut: int, color: Color) -> void:
	var span := SIZE-2*inset
	for y in span:
		var off := maxi(0,cut-mini(y,span-1-y))
		brush.bar(inset+off,inset+y,span-2*off,1,color)


static func _make(fill: Color, edge: Color, weight: int) -> Texture2D:
	var k := "%s:%s:%d" % [fill.to_html(),edge.to_html(),weight]
	if not _swatches.has(k):
		var p := Brush.new(SIZE,SIZE)
		var ink := Color("0c131cee")
		var bright := edge.lerp(Color("ffedb6"),.30)
		var dark := edge.lerp(ink,.42)
		var bevel := fill.lerp(edge,.25)
		var cut := 3 if weight>=4 else 2 if weight>0 else 1
		_plate(p,0,cut,ink)
		_plate(p,1,maxi(0,cut-1),edge)
		p.bar(3,15,11,1,dark)
		p.bar(15,3,1,11,dark)
		if weight>=3:
			p.bar(3,1,11,1,bright)
			_plate(p,2,1,bevel)
			p.bar(3,14,11,1,fill.darkened(.35))
			p.bar(14,3,1,11,fill.darkened(.26))
			_plate(p,3,0,fill)
		else:
			_plate(p,2,0,fill)
		if weight>=5:
			for x in [3,13]:
				for y in [3,13]:
					p.bar(x-1,y,3,1,dark)
					p.bar(x,y-1,1,3,edge)
					p.dot(x,y,Color("ffe497"))
		_swatches[k] = ImageTexture.create_from_image(p.image)
	return _swatches[k]


static func frame(fill: Color, edge: Color, weight := 4) -> StyleBoxTexture:
	var panel := StyleBoxTexture.new()
	panel.texture = _make(fill,edge,weight)
	panel.set_texture_margin_all(7.)
	panel.set_content_margin_all(2.)
	return panel


static func slider(control: HSlider) -> void:
	var shaft := frame(Color("112630"),Color("395960"),1)
	shaft.set_content_margin_all(3.)
	control.add_theme_stylebox_override("slider",shaft)
	control.add_theme_stylebox_override("grabber_area",frame(Color("39998b"),Color("83dbbf"),1))
	control.add_theme_stylebox_override("grabber_area_highlight",frame(Color("54c6b2"),Color("c6ffe0"),1))
	for state in ["grabber","grabber_highlight","grabber_disabled"]:
		if not _thumbs.has(state):
			var cap := Brush.new(15,17)
			var glow := Color("b2fff1") if state=="grabber_highlight" else Color("ffdc8c")
			if state=="grabber_disabled":
				glow = Color("748c94")
			cap.poly([7,1,13,8,7,15,1,8],Color("332833"))
			cap.poly([7,2,12,8,7,14,2,8],glow.darkened(.36))
			cap.poly([7,2,12,8,7,10,2,8],glow)
			cap.bar(6,6,3,5,Color("195768"))
			cap.dot(6,6,Color.WHITE)
			_thumbs[state] = ImageTexture.create_from_image(cap.image)
		control.add_theme_icon_override(state,_thumbs[state])
