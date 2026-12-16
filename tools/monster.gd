extends CharacterBody2D
## M1：怪物（冲锋 / 远程 / 拍地三种预警；树妖保留原动画）

const CompanionWalk := preload("res://tools/companion_walk.gd")
const TYPES := [
	{"family": "emberfox", "hp": 120, "atk": 8, "ai": "charge", "range": 88},
	{"family": "watercat", "hp": 100, "atk": 7, "ai": "shoot", "range": 132},
	{"family": "grass", "hp": 140, "atk": 9, "ai": "charge", "range": 82},
	{"family": "rock", "hp": 180, "atk": 11, "ai": "slam", "range": 44},
	{"family": "treant", "hp": 150, "atk": 10, "ai": "treant", "range": 55},
	{"family": "jelly", "hp": 105, "atk": 6, "ai": "shoot", "range": 136},
	{"family": "sandcrab", "hp": 165, "atk": 12, "ai": "slam", "range": 48},
]
const SPIKE_FRAME := 23  # 与树妖落掌的姿态同步。
signal resolved

var family_id := ""
var element := ""
var type_index := 0
var hit_radius := 14.0
var in_trial := false
var is_hunt := false
var affix := ""
var barrier := 0.0
var _barrier_fill: ColorRect
var _barrier_max := 0.0
var monster_name := ""
var speed := 40.0
var max_hp := 60.0
var hp := 60.0
var atk := 8.0
var path: Array = []
var _restricted := false
var _atk_cd := 0.0
var rng := RandomNumberGenerator.new()
var _patrol_t := 0.0
var _patrol_cell := Vector2i.ZERO
var _chase_t := 0.0
var _nameplate: Control
var _fill: ColorRect
var _mark: Label
var _catch_hint: Label
var _alert: Label
var _spotted := false
var _alert_time := 0.0
var _is_treant := false
var _body_sprite: Sprite2D
var _walk := CompanionWalk.new()
var _heal_cd := 3.0
var _anim2: AnimatedSprite2D
var _attack_playing := false
var _attack_hit_done := false

var _ai := "charge"
var _atk_range := 26.0
var _attack_t := 0.0
var _attack_dir := Vector2.RIGHT
var _tele: Node2D = null

## 状态：湿 / 燃 / 缚 / 破
var statuses: Dictionary = {}
var _burn_tick := 0.0
var _status_label: Label
var taunt_target: Node2D = null
var taunt_t := 0.0


func _draw() -> void:
	draw_set_transform(Vector2(0, 7), 0.0, Vector2(.78, .78))
	draw_circle(Vector2.ZERO, 17.0 if _is_treant else 11.0, Color("0f1b2a50"))
	if not affix.is_empty():
		draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 32, Color("ffcc78"), 2.0)


func _ready() -> void:
	rng.randomize()
	add_to_group("monsters")
	var t: Dictionary = TYPES[clampi(type_index, 0, TYPES.size() - 1)]
	family_id = str(t["family"])
	_restricted = family_id in ["jelly","sandcrab"] and get_parent().has_method("route")
	element = PetData.element(family_id)
	monster_name = str(PetData.get_family(family_id).get("name", family_id))
	max_hp = float(t["hp"])
	hp = max_hp
	atk = float(t["atk"])
	_ai = str(t.get("ai", "charge"))
	_atk_range = float(t.get("range", 26.0))
	if is_hunt:
		monster_name = str(PetData.get_form(family_id, 1).name)
		if _ai == "treant":
			_ai = "slam"
			_atk_range = 62.0
	_is_treant = _ai == "treant"
	_body_sprite = Sprite2D.new()
	add_child(_body_sprite)
	if _is_treant:
		speed *= 0.5
		_build_treant_anim()
		_anim2.visible = false
	if affix.is_empty():
		_walk.setup(_body_sprite, family_id, 0, 32.0 if _is_treant else 29.0, position)
	else:
		_walk.setup(_body_sprite, family_id, 1, 43.0, position)
		hit_radius = 19.0
	_make_bar()
	var top := _bar_height()
	var title := "%s · %s" % [monster_name, PetData.ELEMENT_NAMES.get(element, "")]
	if not affix.is_empty():
		title = affix + "  " + title
	var nm := _label(title, 10, Color("ffdb87") if not affix.is_empty() else Color("fff5dc"))
	nm.position = Vector2(-58, top - 16)
	nm.size.x = 116
	_catch_hint = _label("", 10, Color("ffe48d"))
	_catch_hint.size.x = 120
	_catch_hint.position = Vector2(-60, top - 29)
	_catch_hint.visible = false
	_mark = _label("◆", 10, Color("ffe48d"))
	_mark.position = Vector2(-25, top - 5)
	_mark.visible = false
	_alert = _label("！", 13, Color("ffad76"))
	_alert.position = Vector2(15, top - 8)
	_alert.visible = false
	_status_label = _label("", 9, Color("c5eaff"))
	_status_label.position = Vector2(17, -14)
	_status_label.visible = false
	PixelStage.mount(self, [_body_sprite,_anim2,_nameplate])
	_atk_cd = rng.randf_range(0.5, 1.3)


