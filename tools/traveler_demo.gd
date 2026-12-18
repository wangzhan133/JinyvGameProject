extends SceneTree
## 直接审阅正式导出的透明图，不加载关卡或角色脚本。启动前将 APPDATA 指向独立临时目录。
## godot --path . --script res://tools/traveler_demo.gd [-- --frames]
## --frames 另写入 TRAVELER_PREVIEW_DIR/frame%04d.png，按 30 fps 编码。

const SOURCE := "res://build/WhaleRealm-Pixel/traveler"
const PREVIEW := "res://build/WhaleRealm-Pixel/preview"
const POSTER := Vector2i(2560, 1440)
const MOVIE := Vector2i(1920, 1080)
const FPS := 30
const INK := Color("19263b")
const GOLD := Color("eed39c")
const PAPER := Color("e5e1d7")
const RULE := Color("c4beb0")
const DIRECTIONS := {"S":"南", "SE":"东南", "E":"东", "NE":"东北", "N":"北", "NW":"西北", "W":"西", "SW":"西南"}
const WEAPONS := {"twin_lance":"双月长枪", "wood_bow":"木弓", "tide_sword":"潮汐短剑", "none":"徒手"}
# 装备、镜头题名、顺序、时长倍率、停留帧数、最终朝向。短促动作放慢以便逐帧审阅。
const REEL := [
	["twin_lance", "待机", ["idle"], 1., 0, "SE"],
	["twin_lance", "行走", ["start", "walk", "walk", "stop"], 1., 0, "SE"],
	["twin_lance", "奔跑", ["launch", "run", "run", "run"], 1., 0, "E"],
	["twin_lance", "急停", ["brake"], 1.4, 5, "E"],
	["twin_lance", "转身", ["launch", "run", "turn", "run"], 1.25, 0, "W"],
	["twin_lance", "闪避", ["dash", "brake"], 1.8, 3, "W"],
	["none", "踏步与奔跑", ["walk", "launch", "run", "run", "brake"], 1., 4, "NE"],
	["twin_lance", "受击", ["hurt"], 1.6, 5, "SE"],
	["twin_lance", "倒地", ["down"], 1., 9, "SE"],
	["twin_lance", "起身", ["rise"], 1.2, 6, "SE"],
	["wood_bow", "射击与箭雨", ["shot", "shot", "volley"], 1.55, 6, "E"],
	["tide_sword", "连击与回旋斩", ["cut_1", "cut_2", "cut_3", "cut_4", "rising_spin"], 1.25, 9, "SE"],
	["twin_lance", "四段连击", ["cut_1", "cut_2", "cut_3", "cut_4"], 1., 6, "E"],
	["twin_lance", "破晓", ["charge", "quick"], 1.4, 7, "E"],
]

var ui: Script
var manifest: Dictionary
var view: SubViewport
var equipment_label: Label
var action_label: Label
var frame_dir: String
var frame_index := 0


func _initialize() -> void:
	for name in ["GameState", "InputConfig"]:
		var singleton := root.get_node_or_null(name)
		if singleton:
			singleton.set("sandbox", true)
			if name == "GameState":
				singleton.set("guest_inventory", true)
	await process_frame
	if DisplayServer.get_name() == "headless":
		printerr("角色预览需要图形模式。")
		quit(1)
		return
	ui = load("res://tools/harbor_ui.gd")
	var path := SOURCE.path_join("frames.json")
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not data is Dictionary or not data.has_all(["standing", "columns", "sheets", "cell", "feet"]):
		printerr("请先运行 tools/build_traveler_frames.gd 生成 ", path)
		quit(1)
		return
	manifest = data
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PREVIEW)) != OK:
		printerr("无法创建预览目录：", PREVIEW)
		quit(1)
		return
	var ok := await _poster()
	if ok and "--frames" in OS.get_cmdline_user_args():
		frame_dir = OS.get_environment("TRAVELER_PREVIEW_DIR")
		if frame_dir.is_empty():
			frame_dir = PREVIEW.path_join("traveler_frames")
		frame_dir = ProjectSettings.globalize_path(frame_dir)
		if DirAccess.make_dir_recursive_absolute(frame_dir) != OK:
			printerr("无法创建动作帧目录：", frame_dir)
			ok = false
		else:
			ok = await _movie()
	if view:
		view.queue_free()
	await process_frame
	quit(0 if ok else 1)


