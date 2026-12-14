extends SceneTree
## 七族精灵战斗风格自检：
##   godot --headless --path "F:\Game porject\whale_realm" --script res://tests/check_pet_styles.gd

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	print("=== check_pet_styles.gd | Godot %s | headless 自检 ===" % Engine.get_version_info()["string"])
	await process_frame

	var gs := root.get_node("GameState")
	gs.sandbox = true
	gs._restore({"caught": []})
	for id in ["water_bolt", "tide_surge", "claw", "flame_dash", "rock_wall", "taunt", "earth_spikes", "seed_shot", "spore_trap"]:
		_check(not SkillData.get_skill(id).is_empty(), "技能表有 %s" % id)

	var scene: Node = load("res://scenes/plain.tscn").instantiate()
	scene.encounter_seed = 101
	root.add_child(scene)
	await process_frame
	await physics_frame

	var player := scene.get_node_or_null("Player")
	var pet := scene.get_node_or_null("Pet")
	_check(gs != null and player != null and pet != null, "场景有 GameState / Player / Pet")
	if gs == null or player == null or pet == null:
		_finish()
		return
	var cases := [
		["watercat", "kite", "风筝炮台"],
		["emberfox", "dive", "突进刺客"],
		["rock", "tank", "嘲讽坦克"],
		["treant", "siege", "阵地控制"],
		["grass", "trapper", "孢子陷阱"],
		["jelly", "support", "续航辅助"],
		["sandcrab", "ambush", "潜沙伏击"],
	]
	for c in cases:
		gs.pet_inst = PetData.make_instance(str(c[0]), 0, 5, "guzhi")
		await process_frame
		await physics_frame
		await physics_frame
		_check(str(pet.get("style")) == str(c[1]), "%s 风格 = %s" % [c[0], c[1]])
		_check(str(pet.get("role")) == str(c[2]), "%s 定位 = %s" % [c[0], c[2]])
		var ids: Array = pet.get("skill_ids")
		_check(ids.size() > 0, "%s 有技能" % c[0])

	var monsters := get_nodes_in_group("monsters")
	_check(monsters.size() > 0, "场景有怪")
	if monsters.size() > 0:
		var m: Node = monsters[0]
		m.apply_status("wet", 5.0)
		_check(bool(m.has_status("wet")), "湿润状态可施加")
		m.apply_status("armor_break", 5.0)
		var hp0 := float(m.hp)
		m.take_hit(10.0, player.position)
		_check(hp0 - float(m.hp) >= 11.0, "破甲后伤害提高（实际 %.1f）" % (hp0 - float(m.hp)))

		m.set_taunt(pet, 3.0)
		_check(float(m.taunt_t) > 0.0, "嘲讽计时生效")
		_check(m.call("_get_target") == pet, "嘲讽后目标变成宠物")

	gs.pet_inst = PetData.make_instance("watercat", 0, 5, "guzhi")
	await process_frame
	await physics_frame
	_check(str(pet.get("style")) == "kite", "切回水滴猫是风筝风格")

	# 随机遭遇中的野怪会分散火力，单体伤害检查只保留测试目标。
	for other in monsters:
		if is_instance_valid(other):
			other.queue_free()
	await process_frame
	player.set("pet_cmd", 1)
	for c in cases:
		await _style_damage(scene, player, pet, str(c[0]), str(c[2]))

	var hp_before := float(player.hp)
	player.set("_invuln", 0.0)
	player.add_shield(20.0, 5.0)
	player.take_damage(10.0)
	_check(float(player.hp) == hp_before, "护盾吸收伤害，血量不变")
	_check(float(player.shield) < 20.0, "护盾被消耗")

	_check(load("res://tools/skills/water_bolt.gd") != null, "水弹脚本可加载")
	await _reef_skills(scene, player, pet, gs)

	scene.queue_free()
	await process_frame
	Engine.time_scale = 1.0
	if gs:
		gs.sandbox = false
	_finish()


func _style_damage(scene: Node, player: Node, pet: Node, family: String, label: String) -> void:
	var gs := root.get_node_or_null("GameState")
	if gs:
		gs.pet_inst = PetData.make_instance(family, 0, 5, "guzhi")
	await process_frame
	await physics_frame
	await physics_frame
	var m: Node = scene.call("_make_monster", pet.position + Vector2(55, 0), 4)
	scene.add_child(m)
	m.set("speed", 0.0)
	m.set("atk", 0.0)
	m.set("hp", m.get("max_hp"))
	pet.set("position", m.position + Vector2(-55, 0))
	pet.set("_skill_cd", 0.0)
	pet.set("_atk_cd", 0.0)
	player.set("position", pet.position + Vector2(-40, 0))
	player.set("pet_cmd", 1)
	var hp0 := float(m.get("hp"))
	for i in 150:
		await physics_frame
		if not is_instance_valid(m):
			break
	var hp1 := float(m.get("hp")) if is_instance_valid(m) else 0.0
	_check(hp1 < hp0 - 1.0, "%s 风格能造成伤害（%.0f）" % [label, hp0 - hp1])
	if is_instance_valid(m):
		m.queue_free()
	await process_frame


