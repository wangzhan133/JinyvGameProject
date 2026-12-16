extends SceneTree
## Godot --headless --path . --script res://tests/check_adventure.gd
## 通过实际场景和输入事件覆盖旧档、编队、捕捉、野外和家园；所有改动只在内存里进行。

var gs: Node
var controls: Node
var _checks := 0
var _failed := 0


func _initialize() -> void:
	await process_frame
	gs = root.get_node("GameState")
	controls = root.get_node("InputConfig")
	gs.sandbox = true
	controls.sandbox = true
	controls.reset_defaults()
	_progress()
	_economy()
	await _city()
	await _field()
	await _warnings()
	await _companions()
	await _home()
	await _charms()
	await _hunt()
	await _reef_gear()
	await _new_catches()
	Engine.time_scale = 1.0
	print("[check_adventure] %d / %d PASS" % [_checks - _failed, _checks])
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		printerr("[FAIL] ", what)
		_failed += 1


func _press(code: Key) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	input.physical_keycode = code
	input.pressed = true
	root.push_input(input, true)
	var release := input.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release, true)


func _open_scene(id: String) -> Node:
	var scene: Node = load("res://scenes/" + id + ".tscn").instantiate()
	if id=="wild":
		scene.world_seed = 19527
	root.add_child(scene)
	current_scene = scene
	await process_frame
	await physics_frame
	return scene


func _progress() -> void:
	_check(not gs._valid_save({"caught": [null]}), "损坏的精灵列表不会覆盖备份")
	_check(not gs._valid_save({"caught": [], "balls": {}}), "异常货币字段被拒绝")
	var team := []
	for i in 7:
		team.append(PetData.make_instance("grass", 0, 5, "dadan"))
	var copy: Dictionary = team[6].duplicate(true)
	copy.level = 11
	copy.exp = 219
	gs._restore({"caught": team, "pet_index": 6, "pet_inst": copy, "balls": 14,
		"home_buildings": [{"id": "tree", "gx": 8, "gy": 4}]})
	_check(gs.caught.size() == 6 and gs.storage.size() == 1, "超额成员安全入仓")
	_check(gs.pet_index == 5 and is_same(gs.pet_inst, gs.caught[5]), "超额的出战精灵进入第六格")
	_check(gs.pet_inst.level == 11 and gs.pet_inst.exp == 219, "保留活跃副本进度")
	gs._gain_exp(1)
	_check(gs.pet_inst.form_id == "grass_2" and gs.pet_inst.level == 12, "12 级进化")
	gs.select_pet(0)
	gs.select_pet(5)
	_check(gs.pet_inst.form_id == "grass_2" and gs.pet_inst.exp == 0, "换宠后保留进化")
	gs._gain_exp(4207)
	_check(gs.pet_inst.form_id == "grass_3" and gs.pet_inst.level == 24 and gs.pet_inst.exp == 7, "连续升级至 24 级")
	gs.release_pet(1)
	_check(gs.pet_index == 4 and gs.pet_inst.level == 24, "放生同族时只移动槽号")
	_check(gs.take_from_storage(0) and gs.storage.is_empty(), "仓库取出")
	_check(not gs.store_pet(gs.pet_index), "出战成员不能误存")
	_check(gs.store_pet(0) and gs.pet_index == 3, "存入后出战槽更新")
	gs.select_pet(-1)
	gs._restore(JSON.parse_string(JSON.stringify(gs._snapshot())))
	_check(gs.pet_inst.is_empty() and gs.pet_index == -1, "读档时保持主动卸下")
	_check(gs.home_buildings.size() == 1 and gs.balls == 14, "家园与物品随存档保留")
	var first := PetData.make_instance("rock", 0, 5, "guzhi")
	var active := first.duplicate(true)
	active.exp = 73
	gs._restore({"caught": [first], "pet_inst": active})
	_check(gs.caught.size() == 1 and gs.pet_inst.exp == 73, "无槽号的旧档不复制出战精灵")
	gs._restore({"caught": [], "pet_inst": active})
	_check(gs.pet_index == 0 and gs.caught.size() == 1, "旧档独立的初始精灵占一格")
	gs._restore({"caught": [first], "pet_index": 0, "pet_inst": PetData.make_instance("treant", 0, 24, "wanpi")})
	_check(gs.caught.size() == 2 and gs.pet_inst.form_id == "treant_3", "旧档错位保留两只并补全进化")
	for family in PetData.families():
		var pet := PetData.make_instance(family.id, 0, 24, "renzhen")
		PetData.refresh_growth(pet)
		_check(pet.form_id == family.forms[2].id, "三阶 " + family.id)
	for element in PetData.GOOD_AGAINST:
		var other: String = PetData.GOOD_AGAINST[element]
		_check(PetData.multiplier(element, other) == 1.5 and PetData.multiplier(other, element) == 0.67,
			"元素关系 " + element)
	_check(PetData.multiplier("grass", "grass") == 1.0 and PetData.multiplier("", "fire") == 1.0, "同元素与无元素")


