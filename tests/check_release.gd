extends SceneTree
## 用编辑器的 --main-pack 加载实际交付的 Windows 程序。测试脚本从工程目录外部指定。

var _gs: Node
var _failures := 0
var _checks := 0


func _initialize() -> void:
	await process_frame
	if not FileAccess.file_exists("res://project.binary") or FileAccess.file_exists("res://project.godot"):
		printerr("[FAIL] 请在独立的构建目录通过 --main-pack 加载导出程序，详见 README。")
		quit(1)
		return
	create_timer(45.0, true, false, true).timeout.connect(_timeout)
	_gs = root.get_node("GameState")
	_gs.guest_inventory = true
	_gs.sandbox = true
	var controls := root.get_node("InputConfig")
	controls.sandbox = true
	controls.reset_defaults()
	_gs._restore({"caught": [], "gold": 100, "trial_records": {"calm": {"wins": 1}},
		"hunts_unlocked": true, "reef_materials": {"jelly": 1, "sandcrab": 1}})
	_check(not FileAccess.file_exists("res://tests/check_release.gd"), "测试脚本位于导出包外")
	_check(not FileAccess.file_exists("res://tools/foley/layers.zip"), "脚步原始分层留在制作目录")
	for source in ["pets", "skills", "natures", "duel_skills"]:
		var path := "res://data/%s.json" % source
		_check(JSON.parse_string(FileAccess.get_file_as_string(path)) is Dictionary, "读取数据表 " + source)
	var art = load("res://tools/tide_art.gd")
	for family in PetData.families():
		var frames: Array = art.gait(family.id,0,32)
		_check(frames.size()==6 and frames[0].atlas.get_width()==192, "生成行走帧 " + family.id)
	for id in ["wood_bow","twin_lance","tide_sword","vista","ball","bag","reef_mail"]:
		_check(art.equipment_icon(id) is Texture2D,"绘制 "+id)
	for source in ["scenes/plain.tscn","scenes/forest.tscn","tools/pixel/artwork/motion.png","assets/palace/capital.png","assets/tide/wood_bow.png","assets/tide/riverbank.png",
			"assets/pixels/tiles3.png","assets/pixels/tree/atk_01.png","assets/companion_walk/watercat.png"]:
		_check(not ResourceLoader.exists("res://"+source),"已排除旧材质 "+source)
	for resource in ["assets/pixel/traveler.png","assets/pixel/lance_body.png","assets/pixel/lance_flash.png",
			"assets/pixel/tidelight.png","tools/pixel/stage.gd",
			"tools/duel/book.gd","tools/duel/battle.gd","tools/duel/contest.gd","tools/duel/hall.gd",
			"tools/duel/lobby.gd","tools/duel/skills.gd","tools/duel/board.gd","tools/duel/stage.gd",
			"tools/pixel/soil.gdshader","tools/pixel/firmament.gdshader","tools/pixel/sprite.gdshader",
			"tools/pixel/wave.gdshader","tools/pixel/diamonds.gdshader","tools/pixel/courtyard.gd",
			"tools/pixel/pavilion.gd","tools/pixel/cottage.gd","tools/world/yard.gd","tools/riverbank.gdshader",
			"tools/pixel/halls.gd","tools/pixel/pavilion.gdshader","tools/pixel/timber.gd",
			"tools/pixel/joinery.gd","tools/pixel/tiled_roof.gd","tools/pixel/stone_bridge.gd",
			"tools/garden.gd","tools/garden_book.gd","tools/garden_resident.gd","tools/garden_companion.gd",
			"tools/world/garden.gd","tools/world/garden_walk.gd","tools/pixel/garden_gate.gd","tools/harbor_actors.gd",
			"tools/sky_light.gdshader","tools/combat/weapon_pose.gd","assets/sound/whale.wav",
			"tools/combat/shot.gd","tools/combat/strike_area.gd","tools/combat/strike_art.gd","tools/arrow.gd",
			"tools/combat/targeting.gd","tools/pixel/travel_pose.gd","tools/pixel/traveler.gdshader","tools/pixel/present.gdshader",
			"assets/sound/wade_1.wav","assets/sound/wade_2.wav","assets/sound/wade_3.wav",
			"assets/sound/puddle_1.wav","assets/sound/puddle_2.wav","assets/sound/puddle_3.wav"]:
		_check(load("res://" + resource)!=null,"加载 "+resource)
	var sound := root.get_node("Combat")
	var music := root.get_node("Music")
	music.set_volume(30)
	for id in ["court", "bridges", "ginkgo", "kites", "breakers", "triumph"]:
		var song := load("res://assets/music/%s.ogg" % id) as AudioStreamOggVorbis
		_check(song != null and song.get_length() > 7.0 and music._voices[id].stream == song, "配乐 " + id)
	_check(sound.CUES.size()==75,"正式音效库")
	for id in sound.CUES:
		var sample: AudioStreamWAV = sound.CUES[id]
		_check(sample.mix_rate==44100 and sample.get_length()>.1 and
				((id in sound.AIR)==(sample.loop_mode==AudioStreamWAV.LOOP_FORWARD)),"可播放 "+id)
	_gs.world_seed = 19527
	for area in ["city", "garden", "wild", "home", "arena"]:
		if change_scene_to_file("res://scenes/%s.tscn" % area) != OK:
			_check(false, "加载场景 " + area)
			continue
		await scene_changed
		await physics_frame
		_check(current_scene.has_node("Player"), "进入 " + area)
		var stage := root.get_node("PixelStage")
		_check(stage.zone==area and current_scene.get_node("Player").has_node("Upright"),"等距场景 "+area)
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			_check(stage._views.size()==3 and not stage._views.Terrain.get_texture().get_image().is_empty(),
				"离屏渲染 "+area)
			if area=="city":
				var halls := stage._scenery._halls as SubViewport
				_check(halls != null and halls.get_texture().get_image().get_used_rect().has_area(),
					"发布版皇城有实际屋架图像")
			if area=="home":
				_check(stage._scenery.sheet.entries.home_house.size()==3, "发布版包含三种家园宅院")
		match area:
			"city":
				_check_harbor()
				var capital = load("res://tools/capital.gd")
				_check(current_scene._nearest(capital.GARDEN.at-capital.FEET).get("action")=="garden"
					and current_scene._nearest(capital.REGISTER.at-capital.FEET).get("action")=="register","北门与花园名册")
				_check(current_scene._nearest(capital.EXIT.at-capital.FEET).get("action")=="wild" and
					current_scene._nearest(capital.GATES[1].at-capital.FEET).is_empty(),"只在桥上或桥南出城")
			"garden":
				var visitor := PetData.make_instance("watercat",1,13,"renzhen")
				_gs.storage.append(visitor)
				_gs.companions_changed.emit()
				for i in 3: await physics_frame
				var resident: Node2D = current_scene._resident(visitor)
				_check(is_instance_valid(resident) and resident.sprite.texture!=null,"寄养精灵可散步")
				current_scene._book.open(visitor)
				_check(_gs.active_panel==current_scene._book,"花园名册与个体详情")
				_press(KEY_ESCAPE)
				_gs.storage.pop_back()
			"wild":
				await _check_handling()
				_check_field(area)
			"home":
				_check_farm()
			"arena":
				current_scene._start_wave()
				current_scene.hero.take_damage(2000)
				current_scene.ui._report()
				_check(current_scene.wave_log.size() == 1 and paused, "竞技场结算与战报")
				_press(KEY_ESCAPE)
				_press(KEY_M)
				await scene_changed
				_check(not paused and current_scene.name == "City", "回港恢复操作")
	# 以真实时钟等待结算音播放完，避免主循环在音频线程还持有 WAV 时直接退出。
	music.set_volume(0)
	_check(music._voices.values().all(func(v): return not v.playing), "停止背景音乐")
	if DisplayServer.get_name()!="headless":
		var until := Time.get_ticks_msec()+2500
		for voice in sound._voices.values():
			if voice is AudioStreamPlayer:
				while voice.playing and Time.get_ticks_msec()<until:
					await process_frame
				_check(not voice.playing,"结算后音效正常结束")
		sound.set_volume(0)
		await create_timer(.12,true,false,true).timeout
		_check(sound._air_voices.values().all(func(v): return not v.playing),"静音立即停止循环环境声")
	else:
		OS.delay_msec(200)
	print("[check_release] %d / %d %s" % [_checks - _failures, _checks, "PASS" if not _failures else "FAIL"])
	quit(1 if _failures else 0)