func _process(delta: float) -> void:
	if not _body_sprite:
		return
	if _is_treant:
		var attacking := _anim2.animation == &"attack"
		_anim2.visible = attacking
		_body_sprite.visible = not attacking
	var buried := family_id == "sandcrab" and not _spotted
	_walk.advance(position, delta, buried)
	if family_id == "jelly":
		_body_sprite.offset.y = roundf(2.0 * sin(Time.get_ticks_msec() * 0.003)) / _body_sprite.scale.y
	elif family_id == "sandcrab":
		_body_sprite.modulate.a = 1.0 if _spotted else 0.55
		_body_sprite.offset.y = 0.0 if _spotted else 6.0 / _body_sprite.scale.y


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("0a1827"))
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_font_size_override("font_size", font_size)
	label.z_index = 8 if _nameplate else 3290
	label.z_as_relative = _nameplate != null
	if _nameplate:
		_nameplate.add_child(label)
	else:
		DisplayConfig.adapt(label)
		add_child(label)
	return label


func _build_treant_anim() -> void:
	_anim2 = AnimatedSprite2D.new()
	_anim2.name = "TreantAnim"
	_anim2.sprite_frames = PetData.treant_frames()
	_anim2.position = Vector2(0, -11)
	add_child(_anim2)
	_anim2.play("idle")


func _bar_height() -> float:
	if _is_treant:
		return -50.0
	return -37.0 if not affix.is_empty() else -25.0


func _make_bar() -> void:
	# 围绕血条中心缩放整组名字和状态，保持与精灵的距离。
	_nameplate = Control.new()
	_nameplate.z_as_relative = false
	_nameplate.z_index = 3290
	_nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nameplate.pivot_offset = Vector2(0, _bar_height())
	DisplayConfig.adapt(_nameplate, Vector2.ZERO)
	add_child(_nameplate)
	var holder := Node2D.new()
	holder.position = Vector2(-13, _bar_height())
	holder.z_index = 8
	var bg := ColorRect.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = Color(0.08, 0.08, 0.1, 0.9)
	bg.size = Vector2(26, 3)
	holder.add_child(bg)
	_fill = ColorRect.new()
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill.color = Color(0.92, 0.25, 0.25)
	_fill.size = Vector2(26, 3)
	holder.add_child(_fill)
	if affix == "潮甲":
		_barrier_fill = ColorRect.new()
		_barrier_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_barrier_fill.color = Color("8beaff")
		_barrier_fill.size = Vector2(26, 2)
		_barrier_fill.position.y = 3
		holder.add_child(_barrier_fill)
	_nameplate.add_child(holder)


func prepare_elite(mode: Dictionary) -> void:
	max_hp = roundf(max_hp * float(mode.hp) * (1.80 if not affix.is_empty() else 1.0))
	hp = max_hp
	atk *= float(mode.power)
	speed *= float(mode.speed)
	if affix == "疾风":
		speed *= 1.45
	elif affix == "潮甲":
		_barrier_max = ceilf(max_hp * 0.30)
		barrier = _barrier_max
	_spotted = true


func capture_chance() -> float:
	var chance := 0.05 + 1.0 - hp / max_hp
	if has_status("wet"):
		chance += 0.10
	if has_status("burn") or has_status("root") or has_status("armor_break"):
		chance += 0.05
	return clampi(roundi(chance * 100.0), 5, 100) / 100.0