func _economy() -> void:
	gs.gold = 0
	gs.balls = 0
	_check(not gs.buy_balls(2) and not gs.buy_armor() and gs.gold == 0, "余额不足拒绝购买")
	gs.restock()
	gs.restock()
	_check(gs.balls == gs.FREE_SUPPLY, "补给只补到保底数量")
	gs.gold = gs.ARMOR_PRICE + 2 * gs.BALL_PRICE
	_check(not gs.buy_balls(-1) and not gs.buy_balls(100), "非法数量拒绝购买")
	_check(gs.buy_balls(2) and gs.gold == gs.ARMOR_PRICE and gs.balls == gs.FREE_SUPPLY + 2, "批量购买准确扣款")
	_check(gs.buy_armor() and gs.gold == 0 and gs.armor_owned, "防具首次购买")
	_check(gs.player_damage(10.0) == 10.0, "未穿戴时不减伤")
	gs.equipped_armor = "wood_armor"
	_check(is_equal_approx(gs.player_damage(7.0), 5.6) and is_equal_approx(gs.player_damage(11.0), 8.8), "护甲统一减伤两成")
	_check(gs.player_damage(0.5) == 1.0, "最小伤害为 1")
	gs.equipped_armor = ""
	gs.gold = 100
	_check(not gs.buy_armor() and gs.gold == 100, "已拥有防具不会二次扣款")
	gs.balls = 1
	_check(gs.reserve_ball() and not gs.reserve_ball(), "在途球不能重复投出")
	_check(gs._snapshot().balls == 1 and gs.available_balls() == 0, "在途存档不会提前扣球")
	gs.finish_throw(false)
	_check(gs.available_balls() == 1, "空投返还")


func _city() -> void:
	var scene := await _open_scene("city")
	var hero := scene.get_node("Player")
	var bag := scene.get_node("Bag")
	var pet := scene.get_node("Pet")
	_press(KEY_TAB)
	await process_frame
	_check(paused and gs.active_panel == bag and bag._panel.visible, "Tab 暂停并打开行囊")
	_check(bag._cells.has("wood_bow") and bag._cells.has("wood_armor") and bag._cells.has("ball"), "全部页展示已持有的装备和道具")
	_check(not bag._cells.has("reef_mail") and not bag._cells.has("jelly") and not bag._cells.has("fruit"),
		"未获得的装备、材料和补给不占格")
	bag._pick_equip("helmet")
	_check(bag._item.is_empty() and not bag._equip_button and not bag._cells.has("reef_helm"), "空穿戴槽不预览未获得物品")
	bag._skills.pressed.emit()
	_check(bag._cur == bag.Page.SKILLS and bag._skills.position.y < bag._body.position.y, "物品栏上方可打开技能")
	bag._tabs[2].pressed.emit()
	_check(bag._cells.keys() == ["ball"], "道具页只显示有库存的物品")
	gs.reserve_ball()
	bag._refresh()
	_check(bag._cells.is_empty() and bag._item.is_empty(), "没有可用物品时保留空格")
	gs.finish_throw(false)
	_press(KEY_1)
	_check(gs.pet_index == 0 and is_same(gs.pet_inst, gs.caught[0]), "数字切换使用同一记录")
	bag._on_tab(1)
	bag._cells["wood_armor"].pressed.emit()
	bag._equip_button.pressed.emit()
	_check(gs.equipped_armor == "wood_armor", "已购防具可穿戴")
	bag._do_equip()
	_check(gs.equipped_armor == "" and gs.armor_owned, "拥有与装备分离")
	_press(KEY_ESCAPE)
	await physics_frame
	await physics_frame
	_check(not paused and not gs.bag_open, "Esc 优先关闭行囊")
	_check(pet.style == "tank", "行囊换宠同步到场景")
	_press(KEY_Q)
	_check(gs.available_balls() == 1, "主城不会误投球")
	for spot in scene._spots:
		if spot.action not in ["pc", "shop"]:
			continue
		hero.position = spot.pos
		_press(KEY_F)
		_check(paused and gs.bag_open, "交互打开 " + spot.action)
		_press(KEY_TAB)
		_check(gs.active_panel != bag, "面板互斥 " + spot.action)
		_press(KEY_F)
		_check(not paused and not gs.bag_open, "交互关闭 " + spot.action)
	scene.queue_free()
	await process_frame


