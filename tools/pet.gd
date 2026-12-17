extends CharacterBody2D
## 战斗风格：风筝 / 突进 / 坦克 / 阵地 / 孢子陷阱 / 续航 / 潜沙。
## 三档指令：跟随 / 进攻 / 驻守；技能从 data/skills.json 取。

const CompanionWalk := preload("res://tools/companion_walk.gd")

@export var follow_speed: float = 70.0
@export var keep_dist: float = 30.0
@export var atk: float = 20.0

var target: Node2D
var inventory: Node
var instance: Dictionary = {}
var max_hp: float = 100.0
var hp: float = 100.0
var def: float = 10.0

var style := "brawler"
var role := "游击"
var preferred_dist := 30.0
var skill_ids: Array = []
var passive := ""
var tide_ult := ""
var _combat: Dictionary = {}

var _atk_cd: float = 0.0
var _skill_cd: float = 0.0
var _hurt_cd: float = 0.0
var _armor_stacks := 0
var _rooted := false
var _still_t := 0.0
var _guard_cd := 0.0
var _dive_time := 0.0
var _dive_goal := Vector2.ZERO
var _buried := false

var _sprite: Sprite2D
var _walk := CompanionWalk.new()
var _trail: Array[Vector2] = []
var _trail_length := 0.0
var _last_level := 0
var _stage := 0
var _element := ""
var _deploy_id := 0
var _field_time := 0.0
var power_scale := 1.0
var _bench: Array[Dictionary] = []
var _move_speed := 70.0
var _cmd := 0
var _cmd_prev := 0
var _guard_pos := Vector2.ZERO
var _downed := false
var _downed_t := 0.0


func _draw_shadow(surface: Node2D, factor: Vector2) -> void:
	surface.draw_set_transform(Vector2(0,7),0.,factor)
	surface.draw_circle(Vector2.ZERO,10.,Color("0e2e3b66"))
	surface.draw_arc(Vector2.ZERO,10.,0,TAU,24,Color("7af6d6"),1.5)


func _ready() -> void:
	if not target:
		target = get_parent().get_node_or_null("Player")
	if not inventory:
		inventory = GameState
	if target and target.has_signal("flooded"):
		target.connect("flooded", _on_flood)
	for child in get_children():
		if child is Sprite2D:
			_sprite = child
			break
	if not _sprite:
		_sprite = Sprite2D.new()
		add_child(_sprite)
	var visuals := PixelStage.mount(self,[_sprite])
	if get_parent().has_method("companion_start"):
		# 主城精灵的影子也要随拱桥起伏。直立坐标中保留等距投影的椭圆比例。
		visuals.draw.connect(_draw_shadow.bind(visuals,Vector2(1.075,.5375)))
	else:
		draw.connect(_draw_shadow.bind(self,Vector2(.76,.76)))
	_deploy(get_meta("demo_instance", inventory.pet_inst))


func _deploy(record: Dictionary) -> void:
	if not instance.is_empty() and get_parent().get("field_name") != null:
		_bench.append({"record": instance, "hp": hp, "downed": _downed,
			"revive": _field_time + _downed_t, "skill": _field_time + _skill_cd,
			"attack": _field_time + _atk_cd, "guard": _field_time + _guard_cd})
		for enemy in Lan.members(self, "monsters"):
			if enemy.taunt_target == self:
				enemy.taunt_target = null
				enemy.taunt_t = 0.0
	_deploy_id += 1
	_reset_sand()
	_guard_cd = 0.0
	instance = record
	_downed = false
	_downed_t = 0.0
	_atk_cd = 0.0
	_hurt_cd = 0.0
	_cmd_prev = -1
	visible = not instance.is_empty()
	velocity = Vector2.ZERO
	if not visible:
		_element = ""
		return
	_trail.clear()
	if target:
		position = target.position + Vector2(-30, 10)
		if get_parent().has_method("companion_start"):
			position = get_parent().companion_start(target.position)
			_trail.append(target.position)
			_trail_length = position.distance_to(target.position)
	_element = PetData.element(str(instance.get("family_id", "")))
	_refresh_stats()
	hp = max_hp
	_refresh_combat()
	_apply_skin()
	# 同一次野外探索按精灵记录保留生命与冷却，换回同族同形态也不会满血。
	for i in _bench.size():
		var saved: Dictionary = _bench[i]
		if not is_same(saved.record, instance):
			continue
		_skill_cd = maxf(0.0, saved.skill - _field_time)
		_atk_cd = maxf(0.0, saved.attack - _field_time)
		_guard_cd = maxf(0.0, saved.guard - _field_time)
		hp = saved.hp
		if saved.downed:
			_downed_t = maxf(0.0, saved.revive - _field_time)
			_downed = _downed_t > 0.0
			visible = not _downed
			if not _downed:
				hp = max_hp * 0.5
		_bench.remove_at(i)
		break


