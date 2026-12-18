extends CanvasLayer
## 野外战况与方向提示。城内沿用主城自己的导航条。

const UI := preload("res://tools/harbor_ui.gd")
const Portrait := preload("res://tools/hud_portrait.gd")
const Rules := preload("res://tools/combat/trial_rules.gd")
const Lens := preload("res://tools/pixel/lens.gd")
const BAR_WIDTH := 135.0
const TIDE_WIDTH := 81.0

var _hero: Node
var _pet: Node
var _field: Node
var _in_trial := false
var _wave: Label
var _cue: Label
var _whale_bg: ColorRect
var _whale_hp: ColorRect
var _health: ColorRect
var _tide: ColorRect
var _partner: ColorRect
var _hero_face: Portrait
var _pet_face: Portrait
var _hp_text: Label
var _hp_value: Label
var _shield_text: Label
var _tide_text: Label
var _pet_text: Label
var _pet_value: Label
var _cmd: Label
var _travel: Label
var _hunt_banner: Label
var _remaining: Label
var _controls: Label
var _reward: Label
var _flood: Label
var _wash: ColorRect
var _reward_time := 0.0
var _nav_time := 0.0
var _keys := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var old := get_node_or_null("Label")
	if old:
		old.hide()
	_in_trial = get_parent().is_in_group("trial")
	_hero = get_parent().get_node_or_null("Player")
	if _hero == null or _hero.get("peaceful"):
		return
	_pet = get_parent().get_node_or_null("Pet")
	if get_parent().get("field_name") != null:
		_field = get_parent()
	_cache_keys()
	InputConfig.changed.connect(_cache_keys)
	GameState.rewarded.connect(_on_reward)
	if _field and not _in_trial:
		GameState.player_experience.connect(_on_player_experience)
	_build()


func _cache_keys() -> void:
	for action in ["attack", "dash", "skill", "mark", "catch", "map_return", "pet_cmd", "bag", "heal", "interact"]:
		_keys[action] = InputConfig.primary_text(action)


func _panel(area: Rect2) -> Panel:
	var p := UI.card(self, area, Color("102335e8"), Color("3c6175"))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _bar(parent: Node, area: Rect2, color: Color) -> ColorRect:
	UI.rect(parent, area, Color("071524"))
	return UI.rect(parent, area, color)