func _field() -> void:
	var all_families := {}
	for center in [Vector2.ZERO, Vector2(-1104,832)]:
		var area := str(center)
		var level := await _open_scene("wild")
		level.get_node("Player").position = center
		level._refresh(true)
		await process_frame
		var actor := level.get_node("Player")
		var pet := level.get_node("Pet")
		var enemies := get_nodes_in_group("monsters")
		_check(enemies.size() >= 6 and level.monsters_left == enemies.size(), "按区块生成可交互遭遇 " + area)
		var valid := true
		for m in enemies:
			all_families[m.family_id] = true
			var cell := Vector2i((m.position / 16.0).floor())
			m._repath_to(cell, Vector2i(actor.position / 16.0))
			valid = valid and not m.path.is_empty() and level.land.open_at(m.position)
			m.set_physics_process(false)
		_check(valid, "刷新点可达且走过不封路 " + area)
		_check(level.chunks.size()==25, "无边界时只模拟附近区块 " + area)
		var enemy: Node = enemies[0]
		_check(is_equal_approx(enemy.capture_chance(), 0.05), "满血捕捉率")
		enemy.position = actor.position + Vector2(260, 0)
		enemy.take_hit(1.0, actor.position)
		enemy._spot_check()
		_check(enemy._spotted, "远距离受击也会警戒")
		enemy.hp = enemy.max_hp * 0.5
		enemy.apply_status("wet", 2)
		enemy.apply_status("burn", 4)
		enemy.apply_status("root", 1)
		_check(is_equal_approx(enemy.capture_chance(), 0.70), "异常加成不重复累积")
		gs.marked_monster = enemy
		pet._pet_hit(enemy, 999.0, "", 0, 0)
		enemy._tick_statuses(4.0)
		_check(enemy.hp == 1 and enemy.capture_chance() == 1.0, "宠物与持续伤害给标记目标留血")
		actor._skill_cd = 5.0
		actor.add_tide(100.0)
		_check(actor.flood_t == 8.0 and actor._skill_cd == 1.0, "涨潮压缩当前战技冷却")
		gs.balls = 2
		while gs.caught.size() < gs.BAG_LIMIT:
			gs.catch_pet("rock", PetData.make_instance("rock", 0, 5, "danxiao"))
		var old_count: int = gs.storage.size()
		actor._throw_ball(Vector2.RIGHT)
		var ball := level.get_child(-1)
		ball._hit_monster(enemy)
		ball._hit_monster(enemy)
		_check(gs.storage.size() == old_count + 1 and gs.caught.size() == 6, "满包捕捉只入仓一次")
		_check(gs.balls == 1 and level.monsters_left == enemies.size()-1 and level.progress==1 and gs.marked_monster == null, "成功捕捉一次扣球并清标记")
		actor._throw_ball(Vector2.LEFT)
		_check(gs.available_balls() == 0, "离场前有在途球")
		gs.select_pet(-1)
		await physics_frame
		await physics_frame
		_check(not pet.visible and enemies[1]._get_target() == actor, "卸下的精灵不吸引攻击")
		gs.select_pet(0)
		level.queue_free()
		await process_frame
		_check(gs.available_balls() == 1, "切图返还未命中的球")
	_check(all_families.size() == PetData.families().size() and all_families.has("jelly") and all_families.has("sandcrab"),
		"同一片旷野可收集全部七族")


func _warnings() -> void:
	var scene := await _open_scene("wild")
	var player := scene.get_node("Player")
	for monster in get_nodes_in_group("monsters"):
		monster.set_physics_process(false)
	var center: Vector2 = player.position + Vector2(50, 0)
	for kind in [0, 1, 3, 4]:
		var mob: Node = scene._make_monster(center, kind)
		scene.add_child(mob)
		mob.set_physics_process(false)
		mob._begin_attack(player)
		var tele: Node = mob._tele
		_check(tele.covers(center + Vector2(-30, 0)), "预警内命中 %s" % kind)
		_check(not tele.covers(center + Vector2(0, 90)), "预警外安全 %s" % kind)
		if kind == 0:
			_check(not tele.covers(center + Vector2(-30, 14)), "离开冲锋边线不会被圆形余波击中")
		if kind == 4:
			mob._anim2.frame = 22
			mob._tick_treant_attack()
			_check(not mob._attack_hit_done, "地刺第 23 张未出伤")
			mob._anim2.frame = 23
			mob._tick_treant_attack()
			_check(mob._attack_hit_done and mob._tele == null, "第 24 张出伤并结束预警")
		mob.apply_status("root", 1.0)
		_check(mob._tele == null and mob._attack_t == 0.0 and not mob._attack_playing, "束缚取消预警和伤害 %s" % kind)
		mob.queue_free()
	scene.queue_free()
	await process_frame


