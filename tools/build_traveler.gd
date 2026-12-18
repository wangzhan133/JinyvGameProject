extends SceneTree
## godot --headless --path . --script res://tools/build_traveler.gd
## 从关节表和五个独立视图生成主角原画，行走、持枪、分层攻击共用脚点。
const Rig := preload("res://tools/pixel/traveler.gd")
const Figure := preload("res://tools/pixel/artwork/figure.gd")
const Model := preload("res://tools/pixel/artwork/traveler_model.gd")
const OUT := "res://assets/pixel/traveler.png"
const RECT := Rect2i(Vector2i.ZERO, Rig.SIZE)


func _initialize() -> void:
	var total := Rig.NPC_START+2
	var rows := ceili(float(total) / Rig.COLUMNS)
	var sheet := Image.create_empty(Rig.SIZE.x * Rig.COLUMNS, Rig.SIZE.y * rows, false, Image.FORMAT_RGBA8)
	for layer in [Rig.UNARMED, Rig.LANCE, Rig.COMBAT]:
		for row in Rig.ROWS:
			for phase in (Rig.BODY_COUNT if layer == Rig.COMBAT else Rig.COUNT):
				var painter := Model.new()
				var frame := painter.render(row,phase,layer)
				if painter.invalid:
					quit(1)
					return
				var used := frame.get_used_rect()
				if not used.has_area() or not RECT.grow(-1).encloses(used):
					printerr("旅人画格为空或触边：", layer, "/", row, "/", phase, " ", used)
					quit(1)
					return
				var index := Rig.cell(row, phase, layer)
				sheet.blit_rect(frame, RECT, Rig.area(index).position)
	for kind in 2:
		sheet.blit_rect(_merchant(kind), RECT, Rig.area(Rig.NPC_START + kind).position)
	var error := sheet.save_png(OUT)
	if error != OK:
		printerr("生成失败 ", error_string(error))
		quit(1)
		return
	print("旅人像素图集 ", total, " 格 ", sheet.get_size(), " → ", OUT)
	quit()


func _merchant(kind: int) -> Image:
	var sprite := Figure.new().render(0, 8, Rig.UNARMED)
	var tint := Color("59334b") if kind == 0 else Color("245250")
	var hair := Color("754632") if kind == 0 else Color("55607a")
	for y in Rig.SIZE.y:
		for x in Rig.SIZE.x:
			var c := sprite.get_pixel(x, y)
			if c.a > 0. and c.r > .09 and c.r < .57 and absf(c.r - c.b) < .06:
				var dye := hair if y < 47 else tint
				sprite.set_pixel(x, y, dye.lerp(Color.WHITE, clampf(c.r - .18, 0., 1.)).darkened(maxf(0., .18 - c.r)))
	sprite.resize(108, 84, Image.INTERPOLATE_NEAREST)
	var canvas := Image.create_empty(Rig.SIZE.x, Rig.SIZE.y, false, Image.FORMAT_RGBA8)
	canvas.blit_rect(sprite, Rect2i(0, 0, 108, 84), Vector2i(18, 26))
	return canvas
