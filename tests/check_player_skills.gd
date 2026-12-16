extends SceneTree
## 玩家成长、行囊加点、实际攻击与存档兼容。只操作内存中的进度。

const Growth := preload("res://tools/player_skills.gd")

var gs: Node
var hero: Node
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	gs = root.get_node("GameState")
	gs.guest_inventory = true
	root.get_node("InputConfig").sandbox = true
	root.get_node("InputConfig").reset_defaults()
	_progress()
	_saves()
	await _adventure()
	await _interface()
	_effects()
	await process_frame
	print("[check_player_skills] %d / %d %s" % [checks - failures, checks, "PASS" if failures == 0 else "FAIL"])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] " + label)


func _progress() -> void:
	var p := Growth.new()
	_check(p.level == 1 and p.xp == 0 and p.points == 0, "初始等级与技能点")
	_check(not p.learn("guard", 1) and not p.learn("unknown", 1), "没有点数与无效路线")
	_check(p.gain(-12) == 0 and p.gain(0) == 0 and p.xp == 0, "忽略非正经验")
	_check(p.gain(35) == 0 and p.xp == 35, "升级前一格")
	_check(p.gain(1) == 1 and p.level == 2 and p.points == 1 and p.xp == 0, "到达阈值恰好一技能点")
	_check(not p.learn("tide", 2) and not p.learn("power", 9), "不能跳级或越界")
	_check(p.learn("power", 1) and p.points == 0, "学习扣除一点")
	_check(not p.learn("power", 1) and not p.learn("guard", 1), "禁止重复或透支")
	_check(p.gain(117) == 2 and p.level == 4 and p.xp == 9 and p.points == 2, "多级结转逐级奖励")
	p.reset()
	_check(p.level == 4 and p.xp == 9 and p.points == 3, "重置不丢成长")
	p.gain(99999)
	_check(p.level == Growth.MAX_LEVEL and p.xp == 0 and p.points == 15, "满级封顶")
	_check(p.gain(100) == 0 and p.points == 15 and p.xp == 0, "满级不再产点")
	for path in Growth.PATHS:
		var previous := 0
		for i in Growth.TIERS:
			var before := p.bonus(path)
			_check(p.learn(path, i + 1), "逐阶解锁 %s %d" % [path, i + 1])
			var step := p.bonus(path) - before
			_check(step > previous, "每阶增益递增 " + path)
			previous = step
		_check(p.mastered(path) and not p.learn(path, 6), "满阶不能继续升级 " + path)
	_check(p.bonus("power") == 42 and p.bonus("guard") == 60 and p.bonus("tide") == 60 and p.points == 0, "三路最高加成")


func _saves() -> void:
	var pet := PetData.make_instance("watercat", 1, 17, "renzhen")
	var legacy := {"version": 6, "caught": [pet], "pet_index": 0, "gold": 321, "keep": "legacy"}
	_check(gs._valid_save(legacy), "接受 v6 旧存档")
	gs._restore(legacy)
	var p: Growth = gs.player_skills
	_check(p.level == 1 and gs.pet_inst.level == 17 and gs.gold == 321, "旧档玩家等级独立，保留伙伴和货币")
	p.gain(108)
	gs.learn_skill("guard", 1)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gs._snapshot()))
	_check(saved.version==gs.SAVE_VERSION and saved.world_seed==gs.world_seed and saved.keep == "legacy" and gs._valid_save(saved), "升级存档格式，保留扩展字段")
	gs._restore({"caught": []})
	_check(p.level == 1 and p.points == 0 and p.spent() == 0, "无技能记录时清空旧状态")
	gs._restore(saved)
	_check(p.level == 3 and p.xp == 24 and p.points == 1 and p.ranks.guard == 1, "存档往返保留分配与余量")
	gs.guest_inventory = false
	gs._save_blocked = true
	_check(not gs.learn_skill("power", 1) and p.points == 1 and p.ranks.power == 0, "写入失败回滚加点")
	_check(not gs.reset_skills() and p.ranks.guard == 1 and p.points == 1, "写入失败回滚重置")
	gs._save_blocked = false
	gs.guest_inventory = true
	for invalid in [null, [], {"level": 1}, {"level": 3, "xp": 0, "ranks": []}]:
		saved.player_skills = invalid
		_check(not gs._valid_save(saved), "拒绝格式错误的成长数据")
	for pair in [["level", 0], ["level", Growth.MAX_LEVEL + 1], ["level", 2.5], ["xp", -1], ["xp", 60], ["xp", "1"]]:
		saved.player_skills = p.snapshot()
		saved.player_skills[pair[0]] = pair[1]
		_check(not gs._valid_save(saved), "拒绝异常等级或经验 " + str(pair))
	for rank in [-1, 1.5, 3, 6]:
		saved.player_skills = p.snapshot()
		saved.player_skills.ranks.power = rank
		_check(not gs._valid_save(saved), "拒绝越界、非整阶及超支 " + str(rank))
	saved.player_skills = p.snapshot()
	saved.player_skills.ranks["unknown"] = 1
	_check(not gs._valid_save(saved), "拒绝未知路线")
	saved.player_skills = p.snapshot()
	saved.player_skills["points"] = 999
	gs._restore(saved)
	_check(p.points == 1, "可用点数始终按等级与阶数推算")