func _companions() -> void:
	var rabbit := PetData.make_instance("grass", 0, 5, "guzhi")
	var other := PetData.make_instance("grass", 0, 5, "dadan")
	gs._restore({"caught": [rabbit, other], "pet_index": 0, "version": 2})
	var scene := await _open_scene("wild")
	var pet := scene.get_node("Pet")
	var monster := get_nodes_in_group("monsters")[0]
	for enemy in get_nodes_in_group("monsters"):
		enemy.set_physics_process(false)
	pet.set_physics_process(false)
	pet._cmd = 1
	monster.position = pet.position + Vector2(50, 0)
	pet._plant_spore(monster)
	var trap := get_nodes_in_group("spore_traps")[0]
	trap.set_physics_process(false)
	var before: float = monster.hp
	trap._physics_process(1.9)
	_check(monster.hp == before, "孢子菇未成熟时不触发")
	trap._physics_process(0.2)
	_check(monster.hp < before and monster.has_status("root") and trap.is_queued_for_deletion(), "成熟后引爆并束缚")
	pet.hp = 21.0
	pet._skill_cd = 3.0
	pet._deploy(other)
	_check(is_same(pet.instance, other) and pet.hp == pet.max_hp, "同族同形态分别出战")
	pet._deploy(rabbit)
	_check(pet.hp == 21.0 and is_equal_approx(pet._skill_cd, 3.0), "切换不刷新生命和冷却")
	pet.take_damage(9999)
	pet._deploy(other)
	pet._deploy(rabbit)
	_check(pet._downed and not pet.visible, "切换不能立即解除力竭")
	pet._deploy(other)
	pet._field_time += 8.1
	pet._deploy(rabbit)
	_check(not pet._downed and pet.hp == pet.max_hp / 2.0, "替补期间也能按时恢复")
	scene.queue_free()
	await process_frame


func _home() -> void:
	var scene := await _open_scene("home")
	var ground := scene.get_node("Ground")
	var wall: TileData = ground.get_cell_tile_data(Vector2i(0, 0))
	_check(wall.get_collision_polygons_count(0) == 1, "家园边界有碰撞")
	_press(KEY_B)
	_check(scene._build_mode and scene._ghost.visible, "开启建造预览")
	_press(KEY_B)
	_check(not scene._build_mode and not scene._ghost.visible, "关闭后清除预览")
	_check(not scene._can_build(Vector2i(0, 1)), "禁止在围墙上建造")
	_press(KEY_B)
	_press(KEY_3)
	var click := InputEventMouseButton.new()
	click.position = Vector2(248, 180)
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	root.push_input(click, true)
	root.push_input(click, true)
	_check(gs.home_buildings.size() == 1 and gs.home_buildings.front().id == "flower", "按点击位置放置且不重复")
	click.button_index = MOUSE_BUTTON_RIGHT
	root.push_input(click, true)
	_check(gs.home_buildings.is_empty(), "按点击位置删除")
	gs.gold = 17
	gs.dewfruit = 0
	_press(KEY_5)
	for i in 3:
		scene._place(Vector2i(5 + i, 8))
	_press(KEY_B)
	_press(KEY_TAB)
	var bag := scene.get_node("Bag")
	_check(paused and gs.active_panel == bag, "家园可打开行囊")
	bag._pick_equip("weapon")
	bag._cells.wood_bow.pressed.emit()
	var before: String = gs.equipped_weapon
	bag._equip_button.pressed.emit()
	_check(gs.equipped_weapon != before and scene.get_node("Player").weapon_pose.weapon == gs.equipped_weapon,
		"家园换装同步外观")
	_press(KEY_TAB)
	scene._manage.pressed.emit()
	var menu := scene.get_node("FarmMenu")
	_check(paused and gs.active_panel == menu, "农田管理按钮打开面板")
	menu._change(100)
	_check(menu._amount == 2 and not gs.sow_plots(3) and gs.gold == 17, "超出预算不部分扣款")
	menu._sow()
	_check(gs.gold == 1 and gs.farm_plots("growing").size() == 2, "批量播种准确扣费")
	_check(gs.harvest_all() == 0, "未成熟作物无法收获")
	gs.complete_outing(0, 0, "")
	gs.gold = 8
	gs.sow_plots(1)
	menu._harvest()
	_check(gs.dewfruit == 2 and gs.farm_plots("growing").size() == 1, "仅收成熟作物")
	_check(gs.harvest_all() == 0 and gs.dewfruit == 2, "重复收获无效")
	_press(KEY_ESCAPE)
	_check(not paused and not gs.bag_open, "离开农田面板恢复")
	gs._restore(JSON.parse_string(JSON.stringify(gs._snapshot())))
	_check(gs.farm_plots("").size() == 2 and gs.dewfruit == 2 and gs.gold == 0, "农田和收成读档一致")
	scene.queue_free()
	await process_frame