func get_element() -> String:
	return _element


func reset_position_for_wave() -> void:
	_deploy_id += 1  # 丢弃上一波尚未落地的地刺、孢子与追踪弹。
	_reset_sand()
	_rooted = false
	_cmd_prev = -1
	position = target.position + Vector2(-32, 8)
	velocity = Vector2.ZERO


func restore_for_wave() -> void:
	if instance.is_empty():
		return
	if _downed:
		_revive()
	_downed_t = 0.0
	hp = max_hp


func _refresh_stats() -> void:
	var st: Dictionary = instance.get("stats", {})
	_last_level = int(instance.get("level", 1))
	var previous := max_hp
	max_hp = float(st.get("hp", 100))
	def = float(st.get("def", 10))
	_move_speed = follow_speed + minf(40.0, float(st.get("spd", 0)))
	if not _downed:
		hp = clampf(hp + max_hp - previous, 1.0, max_hp)


func _refresh_combat() -> void:
	var fam := str(instance.get("family_id", "watercat"))
	_combat = PetData.get_combat(fam)
	style = str(_combat.get("style", "brawler"))
	role = str(_combat.get("role", "游击"))
	preferred_dist = float(_combat.get("preferred_dist", 30.0))
	skill_ids = _combat.get("skills", [])
	passive = str(_combat.get("passive", ""))
	tide_ult = str(_combat.get("tide_ult", ""))
	_rooted = false
	_still_t = 0.0
	_armor_stacks = 0
	_skill_cd = 0.0


func _apply_skin() -> void:
	var family := str(instance.get("family_id", "watercat"))
	_stage = PetData.form_index(instance)
	_walk.setup(_sprite, family, _stage, 26.0 + _stage * 7.0, position)


func _process(delta: float) -> void:
	if not visible or instance.is_empty():
		return
	_walk.advance(position, delta, _buried)
	if style == "support":
		_sprite.offset.y = roundf(2.0 * sin(Time.get_ticks_msec() * 0.003)) / _sprite.scale.y


func _physics_process(delta: float) -> void:
	_field_time += delta
	if not has_meta("demo_instance") and not is_same(instance, inventory.pet_inst):
		_deploy(inventory.pet_inst)
	if instance.is_empty():
		return
	if _last_level != int(instance.get("level", 1)):
		_refresh_stats()
		if _stage != PetData.form_index(instance):
			_apply_skin()
			_spawn_ring_fx(position, 33.0, Color("ffe3a4"))
			Combat.popup_text(get_parent(), position, "进化 · " + str(instance.form_name), Color("ffe3a4"))
	_atk_cd = maxf(_atk_cd - delta, 0.0)
	_skill_cd = maxf(_skill_cd - delta, 0.0)
	_hurt_cd = maxf(_hurt_cd - delta, 0.0)
	_guard_cd = maxf(_guard_cd - delta, 0.0)

	if _downed:
		_downed_t = maxf(_downed_t - delta, 0.0)
		if _downed_t <= 0.0:
			_revive()
		return

	_cmd = int(target.get("pet_cmd")) if target else 0
	if _cmd != _cmd_prev:
		_reset_sand()
		_cmd_prev = _cmd
		_rooted = false
		if _cmd == 2:
			_guard_pos = position

	if not _trail.is_empty():
		_follow_trail(delta)
		return

	if target and _cmd != 2 and position.distance_to(target.position) > 250.0:
		_reset_sand()
		_rooted = false
		_follow_player()
		return
	match style:
		"kite":
			_kite()
		"dive":
			_dive()
		"tank":
			_tank()
		"siege":
			_siege(delta)
		"trapper":
			_trapper()
		"support":
			_support()
		"ambush":
			_ambush(delta)
		_:
			_brawler()


# ---------------------------------------------------------------- 各风格

func _allied_heroes() -> Array:
	return Lan.members(self, "player") if Lan.hosting else [target]