func _stage(size: Vector2i) -> void:
	if view:
		view.queue_free()
	view = SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.gui_disable_input = true
	view.world_2d = World2D.new()
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	ui.rect(view, Rect2(Vector2.ZERO, size), PAPER)


func _header(width: int, height: int, action: String) -> void:
	ui.rect(view, Rect2(0, 0, width, height), INK)
	ui.rect(view, Rect2(0, height - 4, width, 4), GOLD)
	ui.label(view, Rect2(72, -3, 150, height), "鲸域", 55, GOLD)
	ui.rect(view, Rect2(225, height / 2 - 23, 2, 42), Color("807763"))
	equipment_label = ui.label(view, Rect2(268, -2, 420, height), WEAPONS.twin_lance, 40, Color("f6f1e7"))
	action_label = ui.label(view, Rect2(width - 570, -2, 498, height), action, 36, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)


func _sprite(image: Image, top_left: Vector2i, zoom: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(image)
	s.centered = false
	s.position = top_left
	s.scale = Vector2.ONE * zoom
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.add_child(s)
	return s


# 在低分辨率底图逐行画圆、台面和脚底投影，整倍放大，不插值角色像素。
func _oval(image: Image, center: Vector2i, radii: Vector2i, color: Color) -> void:
	for y in range(-radii.y, radii.y + 1):
		var dx := roundi(radii.x * sqrt(1. - pow(y / (radii.y + .5), 2.)))
		image.fill_rect(Rect2i(center.x - dx, center.y + y, dx * 2 + 1, 1), color)


func _backdrop(size: Vector2i, feet: Vector2i, radius: int) -> void:
	var bg := Image.create_empty(size.x / 4, size.y / 4, false, Image.FORMAT_RGB8)
	var anchor := feet / 4
	for y in bg.get_height():
		var t := smoothstep(.1, .95, y / float(anchor.y))
		bg.fill_rect(Rect2i(0, y, bg.get_width(), 1), Color("919eab").lerp(Color("ded4be"), t))
	var moon := Vector2i(anchor.x, anchor.y - radius / 4 - 10)
	_oval(bg, moon, Vector2i.ONE * (radius / 4), Color("f2e3bf"))
	bg.fill_rect(Rect2i(0, anchor.y - 7, bg.get_width(), bg.get_height() - anchor.y + 7), Color("c3c0b5"))
	bg.fill_rect(Rect2i(0, anchor.y - 7, bg.get_width(), 1), Color("a5a69f"))
	_oval(bg, anchor, Vector2i(radius / 8, 5), Color("a2a19a"))
	_oval(bg, anchor, Vector2i(radius / 12, 3), Color("858886"))
	_sprite(bg, Vector2i.ZERO, 4)


func _pair(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))


func _read(relative: String) -> Image:
	var path := SOURCE.path_join(relative)
	if FileAccess.file_exists(path):
		var image := Image.load_from_file(path)
		if image and not image.is_empty():
			return image
	printerr("无法读取正式角色图：", path)
	return null