func _charms() -> void:
	var pet := PetData.make_instance("grass", 0, 5, "renzhen")
	gs._restore({"version": 3, "gold": 59, "caught": [pet], "pet_index": 0,
		"trial_records": {"calm": {"wins": 1, "score": 600, "time": 81}}})
	_check(gs.recipe_unlocked("calm") and not gs.recipe_unlocked("spring"), "旧档按通关难度解锁")
	_check(not gs.forge_charm("calm") and gs.gold == 59, "余额不足不扣费")
	gs.gold = 500
	_check(not gs.forge_charm("spring") and not gs.equip_charm("spring"), "禁止打造锁定配方和佩戴未拥有饰品")
	_check(gs.forge_charm("calm") and not gs.forge_charm("calm") and gs.gold == 440, "重复打造只结算一次")
	gs.equip_charm("calm")
	gs._restore(JSON.parse_string(JSON.stringify(gs._snapshot())))
	_check(gs.equipped_charm == "calm" and gs.charms == ["calm"], "饰品读档")
	var scene := await _open_scene("wild")
	var hero := scene.get_node("Player")
	var partner := scene.get_node("Pet")
	hero.add_tide(10.0)
	_check(is_equal_approx(hero.tide, 12.0), "潮纹坠加成")
	var bag := scene.get_node("Bag")
	bag._pick_equip("accessory")
	_check(bag._item == "calm" and not bag._equip_button.disabled, "战斗时可操作饰品槽")
	bag._equip_button.pressed.emit()
	_check(gs.equipped_charm.is_empty(), "战斗中卸下饰品")
	bag._equip_button.pressed.emit()
	_check(gs.equipped_charm == "calm", "战斗中重新戴上饰品")
	gs.trial_records.rising = {"wins": 1}
	gs.trial_records.spring = {"wins": 1}
	gs.forge_charm("rising")
	gs.forge_charm("spring")
	gs.equip_charm("rising")
	partner.take_damage(10000)
	_check(is_equal_approx(partner._downed_t, 5.0), "回响铃缩短力竭")
	partner.restore_for_wave()
	gs.equip_charm("spring")
	var mob: Node = scene._make_monster(hero.position + Vector2(60, 0), 2)
	scene.add_child(mob)
	var hp: float = mob.hp
	partner._pet_hit(mob, 10.0, "", 0.0, 0.0)
	_check(is_equal_approx(hp - mob.hp, 11.2), "鲸尾徽提高直接伤害")
	hero.add_tide(10.0)
	_check(is_equal_approx(hero.tide, 22.0), "换装后原效果停止")
	scene.queue_free()
	await process_frame


