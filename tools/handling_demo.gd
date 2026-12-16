extends SceneTree
## 以固定按键和站位复现 18 秒实机片段。使用内存进度，录制前先建好输出目录。
## godot --path . --fixed-fps 60 --write-movie build/shot.png --script res://tools/handling_demo.gd
## 只注入移动键和滚轮，不直接调用攻击接口。
var game: Node
var stage: Node
var hero: Node2D
var foe: Node2D
var title: Label
var detail: Label
var held := []
var tick := 0


func _initialize() -> void:
	await process_frame
	game = root.get_node("GameState")
	game.sandbox = true
	game.guest_inventory = true
	game._restore({"caught":[], "gold":200, "balls":6, "equipped_weapon":"twin_lance", "sky_minutes":540})
	var controls := root.get_node("InputConfig")
	controls.sandbox = true
	controls.sound_level = 80
	controls.reset_defaults()
	stage = root.get_node("PixelStage")
	var field: Node = load("res://scenes/wild.tscn").instantiate()
	field.world_seed = 19527
	root.add_child(field)
	current_scene = field
	field.set_physics_process(false)
	hero = field.get_node("Player")
	for monster in get_nodes_in_group("monsters"):
		monster.set_physics_process(false)
		monster.hide()
		if monster.family_id == "emberfox":
			foe = monster
	hero.position = Vector2(-55,41)
	hero._dir8(Vector2.RIGHT)
	hero.show_motion("idle",0.)
	_caption()
	RenderingServer.frame_pre_draw.connect(_overlay)
	for i in 1080:
		tick = i
		match i:
			16, 293: _keys([KEY_S,KEY_D])
			100, 397, 547, 641, 891: _keys([])
			114, 119, 124, 129, 134: _wheel(MOUSE_BUTTON_WHEEL_DOWN)
			201, 206, 211, 216, 221: _wheel(MOUSE_BUTTON_WHEEL_UP)
			253:
				hero.position = Vector2(-384,-108)
				game.sky.local_minutes = 900.
				title.text = "雨洼与河水"
			495:
				hero.position = Vector2(0,0)
				game.sky.local_minutes = 573.
				_place_foe(87.)
				title.text = "自动锁敌"
				_wheel(MOUSE_BUTTON_WHEEL_UP)
			526: _keys([KEY_A])
			596, 863: _keys([KEY_D])
			633: title.text = "双月长枪"
			852:
				hero.position = Vector2(8,8)
				game.equipped_weapon = "tide_sword"
				if is_instance_valid(foe):
					foe.hide()
				foe = field._make_monster(hero.position,0)
				field.add_child(foe)
				foe.set_physics_process(false)
				_place_foe(76.)
				title.text = "潮汐短剑"
		await process_frame
	root.get_node("Combat").set_volume(0)
	for i in 10: await process_frame
	quit()


func _place_foe(distance: float) -> void:
	foe.position = hero.position + stage.lens.axis(Vector2.RIGHT)*distance
	foe.show()
	foe._spot_check()
	foe._update_labels()
	foe._alert.hide()


func _keys(next: Array) -> void:
	for code in held+next:
		var event := InputEventKey.new()
		event.pressed = code in next
		event.keycode = code
		event.physical_keycode = code
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	held = next


func _wheel(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = Vector2(320,190)
	event.pressed = true
	event.button_index = button
	root.push_input(event,true)


func _caption() -> void:
	var ui: Script = load("res://tools/harbor_ui.gd")
	var bar := CanvasLayer.new()
	bar.layer = 70
	root.add_child(bar)
	var card: Panel = ui.card(bar,Rect2(14,14,276,30),Color("0d202ff2"),Color("d1ac6a"))
	ui.icon(card,Rect2(6,4,22,22),load("res://tools/tide_art.gd").equipment_icon("compass"))
	title = ui.label(card,Rect2(32,0,102,30),"斜向移动",12,ui.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	ui.rect(card,Rect2(136,8,1,14),Color("987b50"))
	detail = ui.label(card,Rect2(140,0,132,30),"",11,ui.TEXT,HORIZONTAL_ALIGNMENT_CENTER)


func _overlay() -> void:
	current_scene.get_node("HUD").hide()
	root.get_node("Weather")._badge.hide()
	if tick < 114:
		var input := "D + S" if held else "静止" if hero.velocity.length()<.1 else "松开"
		detail.text = "%s    ·    速度 %02d" % [input,roundi(hero.velocity.length())]
	elif tick < 253:
		title.text = "滚轮缩放"
		detail.text = "视野倍率    × %.3f" % stage.lens.zoom
	elif tick < 495:
		detail.text = "D + S    ·    涉水脚步" if held else "停步"
	elif tick < 633:
		detail.text = "A    ·    后撤" if KEY_A in held else "D    ·    接近" if held else "保持朝向"
	elif hero.weapon_pose.action and hero._automatic:
		detail.text = "自动普攻    ·    第 %d 段" % (hero.weapon_pose.cut+1)
	else:
		detail.text = "D    ·    接近" if held else "未按攻击键"
