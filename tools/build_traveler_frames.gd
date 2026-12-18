extends SceneTree
## 在透明视口按游戏自身的握点、肢体、武器和特效出图。无需进入关卡，也不读写游戏进度。
## godot --path . --script res://tools/build_traveler_frames.gd
const Art := preload("res://tools/tide_art.gd")
var Pose: Script
const Stride := Art.Stride
const OUT := "res://build/WhaleRealm-Pixel/traveler"
const CELL := Vector2i(256, 256)
const ANCHOR := Vector2i(128, 156)
# 破晓的枪芒可到 136 单位，向北还需容纳肩线高度，单独扩展这两张动作表。
const PIERCE_CELL := Vector2i(304, 352)
const PIERCE_ANCHOR := Vector2i(152, 216)
const CROP := Rect2i(56, 52, 144, 128)
const EQUIPMENT := ["twin_lance", "none", "wood_bow", "tide_sword"]
const ROWS := 16

var view := SubViewport.new()
var samples: Array[Node2D] = []
var clips := {}
var failed := false


func _initialize() -> void:
	await process_frame
	Pose = load("res://tools/combat/weapon_pose.gd")
	if DisplayServer.get_name() == "headless":
		printerr("出图需要图形模式。")
		quit(1)
		return
	for dir in EQUIPMENT + ["standing"]:
		var folder := ProjectSettings.globalize_path(OUT.path_join(dir))
		if DirAccess.make_dir_recursive_absolute(folder) != OK:
			printerr("无法创建目录 ", folder)
			quit(1)
			return
	_prepare()
	for item in EQUIPMENT:
		for clip in Stride.CLIPS:
			await _render(item, clip)
		if item in ["tide_sword", "twin_lance"]:
			for cut in 4:
				await _render(item, "cut_%d" % (cut + 1), Pose.BASIC, cut)
			if item == "twin_lance":
				await _render(item, "charge", Pose.SPECIAL)
				await _render(item, "quick", Pose.SPECIAL, 1)
				continue
			await _render(item, "rising_spin", Pose.SPECIAL, 1)
		else:
			await _render(item, "shot" if item == "wood_bow" else "punch", Pose.BASIC)
		await _render(item, "volley" if item == "wood_bow" else "spin", Pose.SPECIAL)
	var data := {
		"columns": Art.DIRECTIONS,
		"rows": "从上到下按时间顺序读取，每帧时长见 durations_ms",
		"cell": [CELL.x, CELL.y],
		"feet": [ANCHOR.x, ANCHOR.y],
		"standing": {"file": "standing/{equipment}-{direction}.png", "size": [CROP.size.x, CROP.size.y], "feet": [ANCHOR.x - CROP.position.x, ANCHOR.y - CROP.position.y]},
		"sheets": clips,
	}
	var index := FileAccess.open(OUT.path_join("frames.json"), FileAccess.WRITE)
	if index == null:
		printerr("无法写入 frames.json")
		quit(1)
		return
	index.store_string(JSON.stringify(data, "\t", true, true) + "\n")
	index.close()
	print(clips.size(), " sheets, 32 stills → ", ProjectSettings.globalize_path(OUT))
	view.queue_free()
	await process_frame
	quit(1 if failed else 0)


func _prepare() -> void:
	view.size = CELL * Vector2i(8, ROWS)
	view.disable_3d = true
	view.transparent_bg = true
	view.gui_disable_input = true
	view.world_2d = World2D.new()
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	for i in 8 * ROWS:
		var pivot := Node2D.new()
		var sprite := Sprite2D.new()
		sprite.position = Vector2(Art.Traveler.SIZE) * .5 - Art.Traveler.ORIGIN
		pivot.add_child(sprite)
		pivot.add_child(Pose.new())
		view.add_child(pivot)
		samples.append(pivot)


func _render(item: String, name: String, action := 0, cut := 0) -> void:
	var body := action == 0
	var phases: Array = Stride.CLIPS[name] if body else []
	var count := phases.size() if body else 14 if action == Pose.SPECIAL else 12
	if item == "twin_lance" and not body:
		count = Pose.LANCE_SHOTS[4 + cut if action == Pose.SPECIAL else cut][1]
	var long_thrust: bool = item == "twin_lance" and action == Pose.SPECIAL
	var cell := PIERCE_CELL if long_thrust else CELL
	var anchor := PIERCE_ANCHOR if long_thrust else ANCHOR
	view.size = cell * Vector2i(8,14 if long_thrust else ROWS)
	var durations := []
	var contact := -1.
	for i in samples.size():
		var f := i / 8
		var dir := i % 8
		var sample := samples[i]
		sample.visible = f < count
		if f >= count:
			continue
		sample.position = Vector2(Vector2i(dir,f)*cell+anchor)-Vector2(0,8)
		var sprite := sample.get_child(0) as Sprite2D
		var pose := sample.get_child(1) as Node2D
		var phase: int = phases[f] if body else Stride.STILL
		var shown := posmod(dir + Stride.turn_offset(phase), 8)
		sprite.visible = body
		sprite.flip_h = shown > 4
		sprite.texture = Art.hero_frame(mini(shown, 8 - shown), phase, int(item == "twin_lance"))
		pose.carry(item, shown, phase)
		var face := Vector2.from_angle((2 - dir) * PI / 4.)
		pose.pose_at(action, face, 0., cut)
		if body:
			if dir == 0:
				durations.append(snappedf(1000. / float(Stride.FPS[name]), .01))
		else:
			var step: float = pose.duration() / count
			contact = pose.contact_time()
			pose.pose_at(action, face, step * f + .00001, cut)
			if dir == 0:
				durations.append(snappedf(step * 1000., .01))
	await process_frame
	await RenderingServer.frame_post_draw
	var full := view.get_texture().get_image()
	var strip := full.get_region(Rect2i(Vector2i.ZERO, cell * Vector2i(8, count)))
	var path := item + "/" + name + ".png"
	_save(strip, path)
	var info := {"durations_ms": durations, "loop": name in Stride.LOOP}
	if long_thrust:
		info["cell"]=[cell.x,cell.y]
		info["feet"]=[anchor.x,anchor.y]
	if contact >= 0.:
		info["contact_ms"] = roundi(contact * 1000.)
	if item == "twin_lance" and action == Pose.BASIC:
		info["link_frame"] = Pose.LANCE_LINK[cut]
	clips[path] = info
	for f in count:
		for dir in 8:
			var tile := strip.get_region(Rect2i(Vector2i(dir,f)*cell,cell))
			var used := tile.get_used_rect()
			if not used.has_area() or not Rect2i(Vector2i.ONE, cell - Vector2i(2, 2)).encloses(used):
				printerr("画格为空或越界 ", path, " ", dir, "/", f, " ", used)
				failed = true
			if name == "idle" and f == 0:
				if not CROP.encloses(used):
					printerr("站姿裁切越界 ", path, " ", dir)
					failed = true
				_save(tile.get_region(CROP), "standing/%s-%s.png" % [item, Art.DIRECTIONS[dir]])


func _save(data: Image, relative: String) -> void:
	if data.save_png(OUT.path_join(relative)) != OK:
		printerr("保存失败 ", relative)
		failed = true