func _hunt() -> void:
	var first := PetData.make_instance("watercat", 0, 11, "guzhi")
	gs._restore({"caught": [first], "pet_index": 0, "version": 3})
	_check(not gs.hunts_unlocked, "新手阶段无精英追猎")
	gs._gain_exp(220)
	_check(gs.hunts_unlocked, "首次进化解锁追猎")
	gs._restore({"caught": [], "storage": [first], "version": 3})
	_check(gs.hunts_unlocked, "仓库中的老伙伴可解锁追猎")
	for capture in [true,false]:
		var scene := await _open_scene("wild")
		var types := []
		for wild in get_nodes_in_group("monsters"):
			types.append(wild.type_index)
			wild.retire()
		_check(not scene.hunt_name.is_empty() and scene.completed>=1, "六只后可选追猎")
		scene.get_node("Player").position = Vector2(36, 36)
		scene._hunt_type = scene.Land.CRAB
		_press(KEY_F)
		_press(KEY_F)
		var active := get_nodes_in_group("monsters")
		_check(active.size() == 1 and scene.hunt_started, "连续交互只生成一只精英")
		var elite := active.front() as Node2D
		_check(elite.type_index in types and elite.is_hunt and not elite.in_trial, "本地可捕捉精英")
		_check(scene.land.open_at(elite.position) and scene.land.habitat(elite.position,elite.type_index), "边界刷新点可通行")
		gs.home_buildings = [{"id": "farm", "gx": 4, "gy": 5, "crop": "growing"}]
		if capture:
			while gs.caught.size() < gs.BAG_LIMIT:
				gs.catch_pet("grass", PetData.make_instance("grass", 0, 5, "dadan"))
			var count: int = gs.storage.size()
			gs.marked_monster = elite
			elite.take_hit(99999, Vector2.INF, true)
			_check(elite.hp == 1, "精英可留血")
			scene.get_node("Player")._throw_ball(Vector2.RIGHT)
			scene.get_child(-1)._hit_monster(elite)
			_check(gs.storage.size() == count + 1 and gs.storage.back().level == 12 and PetData.form_index(gs.storage.back()) == 1, "满包捕捉二阶入仓")
		else:
			elite.take_hit(99999)
		_press(KEY_F)
		_check(scene.monsters_left == 0 and get_nodes_in_group("monsters").is_empty(), "追猎结束不能再次触发")
		_check(gs.home_buildings.front().crop == "growing", "追猎不会再次催熟农田")
		scene.queue_free()
		await process_frame


func _reef_drops() -> void:
	# 和联机测试相同，正常结算击败奖励，但只使用内存存档。
	gs.guest_inventory = true
	gs.sandbox = false
	for family in ["sandcrab", "jelly"]:
		var scene := await _open_scene("wild")
		var target: Node
		var before: Dictionary = gs.reef_materials.duplicate()
		for wild in get_nodes_in_group("monsters"):
			if wild.family_id == family and not target:
				target = wild
			elif wild.family_id in gs.REEF_RECIPE:
				# 本轮单独验证一种材料，另一只直接移出场景。
				wild.retire()
			else:
				wild.take_hit(99999)
		_check(gs.reef_materials == before, "草地精灵不掉专属材料 " + family)
		var kind: int = target.type_index
		var trial: Node = scene._make_monster(target.position, kind)
		trial.in_trial = true
		scene.add_child(trial)
		trial.take_hit(99999)
		_check(gs.reef_materials == before, "竞技场敌人不掉材料 " + family)
		target.take_hit(1)
		_check(gs.material_count(family) == 0, "受伤未击败不掉落 " + family)
		target.take_hit(99999)
		target.take_hit(99999)
		_check(gs.material_count(family) == 1 and scene.monsters_left == 0, "击败与清图只发一份材料 " + family)
		scene._hunt_type = kind
		scene._start_hunt()
		var elite: Node = get_nodes_in_group("monsters").front()
		elite.take_hit(99999)
		_check(gs.material_count(family) == 2 and elite.is_hunt, "同族追猎精英也掉一份 " + family)
		scene.queue_free()
		await process_frame
		var saved: Dictionary = JSON.parse_string(JSON.stringify(gs._snapshot()))
		_check(gs._valid_save(saved), "材料存档格式可读 " + family)
		gs._restore(saved)
		_check(gs.material_count(family) == 2, "材料跨地图读档保留 " + family)
		if family == "sandcrab":
			_check(not gs.forge_reef_mail() and gs.material_count(family) == 2, "缺少水母凝珠时不扣甲片")
	gs.sandbox = true
	gs.guest_inventory = false