func _support() -> void:
	_follow_player()
	if not target or target.peaceful:
		return
	var distance := position.distance_to(target.position)
	if passive == "tide_guard" and _guard_cd <= 0 and target.hp > 0 and target.hp < target.max_hp * 0.4 and distance <= 150:
		_guard_cd = 60.0
		target.add_shield(20.0, 5.0)
		_spawn_ring_fx(target.position, 27, Color("9cefff"))
		Combat.popup_text(get_parent(), target.position, "潮护", Color("a6eaff"))
	var foe := _pick_target()
	if _skill_cd <= 0.0:
		if _cmd == 1:
			var veil := SkillData.get_skill("water_veil")
			if foe and target.hp > 0 and target.shield <= 0 and distance <= veil.range:
				target.add_shield(veil.shield, veil.duration)
				_skill_cd = veil.cd
				_spawn_ring_fx(target.position, 27, Color("99e7ff"))
		else:
			_tide_heal()
	var bubble := SkillData.get_skill("glow_bubble")
	if foe and _atk_cd <= 0.0 and position.distance_to(foe.position) <= bubble.range:
		_fire_bolt(foe, "glow_bubble")
		_atk_cd = bubble.cd


func _tide_heal() -> void:
	var skill := SkillData.get_skill("tide_heal")
	var reach: float = skill.guard_radius if _cmd == 2 else skill.range
	var patient: Node2D
	var lowest := 1.0
	for hero in _allied_heroes():
		if hero.hp <= 0.0 or position.distance_to(hero.position) > reach:
			continue
		var ratio: float = hero.hp / hero.max_hp
		if ratio < lowest:
			lowest = ratio
			patient = hero
	if patient:
		patient.heal(patient.max_hp * skill.ratio)
		_skill_cd = skill.cd
		_spawn_ring_fx(patient.position, 26, Color("6cf3ba"))
		Combat.popup_text(get_parent(), position, skill.name, Color("8ff5bc"))


func _on_flood() -> void:
	if not visible or _downed or instance.is_empty():
		return
	var skill := SkillData.get_skill(tide_ult)
	if tide_ult == "whale_light":
		for hero in _allied_heroes():
			if hero.hp <= 0.0 or position.distance_to(hero.position) > skill.radius:
				continue
			hero.heal(hero.max_hp * skill.ratio)
			if _stage == 2:
				hero.add_shield(skill.shield, skill.duration)
		_spawn_ring_fx(position, skill.radius, Color("89f8ea"))
		Combat.popup_text(get_parent(), position, skill.name, Color("8ff5bc"))
	elif tide_ult == "sandstorm":
		_sand_burst(skill.radius, skill.blind if _stage == 2 else 0.0)
		Combat.popup_text(get_parent(), position, skill.name, Color("ffd783"))


func _reset_sand() -> void:
	_dive_time = 0.0
	_still_t = 0.0
	set_buried(false)
	_sprite.offset = Vector2.ZERO


func set_buried(value: bool) -> void:
	if _buried == value:
		return
	_buried = value
	_sprite.modulate.a = 0.42 if value else 1.0
	_sprite.offset.y = 7.0 / _sprite.scale.y if value else 0.0


func concealed() -> bool:
	return _buried


func _ambush(delta: float) -> void:
	if not target or target.peaceful:
		_follow_player()
		return
	var skill := SkillData.get_skill("sand_ambush")
	if _dive_time > 0.0:
		_dive_time = maxf(0.0, _dive_time - delta)
		position = position.move_toward(_dive_goal, 175.0 * delta)
		if _dive_time <= 0.0:
			_reset_sand()
			_sand_burst(skill.radius)
		return
	var foe := _pick_target()
	if not foe:
		_follow_player()
		_still_t = _still_t + delta if velocity.is_zero_approx() else 0.0
		set_buried(passive == "camouflage" and _still_t >= 2.0)
		return
	var distance := position.distance_to(foe.position)
	var reach: float = skill.radius if _cmd == 2 else skill.range
	if _skill_cd <= 0.0 and distance <= reach:
		_stop()
		_dive_goal = position if _cmd == 2 else foe.position
		_dive_time = skill.delay
		_skill_cd = skill.cd
		set_buried(true)
		return
	var pinch := SkillData.get_skill("pincer")
	var bonus := 1.5 if _buried else 1.0
	_reset_sand()
	if distance > pinch.range:
		if _cmd == 2:
			_follow_player()
		else:
			_move_to(foe.position)
		return
	_stop()
	if _atk_cd <= 0:
		_atk_cd = pinch.cd
		_pet_hit(foe, _atk_val() * pinch.power * bonus, "", 0, 0)