func _poster() -> bool:
	_stage(POSTER)
	var lead := Vector2i(452, 1252)
	_backdrop(Vector2i(1024, POSTER.y), lead, 428)
	_header(POSTER.x, 160, "八向站姿")
	ui.rect(view, Rect2(1024, 160, 2, 1280), Color("99958a"))
	ui.rect(view, Rect2(1096, 798, 1392, 2), RULE)
	var standing: Dictionary = manifest.standing
	var pivot := _pair(standing.feet)
	var columns: Array = manifest.columns
	for i in columns.size():
		var dir: String = columns[i]
		var path := String(standing.file).format({"equipment":"twin_lance", "direction":dir})
		var image := _read(path)
		if not image or image.get_size() != _pair(standing.size):
			return false
		if dir == "SE":
			_sprite(image, lead - pivot * 11, 11)
		var feet := Vector2i(1260 + 356 * (i % 4), 622 + 624 * (i / 4))
		var shade := Image.create_empty(49, 5, false, Image.FORMAT_RGBA8)
		_oval(shade, Vector2i(24, 2), Vector2i(24, 2), Color("c6c1b6"))
		_sprite(shade, feet - Vector2i(98, 8), 4)
		_sprite(image, feet - pivot * 4, 4)
		ui.label(view, Rect2(feet.x - 132, feet.y + 41, 264, 66), DIRECTIONS[dir], 35, INK, HORIZONTAL_ALIGNMENT_CENTER)
	await process_frame
	await RenderingServer.frame_post_draw
	var path := PREVIEW.path_join("Traveler.png")
	if view.get_texture().get_image().save_png(path) != OK:
		printerr("无法保存立绘：", path)
		return false
	print("Traveler → ", ProjectSettings.globalize_path(path))
	return true


func _movie() -> bool:
	_stage(MOVIE)
	var feet := Vector2i(960, 920)
	_backdrop(MOVIE, feet, 348)
	_header(MOVIE.x, 124, "")
	var actor := Sprite2D.new()
	actor.centered = false
	actor.region_enabled = true
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.add_child(actor)
	var previous := ""
	for scene in REEL:
		equipment_label.text = WEAPONS[scene[0]]
		action_label.text = scene[1]
		var names: Array = scene[2]
		var target: int = manifest.columns.find(scene[5])
		var turn := names.find("turn")
		var right_foot := false
		for i in names.size():
			var direction := posmod(target + 4, 8) if i < turn else target
			if names[i] != "run":
				right_foot = names[i] == "launch"
			var name := "%s/%s.png" % [scene[0], names[i]]
			var sheet_info: Dictionary = manifest.sheets.get(name,{})
			var durations: Array = sheet_info.get("durations_ms", [])
			var cell := _pair(sheet_info.get("cell",manifest.cell))
			if durations.is_empty() or direction < 0:
				printerr("动作索引不完整：", name)
				return false
			if name != previous:
				var pivot := _pair(sheet_info.get("feet",manifest.feet))
				var zoom := mini(7,(MOVIE.x-feet.x)/(cell.x-pivot.x))
				actor.scale = Vector2.ONE*zoom
				actor.position = feet-pivot*zoom
				var sheet := _read(name)
				if not sheet or sheet.get_size() != cell * Vector2i(manifest.columns.size(), durations.size()):
					printerr("动作图集尺寸错误：", name)
					return false
				actor.texture = ImageTexture.create_from_image(sheet)
				previous = name
			# 按累计时间取整，避免逐格取整在整段连击中累积误差。
			var elapsed := 0.
			var emitted := 0
			var steps := durations.size()
			if scene[0] == "twin_lance" and i < names.size() - 1 and manifest.sheets[name].has("link_frame"):
				steps = int(manifest.sheets[name].link_frame)
			for row in steps:
				elapsed += float(durations[row]) * float(scene[3]) * FPS / 1000.
				var count := roundi(elapsed) - emitted
				emitted += count
				if i == names.size() - 1 and row == durations.size() - 1:
					count += int(scene[4])
				if count <= 0:
					continue
				var frame := (row + steps / 2) % steps if right_foot and names[i] == "run" else row
				actor.region_rect = Rect2(Vector2i(direction, frame) * cell, cell)
				if not await _expose(count):
					return false
		print(scene[1], " → ", frame_index)
	print(frame_index, " frames at ", FPS, " fps → ", frame_dir)
	return true


func _expose(count: int) -> bool:
	await process_frame
	await RenderingServer.frame_post_draw
	var first := frame_dir.path_join("frame%04d.png" % frame_index)
	if view.get_texture().get_image().save_png(first) != OK:
		printerr("无法写入动作帧：", first)
		return false
	frame_index += 1
	for _tick in count - 1:
		var next := frame_dir.path_join("frame%04d.png" % frame_index)
		if DirAccess.copy_absolute(first, next) != OK:
			printerr("无法写入动作帧：", next)
			return false
		frame_index += 1
	return true
