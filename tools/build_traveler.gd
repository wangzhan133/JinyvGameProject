extends SceneTree
## godot --headless --path . --script res://tools/build_traveler.gd
## 从原画、关节表和逐向补绘配方烘焙正式图集。运行游戏不再逐像素绘制身体。
const Rig := preload("res://tools/pixel/traveler.gd")
const Figure := preload("res://tools/pixel/artwork/figure.gd")
const Heads := preload("res://tools/pixel/artwork/faces.gd")
const Cuts := preload("res://tools/pixel/artwork/cuts.gd")
const OUT := "res://assets/pixel/traveler.png"
const RECT := Rect2i(Vector2i.ZERO, Rig.SIZE)
var source: Image


func _initialize() -> void:
	var motion: Texture2D = load("res://tools/pixel/artwork/motion.png")
	source = motion.get_image() if motion else null
	if not source or source.get_size() != Rig.SIZE * Vector2i(8, 9) or Rig.Motion.CELLS.size() != Rig.COUNT:
		printerr("缺少 65 格动作原画或关节数据。")
		quit(1)
		return
	var total := Rig.STRIKE_START + Rig.STRIKE_ROWS.size() * Rig.STRIKE_COUNT
	var rows := ceili(float(total) / Rig.COLUMNS)
	var sheet := Image.create_empty(Rig.SIZE.x * Rig.COLUMNS, Rig.SIZE.y * rows, false, Image.FORMAT_RGBA8)
	for layer in [Rig.UNARMED, Rig.LANCE, Rig.COMBAT]:
		for row in Rig.ROWS:
			for phase in (Rig.BODY_COUNT if layer == Rig.COMBAT else Rig.COUNT):
				var frame: Image
				if layer == Rig.LANCE and (row in [1,2] or phase >= 54):
					frame = _lateral(row, phase)
				else:
					frame = Figure.new().render(row, phase, layer)
				var used := frame.get_used_rect()
				if not used.has_area() or not RECT.grow(-1).encloses(used):
					printerr("旅人画格为空或触边：", layer, "/", row, "/", phase, " ", used)
					quit(1)
					return
				var index := Rig.cell(row, phase, layer)
				sheet.blit_rect(frame, RECT, Rig.area(index).position)
	for kind in 2:
		sheet.blit_rect(_merchant(kind), RECT, Rig.area(Rig.NPC_START + kind).position)
	for j in Rig.STRIKE_ROWS.size():
		for i in Rig.STRIKE_COUNT:
			var attack := Figure.new().attack(Rig.STRIKE_ROWS[j], i, Cuts.POSES[i])
			var offset := Rig.STRIKE_START + j * Rig.STRIKE_COUNT + i
			if not attack.get_used_rect().has_area() or not RECT.grow(-1).encloses(attack.get_used_rect()):
				printerr("长枪画格触边：", j, "/", i, " ", attack.get_used_rect())
				quit(1)
				return
			sheet.blit_rect(attack, RECT, Rig.area(offset).position)
	var error := sheet.save_png(OUT)
	if error != OK:
		printerr("生成失败 ", error_string(error))
		quit(1)
		return
	print("旅人像素图集 ", total, " 格 ", sheet.get_size(), " → ", OUT)
	quit()


func _lateral(row: int, phase: int) -> Image:
	var tile := Vector2i(phase % 8, phase / 8) * Rig.SIZE
	var frame := source.get_region(Rect2i(tile, Rig.SIZE))
	var pose: Array = Rig.Motion.CELLS[phase]
	# 静立是斜前，行进时转向正侧。另一机位换用手绘发型与五官，保留衣摆相位。
	if phase < 38 and (pose[17] != row or phase == 16):
		var center := Rig.FEET + Vector2i(pose[0], pose[1])
		var face := Heads.draw(row, phase == 16)
		frame.blend_rect(face, Rect2i(0,0,26,26), center - Vector2i(13,13))
	return frame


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