func _sand_burst(radius: float, blind := 0.0) -> void:
	var skill := SkillData.get_skill("sand_ambush")
	_spawn_ring_fx(position, radius, Color("ffc361"))
	for enemy in Lan.members(self, "monsters"):
		if enemy.is_queued_for_deletion() or enemy.position.distance_to(position) > radius:
			continue
		_pet_hit(enemy, _atk_val() * skill.power, "root", 1.0, skill.root)
		if not enemy.is_queued_for_deletion():
			enemy.apply_status("armor_break", skill.armor_break)
			if blind > 0.0:
				enemy.apply_status("blind", blind)


func _kite() -> void:
	var tgt := _pick_target()
	if _cmd == 2:
		if position.distance_to(_guard_pos) > 8.0:
			_move_to(_guard_pos, 1.0)
		else:
			_stop()
		if tgt:
			_try_attack(tgt)
			_try_skill(tgt)
		return
	if tgt == null:
		_follow_player()
		return
	var d := position.distance_to(tgt.position)
	if d < 58.0:
		_move_dir((position - tgt.position).normalized(), 1.0)
	elif d > preferred_dist + 10.0:
		_move_to(tgt.position, 1.0)
	else:
		_stop()
	_try_attack(tgt)
	_try_skill(tgt)


func _dive() -> void:
	var tgt := _pick_target()
	if tgt == null or (_cmd == 2 and _guard_pos.distance_to(tgt.position) > 60.0):
		_follow_player()
		return
	var d := position.distance_to(tgt.position)
	if _cmd == 1 and _skill_cd <= 0.0 and d <= 90.0 and d >= 24.0:
		_flame_dash(tgt)
		return
	if d > 30.0:
		_move_to(tgt.position, 1.0)
	else:
		_stop()
		if _atk_cd <= 0.0:
			_atk_cd = 0.5
			_pet_hit(tgt, _atk_val() * 1.1, "burn", 0.1, 4.0)


func _tank() -> void:
	var tgt := _pick_target()
	if _cmd == 2:
		if position.distance_to(_guard_pos) > 8.0:
			_move_to(_guard_pos, 1.0)
		else:
			_stop()
		if tgt and position.distance_to(tgt.position) <= 40.0:
			_try_attack(tgt, 1.2)
			_try_skill(tgt)
		elif tgt and _skill_cd <= 0.0:
			_cast_taunt()
		return
	if tgt == null:
		_follow_player()
		return
	var d := position.distance_to(tgt.position)
	if d > 24.0:
		_move_to(tgt.position, 1.0)
	else:
		_stop()
		_try_attack(tgt, 1.2)
	_try_skill(tgt)


func _siege(delta: float) -> void:
	var tgt := _pick_target()
	if _cmd == 0:
		_rooted = false
		_still_t = 0.0
		_follow_player()
		return

	if _rooted:
		_stop()
		_still_t += delta
		if _cmd == 1 and (not tgt or position.distance_to(tgt.position) > _siege_range() + 12.0):
			_rooted = false
			_still_t = 0.0
			return
		if tgt and position.distance_to(tgt.position) <= _siege_range():
			_try_attack(tgt, 1.0)
			_try_skill(tgt)
		return

	if _cmd == 2:
		if position.distance_to(_guard_pos) > 10.0:
			_move_to(_guard_pos, 0.8)
		else:
			_rooted = true
			_still_t = 0.0
			_stop()
		return

	if tgt:
		if position.distance_to(tgt.position) > preferred_dist:
			_move_to(tgt.position, 1.0)
		else:
			_rooted = true
			_still_t = 0.0
			_stop()
	else:
		_follow_player()


func _trapper() -> void:
	var tgt := _pick_target()
	if not tgt:
		_follow_player()
		return
	var distance := position.distance_to(tgt.position)
	var shot := SkillData.get_skill("seed_shot")
	if _cmd == 2:
		_follow_player()
	elif distance > preferred_dist + 10.0:
		_move_to(tgt.position)
	elif distance < 42.0:
		_move_dir(tgt.position.direction_to(position))
	else:
		_stop()
	if distance <= float(shot["range"]) and _atk_cd <= 0.0:
		_atk_cd = float(shot["cd"])
		_fire_bolt(tgt, "seed_shot")
	if _skill_cd <= 0.0 and distance <= float(shot["range"]):
		_plant_spore(tgt)


