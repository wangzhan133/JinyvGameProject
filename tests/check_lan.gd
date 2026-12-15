extends SceneTree
## 两个独立进程运行，先启动 -- host 24980，再启动 -- guest 24980。
## 使用内存存档。通过真实联机菜单、场景和 ENet 套接字回归。

var lan: Node
var gs: Node
var menu: Node
var panel: Node
var role := ""
var port := 24980
var failures := 0


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] not in ["host", "guest"]:
		printerr("请传入 -- host 或 -- guest，可选第二个参数为端口号。")
		quit(2)
		return
	role = args[0]
	if args.size() > 1:
		port = int(args[1])
	lan = root.get_node("Lan")
	gs = root.get_node("GameState")
	menu = root.get_node("PauseMenu")
	panel = menu._lan_panel
	lan.message.connect(func(line): print("[%s] %s" % [role, line]))
	gs.guest_inventory = true
	root.get_node("InputConfig").sandbox = true
	root.get_node("InputConfig").reset_defaults()
	var pet := PetData.make_instance("treant" if role == "guest" else "rock", 0, 5, "renzhen")
	gs._restore({"caught": [pet], "pet_index": 0, "balls": 5, "dewfruit": 1, "hunts_unlocked": true})
	if role == "guest":
		gs.charms = ["calm"]
		gs.owned_gear.assign(gs.REEF_SET)
		for id in gs.REEF_SET:
			gs.toggle_gear(id)
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	await process_frame
	_key(KEY_ESCAPE)
	_check(paused and menu.is_open(), "单人菜单暂停")
	menu._network_button.pressed.emit()
	_check(panel.visible, "局域网面板")
	panel._port.text = str(port)
	panel._name_input.text = "海风"
	if role == "host":
		await _host()
	else:
		await _guest()
	lan.leave()
	await process_frame
	await process_frame
	print("[check_lan %s] %s" % [role, "PASS" if failures == 0 else "FAIL"])
	quit(1 if failures else 0)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("[FAIL][%s] %s" % [role, label])
	else:
		print("[OK][%s] %s" % [role, label])


func _wait(label: String, condition: Callable, timeout := 6000) -> void:
	var end := Time.get_ticks_msec() + timeout
	while not condition.call():
		if Time.get_ticks_msec() > end:
			_check(false, "超时：" + label)
			quit(1)
			await process_frame
			return
		await process_frame
	_check(true, label)


func _ready_in(zone: String) -> bool:
	return lan.active and lan.zone == zone and lan.world != null and lan.world.heroes.size() == 2


