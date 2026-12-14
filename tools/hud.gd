extends CanvasLayer
## 野外战况与方向提示。城内沿用主城自己的导航条。

const UI := preload("res://tools/harbor_ui.gd")
const DIRECTIONS := ["东", "东南", "南", "西南", "西", "西北", "北", "东北"]
const BAR_WIDTH := 117.0

var _hero: Node
var _pet: Node
var _field: Node
var _health: ColorRect
var _tide: ColorRect
var _partner: ColorRect
var _hp_text: Label
var _tide_text: Label
var _pet_text: Label
var _cmd: Label
var _travel: Label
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
	_hero = get_parent().get_node_or_null("Player")
	if _hero == null or _hero.get("peaceful"):
		return
	_pet = get_parent().get_node_or_null("Pet")
	if get_parent().get("field_name") != null:
		_field = get_parent()
	_cache_keys()
	InputConfig.changed.connect(_cache_keys)
	GameState.rewarded.connect(_on_reward)
	_build()


func _cache_keys() -> void:
	for action in ["attack", "dash", "skill", "mark", "catch", "map_return", "pet_cmd", "bag"]:
		_keys[action] = InputConfig.primary_text(action)


func _panel(area: Rect2) -> Panel:
	var p := UI.card(self, area, Color("102335e8"), Color("3c6175"))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _bar(parent: Node, top: float, color: Color) -> ColorRect:
	UI.rect(parent, Rect2(8, top, BAR_WIDTH, 5), Color("071524"))
	return UI.rect(parent, Rect2(8, top, BAR_WIDTH, 5), color)