func _plant_spore(tgt: Node2D) -> void:
	var skill := SkillData.get_skill("spore_trap")
	var pos := position.move_toward(tgt.position, float(skill["range"]))
	if _cmd == 0 and target:
		pos = target.position.move_toward(tgt.position, 30.0)
	elif _cmd == 2:
		pos = _guard_pos.move_toward(tgt.position, 24.0)
	var trap := Node2D.new()
	trap.set_script(preload("res://tools/skills/spore_trap.gd"))
	trap.add_to_group("wave_effects")
	trap.set("caster", self)
	trap.set("deploy_id", _deploy_id)
	trap.set("damage", _atk_val() * float(skill["power"]))
	trap.position = pos
	get_parent().add_child(trap)
	_skill_cd = float(skill["cd"])


func _brawler() -> void:
	var tgt := _pick_target()
	if tgt:
		var d := position.distance_to(tgt.position)
		if d > 32.0:
			_move_to(tgt.position, 1.0)
		else:
			_stop()
		if _atk_cd <= 0.0 and d < 46.0:
			_atk_cd = 0.8
			_pet_hit(tgt, _atk_val(), "", 0.0, 0.0)
		return
	_follow_player()


# ---------------------------------------------------------------- 攻击 / 技能

func _try_attack(tgt: Node2D, cd: float = 1.0) -> void:
	if _atk_cd > 0.0:
		return
	if position.distance_to(tgt.position) > _attack_range():
		return
	_atk_cd = cd
	if style == "kite":
		_fire_bolt(tgt, "water_bolt")
		return
	var dmg := _atk_val() * _auto_power()
	_pet_hit(tgt, dmg, _auto_status(), _auto_chance(), 4.0)


func _try_skill(tgt: Node2D) -> void:
	if _skill_cd > 0.0 or skill_ids.is_empty() or tgt.is_queued_for_deletion():
		return
	match style:
		"kite":
			_cast_tide_surge(tgt)
		"dive":
			_flame_dash(tgt)
		"tank":
			if target and float(target.get("hp")) < float(target.get("max_hp")) * 0.6:
				_cast_rock_wall()
			else:
				_cast_taunt()
		"siege":
			_cast_earth_spikes(tgt)
		_:
			pass


func _auto_power() -> float:
	match style:
		"kite":
			return 0.9
		"dive":
			return 1.1
		"tank":
			return 0.9
		"siege":
			return 0.9
		_:
			return 1.0


func _auto_status() -> String:
	match style:
		"kite":
			return "wet"
		"dive":
			return "burn"
		"siege":
			return "root"
		_:
			return ""


func _auto_chance() -> float:
	match style:
		"kite":
			return 0.3
		"dive":
			return 0.1
		"siege":
			return 0.0
		_:
			return 0.0


func _attack_range() -> float:
	match style:
		"support":
			return float(SkillData.get_skill("glow_bubble").range)
		"ambush":
			return float(SkillData.get_skill("sand_ambush").radius)
		"kite":
			return 130.0 * (1.3 if _cmd == 2 else 1.0)
		"dive":
			return 30.0
		"tank":
			return 40.0
		"siege":
			return _siege_range()
		"trapper":
			return float(SkillData.get_skill("seed_shot")["range"])
		_:
			return 46.0


func _siege_range() -> float:
	return 60.0 * (1.4 if _still_t >= 3.0 else 1.0)


func _pet_hit(t: Node2D, dmg: float, status: String, chance: float, duration: float) -> void:
	if not is_instance_valid(t) or t.is_queued_for_deletion() or not visible:
		return
	var real := dmg * power_scale * PetData.multiplier(_element, str(t.get("element")))
	if inventory.equipped_charm == "spring":
		real *= 1.12
	if passive == "wet_crit" and t.has_method("has_status") and t.has_status("wet") \
			and randf() < 0.25:
		real *= 1.5
	if passive == "hunt_weak" and t.has_method("has_status") and t.has_status("burn"):
		real *= 1.2
	if style == "tank" and _armor_stacks >= 5:
		_armor_stacks = 0
		if t.has_method("apply_status"):
			t.apply_status("armor_break", 8.0)
	t.take_hit(real, position, true)
	if status != "" and chance > 0.0 and randf() < chance and t.has_method("apply_status"):
		t.apply_status(status, duration)
	_spawn_hit_fx(t.position)