func _check_harbor() -> void:
	_press(KEY_M)
	var guide := current_scene.get_node("PortGuide")
	_check(_gs.active_panel == guide, "港口指南")
	_press(KEY_2)
	var hall := current_scene.get_node_or_null("DuelHall")
	_check(hall!=null and _gs.active_panel==hall and paused,"打开精灵对战")
	if hall:
		hall.lobby.team_size(2)
		hall.lobby.start()
		_check(hall.board!=null and hall.board.battle.fighters.size()==4,"无收藏时可以借用双打陪练")
		if hall.board:
			hall.board.confirm()
			hall.board.confirm()
			hall.board.skip()
			_check(hall.board.history.size()==4 and hall.board.battle.round_no==2,"发布版双打完整回合")
		hall._lobby()
		hall._close()
		_check(_gs.active_panel==guide,"对战退出后恢复指南")
	guide.open("smith", true)
	guide._forge_mail()
	guide._wear_mail()
	_check(_gs.equipped_armor == "reef_mail" and _gs.material_count("jelly") == 0
		and _gs.material_count("sandcrab") == 0, "潮鳞甲材料消耗与穿戴")
	guide.open("charms", true)
	guide._forge("calm")
	guide._wear("calm")
	_check(_gs.equipped_charm == "calm" and _gs.gold == 40, "饰品打造与穿戴")
	_press(KEY_M)
	_gs.player_skills.gain(36)
	_press(KEY_TAB)
	var bag := current_scene.get_node("Bag")
	_check(_gs.active_panel == bag and bag._cells.has("reef_mail") and not bag._cells.has("reef_helm")
		and not bag._cells.has("jelly"), "物品栏仅显示已获得的物品")
	bag._skills.pressed.emit()
	var tree = bag._tree_page
	tree._nodes.guard[0].pressed.emit()
	tree._learn_button.pressed.emit()
	_check(_gs.player_skills.points == 0 and current_scene.get_node("Player").max_hp == 103, "技能树学习磐礁")
	_press(KEY_ESCAPE)