func _reef_skills(scene: Node, hero: Node, pet: Node, gs: Node) -> void:
	hero.set_physics_process(false)
	pet.set_physics_process(false)
	gs.pet_inst = PetData.make_instance("jelly", 2, 24, "renzhen")
	pet._deploy(gs.pet_inst)
	hero.position = Vector2(480, 320)
	pet.position = hero.position
	hero.pet_cmd = 0
	hero.shield = 0
	hero.hp = 30
	pet._physics_process(0.1)
	_check(hero.hp == 45 and hero.shield == 20, "低生命触发潮愈和潮护")
	pet._physics_process(0.1)
	_check(hero.hp == 45, "潮愈冷却期间不重复回复")
	hero.shield = 0
	hero.tide = 0
	hero.flood_t = 0
	hero.add_tide(100)
	_check(hero.hp == 75 and hero.shield == 20, "鲸灯母涨潮群疗与护盾")
	var jelly: Node = scene._make_monster(hero.position + Vector2(74, 0), 5)
	var crab: Node = scene._make_monster(hero.position + Vector2(30, 0), 6)
	for mob in [jelly, crab]:
		scene.add_child(mob)
		mob.set_physics_process(false)
	crab.hp = 50
	jelly._heal_ally()
	_check(crab.hp > 50 and jelly._heal_cd > 0, "野生灯水母治疗身边受伤的同伴")
	hero.pet_cmd = 1
	hero.shield = 0
	pet._skill_cd = 0
	pet._physics_process(0.1)
	_check(hero.shield == 20 and pet._skill_cd == 8, "进攻指令开启水幕")
	for i in 30:
		await physics_frame
		if crab.has_status("blind"):
			break
	_check(crab.has_status("blind"), "微光水泡致盲")
	hero._invuln = 0
	hero.shield = 0
	hero.hp = 100
	hero._physics_process(8.0)
	_check(hero.tide == 0 and hero.flood_t == 0, "涨潮结束时潮汐清零")
	hero._melee_hit(crab, 20.0)
	_check(hero.hp == 94, "野生沙蟹反弹近战伤害")
	hero._invuln = 0
	hero.tide = 96
	hero._melee_hit(crab, 10.0)
	_check(hero.hp == 100 and hero.shield == 17, "命中触发鲸灯，先回血上盾再承受反伤")
	hero._physics_process(8.0)
	# 把水母放在埋沙范围外，并按追猎血量验证三阶岩克水攻击后的异常状态。
	jelly.prepare_elite({"hp": 3.6, "power": 1.5, "speed": 1.25})
	jelly.position = crab.position + Vector2(70, 0)
	gs.pet_inst = PetData.make_instance("sandcrab", 2, 24, "renzhen")
	pet._deploy(gs.pet_inst)
	pet.position = hero.position
	gs.marked_monster = crab
	crab.hp = 2
	pet._physics_process(0.1)
	var old_hp: float = pet.hp
	pet.take_damage(50)
	_check(pet.concealed() and pet.hp == old_hp and crab._get_target() == hero, "潜沙时回避攻击与索敌")
	pet._physics_process(0.7)
	_check(not pet.concealed() and crab.has_status("root") and crab.has_status("armor_break"), "伏击束缚与破甲")
	_check(crab.hp == 1 and not crab.is_queued_for_deletion(), "伏击保护标记目标")
	_check(jelly.hp == jelly.max_hp and not jelly.has_status("root"), "埋沙不会击中范围外目标")
	hero.add_tide(100)
	_check(jelly.hp < jelly.max_hp and jelly.has_status("armor_break") and crab.hp == 1, "涨潮沙暴扩大范围且保留捕捉目标")
	_check(jelly.has_status("blind"), "沙暴蟹王的沙暴额外致盲")
	hero.pet_cmd = 2
	pet._physics_process(0.1)
	pet._physics_process(2.1)
	_check(pet.concealed(), "驻守两秒后伪装")
	pet._deploy(PetData.make_instance("grass", 0, 5, "guzhi"))
	_check(not pet.concealed() and pet._sprite.modulate.a == 1.0, "换宠不继承潜沙")
	gs.marked_monster = null


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("[ OK ] " + msg)
	else:
		_failures.append(msg)
		printerr("[FAIL] " + msg)


func _finish() -> void:
	print("")
	if _failures.is_empty():
		print("[check_pet_styles] PASS：%d 项检查全部通过" % _checks)
		quit(0)
	else:
		printerr("[check_pet_styles] FAIL：%d 项检查中 %d 项未通过" % [_checks, _failures.size()])
		quit(1)