func _host() -> void:
	panel._host.pressed.emit()
	_check(lan.hosting and not paused, "建房后继续运行")
	menu.close_menu()
	await _wait("队友加入", func(): return _ready_in("city"), 14000)
	var id: int = lan.roster.keys()[1]
	_check(lan.roster[id] == "海风2", "重名处理")
	var remote: Node = lan.world.heroes[id]
	_check(remote.inventory.pet_inst.family_id == "treant", "客机独立伙伴")
	_check(remote.max_hp == 120 and remote.speed == 92 and remote.inventory.player_defense() == 10, "房主重建队友装备加成")
	_check(lan.world.heroes[1].max_hp == 100 and gs.player_defense() == 0, "装备属性不串号")
	var start: Vector2 = remote.position
	await _wait("房主收到纯文本聊天", func(): return lan.chat.history.size() == 1)
	_check(lan.chat.history[0].sender == "海风2" and lan.chat.history[0].text == "[b]一起出发！", "昵称与正文")
	_key(KEY_ENTER)
	await process_frame
	lan.chat._field.text = "收到，去平原"
	_key(KEY_ENTER)
	_check(not lan.typing(), "回车发送并关闭输入框")
	await _wait("房主收到客机移动", func(): return remote.position.distance_to(start) > 8)
	current_scene._do_action("plain", {})
	await _wait("房主独自进入平原", func(): return lan.zone == "plain" and lan.world.heroes.size() == 1)
	var plain := current_scene
	for m in lan.members(plain, "monsters"):
		m.set_physics_process(false)
	await _wait("队友独自进入树林", func(): return lan.rooms.has("forest") and lan.rooms.forest.heroes.has(id))
	var forest: Node = lan.rooms.forest.scene
	_check(lan.world.heroes.size() == 1 and lan.rooms.forest.heroes.size() == 1 and not lan.rooms.has("city"),
		"地图队员独立，无人港口释放")
	_check(lan.members(plain, "monsters").size() == 6 and lan.members(forest, "monsters").size() == 6,
		"两图野怪和快照隔离")
	_check(lan.members(plain, "player").size() == 1 and forest.get_world_2d() != plain.get_world_2d(), "独立物理空间")
	var separate: Node = lan.rooms.forest.heroes[id]
	await _wait("异图标记与聊天", func(): return forest.marked_monster != null and lan.chat.history.size() == 3)
	_check(gs.marked_monster == null and lan.chat.history.back().text == "树林见", "标记分区，聊天全房间可见")
	forest.marked_monster.take_hit(10000)
	_check(gs.player_skills.xp == 0 and separate.inventory.player_skills.xp == 12, "异图玩家经验不串号")
	_check(gs.gold == 0 and separate.inventory.gold == 2 and plain.monsters_left == 6, "异图不分享击败奖励和进度")
	await _wait("异图战斗指令", func(): return separate.pet_cmd == 1)
	separate._invuln = 0
	separate.take_damage(10000)
	await _wait("树林队员力竭，房主留在平原", func(): return not lan.rooms.has("forest"))
	_check(current_scene == plain and current_scene.monsters_left == 6, "异图团灭不影响本地")
	await _wait("队友主动进入平原会合", func(): return _ready_in("plain"))
	remote = lan.world.heroes[id]
	for m in get_nodes_in_group("monsters"):
		m.set_physics_process(false)
	for p in lan.world.pets.values():
		p.set_physics_process(false)
	remote.hp = 45
	var enemy: Node = get_nodes_in_group("monsters").filter(func(m): return m.family_id == "sandcrab").front()
	var crab_type: int = enemy.type_index
	_check_shore()
	# 保持实际刷新点，从远离灯水母的一侧朝沙滩投球。
	var jelly: Node = get_nodes_in_group("monsters").filter(func(m): return m.family_id == "jelly").front()
	remote.position = enemy.position + Vector2(72 if enemy.position.x > jelly.position.x else -72, 0)
	enemy.hp = 1
	enemy._begin_attack(remote)
	await _wait("房主收到战斗换装", func(): return remote.max_hp == 100 and remote.weapon_pose.weapon == "tide_sword" and remote.inventory.equipped_charm == "calm")
	_check(is_equal_approx(remote.hp, 37.5) and remote.inventory.player_defense() == 0, "联机战斗中卸下头盔和胸甲")
	_check(remote.inventory.dewfruit == 1 and remote.inventory.pet_inst.family_id == "treant" and remote.inventory.player_skills.xp == 12, "换装不重置背包、伙伴和经验")
	remote.add_shield(2.0, 3.0)
	await _wait("房主收到恢复穿戴", func(): return remote.max_hp == 120 and remote.weapon_pose.weapon == "wood_bow" and remote.inventory.equipped_charm == "")
	_check(remote.hp == 45 and remote.inventory.player_defense() == 10, "联机重新装备保留生命")
	await _wait("队友指令、治疗与标记", func(): return remote.pet_cmd == 1 and remote.hp == 80 and gs.marked_monster == enemy)
	await _wait("捕捉移除同一目标", func(): return current_scene.monsters_left == 5)
	_check(gs.balls == 5 and gs.caught.size() == 1 and gs.gold == 2, "房主获得协作奖励，未消耗球")
	_check(gs.material_count("sandcrab") == 0, "队友捕捉不发击败材料")
	_check(gs.player_skills.xp == 0 and remote.inventory.player_skills.xp == 12, "双方捕捉不发玩家经验")
	_check(remote.inventory.balls == 4 and remote.inventory.dewfruit == 0, "消耗品归属")
	for m in get_nodes_in_group("monsters"):
		m.take_hit(10000)
	_check(gs.gold == 16, "全队清图奖励")
	_check(gs.material_count("jelly") == 1 and remote.inventory.material_count("jelly") == 1,
		"平原击败灯水母，双方各得一份凝珠")
	current_scene._hunt_type = crab_type
	await _wait("同图客机发起追猎", func(): return current_scene.hunt_started)
	var elite: Node = get_nodes_in_group("monsters")[0]
	elite.set_physics_process(false)
	_check(current_scene.river.surface_at(elite.position) == current_scene.Surface.BEACH, "房主的精英沙蟹出现在沙滩")
	await _wait("客机看见精英后切换指令", func(): return remote.pet_cmd == 2)
	elite.take_hit(10000)
	_check(gs.player_skills.level == 3 and gs.player_skills.xp == 16 and gs.player_skills.points == 2,
		"房主同图五只野怪和一只精英获得 100 经验")
	_check(remote.inventory.player_skills.level == 3 and remote.inventory.player_skills.xp == 28,
		"队友的独立战斗进度计入总经验")
	_check(gs.material_count("sandcrab") == 1 and remote.inventory.material_count("sandcrab") == 1,
		"房主结算精英沙蟹，双方各得一份甲片")
	_key(KEY_M)
	await _wait("双方各自回港", func(): return _ready_in("city"))
	await _wait("队友切换新伙伴与卸装", func(): return lan.world.pets[id].style == "ambush" and lan.world.heroes[id].max_hp == 103)
	_check(lan.world.heroes[id].weapon_pose.weapon == "tide_sword" and lan.world.heroes[1].weapon_pose.weapon == "wood_bow",
		"队友在港内换剑后房主仍然持弓")
	_check(gs.player_skills.spent() == 0 and is_equal_approx(lan.world.heroes[id].damage_scale(), 1.02), "客机回港加点同步到房主，双方属性独立")
	gs.caught.append(PetData.make_instance("jelly", 0, 5, "renzhen"))
	gs.select_pet(1)
	await _wait("队友先前往树林", func(): return lan.rooms.has("forest") and lan.rooms.forest.heroes.has(id))
	var trail: Node = lan.rooms.forest.scene
	for m in lan.members(trail, "monsters"):
		m.set_physics_process(false)
	var kept: Node = lan.members(trail, "monsters").front()
	kept.hp = 17
	current_scene._do_action("forest", {})
	await _wait("房主加入队友的树林", func(): return _ready_in("forest"))
	_check(current_scene == trail and is_instance_valid(kept) and kept.hp == 17, "加入已有地图保留精灵和伤害")
	var patient: Node = lan.world.heroes[id]
	_check(patient.max_hp == 103 and is_equal_approx(patient.damage_scale(), 1.02), "再次出港按技能和装备重新计算")
	patient.hp = 50.0
	lan.world.pets[1]._tide_heal()
	_check(is_equal_approx(patient.hp, 65.45) and lan.world.heroes[1].hp == 100, "灯水母优先治疗受伤的队友")
	await _wait("客机确认进入树林", func(): return patient.pet_cmd == 1)
	_check(get_nodes_in_group("monsters").all(func(m): return m.family_id not in gs.REEF_RECIPE),
		"树林中没有野生灯水母或沙蟹")
	_check(gs.material_count("jelly") == 1 and gs.gear_unlocked("reef_mail"), "房主跨地图保留两种材料")
	gs.marked_monster = kept
	patient._throw_ball(Vector2.RIGHT)
	var pending: Node = lan.members(trail, "capture_balls")[0]
	pending.set_physics_process(false)
	lan.world.heroes[1]._throw_ball(Vector2.LEFT)
	_check(patient.inventory.available_balls() == 3 and gs.available_balls() == 4, "双方各自预留捕捉球")
	_key(KEY_M)
	await _wait("房主单独回港", func(): return lan.at_port() and lan.rooms.has("forest"))
	_check(trail.marked_monster == kept and gs.marked_monster == null, "房主离图后保留原图标记")
	_check(pending._reserved and patient.inventory.available_balls() == 3 and gs.available_balls() == 5,
		"房主投空的球返还，队友飞行中的球保留")
	gs.select_pet(0) # 换下治疗伙伴，避免归队时自动再次治疗。
	await _wait("队友继续探索", func(): return patient.pet_cmd == 2)
	current_scene._do_action("forest", {})
	await _wait("房主再次加入树林", func(): return _ready_in("forest"))
	_check(current_scene == trail and is_equal_approx(patient.hp, 65.45), "重复切图保持队友及生命")
	_check(kept.hp == 17 and gs.marked_monster == kept, "重复切图保持标记和伤害")
	pending.free()
	_check(patient.inventory.available_balls() == 4, "队友的球投空后仅返还一次")
	await _wait("客机主动离开", func(): return lan.roster.size() == 1 and lan.world.heroes.size() == 1)
	_check(get_nodes_in_group("lan_allies").is_empty(), "清理离线队友及伙伴")
	await _wait("房主在野外时新玩家也可入港", func(): return lan.rooms.has("city") and lan.rooms.city.heroes.size() == 1)
	current_scene.get_node("Player").take_damage(1000)
	await _wait("全员力竭回港", func(): return lan.at_port() and lan.world != null)
	_check(gs.forge_reef_mail() and gs.material_count("jelly") == 0 and gs.material_count("sandcrab") == 0,
		"房主回港打造只消耗自己持有的材料")
	await _wait("同一房间再次加入", func(): return _ready_in("city"))
	_check(lan.chat.history.size() == 3, "保留本房间记录")
	var progress = lan.world.heroes[lan.roster.find_key("再出发")].inventory.player_skills
	_check(progress.ranks.guard == 1 and progress.ranks.power == 1 and progress.points == 0, "重新联机保留玩家技能")
	await create_timer(0.4).timeout
	lan.leave()
	_check(not lan.active and current_scene.get_node("Player").is_physics_processing(), "解散后恢复单人模式")