func take_hit(dmg: float, from_pos: Vector2 = Vector2.INF, assist: bool = false) -> void:
	if hp <= 0.0 or is_queued_for_deletion():
		return
	if has_status("armor_break"):
		dmg *= 1.2
	if not _apply_damage(dmg, assist):
		return
	if not _spotted:
		_chase_t = 0.0
	_spotted = true
	_alert_time = 3.0
	Combat.flash(self, Color(2.4, 2.4, 2.4), 0.08)
	# 伙伴及自动普攻保留音效、闪白、击退和伤害数字，不反复打断玩家移动。
	if not assist:
		Combat.hitstop(0.05)
		Combat.shake(_camera(), 2.0, 0.1)
	if from_pos != Vector2.INF and hp > 0:
		knockback(global_position - from_pos, 4.0)


func _apply_damage(amount: float, assist: bool) -> bool:
	if amount <= 0.0 or is_queued_for_deletion():
		return false
	if barrier > 0.0:
		Combat.cue("knock",self)
		var blocked := minf(barrier, amount)
		barrier -= blocked
		amount -= blocked
		_barrier_fill.size.x = 26.0 * barrier / _barrier_max
		Combat.popup_text(get_parent(), global_position, "护盾 -%d" % ceili(blocked), Color("8beaff"), 10)
		if amount <= 0.0:
			return true
	# 先结算护盾，再对真正扣除的生命值应用留血保护。
	if assist and not in_trial and Lan.marks(get_parent()).marked_monster == self:
		amount = minf(amount, hp - 1.0)
		if amount <= 0.0:
			return false
	hp = maxf(hp - amount, 0.0)
	if _fill:
		_fill.size.x = 26.0 * hp / max_hp
	Combat.cue("hit",self)
	Combat.damage_number(get_parent(), global_position, amount)
	if hp <= 0.0:
		_die()
	return true


func _die() -> void:
	if is_queued_for_deletion():
		return
	if Lan.in_field(get_parent()):
		Lan.team_reward(get_parent(), is_hunt, false, family_id)
		for ally in Lan.members(self, "lan_allies"):
			if ally.has_method("on_monster_killed") and ally.hp > 0.0:
				ally.on_monster_killed()
	elif not in_trial:
		GameState.reward_defeat(is_hunt, family_id)
	retire()
	var player := get_parent().get_node_or_null("Player")
	if player and player.has_method("on_monster_killed") and (not Lan.active or player.hp > 0.0):
		player.on_monster_killed()


func retire() -> void:
	if is_queued_for_deletion():
		return
	_cancel_attack()
	if Lan.marks(get_parent()).marked_monster == self:
		Lan.marks(get_parent()).marked_monster = null
	remove_from_group("monsters")
	queue_free()
	resolved.emit()


func _exit_tree() -> void:
	if get_parent() and get_parent().has_meta("moving_viewport"):
		return
	_clear_tele()
	if is_instance_valid(Lan) and is_instance_valid(GameState) and Lan.marks(get_parent()).marked_monster == self:
		Lan.marks(get_parent()).marked_monster = null


func has_status(id: String) -> bool:
	return statuses.has(id) and float(statuses[id]) > 0.0


func apply_status(id: String, duration: float) -> void:
	if id == "" or duration <= 0.0 or is_queued_for_deletion():
		return
	if id == "root":
		_cancel_attack()
	statuses[id] = maxf(float(statuses.get(id, 0.0)), duration)
	_update_status_ui()


func clear_statuses() -> void:
	statuses.clear()
	_burn_tick = 0.0
	_update_status_ui()