func _reef_gear() -> void:
	gs._restore({"version": 5, "caught": [], "owned_gear": ["reef_mail"], "worn_gear": {"chest": "reef_mail"}})
	_check(gs.player_defense() == 10 and gs.gear_unlocked("reef_mail") and not gs.forge_reef_mail(), "保留旧版已购潮鳞甲")
	_check(not gs._valid_save({"caught": [], "reef_materials": []})
		and not gs._valid_save({"caught": [], "reef_materials": {"jelly": -1}})
		and not gs._valid_save({"caught": [], "reef_materials": {"sandcrab": 0.5}}), "拒绝损坏的材料存档")
	var blocked: Node = gs.get_script().new()
	blocked._save_blocked = true
	blocked._restore({"caught": [], "reef_materials": {"jelly": 1, "sandcrab": 1}})
	_check(not blocked.forge_reef_mail() and blocked.owned_gear.is_empty()
		and blocked.material_count("jelly") == 1 and blocked.material_count("sandcrab") == 1, "保存失败退回全部材料并撤销打造")
	blocked.free()
	gs._restore({"version": 4, "caught": [], "equipped_armor": "wood_armor", "gold": 12, "hunts_unlocked": true})
	_check(gs.armor_owned and gs.player_defense() == 5, "旧木甲存档保留所有权与穿戴状态")
	_check(not gs.gear_unlocked("reef_mail") and not gs.forge_reef_mail(), "旧档无材料不能打造")
	_check(not gs.toggle_gear("reef_helm") and not gs.buy_gear("invalid"), "拒绝未拥有和无效装备")
	await _reef_drops()
	_check(gs.pokedex.is_empty() and gs.gear_unlocked("reef_mail"), "未捕捉也能凭材料解锁配方")
	var balance: int = gs.gold
	_check(balance>=60 and not gs.buy_gear("reef_mail") and gs.gold==balance, "材料和余额充足也不能直接购买")
	var scene := await _open_scene("city")
	var hero := scene.get_node("Player")
	var shop := scene.get_node("ShopUI")
	var guide := scene.get_node("PortGuide")
	var bag := scene.get_node("Bag")
	shop.toggle()
	shop._page_button.pressed.emit()
	_check(shop._equipment.visible and not shop._supplies.visible, "商店切至套装页")
	for id in ["reef_helm", "reef_boots"]:
		var button: Button = shop._gear_buttons[id]
		_check(not button.disabled, "已解锁 " + id)
		button.pressed.emit()
		_check(button.disabled and not gs.buy_gear(id), "每件限购一次 " + id)
	_check(gs.gold==balance-60 and gs.owned_gear.size()==3, "冠与靴共扣 60 能量币")
	gs.gold = 0  # 单独验证无币时的打造。
	shop._gear_buttons.reef_mail.pressed.emit()
	_check(guide._page == "smith" and gs.active_panel == guide and not shop._panel.visible, "商店转到铁砧铺查看配方")
	guide._forge_mail()
	_check(gs.owned_gear.size() == 4 and gs.equipped_armor == "wood_armor" and gs.gold == 0, "无币也能打造，保留原穿戴")
	_check(not gs.forge_reef_mail() and gs.material_count("jelly") == 1 and gs.material_count("sandcrab") == 1,
		"各消耗一份，重复打造不再扣料")
	guide._wear_mail()
	_check(gs.equipped_armor == "reef_mail" and gs.player_defense() == 10, "铁砧铺可直接装备")
	guide._escape()
	gs.toggle_gear("wood_armor")
	hero.hp = 50
	_press(KEY_TAB)
	bag._on_tab(1)
	for id in gs.REEF_SET:
		bag._pick_equip(gs.GEAR[id].slot)
		bag._do_equip(id)
	_check(hero.hp == 60 and hero.max_hp == 120 and hero.speed == 140, "头盔按比例调整生命，护腿增加速度")
	_check(gs.reef_count() == 3 and gs.player_damage(15) == 10 and gs.armor_owned, "胸甲替换木甲，按防御 10 结算")
	bag._pick_equip("chest")
	bag._do_equip("wood_armor")
	_check(gs.reef_count() == 2 and gs.player_defense() == 5, "切回木甲时套装效果失效")
	bag._do_equip("reef_mail")
	bag._pick_equip("helmet")
	bag._do_equip("reef_helm")
	_check(hero.max_hp == 100 and hero.hp == 50, "反复换装不能恢复生命")
	bag._do_equip("reef_helm")
	bag._on_tab(2)
	await process_frame
	_check(bag._cells.has("jelly") and bag._cells.has("sandcrab"), "获得的两种材料都在道具格中")
	for row in bag._cells.values():
		for icon in row.get_children():
			if icon is TextureRect:
				_check(Rect2(Vector2.ZERO, row.size).encloses(icon.get_rect()), "物品图标保持在格内")
	_press(KEY_ESCAPE)
	hero.try_dash(Vector2.RIGHT)
	hero.on_perfect_dodge()
	hero.on_perfect_dodge()
	_check(hero.hp == 65, "同一次闪避躲开多次攻击只回复 5 点")
	bag._pick_equip("helmet")
	bag._equip_button.pressed.emit()
	_check(gs.reef_count() == 2 and is_equal_approx(hero.hp / hero.max_hp, 65.0 / 120.0), "战斗中卸下头盔保留生命比例")
	bag._equip_button.pressed.emit()
	_check(gs.reef_count() == 3 and is_equal_approx(hero.hp, 65), "战斗中穿戴恢复套装，生命不增加")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gs._snapshot()))
	gs._restore(saved)
	_check(gs.reef_count() == 3 and gs.armor_owned and gs.owned_gear.size() == 4, "装备与套装存档往返")
	_check(gs.material_count("jelly") == 1 and gs.material_count("sandcrab") == 1, "剩余材料与已打造装备一起保存")
	scene.queue_free()
	await process_frame
	scene = await _open_scene("arena")
	_check(scene.hero.hp == 120 and scene.hero.speed == 140, "进入竞技场应用整套装备")
	scene.Rules.apply_boon("shell", scene.hero, scene.partner)
	scene.Rules.apply_boon("step", scene.hero, scene.partner)
	_check(scene.hero.max_hp == 150 and is_equal_approx(scene.hero.speed, 161.), "竞技场强化可与装备叠加")
	scene.hero.hp = 75
	scene._start_wave()
	_press(KEY_TAB)
	bag = scene.get_node("Bag")
	_check(gs.active_panel == bag and paused, "竞技场波次中打开行囊")
	bag._pick_equip("legs")
	bag._equip_button.pressed.emit()
	_check(is_equal_approx(scene.hero.speed, 147.2), "卸下护腿保留疾步对基础移速的加成")
	bag._equip_button.pressed.emit()
	_check(is_equal_approx(scene.hero.speed, 161.), "重新穿戴后疾步作用于装备移速")
	bag._pick_equip("helmet")
	bag._equip_button.pressed.emit()
	_check(scene.hero.max_hp == 130 and scene.hero.hp == 65, "卸下头盔保留竞技场生命强化")
	bag._equip_button.pressed.emit()
	_check(scene.hero.max_hp == 150 and scene.hero.hp == 75, "重新穿戴保留当前生命比例")
	bag._pick_equip("weapon")
	bag._cells.tide_sword.pressed.emit()
	bag._equip_button.pressed.emit()
	_check(scene.hero.weapon_pose.weapon == "tide_sword", "波次中即时换装")
	bag._equip_button.pressed.emit()
	_check(scene.hero.weapon_pose.weapon == "none", "波次中即时卸下")
	_press(KEY_TAB)
	scene.queue_free()
	await process_frame