func _check_handling() -> void:
	var stage := root.get_node("PixelStage")
	var hero := current_scene.get_node("Player")
	var original: String = _gs.equipped_weapon
	_gs.equipped_weapon = "twin_lance"
	var target := get_first_node_in_group("monsters") as Node2D
	for enemy in get_nodes_in_group("monsters"):
		enemy.set_physics_process(false)
		enemy.position = hero.position + Vector2(250,250)
	target.position = hero.position + Vector2(30,0)
	var zoom: int = stage.lens.zoom_step
	var event := InputEventMouseButton.new()
	event.pressed = true
	event.position = Vector2(320,190)
	event.button_index = MOUSE_BUTTON_WHEEL_UP
	root.push_input(event,true)
	_check(stage.lens.zoom_step == zoom+1, "发布包接收滚轮缩放")
	stage.lens.scroll(-1)
	hero.external_move = Vector2.LEFT
	await physics_frame
	await physics_frame
	_check(hero.velocity.x < 0. and hero.velocity.length() < hero.speed, "发布包起步逐步加速")
	_check(hero.locked_enemy == target and hero.facing_vec.x > .99, "发布包后撤锁敌")
	_check(hero._automatic and hero.weapon_pose.action == hero.weapon_pose.BASIC, "发布包近战自动起手")
	_check(hero.strike_area.get_parent()==hero,"发布包角色带有攻击范围显示")
	var screen: Vector2 = stage.shoulder(hero)+Vector2(116.,-21.)
	var ray: Vector4 = stage.bow_ray(hero,screen)
	var local: Vector2 = hero.weapon_pose.plane().basis_xform(Vector2(ray.x,ray.y)*ray.z)+Vector2.DOWN*ray.w
	_check((stage.shoulder(hero)+local*stage.lens.zoom).distance_to(screen)<.01,"发布包弓箭反投影和准星对齐")
	hero.external_move = Vector2.ZERO
	_gs.equipped_weapon = original


func _check_field(area: String) -> void:
	_check(current_scene.get_node("Player").max_hp == 103, "切图保留玩家技能 " + area)
	var families := {}
	var total := get_nodes_in_group("monsters").size()
	for monster in get_nodes_in_group("monsters"):
		families[monster.family_id] = true
		monster.retire()
	for family in ["jelly", "sandcrab"]:
		_check(families.has(family), "河滩栖息地 %s / %s" % [area, family])
	_check(current_scene.completed==int(total/6) and current_scene.progress==total%6,"完成探索")
	current_scene._hunt_type=current_scene.Land.CRAB
	_press(KEY_F)
	_check(current_scene.hunt_started and current_scene.monsters_left == 1, "精英追猎 " + area)


func _check_farm() -> void:
	current_scene._select(4)
	current_scene._place(Vector2i(5, 5))
	_press(KEY_B)
	_press(KEY_TAB)
	_check(_gs.active_panel == current_scene.get_node("Bag"), "家园行囊")
	_press(KEY_TAB)
	current_scene._manage.pressed.emit()
	var menu := current_scene.get_node("FarmMenu")
	menu._sow()
	_gs.complete_outing(0, 0, "")
	menu._harvest()
	_check(_gs.gold == 32 and _gs.dewfruit == 1, "家园播种与收获")
	_press(KEY_ESCAPE)


func _press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] ", label)


func _timeout() -> void:
	printerr("[FAIL] 导出包测试超时")
	quit(1)