func _adventure() -> void:
	gs._restore({"caught": [], "balls": 3})
	change_scene_to_file("res://scenes/wild.tscn")
	await scene_changed
	hero = current_scene.get_node("Player")
	var monsters := get_nodes_in_group("monsters")
	for m in monsters:
		m.set_physics_process(false)
	var p: Growth = gs.player_skills
	for i in 3:
		monsters[i].take_hit(99999)
	_check(p.level == 2 and p.xp == 0 and p.points == 1 and gs.pet_inst.is_empty(), "没有出战精灵也能击败升级")
	monsters[0].take_hit(99999)
	_check(p.xp == 0, "已退场对象不能重复发经验")
	monsters[3].hp = 1
	hero._throw_ball(Vector2.RIGHT)
	current_scene.get_child(-1)._hit_monster(monsters[3])
	_check(gs.caught.size() == 1 and p.xp == 0, "捕捉不发击败经验")
	gs.reward_capture_assist(false)
	_check(p.xp == 0, "协助捕捉不发玩家经验")
	gs.select_pet(0)
	monsters[4].take_hit(99999)
	monsters[5].take_hit(99999)
	_check(p.xp == 24 and gs.pet_inst.level > 5, "清图额外经验只给伙伴")
	gs.reward_defeat(true, "rock")
	_check(p.level == 3 and p.xp == 16 and p.points == 2, "追猎精英 40 经验并结转")
	await process_frame


func _interface() -> void:
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	hero = current_scene.get_node("Player")
	var p: Growth = gs.player_skills
	var bag := current_scene.get_node("Bag")
	hero.hp = 50
	gs.open_panel(bag)
	bag._panel.show()
	bag._on_tab(bag.Page.ALL)
	bag._skills.pressed.emit()
	var tree = bag._tree_page
	_check(tree._nodes.size() == 3 and tree._nodes.guard.size() == 5 and bag._profile.visible, "三条路线与角色属性同时显示")
	tree._nodes.guard[2].pressed.emit()
	_check(tree._learn_button.disabled, "未学前置的节点不可学习")
	tree._nodes.guard[0].pressed.emit()
	tree._learn_button.pressed.emit()
	_check(is_equal_approx(hero.hp, 51.5) and hero.max_hp == 103 and p.points == 1, "学习磐礁保留生命比例")
	tree._learn_button.pressed.emit()
	_check(p.points == 0 and tree._learn_button.disabled and hero.max_hp == 109, "自动转到下一阶，点数耗尽锁定")
	tree._reset_button.pressed.emit()
	_check(tree._confirming and p.points == 0, "单击重置不立即返还")
	tree._tree_button.pressed.emit()
	_check(not tree._confirming and p.spent() == 2, "取消重置保留技能")
	tree._reset_button.pressed.emit()
	tree._confirm_button.pressed.emit()
	_check(p.points == 2 and hero.max_hp == 100 and is_equal_approx(hero.hp, 50), "确认重置返还点数且不能刷血")
	hero._combat_t = 2.0
	tree._select("power", 1)
	tree._learn()
	_check(tree._learn_button.disabled and p.spent() == 0, "战斗中禁止加点")
	hero._combat_t = 0.0
	tree._moves_button.pressed.emit()
	_check(tree._show_moves, "战技说明入口")
	bag._skills.pressed.emit()
	_check(bag._cur == bag.Page.ALL and bag._cells.has("wood_bow"), "返回原物品页")
	bag._escape()
	gs._restore({"caught": [], "owned_gear": ["reef_helm"], "worn_gear": {"helmet": "reef_helm"}})
	p.gain(99999)
	for path in Growth.PATHS:
		for i in Growth.TIERS:
			gs.learn_skill(path, i + 1)
	change_scene_to_file("res://scenes/wild.tscn")
	await scene_changed
	hero = current_scene.get_node("Player")
	for m in get_nodes_in_group("monsters"):
		m.set_physics_process(false)


func _effects() -> void:
	hero.refresh_gear()
	hero.refresh_gear()
	_check(hero.max_hp == 180 and hero.hp == 180, "磐礁和头盔叠加，反复刷新不重复计算")
	var target := get_nodes_in_group("monsters")[0]
	target.position = hero.position + Vector2(22, 0)
	target.hp = 1000
	target.max_hp = 1000
	gs.equipped_weapon = "none"
	hero._attack_at(Vector2.RIGHT)
	hero._advance_attack(0.5)
	_check(is_equal_approx(target.hp, 1000.0 - 25.0 * 1.42), "破浪提高近战伤害")
	hero._use_skill()
	hero._advance_attack(0.5)
	_check(is_equal_approx(target.hp, 1000.0 - 55.0 * 1.42) and hero._skill_cd == 4.5, "回旋斩与满阶冷却")
	gs.equipped_weapon = "wood_bow"
	hero._attack_at(Vector2.RIGHT)
	hero._advance_attack(0.5)
	hero._use_skill()
	hero._advance_attack(0.5)
	var arrows := get_nodes_in_group("wave_effects").filter(func(n): return n.get("archer") == hero)
	_check(arrows.size() == 6 and is_equal_approx(arrows[0].damage, 18.0 * 1.42) and is_equal_approx(arrows[5].damage, 12.0 * 1.42), "木弓和箭雨享受相同加成")
	hero.hp = 75
	hero.tide = 0
	hero.on_monster_killed()
	_check(hero.hp == 79 and is_equal_approx(hero.tide, 16), "磐礁回血，逐潮提高击败充能")
	gs.equipped_charm = "calm"
	hero.tide = 0
	hero.add_tide(10)
	_check(is_equal_approx(hero.tide, 19.2), "逐潮与潮纹坠相乘")
	hero.add_tide(100)
	_check(hero.flood_t == 10 and hero.skill_cooldown() == 1.0, "满阶涨潮延长且不缩短涨潮战技下限")
	hero.attack_scale = 1.22
	_check(is_equal_approx(hero.damage_scale(), 1.22 * 1.42 * 1.25), "竞技场强化、涨潮与技能树独立叠加")