func _readout(parent: Panel, area: Rect2, color := UI.TEXT, font_size := 10,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := UI.label(parent, area, "", font_size, color, align)
	# 主题默认行高超过紧凑血条，在小字号生效后重新设置行高。
	label.size = area.size
	return label


func _build_vitals() -> void:
	# 左栏宽度不变，竞技场压缩行高，为中间的波次和首领提示留出空间。
	var vitals := _panel(Rect2(8, 4, 185, 53) if _in_trial else Rect2(8, 7, 185, 78))
	DisplayConfig.adapt(vitals, Vector2.ZERO)
	_hero_face = Portrait.new(Rect2(9, 2, 24, 24) if _in_trial else Rect2(5, 4, 32, 32), true)
	_pet_face = Portrait.new(Rect2(9, 27, 24, 24) if _in_trial else Rect2(5, 40, 32, 32), false)
	vitals.add_child(_hero_face)
	vitals.add_child(_pet_face)
	var top := 0 if _in_trial else 2
	var lower := 31 if _in_trial else 36
	var line_height := 14 if _in_trial else 16
	var bar_height := 4 if _in_trial else 5
	var x := 43
	_hp_text = _readout(vitals, Rect2(x, top, 50, line_height))
	_shield_text = _readout(vitals, Rect2(x + 50, top, 36, line_height), UI.GOLD, 9, HORIZONTAL_ALIGNMENT_CENTER)
	_hp_value = _readout(vitals, Rect2(x + 86, top, 49, line_height), UI.TEXT, 10, HORIZONTAL_ALIGNMENT_RIGHT)
	_health = _bar(vitals, Rect2(x, top + line_height, BAR_WIDTH, bar_height), Color("71e09c"))
	_tide = _bar(vitals, Rect2(x, 23 if _in_trial else 28, TIDE_WIDTH, 3 if _in_trial else 4), Color("51bcfe"))
	_tide_text = _readout(vitals, Rect2(x + 83, lower - 13, 52, 13), UI.SEA, 9, HORIZONTAL_ALIGNMENT_RIGHT)
	_pet_text = _readout(vitals, Rect2(x, lower, 77, line_height), Color("cceefa"))
	_pet_value = _readout(vitals, Rect2(x + 77, lower, 58, line_height), Color("cceefa"), 10, HORIZONTAL_ALIGNMENT_RIGHT)
	_partner = _bar(vitals, Rect2(x, lower + line_height, BAR_WIDTH, bar_height), UI.SEA)
	_cmd = _readout(vitals, Rect2(x, 59, BAR_WIDTH, 16), UI.MUTED, 9)


func _build() -> void:
	_wash = UI.rect(self, Rect2(0, 0, 640, 360), Color(0.22, 0.64, 1.0, 0.08))
	_wash.hide()
	_build_vitals()
	if _field:
		var navigation := _panel(Rect2(491, 7, 141, 44))
		DisplayConfig.adapt(navigation, Vector2(1, 0))
		_remaining = UI.label(navigation, Rect2(6, 3, 129, 18), "", 11, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		_travel = UI.label(navigation, Rect2(6, 22, 129, 18), "", 10, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		var bottom := _panel(Rect2(8, 329, 624, 24))
		DisplayConfig.adapt(bottom, Vector2(0.5, 1))
		_controls = UI.label(bottom, Rect2(5, 0, 614, 24), "", 10, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		if _in_trial:
			_trial_layout(navigation)
		else:
			_hunt_banner = UI.label(self, Rect2(205, 7, 274, 44), "", 11, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
			DisplayConfig.adapt(_hunt_banner, Vector2(0.5, 0))
			_hunt_banner.add_theme_stylebox_override("normal", UI.box(Color("102335f5"), Color("c7a778")))
			_hunt_banner.hide()
	_reward = UI.label(self, Rect2(72, 283, 496, 40), "", 11, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	if Lan.active:
		_reward.position = Vector2(196, 53)
		_reward.size.x = 434
		_reward.add_theme_font_size_override("font_size", 10)
	_reward.add_theme_color_override("font_outline_color", Color("081724"))
	_reward.add_theme_constant_override("outline_size", 4)
	DisplayConfig.adapt(_reward, Vector2(0.5, 0 if Lan.active else 1))
	_reward.hide()
	_flood = UI.label(self, Rect2(254, 8, 132, 30), "", 15, Color("a4e7ff"), HORIZONTAL_ALIGNMENT_CENTER)
	DisplayConfig.adapt(_flood, Vector2(0.5, 0))
	_flood.add_theme_stylebox_override("normal", UI.box(Color("123454ed"), Color("58c6ed")))
	_flood.hide()


func _trial_layout(navigation: Panel) -> void:
	navigation.position = Vector2(450, 4)
	navigation.size = Vector2(182, 53)
	_remaining.position = Vector2(3, 1)
	_remaining.size = Vector2(176, 16)
	_travel.position = Vector2(3, 17)
	_travel.size = Vector2(176, 16)
	_cmd.reparent(navigation, false)
	_cmd.position = Vector2(3, 33)
	_cmd.size = Vector2(176, 16)
	_cmd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var info := _panel(Rect2(199, 4, 245, 53))
	DisplayConfig.adapt(info, Vector2(0.5, 0))
	_wave = UI.label(info, Rect2(4, 1, 237, 19), "", 11, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_whale_bg = UI.rect(info, Rect2(12, 22, 221, 5), Color("051822"))
	_whale_hp = UI.rect(info, Rect2(12, 22, 221, 5), UI.CORAL)
	_cue = UI.label(info, Rect2(4, 28, 237, 21), "", 11, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)


func _process(delta: float) -> void:
	visible = not GameState.bag_open
	if not visible or not _health or get_tree().paused:
		return
	var hp_ratio := clampf(_hero.hp / _hero.max_hp, 0.0, 1.0)
	_health.size.x = BAR_WIDTH * hp_ratio
	_health.color = Color("71e09c") if hp_ratio > 0.3 else UI.CORAL
	_hp_text.text = "Lv.%d 生命" % GameState.player_skills.level
	_shield_text.text = "护盾 %d" % ceili(_hero.shield) if _hero.shield > 0.0 else ""
	_hp_value.text = "%d / %d" % [ceili(_hero.hp), ceili(_hero.max_hp)]
	_tide.size.x = TIDE_WIDTH * clampf(_hero.tide / 100.0, 0.0, 1.0)
	_tide_text.text = "潮汐 %d" % int(_hero.tide)
	_wash.visible = _hero.flood_t > 0.0
	_flood.visible = _wash.visible and not _in_trial
	if _in_trial and _wash.visible:
		_tide_text.text = "涨潮 %.1f" % _hero.flood_t
	if _flood.visible:
		_flood.text = "涨潮   %.1f s" % _hero.flood_t
	_update_partner()
	if _in_trial:
		_update_trial()
	elif _field:
		_update_field(delta)
	_reward_time = maxf(0.0, _reward_time - delta)
	_reward.visible = _reward_time > 0
	_reward.modulate.a = minf(1.0, _reward_time * 2.5)


func _update_partner() -> void:
	if not _pet or _pet.instance.is_empty():
		_pet_face.set_companion({}, false)
		_partner.size.x = 0
		_pet_text.text = "暂无出战伙伴"
		_pet_value.text = ""
		_cmd.text = "回城后可选择伙伴出战" if Lan.active else "%s 行囊 · 选择精灵出战" % _keys.bag
		return
	var inst: Dictionary = _pet.instance
	_pet_face.set_companion(inst, _pet._downed)
	_partner.size.x = BAR_WIDTH * clampf(_pet.hp / _pet.max_hp, 0.0, 1.0)
	_pet_text.text = "%s Lv.%d" % [inst.form_name, inst.level]
	_pet_value.text = "%d / %d" % [ceili(_pet.hp), ceili(_pet.max_hp)]
	if _pet._downed:
		_cmd.text = "力竭   %.1f 秒后回场" % _pet._downed_t
		return
	if _pet.style == "siege" and _hero.pet_cmd == 0:
		_cmd.text = "跟随中 · 按 %s 进攻扎根" % _keys.pet_cmd
		return
	var command: String = _hero.PET_CMDS[_hero.pet_cmd]
	var action: String = _pet.role
	if not _pet.skill_ids.is_empty():
		var id: String = "water_veil" if _pet.style == "support" and _hero.pet_cmd == 1 else _pet.skill_ids[0]
		var skill: Dictionary = SkillData.get_skill(id)
		action = "%s %s" % [skill.get("name", ""), _ready_in(_pet._skill_cd)]
		if _pet.concealed():
			action = "潜沙中"
	_cmd.text = "%s %s  ·  %s" % [_keys.pet_cmd, command, action]


func _supply_text() -> String:
	if _hero.used_fruit:
		return "果实已用"
	return "%s 潮露果 ×%d" % [_keys.heal, GameState.dewfruit]


func _attack_hint() -> String:
	if _hero.inventory.equipped_weapon in ["tide_sword","twin_lance"]:
		return "近身自动 · %s 普攻" % _keys.attack
	return "%s 普攻" % _keys.attack


func _update_trial() -> void:
	var active: bool = is_instance_valid(_field.whale) and not _field.whale.is_queued_for_deletion()
	_whale_bg.visible = active
	_whale_hp.visible = active
	_remaining.text = "%s   第 %d / 5 波    %s" % [
		_field.field_name, _field.wave, Rules.clock_text(_field.elapsed)]
	_travel.text = "已通过 %d 波   ·   %d 分" % [_field.cleared, _field.score]
	if active:
		var boss: Node = _field.whale
		_wave.text = "潮汐鲸影 · 水    %d / %d" % [ceili(boss.hp), ceili(boss.max_hp)]
		_whale_hp.size.x = 221.0 * boss.hp / boss.max_hp
		_cue.text = boss.move_hint
		if not boss.cores.is_empty():
			_wave.text = "鲸影减伤 65%%  ·  优先击破潮核 ×%d" % boss.cores.size()
	else:
		_wave.text = Rules.WAVE_NAMES[_field.wave - 1]
		_cue.text = "剩余 %d 只  ·  %s 集火" % [_field.monsters_left, _keys.mark] if _field.monsters_left > 0 else "准备迎战"
	_controls.text = "%s    %s 战技 %s    %s 闪避 %s    %s 集火    %s    %s 行囊    %s 撤退" % [
		_attack_hint(), _keys.skill, _ready_in(_hero._skill_cd), _keys.dash, _ready_in(_hero._dash_cd),
		_keys.mark, _supply_text(), _keys.bag, _keys.map_return
	]


func _update_field(delta: float) -> void:
	_nav_time -= delta
	if _nav_time <= 0.0:
		_nav_time = 0.15
		_remaining.text = "%s  ·  探索 %d / 6" % [_field.field_name, _field.progress]
		_travel.text = "%s   %s 回城" % [_nearest_direction(), _keys.map_return]
		_hunt_banner.visible = not _field.hunt_name.is_empty()
		if _field.hunt_started:
			_remaining.text = "%s · 追猎中" % _field.field_name
			_hunt_banner.text = "%s\n%s 标记留血   ·   %s 投球" % [_field.hunt_name, _keys.mark, _keys.catch]
		elif _hunt_banner.visible:
			_hunt_banner.text = "%s   追猎 %s\n可捕捉二阶精灵   ·   %s 回城" % [
				_keys.interact, _field.hunt_name, _keys.map_return]
		elif _field.completed>0 and _field.progress==0 and not GameState.hunts_unlocked:
			_remaining.text = "%s · 伙伴12级追猎" % _field.field_name
	var capture := "%s 标记留血" % _keys.mark
	if is_instance_valid(GameState.marked_monster):
		var m := GameState.marked_monster
		var multi := PetData.multiplier(_pet.get_element(), m.get("element")) if _pet else 1.0
		capture = "%s 取消标记" % _keys.mark
		if multi != 1.0:
			capture += "  伙伴×%s" % str(multi)
	var balls := "%s 投球 ×%d" % [_keys.catch, _hero.display_balls if Lan.is_guest() else GameState.available_balls()]
	if _hero._catch_cd > 0:
		balls += " (%.1fs)" % _hero._catch_cd
	var last := "Esc 队伍" if Lan.active else "%s 行囊" % _keys.bag
	_controls.text = "%s    %s 战技 %s    %s 闪避 %s    %s    %s    %s    %s" % [
		_attack_hint(), _keys.skill, _ready_in(_hero._skill_cd), _keys.dash, _ready_in(_hero._dash_cd),
		capture, balls, _supply_text(), last
	]


func _nearest_direction() -> String:
	var nearest := Vector2.INF
	for enemy in Lan.members(self, "monsters"):
		if _field.hunt_started and not enemy.is_hunt:
			continue
		var offset: Vector2 = enemy.global_position - _hero.global_position
		if offset.length_squared() < nearest.length_squared():
			nearest = offset
	if nearest == Vector2.INF:
		return "继续探索"
	var direction := Lens.arrow(_hero.get_canvas_transform().basis_xform(nearest))
	return "%s %d格" % [direction, ceili(nearest.length() / 16.0)]


func _ready_in(seconds: float) -> String:
	return "就绪" if seconds <= 0.0 else "%.1fs" % seconds


func _on_player_experience(amount: int, levels: int) -> void:
	var pos: Vector2 = _hero.global_position
	if levels > 0:
		Combat.popup_text(_field, pos, "升级 Lv.%d  技能点 +%d" % [
			GameState.player_skills.level, levels], UI.GOLD, 12)
		Combat.cue("boon")
	else:
		Combat.popup_text(_field, pos, "玩家经验 +%d" % amount, UI.GOLD, 10)


func _on_reward(message: String) -> void:
	if Lan.active:
		message = message.replace("  ·  ", " · ")
	if _reward_time > 0.5:
		_reward.text = _reward.text.get_slice("\n", _reward.text.count("\n")) + "\n" + message
	else:
		_reward.text = message
	_reward_time = 2.6