func _fire_bolt(tgt: Node2D, skill_id: String) -> void:
	Combat.cue("sprout" if skill_id=="seed_bolt" else "bolt",self)
	var bolt := Node2D.new()
	bolt.set_script(load("res://tools/skills/water_bolt.gd"))
	bolt.add_to_group("wave_effects")
	bolt.set("target", tgt)
	bolt.set("skill_id", skill_id)
	bolt.set("damage", _atk_val() * float(SkillData.get_skill(skill_id)["power"]))
	bolt.set("owner_pet", self)
	bolt.set("deploy_id", _deploy_id)
	bolt.position = global_position + Vector2(0, -6)
	get_parent().add_child(bolt)


func _cast_tide_surge(tgt: Node2D) -> void:
	var sk := SkillData.get_skill("tide_surge")
	if sk.is_empty():
		return
	var reach := float(sk.get("range", 110.0)) * (1.3 if _cmd == 2 else 1.0)
	if position.distance_to(tgt.position) > reach:
		return
	_skill_cd = float(sk.get("cd", 6.0))
	var dir := (tgt.position - position).normalized()
	var dmg := _atk_val() * float(sk.get("power", 1.2))
	for m in Lan.members(self, "monsters"):
		if not is_instance_valid(m):
			continue
		var to: Vector2 = m.position - position
		if to.length() <= reach:
			var diff := absf(wrapf(dir.angle() - to.angle(), -PI, PI))
			if diff <= 0.65:
				_pet_hit(m, dmg, "wet", 1.0, 6.0)
				if m.has_method("knockback") and Lan.marks(get_parent()).marked_monster != m:
					m.knockback(dir, 40.0)
	_spawn_arc_fx(dir, reach, Color(0.35, 0.75, 1.0))
	Combat.popup_text(get_parent(), global_position,
		"潮涌", Color(0.55, 0.9, 1.0), 11)
	Combat.shake(_camera(), 2.0, 0.12)


func _flame_dash(tgt: Node2D) -> void:
	Combat.cue("rush",self)
	var sk := SkillData.get_skill("flame_dash")
	if sk.is_empty():
		return
	_skill_cd = float(sk.get("cd", 5.0))
	var to := tgt.position - position
	var dist := to.length()
	var dir := to.normalized() if dist > 0.01 else Vector2.RIGHT
	var step := minf(70.0, maxf(dist - 22.0, 0.0))
	var hit_pos := position + dir * step
	_spawn_dash_trail(position, hit_pos)
	position = hit_pos
	var dmg := _atk_val() * float(sk.get("power", 1.3))
	for m in Lan.members(self, "monsters"):
		if is_instance_valid(m) and m.position.distance_to(position) <= 44.0:
			_pet_hit(m, dmg, "burn", 1.0, 4.0)
	if tgt.has_method("get") and float(tgt.get("hp")) <= 0.0:
		_skill_cd = 0.0
	Combat.shake(_camera(), 2.0, 0.1)


func _cast_taunt() -> void:
	var sk := SkillData.get_skill("taunt")
	if sk.is_empty():
		return
	var n := 0
	for m in Lan.members(self, "monsters"):
		if is_instance_valid(m) and m.position.distance_to(position) <= float(sk.get("range", 120.0)):
			if m.has_method("set_taunt"):
				m.set_taunt(self, float(sk.get("duration", 4.0)))
				n += 1
	if n > 0:
		_skill_cd = float(sk.get("cd", 8.0))
		_spawn_ring_fx(position, float(sk["range"]), Color(0.9, 0.75, 0.35))
		Combat.popup_text(get_parent(), global_position,
			"嘲讽", Color(1.0, 0.85, 0.45), 11)


func _cast_rock_wall() -> void:
	var sk := SkillData.get_skill("rock_wall")
	if sk.is_empty():
		return
	_skill_cd = float(sk.get("cd", 8.0))
	if target and target.has_method("add_shield"):
		target.add_shield(float(sk.get("shield", 20.0)), float(sk.get("duration", 5.0)))
	_spawn_ring_fx(position, 36.0, Color(0.8, 0.7, 0.5))
	Combat.popup_text(get_parent(), global_position,
		"岩壁", Color(0.9, 0.82, 0.6), 11)