func _build() -> void:
	_wash = UI.rect(self, Rect2(0, 0, 640, 360), Color(0.22, 0.64, 1.0, 0.08))
	_wash.hide()
	var vitals := _panel(Rect2(8, 7, 185, 78))
	_hp_text = UI.label(vitals, Rect2(8, 1, 170, 18), "", 10)
	_health = _bar(vitals, 19, Color("71e09c"))
	_tide_text = UI.label(vitals, Rect2(130, 16, 50, 12), "", 9, UI.SEA, HORIZONTAL_ALIGNMENT_CENTER)
	_tide = _bar(vitals, 28, Color("51bcfe"))
	_pet_text = UI.label(vitals, Rect2(8, 35, 172, 16), "", 10, Color("cceefa"))
	_partner = _bar(vitals, 52, UI.SEA)
	_cmd = UI.label(vitals, Rect2(8, 59, 174, 16), "", 9, UI.MUTED)
	if _field:
		var navigation := _panel(Rect2(491, 7, 141, 44))
		_remaining = UI.label(navigation, Rect2(6, 3, 129, 18), "", 11, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		_travel = UI.label(navigation, Rect2(6, 22, 129, 18), "", 10, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		var bottom := _panel(Rect2(8, 329, 624, 24))
		_controls = UI.label(bottom, Rect2(5, 0, 614, 24), "", 10, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_reward = UI.label(self, Rect2(72, 283, 496, 40), "", 11, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_reward.add_theme_color_override("font_outline_color", Color("081724"))
	_reward.add_theme_constant_override("outline_size", 4)
	_reward.hide()
	_flood = UI.label(self, Rect2(254, 8, 132, 30), "", 15, Color("a4e7ff"), HORIZONTAL_ALIGNMENT_CENTER)
	_flood.add_theme_stylebox_override("normal", UI.box(Color("123454ed"), Color("58c6ed")))
	_flood.hide()


func _process(delta: float) -> void:
	visible = not GameState.bag_open
	if not visible or not _health or get_tree().paused:
		return
	var hp_ratio := clampf(_hero.hp / _hero.max_hp, 0.0, 1.0)
	_health.size.x = BAR_WIDTH * hp_ratio
	_health.color = Color("71e09c") if hp_ratio > 0.3 else UI.CORAL
	_hp_text.text = "生命  %d / %d" % [ceili(_hero.hp), ceili(_hero.max_hp)]
	if _hero.shield > 0.0:
		_hp_text.text += "   护盾 %d" % ceili(_hero.shield)
	_tide.size.x = BAR_WIDTH * _hero.tide / 100.0
	_tide_text.text = "潮汐 %d" % int(_hero.tide)
	_flood.visible = _hero.flood_t > 0.0
	_wash.visible = _flood.visible
	if _flood.visible:
		_flood.text = "涨潮   %.1f s" % _hero.flood_t
	_update_partner()
	if _field:
		_update_field(delta)
	_reward_time = maxf(0.0, _reward_time - delta)
	_reward.visible = _reward_time > 0
	_reward.modulate.a = minf(1.0, _reward_time * 2.5)


func _update_partner() -> void:
	if not _pet or _pet.instance.is_empty():
		_partner.size.x = 0
		_pet_text.text = "暂无出战伙伴"
		_cmd.text = "%s 行囊 · 选择精灵出战" % _keys.bag
		return
	var inst: Dictionary = _pet.instance
	_partner.size.x = BAR_WIDTH * clampf(_pet.hp / _pet.max_hp, 0.0, 1.0)
	_pet_text.text = "%s Lv.%d   %d / %d" % [inst.form_name, inst.level, ceili(_pet.hp), ceili(_pet.max_hp)]
	if _pet._downed:
		_cmd.text = "力竭   %.1f 秒后回场" % _pet._downed_t
		return
	if _pet.style == "siege" and _hero.pet_cmd == 0:
		_cmd.text = "跟随中 · 按 %s 进攻扎根" % _keys.pet_cmd
		return
	var command: String = _hero.PET_CMDS[_hero.pet_cmd]
	var action: String = _pet.role
	if not _pet.skill_ids.is_empty():
		var skill: Dictionary = SkillData.get_skill(_pet.skill_ids[0])
		action = "%s %s" % [skill.get("name", ""), _ready_in(_pet._skill_cd)]
	_cmd.text = "%s %s  ·  %s" % [_keys.pet_cmd, command, action]


func _update_field(delta: float) -> void:
	_nav_time -= delta
	if _nav_time <= 0.0:
		_nav_time = 0.15
		_remaining.text = "%s  ·  剩余 %d 只" % [_field.field_name, _field.monsters_left]
		_travel.text = "%s   %s 回港" % [_nearest_direction(), _keys.map_return]
	var capture := "%s 标记留血" % _keys.mark
	if is_instance_valid(GameState.marked_monster):
		var m := GameState.marked_monster
		var multi := PetData.multiplier(_pet.get_element(), m.get("element")) if _pet else 1.0
		capture = "%s 取消标记" % _keys.mark
		if multi != 1.0:
			capture += "  伙伴×%s" % str(multi)
	var balls := "%s 投球 ×%d" % [_keys.catch, GameState.available_balls()]
	if _hero._catch_cd > 0:
		balls += " (%.1fs)" % _hero._catch_cd
	_controls.text = "%s 普攻     %s 战技 %s     %s 闪避 %s     %s     %s     %s 行囊" % [
		_keys.attack, _keys.skill, _ready_in(_hero._skill_cd), _keys.dash, _ready_in(_hero._dash_cd),
		capture, balls, _keys.bag
	]


func _nearest_direction() -> String:
	var nearest := Vector2.INF
	for enemy in get_tree().get_nodes_in_group("monsters"):
		var offset: Vector2 = enemy.global_position - _hero.global_position
		if offset.length_squared() < nearest.length_squared():
			nearest = offset
	if nearest == Vector2.INF:
		return "探索完成"
	var direction := roundi(nearest.angle() * 4.0 / PI)
	return "%s %d格" % [DIRECTIONS[posmod(direction, 8)], ceili(nearest.length() / 16.0)]


func _ready_in(seconds: float) -> String:
	return "就绪" if seconds <= 0.0 else "%.1fs" % seconds


func _on_reward(message: String) -> void:
	if _reward_time > 0.5:
		_reward.text = _reward.text.get_slice("\n", _reward.text.count("\n")) + "\n" + message
	else:
		_reward.text = message
	_reward_time = 2.6