func _new_catches() -> void:
	gs._restore({"caught": [], "balls": 4, "gold": 100, "hunts_unlocked": true})
	gs.guest_inventory = true
	gs.sandbox = false
	for family in ["sandcrab", "jelly"]:
		var scene := await _open_scene("wild")
		var kind := -1
		for wild in get_nodes_in_group("monsters"):
			if wild.family_id != family or kind!=-1:
				wild.retire()
				continue
			kind = wild.type_index
			wild.hp = 1
			scene.get_node("Player")._throw_ball(Vector2.RIGHT)
			scene.get_child(-1)._hit_monster(wild)
		_check(kind in scene.RARE and gs.pokedex.has(family), "结识新族并纳入本地追猎 " + family)
		if kind >= 0:
			scene._hunt_type = kind
			scene._start_hunt()
			var elite: Node = get_nodes_in_group("monsters").front()
			elite.hp = 1
			scene.get_node("Player")._throw_ball(Vector2.RIGHT)
			scene.get_child(-1)._hit_monster(elite)
			_check(gs.caught.back().form_id == family + "_2" and gs.caught.back().level == 12, "捕获二阶 " + family)
			gs.select_pet(gs.caught.size() - 1)
			gs._gain_exp(4200)
			_check(gs.pet_inst.form_id == family + "_3", "升级进化三阶 " + family)
		scene.queue_free()
		await process_frame
	_check(gs.caught.size() == 4 and gs.balls == 0 and gs.material_count("jelly") == 0 and gs.material_count("sandcrab") == 0,
		"捕获普通和精英精灵均不掉材料")
	_check(not gs.gear_unlocked("reef_mail") and not gs.buy_gear("reef_mail") and not gs.forge_reef_mail(),
		"图鉴收齐两族也不能购买或打造胸甲")
	gs.sandbox = true
	gs.guest_inventory = false