func _cast_earth_spikes(tgt: Node2D) -> void:
	Combat.cue("slam",self)
	var sk := SkillData.get_skill("earth_spikes")
	if sk.is_empty():
		return
	_skill_cd = float(sk.get("cd", 7.0))
	var pos := tgt.position
	var tele := Node2D.new()
	tele.set_script(load("res://tools/combat/telegraph.gd"))
	tele.add_to_group("wave_effects")
	get_parent().add_child(tele)
	tele.global_position = pos
	tele.set("color", Color("76dca1"))
	var delay := float(sk["delay"])
	var caster := _deploy_id
	tele.call("setup", "circle", Vector2.RIGHT, 60.0, 0.0, delay)
	Combat.popup_text(get_parent(), global_position,
		"地刺", Color(0.75, 1.0, 0.6), 11)
	await get_tree().create_timer(delay, false).timeout
	if _deploy_id != caster or _downed:
		return
	var dmg := _atk_val() * float(sk.get("power", 1.4))
	for m in Lan.members(self, "monsters"):
		if is_instance_valid(m) and m.position.distance_to(pos) <= 60.0:
			_pet_hit(m, dmg, "root", 1.0, 1.5)
	_spawn_ring_fx(pos, 60.0, Color(0.55, 0.85, 0.45))


# ---------------------------------------------------------------- 移动 / 目标

## 城内沿角色实际走过的折线跟随，转过月门时不会斜穿墙角。
func _follow_trail(delta: float) -> void:
	var point := target.position
	var gap: float = _trail.back().distance_to(point)
	if gap > 72.0:
		position = get_parent().companion_start(point)
		_trail.assign([point])
		_trail_length = position.distance_to(point)
		velocity = Vector2.ZERO
		return
	if gap > 0.5:
		_trail.append(point)
		_trail_length += gap
	var start := position
	var distance := minf(maxf(0, _trail_length - keep_dist), maxf(120.0, target.speed * 1.25) * delta)
	while distance > 0.001 and not _trail.is_empty():
		var next: Vector2 = _trail.front()
		var length := position.distance_to(next)
		var step := minf(length, distance)
		position = position.move_toward(next, step)
		distance -= step
		_trail_length -= step
		if length <= step:
			_trail.pop_front()
	velocity = (position - start) / delta


func _follow_player() -> void:
	if _cmd == 2:
		if position.distance_to(_guard_pos) > 8.0:
			_move_to(_guard_pos)
		else:
			_stop()
		return
	if target == null:
		_stop()
		return
	var to: Vector2 = target.position - position
	if to.length() > keep_dist:
		# 跟随时计入旅人的装备与潮汐加速，主动战斗仍保留精灵自己的速度属性。
		var pace: float = maxf(86.,target.velocity.length())
		if to.length()>70.: pace=maxf(pace,float(target.speed))*1.25
		velocity = to.normalized() * maxf(_move_speed,pace)
		move_and_slide()
	else:
		_stop()


func _move_to(pos: Vector2, mult: float = 1.0) -> void:
	var to := pos - position
	if to.length() > 2.0:
		velocity = to.normalized() * _move_speed * mult
		move_and_slide()
	else:
		_stop()


func _move_dir(dir: Vector2, mult: float = 1.0) -> void:
	if dir == Vector2.ZERO:
		_stop()
		return
	velocity = dir.normalized() * _move_speed * mult
	move_and_slide()


func _stop() -> void:
	velocity = Vector2.ZERO
	move_and_slide()


func _pick_target() -> Node2D:
	var gs := Lan.marks(get_parent())
	if gs and is_instance_valid(gs.marked_monster):
		var m: Node2D = gs.marked_monster
		var md := m.global_position.distance_to(position)
		if md < 300.0 and (_cmd != 2 or md < _attack_range()):
			if (not m.in_trial and float(m.get("hp")) <= 1.0) or m.is_queued_for_deletion():
				return null
			return m
	return _nearest_monster(_target_limit())


func _target_limit() -> float:
	match style:
		"support":
			return _attack_range()
		"ambush":
			return _attack_range() if _cmd == 2 else (225.0 if _cmd == 1 else 110.0)
		"kite":
			return 240.0 if _cmd == 1 else (160.0 if _cmd == 0 else 200.0)
		"dive":
			return 240.0 if _cmd == 1 else (80.0 if _cmd == 0 else 60.0)
		"tank":
			return 240.0 if _cmd == 1 else 90.0
		"siege", "trapper":
			return 240.0 if _cmd == 1 else 120.0
		_:
			return 220.0 if _cmd == 1 else (48.0 if _cmd == 0 else 90.0)


func _atk_val() -> float:
	var v := atk
	if not instance.is_empty():
		v = float(instance.get("stats", {}).get("atk", atk))
	if _cmd == 1:
		v *= 1.2
	return v


# ---------------------------------------------------------------- 受击 / 表现