func _guest() -> void:
	panel._address.text = "bad"
	panel._join.pressed.emit()
	_check(not lan.connecting and not lan.active, "拒绝无效地址")
	panel._address.text = "127.0.0.1"
	panel._join.pressed.emit()
	await _wait("加入房间并收到角色", func(): return _ready_in("city"), 10000)
	_check(lan.is_guest() and not paused, "客机进入联机模式")
	menu.close_menu()
	_key(KEY_ENTER)
	_check(lan.typing(), "回车打开聊天输入框")
	_key(KEY_M)
	_key(KEY_TAB)
	_check(not gs.bag_open and lan.typing(), "聊天屏蔽快捷键")
	_key(KEY_ESCAPE)
	_check(not lan.typing() and not menu.is_open(), "取消聊天不会打开暂停菜单")
	_key(KEY_ENTER)
	await process_frame
	lan.chat._field.text = " [b]一起出发！ "
	_key(KEY_ENTER)
	_check(not lan.typing(), "客机完成发送")
	await _wait("客机收到队伍聊天", func(): return lan.chat.history.size() == 2)
	_check(lan.chat.history.back().text == "收到，去平原", "房主回复")
	current_scene.get_node("Player").external_move = Vector2.DOWN
	await _wait("房主先出港", func(): return lan.locations.get(1) == "plain")
	_check(lan.at_port() and lan.world.heroes.size() == 1, "客机未被强制切图")
	current_scene._do_action("forest", {})
	await _wait("客机独自探索树林", func(): return lan.zone == "forest" and lan.world and current_scene.monsters_left == 6)
	_check(lan.world.heroes.size() == 1 and not lan.world.heroes.has(1), "客机无异图房主角色")
	lan.send_action("mark", get_nodes_in_group("monsters").front().position)
	await _wait("客机看到自己的标记", func(): return gs.marked_monster != null)
	await create_timer(0.55).timeout
	lan.send_chat("树林见")
	await _wait("只结算本图击败", func(): return gs.gold == 2 and current_scene.monsters_left == 5)
	_key(KEY_R)
	await _wait("客机力竭单独回港", func(): return lan.at_port() and lan.world and lan.locations[1] == "plain")
	current_scene._do_action("plain", {})
	await _wait("六只野怪与攻击预警", func(): return _ready_in("plain") and get_nodes_in_group("monsters").size() == 6 and not lan.world._replicas._effects.is_empty())
	_check_shore()
	var hero := current_scene.get_node("Player")
	_check(lan.chat.history.size() == 3, "切图保留聊天记录")
	_check(hero.hp == 45 and hero.max_hp == 120 and hero.speed == 92, "客机生命与装备同步")
	_key(KEY_ENTER)
	await process_frame
	for code in [KEY_R, KEY_Q, KEY_C, KEY_M]:
		_key(code)
	await create_timer(0.15).timeout
	_check(lan.typing() and hero.pet_cmd == 0 and hero._catch_cd == 0 and gs.dewfruit == 1, "聊天期间不触发战斗操作")
	_key(KEY_ESCAPE)
	_key(KEY_TAB)
	var bag := current_scene.get_node("Bag")
	_check(not paused and gs.active_panel == bag and bag._cur == bag.Page.EQUIPMENT, "联机野外直接打开装备页且不暂停")
	for item in ["reef_helm", "reef_mail", "tide_sword", "calm"]:
		bag._cells[item].pressed.emit()
		bag._equip_button.pressed.emit()
	await _wait("收到房主确认换装后的护盾", func(): return hero.shield > 0.0)
	_check(hero.max_hp == 100 and is_equal_approx(hero.hp, 37.5), "客机按比例换算生命")
	for item in ["reef_helm", "reef_mail", "wood_bow", "calm"]:
		bag._cells[item].pressed.emit()
		bag._equip_button.pressed.emit()
	_key(KEY_TAB)
	_check(not gs.bag_open and not paused, "关闭联机装备页继续战斗")
	_key(KEY_R)
	_key(KEY_C)
	await _wait("目标位置同步", func(): return _capture_target() != null)
	var target := _capture_target()
	lan.send_action("mark", target.position)
	await _wait("标记和治疗回传", func(): return gs.marked_monster != null and gs.dewfruit == 0 and current_scene.get_node("Player").pet_cmd == 1)
	lan.send_action("catch", gs.marked_monster.position)
	await _wait("捕获写入客机背包并清图", func(): return gs.caught.size() == 2 and gs.gold == 21)
	_check(gs.balls == 4, "仅结算一个球")
	_check(gs.caught[1].family_id == "sandcrab", "联机捕获沙蟹")
	_check(gs.material_count("sandcrab") == 0, "捕捉与清图都不发甲片")
	await _wait("本图清理完毕可接追猎", func(): return not current_scene.hunt_name.is_empty())
	_key(KEY_F)
	await _wait("精英同步", func(): return current_scene.hunt_started and current_scene.monsters_left == 1)
	var elite: Node = get_nodes_in_group("monsters").front()
	_check(current_scene.river.surface_at(elite.position) == current_scene.Surface.BEACH, "客机的精英沙蟹出现在沙滩")
	_check(gs.material_count("jelly") == 1, "客机在平原获得水母凝珠")
	_key(KEY_R)
	await _wait("房主离图后留在平原", func(): return lan.locations[1] == "city" and gs.material_count("sandcrab") == 1)
	_check(lan.zone == "plain" and current_scene.hunt_started, "房主离开后追猎进度保留")
	_key(KEY_M)
	await _wait("回港调整装备与出战精灵", func(): return _ready_in("city"))
	_check(gs.material_count("sandcrab") == 1, "精英掉落在切图前写入客机行囊")
	_check(gs.player_skills.level == 3 and gs.player_skills.xp == 28 and gs.player_skills.points == 2, "客机独立击败加同图协作共获得 112 经验")
	_check(gs.learn_skill("power", 1) and gs.learn_skill("guard", 1) and gs.player_skills.points == 0, "客机回港花费两个技能点")
	gs.select_pet(1)
	gs.toggle_gear("reef_helm")
	gs.toggle_weapon("tide_sword")
	current_scene.get_node("Player").refresh_gear()
	await create_timer(0.18).timeout
	current_scene._do_action("forest", {})
	await _wait("和房主在树林会合", func(): return _ready_in("forest") and current_scene.monsters_left == 6 and is_equal_approx(lan.world.heroes[lan.local_id].hp, 65.45))
	_check(lan.world.heroes[lan.local_id].max_hp == 103 and gs.player_skills.spent() == 2, "客机再出港保留技能")
	_check(lan.world.heroes[lan.local_id].weapon_pose.weapon == "tide_sword" and lan.world.heroes[1].weapon_pose.weapon == "wood_bow",
		"客机和房主在树林会合后各自保留持械外观")
	_check(lan.world.pets[1].style == "support" and current_scene.get_node("Pet").style == "ambush", "双方新精灵与治疗同步")
	_key(KEY_R)
	await _wait("客机收到树林中的指令回执", func(): return lan.world.heroes[lan.local_id].pet_cmd == 1)
	_check(get_nodes_in_group("monsters").all(func(m): return m.family_id not in gs.REEF_RECIPE),
		"客机树林中没有野生灯水母或沙蟹")
	await _wait("房主已回港，客机保留树林标记", func(): return lan.locations[1] == "city" and gs.marked_monster != null)
	_key(KEY_R)
	await _wait("房主归队且客机仍在树林", func(): return _ready_in("forest") and lan.world.heroes[lan.local_id].pet_cmd == 2)
	_key(KEY_ESCAPE)
	_check(not paused and menu.is_open(), "联机菜单不暂停战斗")
	menu._network_button.pressed.emit()
	panel._leave()
	await _wait("离开后回到单人港口", func(): return lan.at_port() and not lan.active and not paused)
	_check(lan.chat.history.is_empty(), "离房清空聊天记录")
	await create_timer(0.7).timeout
	lan.join("再出发", "127.0.0.1", port)
	await _wait("重新加入并恢复快照", func(): return _ready_in("city"))
	_check(gs.material_count("jelly") == 1 and gs.material_count("sandcrab") == 1, "房主打造和重新进房不影响客机材料")
	await _wait("房主解散通知与单人恢复", func(): return not lan.active and current_scene.get_node("Player").is_physics_processing())


func _capture_target() -> Node2D:
	var player := current_scene.get_node("Player") as Node2D
	for enemy in get_nodes_in_group("monsters"):
		if enemy.hp == 1 and absf(enemy.position.distance_to(player.position) - 72.0) < 2:
			return enemy
	return null


func _check_shore() -> void:
	var found := {}
	for monster in get_nodes_in_group("monsters"):
		found[monster.family_id] = current_scene.river.surface_at(monster.position)
	_check(found.get("jelly") == current_scene.Surface.RIVER, "灯水母在平原河流")
	_check(found.get("sandcrab") == current_scene.Surface.BEACH, "沙蟹在平原沙滩")
