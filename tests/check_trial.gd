extends SceneTree
## 通过真实场景、按键与伤害流程验证波次、结算和战报。仅在内存中修改游戏状态。

var _checks := 0
var _failures := 0
var _gs: Node


func _initialize() -> void:
	await process_frame
	_gs = root.get_node("GameState")
	_gs.guest_inventory = true
	var controls := root.get_node("InputConfig")
	controls.sandbox = true
	controls.reset_defaults()
	_gs._restore({"version": 4, "caught": [PetData.make_instance("watercat", 0, 5, "guzhi")],
		"pet_index": 0, "balls": 4, "gold": 25})
	_gs.trial_tier = 2
	change_scene_to_file("res://scenes/arena.tscn")
	await scene_changed
	var arena := current_scene
	arena.partner.set_physics_process(false)
	for i in 5:
		arena._start_wave()
		_check(arena.wave == i + 1 and arena.stage == arena.Stage.FIGHT, "正常进入战斗")
		_press(KEY_Q)
		_check(_gs.available_balls() == 4, "竞技场无捕捉消耗")
		if i == 0:
			_press(KEY_M)
			_check(paused, "撤退确认暂停计时")
			_press(KEY_ESCAPE)
			_check(not paused and arena.wave == 1, "取消撤退继续本波")
			_counterattack(arena)
		if i == 4:
			var boss: Node = arena.whale
			boss.hp = boss.max_hp * 0.6
			await physics_frame
			await physics_frame
			_check(boss.cores.size() == 2, "大潮第二阶段生成双核")
			var before: float = boss.hp
			boss.take_hit(100)
			_check(is_equal_approx(before - boss.hp, 35.0), "潮核减伤")
			for core in boss.cores.duplicate():
				core.take_hit(99999)
			_check(boss.cores.is_empty(), "潮核击破")
			before = boss.hp
			boss.take_hit(100)
			_check(is_equal_approx(before - boss.hp, 100.0), "击破潮核解除减伤")
		for enemy in get_nodes_in_group("monsters"):
			enemy.take_hit(99999)
		await physics_frame
		await physics_frame
		_check(paused and arena.wave_log.size() == i + 1, "每波只记录一次")
		if i < 4:
			var offers: Array = arena.choices.duplicate()
			_check(offers.size() == 3 and not arena.selected.has(offers[0]), "可选强化不重复")
			_press(KEY_ESCAPE)
			_press(KEY_ESCAPE)
			_check(offers == arena.choices and paused, "取消撤退不能刷新强化")
			_press(KEY_1)
			_check(not paused and arena.selected.back() == offers[0], "强化生效后继续")
	_check(arena.stage == arena.Stage.WON and arena.perfect == 4, "五波全胜，首波受伤")
	_check(_gs.player_skills.level == 4 and _gs.player_skills.xp == 0 and _gs.player_skills.points == 3, "大潮五波全胜获得 144 玩家经验和 3 点技能点")
	var score: int = arena.score
	var balls: int = _gs.balls
	for i in 2:
		arena.ui._report()
		_press(KEY_ESCAPE)
		_check(paused and arena.ui.page == arena.ui.Page.RESULT, "战报返回结算")
	_check(arena.score == score and _gs.trial_records.spring.wins == 1 and _gs.balls == balls,
		"查看战报不重复结算")
	_press(KEY_F)
	await scene_changed
	arena = current_scene
	_check(arena.wave_log.is_empty() and arena.selected.is_empty(), "重试清空本局记录和强化")
	arena._start_wave()
	arena.hero.take_damage(9999)
	_check(arena.stage == arena.Stage.LOST and arena.wave_log.size() == 1, "失败波也可查看")
	_check(is_equal_approx(arena.wave_log[0].damage, 100.0), "超额伤害不计入损失")
	arena.ui._report()
	_press(KEY_ESCAPE)
	_check(_gs.balls == balls and _gs.trial_records.spring.wins == 1 and _gs.player_skills.points == 3, "失败和战报不重复发放奖励")
	_press(KEY_M)
	await scene_changed
	_check(not paused and current_scene.name == "City", "回港恢复控制")
	print("[check_trial] %d / %d %s" % [_checks - _failures, _checks, "PASS" if _failures == 0 else "FAIL"])
	quit(0 if _failures == 0 else 1)


func _counterattack(arena: Node) -> void:
	# 受击恰好触发涨潮，攻击者在结算到第二个目标之前被反杀。
	var enemy := get_nodes_in_group("monsters")[0] as Node2D
	arena.hero.tide = 95.0
	arena.partner.position = arena.hero.position
	var saved_hp: float = arena.partner.hp
	enemy.position = arena.hero.position - Vector2(40, 0)
	enemy.hp = 1.0
	enemy._begin_attack(arena.hero)
	enemy._resolve_attack()
	_check(enemy.is_queued_for_deletion() and arena.hero.flood_t > 0, "涨潮反击取消当前预警")
	_check(arena.partner.hp == saved_hp, "退场后停止余下命中判定")


func _press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event, true)


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] ", label)