func take_damage(dmg: float) -> void:
	if _downed or not visible or _hurt_cd > 0.0 or _dive_time > 0.0:
		return
	_hurt_cd = 0.35
	var d := def
	if _cmd == 1:
		d *= 0.8
	elif _cmd == 2:
		d *= 1.5
	if style == "siege" and _rooted and _still_t >= 3.0:
		d *= 1.3
	if style == "kite" and _cmd == 2:
		d *= 0.8
	if style == "tank":
		d *= 1.0 + 0.05 * float(_armor_stacks)
		_armor_stacks = mini(_armor_stacks + 1, 5)
	var real := maxf(dmg * 60.0 / (60.0 + d), 1.0)
	hp = maxf(hp - real, 0.0)
	Combat.damage_number(get_parent(), global_position, real, "player")
	Combat.flash(self, Color(2.2, 1.2, 1.2), 0.08)
	if hp <= 0.0:
		_down()


func _down() -> void:
	_downed = true
	_downed_t = 5.0 if inventory.equipped_charm == "rising" else 8.0
	_rooted = false
	visible = false
	Combat.popup_text(get_parent(), global_position,
		"力竭", Color(1.0, 0.55, 0.45), 12)


func _revive() -> void:
	_downed = false
	hp = max_hp * 0.5
	visible = true
	Combat.popup_text(get_parent(), global_position,
		"回场", Color(0.55, 1.0, 0.7), 12)


func _spawn_hit_fx(pos: Vector2) -> void:
	var fx := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0
		pts.append(Vector2(cos(a), sin(a)) * 6.0)
	fx.polygon = pts
	fx.color = Color(0.55, 0.85, 1.0, 0.9)
	fx.position = pos
	get_parent().add_child(fx)
	var tw := fx.create_tween()
	tw.tween_property(fx, "scale", Vector2(1.8, 1.8), 0.15)
	tw.parallel().tween_property(fx, "modulate:a", 0.0, 0.15)
	tw.tween_callback(fx.queue_free)


func _spawn_ring_fx(pos: Vector2, radius: float, color: Color) -> void:
	var fx := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
	fx.polygon = pts
	fx.color = Color(color.r, color.g, color.b, 0.25)
	fx.position = pos
	get_parent().add_child(fx)
	var tw := fx.create_tween()
	tw.tween_property(fx, "scale", Vector2(1.2, 1.2), 0.2)
	tw.parallel().tween_property(fx, "modulate:a", 0.0, 0.2)
	tw.tween_callback(fx.queue_free)


func _spawn_arc_fx(dir: Vector2, radius: float, color: Color) -> void:
	var fx := Polygon2D.new()
	var pts := PackedVector2Array([Vector2.ZERO])
	for i in 13:
		var ang := -0.65 + 1.3 * float(i) / 12.0
		pts.append(Vector2(cos(ang), sin(ang)) * radius)
	fx.polygon = pts
	fx.color = Color(color.r, color.g, color.b, 0.28)
	fx.position = position
	fx.rotation = dir.angle()
	get_parent().add_child(fx)
	var tw := fx.create_tween()
	tw.tween_property(fx, "modulate:a", 0.0, 0.25)
	tw.tween_callback(fx.queue_free)


func _spawn_dash_trail(from: Vector2, to: Vector2) -> void:
	for i in 4:
		var t := float(i) / 3.0
		var fx := Polygon2D.new()
		var pts := PackedVector2Array()
		for k in 8:
			var a := TAU * float(k) / 8.0
			pts.append(Vector2(cos(a), sin(a)) * 9.0)
		fx.polygon = pts
		fx.color = Color(1.0, 0.55, 0.25, 0.55)
		fx.position = from.lerp(to, t)
		get_parent().add_child(fx)
		var tw := fx.create_tween()
		tw.tween_property(fx, "modulate:a", 0.0, 0.22)
		tw.tween_callback(fx.queue_free)


func _camera() -> Camera2D:
	var par := get_parent()
	if par == null:
		return null
	var player := par.get_node_or_null("Player") as Node2D
	if player == null:
		return null
	return player.get_node_or_null("Camera2D") as Camera2D


func _nearest_monster(max_dist: float = 1e9) -> Node2D:
	var best: Node2D = null
	var bd := max_dist
	for m in Lan.members(self, "monsters"):
		if not is_instance_valid(m) or m.is_queued_for_deletion():
			continue
		if _cmd == 0 and not m.get("_spotted") and m.hp >= m.max_hp:
			continue
		var d: float = position.distance_to(m.position)
		if d < bd:
			bd = d
			best = m
	return best