func set_taunt(target: Node2D, duration: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	taunt_target = target
	taunt_t = maxf(taunt_t, duration)
	_spotted = true


func knockback(dir: Vector2, dist: float) -> void:
	if dir == Vector2.ZERO or _attack_t > 0.0 or _attack_playing or is_queued_for_deletion():
		return
	_habitat_motion(dir.normalized() * dist)


func _habitat_motion(offset: Vector2) -> void:
	var field := get_parent()
	if not field.has_method("constrain_travel"):
		move_and_collide(offset)
		return
	# 击退和突进也逐小段验证，不能从河流的一侧穿越陆地跳至另一侧。
	var steps := maxi(1,ceili(offset.length()/3.))
	for i in steps:
		var piece := offset/steps
		var valid: bool = field.land.habitat(position+piece,type_index) if _restricted else not field.land.is_sea(position+piece)
		if not valid or move_and_collide(piece):
			break


func _tick_statuses(delta: float) -> void:
	if taunt_t > 0.0:
		taunt_t = maxf(taunt_t - delta, 0.0)
		if taunt_t <= 0.0:
			taunt_target = null
	if statuses.is_empty():
		return
	if has_status("burn"):
		_burn_tick += minf(delta, float(statuses["burn"]))
		while _burn_tick >= 0.99999 and hp > 0.0:
			_burn_tick -= 1.0
			_apply_damage(3.0, true)
	var changed := false
	for id in statuses.keys():
		statuses[id] = float(statuses[id]) - delta
		if float(statuses[id]) <= 0.00001:
			statuses.erase(id)
			changed = true
	if not has_status("burn"):
		_burn_tick = 0.0
	if changed:
		_update_status_ui()


func _update_status_ui() -> void:
	if _status_label == null:
		return
	var parts: Array[String] = []
	var col := Color(0.85, 0.95, 1.0)
	if has_status("wet"):
		parts.append("湿")
		col = Color(0.55, 0.85, 1.0)
	if has_status("burn"):
		parts.append("燃")
		col = Color(1.0, 0.62, 0.30)
	if has_status("root"):
		parts.append("缚")
		col = Color(0.55, 1.0, 0.55)
	if has_status("armor_break"):
		parts.append("破")
		col = Color(1.0, 0.80, 0.45)
	if has_status("blind"):
		parts.append("盲")
		col = Color("dfc2ff")
	_status_label.text = " ".join(parts)
	_status_label.add_theme_color_override("font_color", col)
	_status_label.visible = not parts.is_empty()


func _spd() -> float:
	return speed * (0.9 if has_status("wet") else 1.0)


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	_alert_time = maxf(0.0, _alert_time - delta)
	_spot_check()
	_tick_statuses(delta)
	if hp <= 0.0:
		return
	_update_labels()
	_atk_cd = maxf(_atk_cd - delta, 0.0)
	if has_status("root"):
		velocity = Vector2.ZERO
		return
	if family_id == "sandcrab" and not _spotted:
		velocity = Vector2.ZERO
		return
	if family_id == "jelly" and _spotted:
		_heal_cd = maxf(0.0, _heal_cd - delta)
		if _heal_cd <= 0.0 and _attack_t <= 0.0:
			_heal_ally()
	if _attack_playing:
		_tick_treant_attack()
		return
	if _attack_t > 0.0:
		_attack_t = maxf(_attack_t - delta, 0.0)
		if _attack_t <= 0.0:
			_resolve_attack()
		return

	var target := _get_target()
	if _spotted and target and _atk_cd <= 0.0 and position.distance_to(target.position) <= _atk_range:
		_begin_attack(target)
		return
	if _ai == "shoot" and _spotted and target:
		var distance := position.distance_to(target.position)
		var direction := position.direction_to(target.position)
		if distance > 100.0:
			velocity = direction * _spd()
		elif distance < 58.0:
			velocity = -direction * _spd()
		else:
			velocity = Vector2.ZERO
	else:
		_follow_path(delta)
	if _restricted:
		_habitat_motion(velocity * delta)
	else:
		var start := position
		move_and_slide()
		var field := get_parent()
		if start!=position and field.has_method("constrain_travel") and field.land.is_sea(position):
			position = start
			velocity = Vector2.ZERO
	if _is_treant:
		_anim2.play("walk" if velocity.length_squared() > 0.0 else "idle")


func _heal_ally() -> void:
	var ally: Node2D
	var lowest := 0.8
	for other in Lan.members(self, "monsters"):
		if other.is_queued_for_deletion() or other.hp <= 0 or position.distance_to(other.position) > 150.0:
			continue
		var ratio: float = other.hp / other.max_hp
		if ratio < lowest:
			lowest = ratio
			ally = other
	if not ally:
		_heal_cd = 0.25
		return
	_heal_cd = 9.0
	var amount := minf(30.0, ally.max_hp * 0.12)
	ally.hp += amount
	ally._fill.size.x = 26.0 * ally.hp / ally.max_hp
	Combat.popup_text(get_parent(), position, "潮愈", Color("98ffde"), 11)
	Combat.damage_number(get_parent(), ally.position, amount, "heal")


func _follow_path(delta: float) -> void:
	if _spotted:
		_chase_t -= delta
		if _chase_t <= 0.0:
			_chase_t = 0.5
			_chase_player()
	else:
		_patrol_t -= delta
		if _patrol_t <= 0.0:
			_patrol_t = rng.randf_range(9.0, 11.0)
			_pick_patrol()
	velocity = Vector2.ZERO
	if path.size() > 1:
		var point := Vector2(path[1]) * 16.0 + Vector2(8, 8)
		if position.distance_to(point) < 3.0:
			path.remove_at(0)
		velocity = position.direction_to(point) * _spd()


func _get_target() -> Node2D:
	if taunt_t > 0.0 and is_instance_valid(taunt_target) and taunt_target.visible:
		return taunt_target
	var nearest: Node2D
	for actor in _targets():
		if not actor or not actor.visible or (Lan.active and actor.hp <= 0.0):
			continue
		if actor.has_method("concealed") and actor.concealed():
			continue
		if not nearest or position.distance_squared_to(actor.position) < position.distance_squared_to(nearest.position):
			nearest = actor
	return nearest


func _targets() -> Array:
	var actors := [get_parent().get_node_or_null("Player"), get_parent().get_node_or_null("Pet")]
	if Lan.in_field(get_parent()):
		actors.append_array(Lan.members(self, "lan_allies"))
	return actors


func _begin_attack(target: Node2D) -> void:
	velocity = Vector2.ZERO
	_attack_dir = position.direction_to(target.position)
	if _attack_dir == Vector2.ZERO:
		_attack_dir = Vector2.RIGHT
	match _ai:
		"treant":
			_attack_playing = true
			_attack_hit_done = false
			_anim2.play("attack")
			var windup := float(SPIKE_FRAME) / _anim2.sprite_frames.get_animation_speed("attack")
			_spawn_tele("circle", _atk_range, 0.0, windup)
		"shoot":
			_attack_t = 0.55
			_spawn_tele("fan", _atk_range, 0.0, _attack_t)
		"slam":
			_attack_t = 0.6
			_spawn_tele("circle", _atk_range, 0.0, _attack_t)
		_:
			_attack_t = 0.5
			var reach := minf(position.distance_to(target.position) + 20.0, 130.0)
			_spawn_tele("line", 0.0, reach, _attack_t)


func _spawn_tele(kind: String, radius: float, length: float, duration: float) -> void:
	_tele = Node2D.new()
	_tele.set_script(preload("res://tools/combat/telegraph.gd"))
	_tele.set("managed", true)
	get_parent().add_child(_tele)
	_tele.global_position = global_position
	_tele.call("setup", kind, _attack_dir, radius, length, duration)


func _tick_treant_attack() -> void:
	if _anim2.frame >= SPIKE_FRAME and not _attack_hit_done:
		_attack_hit_done = true
		_resolve_attack()
	if not _anim2.is_playing():
		_attack_playing = false
		_anim2.play("idle")


func _clear_tele() -> void:
	if is_instance_valid(_tele):
		_tele.queue_free()
	_tele = null


func _cancel_attack() -> void:
	_clear_tele()
	_attack_t = 0.0
	if _attack_playing:
		_attack_playing = false
		_anim2.play("idle")


func _resolve_attack() -> void:
	if not is_instance_valid(_tele) or is_queued_for_deletion():
		return
	Combat.cue("rush" if _ai=="charge" else "bolt" if _ai=="shoot" else "slam",self)
	for target in _targets():
		if target and target.visible and _tele.covers(target.global_position):
			_hit_target(target)
			# 受击或完美闪避可能触发涨潮，反过来击败当前攻击者。
			if is_queued_for_deletion() or not is_instance_valid(_tele):
				return
	match _ai:
		"charge":
			_habitat_motion(_attack_dir * float(_tele.get("length")))
			_spawn_impact(position, Color(1.0, 0.55, 0.3))
		"shoot":
			_spawn_impact(position + _attack_dir * 40.0, Color(0.35, 0.65, 1.0))
		"slam":
			_spawn_impact(position, Color(0.75, 0.65, 0.45))
	_clear_tele()
	_atk_cd = 0.62 if affix == "疾风" else 1.0


func _hit_target(t: Node2D) -> void:
	if t.has_method("is_dodging") and t.is_dodging():
		t.on_perfect_dodge()
		return
	if t.has_method("take_damage"):
		if has_status("blind") and rng.randf() < 0.3:
			Combat.popup_text(get_parent(), t.position, "未命中", Color("dfc2ff"), 10)
			return
		var damage := atk
		if t.has_method("get_element"):
			damage *= PetData.multiplier(element, t.get_element())
		var old_hp := float(t.get("hp"))
		t.take_damage(damage)
		if affix == "汲取" and hp > 0.0 and not is_queued_for_deletion():
			var regained := minf(max_hp - hp, (old_hp - float(t.get("hp"))) * 0.65)
			if regained > 0.0:
				hp += regained
				_fill.size.x = 26.0 * hp / max_hp
				Combat.damage_number(get_parent(), global_position, regained, "heal")


func _spawn_impact(pos: Vector2, color: Color) -> void:
	var fx := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 12:
		var a := TAU * float(i) / 12.0
		pts.append(Vector2(cos(a), sin(a)) * 10.0)
	fx.polygon = pts
	fx.color = Color(color.r, color.g, color.b, 0.65)
	get_parent().add_child(fx)
	fx.global_position = pos
	fx.z_index = 7
	var tw := fx.create_tween()
	tw.tween_property(fx, "scale", Vector2(2.0, 2.0), 0.2)
	tw.parallel().tween_property(fx, "modulate:a", 0.0, 0.2)
	tw.tween_callback(fx.queue_free)


func _update_labels() -> void:
	if in_trial:
		_nameplate.position.y = 32.0 - _bar_height() if get_global_transform_with_canvas().origin.y + _bar_height() < 64.0 else 0.0
	var marked: bool = Lan.marks(get_parent()).marked_monster == self
	_mark.visible = marked
	_catch_hint.visible = not in_trial and (marked or hp <= max_hp / 3.0)
	if _catch_hint.visible:
		var rate := roundi(capture_chance() * 100.0)
		_catch_hint.text = ("留血 · %d%%" if marked else "捕捉 %d%%") % rate


func _spot_check() -> void:
	if in_trial or is_hunt:
		_spotted = true
		return
	var dist := INF
	for hero in Lan.members(self, "player"):
		if hero.hp > 0.0:
			dist = minf(dist, position.distance_to(hero.position))
	var notice_range := 94.0 if family_id == "sandcrab" else 140.0
	if not _spotted and dist < notice_range:
		_spotted = true
	elif _spotted and dist > 220.0 and taunt_t <= 0.0 and _alert_time <= 0.0:
		_spotted = false
	if taunt_t > 0.0:
		_spotted = true
	if _alert:
		_alert.visible = _spotted


func _chase_player() -> void:
	var main := get_parent()
	if main == null or (not main.has_method("route") and main.get("astar") == null):
		return
	var target := _get_target()
	if target == null:
		return
	var from := Vector2i(floori(position.x / 16.0), floori(position.y / 16.0))
	var to := Vector2i(floori(target.position.x / 16.0), floori(target.position.y / 16.0))
	_repath_to(from, to)


func _pick_patrol() -> void:
	var main := get_parent()
	if main and main.has_method("route"):
		var here := Vector2i((position/16.).floor())
		path = main.route(here, here + Vector2i(rng.randi_range(-5,5),rng.randi_range(-5,5)),type_index)
		return
	if main == null or main.get("astar") == null:
		return
	var astar: AStarGrid2D = main.astar
	var from := Vector2i(floori(position.x / 16.0), floori(position.y / 16.0))
	var size: Vector2i = astar.region.size
	for attempt in 12:
		var off := Vector2i(rng.randi_range(-5, 5), rng.randi_range(-5, 5))
		var cell := from + off
		if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
			continue
		if astar.is_point_solid(cell):
			continue
		_patrol_cell = cell
		_repath_to(from, cell)
		return


func _repath_to(from: Vector2i, to: Vector2i) -> void:
	var main := get_parent()
	if main and main.has_method("route"):
		path = main.route(from,to,type_index)
		return
	if main == null or main.get("astar") == null:
		return
	var astar: AStarGrid2D = main.astar
	var size: Vector2i = astar.region.size
	from = Vector2i(clampi(from.x, 0, size.x - 1), clampi(from.y, 0, size.y - 1))
	to = Vector2i(clampi(to.x, 0, size.x - 1), clampi(to.y, 0, size.y - 1))
	# 受击后可能落在障碍格中，查询后恢复原值，避免把走过的路封死。
	var blocked := astar.is_point_solid(from)
	if blocked:
		astar.set_point_solid(from, false)
	path = astar.get_id_path(from, to, true)
	if blocked:
		astar.set_point_solid(from, true)


func _camera() -> Camera2D:
	var par := get_parent()
	if par == null:
		return null
	var player := par.get_node_or_null("Player") as Node2D
	if player == null:
		return null
	return player.get_node_or_null("Camera2D") as Camera2D
