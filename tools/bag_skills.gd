extends Control
## 逐阶学习，点选任意节点可预览。重置需要单独确认，先写入存档再刷新属性。

signal changed
signal hint(text: String)

const UI := preload("res://tools/harbor_ui.gd")
const Style := preload("res://tools/bag_style.gd")
const Growth := preload("res://tools/player_skills.gd")
const COLORS := {"power": Color("ffb06b"), "guard": Color("98c9ff"), "tide": Color("86ebcf")}
const COLORS_DARK := {"power": Color("863d20"), "guard": Color("274c73"), "tide": Color("205247")}

var _hero: Node
var _path := "power"
var _tier := 1
var _show_moves := false
var _confirming := false
var _nodes := {}
var _learn_button: Button
var _reset_button: Button
var _confirm_button: Button
var _moves_button: Button
var _tree_button: Button


func setup(hero: Node) -> void:
	size = Vector2(286, 257)
	_hero = hero
	for path in Growth.PATHS:
		if not GameState.player_skills.mastered(path):
			_path = path
			_tier = GameState.player_skills.ranks[path] + 1
			break
	_refresh()


func _locked() -> bool:
	return Lan.in_field() or (_hero and _hero.in_combat())


func _toggle_moves(show_moves: bool) -> void:
	_show_moves = show_moves
	_confirming = false
	_refresh()


func _select(path: String, tier: int) -> void:
	_path = path
	_tier = tier
	_confirming = false
	_refresh()


func _learn() -> void:
	if _locked() or not GameState.player_skills.can_learn(_path, _tier):
		return
	if not GameState.learn_skill(_path, _tier):
		hint.emit("加点保存失败，技能点已退回。")
		return
	changed.emit()
	Combat.cue("boon")
	_tier = mini(_tier + 1, Growth.TIERS)
	_refresh()


func _confirm_reset() -> void:
	if _locked() or GameState.player_skills.spent() == 0:
		return
	_show_moves = false
	_confirming = true
	_refresh()


func _reset() -> void:
	if _locked() or not _confirming:
		return
	if not GameState.reset_skills():
		hint.emit("重置保存失败，已保留原有技能。")
		return
	changed.emit()
	_select(_path, 1)


func _refresh() -> void:
	UI.clear(self)
	_nodes.clear()
	_confirm_button = null
	_learn_button = null
	_tree_button = Style.button(self, Rect2(0, 0, 90, 25), "技能树", _toggle_moves.bind(false), not _show_moves)
	_moves_button = Style.button(self, Rect2(96, 0, 90, 25), "战技说明", _toggle_moves.bind(true), _show_moves)
	_reset_button = Style.button(self, Rect2(192, 0, 94, 25), "重置加点", _confirm_reset)
	_reset_button.disabled = _locked() or GameState.player_skills.spent() == 0 or _confirming
	if _show_moves:
		_abilities()
		return
	for i in Growth.PATHS.size():
		_branch(Growth.PATHS[i], 33 + 48 * i)
	if _confirming:
		_confirmation()
	else:
		_details()


func _branch(path: String, y: int) -> void:
	var stats := GameState.player_skills
	var route: Dictionary = Growth.TRAITS[path]
	var rank: int = stats.ranks[path]
	var color: Color = COLORS[path]
	Style.icon(self, Rect2(7, y, 29, 26), path)
	Style.label(self, Rect2(0, y + 25, 43, 16), route.title, 11, color, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rect(self, Rect2(40, y + 19, 222, 3), Color("815032"))
	UI.rect(self, Rect2(40, y + 19, mini(222, 12 + 48 * rank), 3), color)
	var row := []
	for i in Growth.TIERS:
		var tier := i + 1
		var learned := tier <= rank
		var selected := _path == path and _tier == tier
		var ready := stats.can_learn(path, tier) and not _locked()
		var b := Style.slot(self, Rect2(51 + 48 * i, y, 42, 41), _select.bind(path, tier))
		var fill: Color = COLORS_DARK[path] if learned else Style.DARK
		var edge: Color = color if learned or ready else Color("825034")
		var face := Style.box(fill, Style.GOLD if selected else edge, 5 if selected else 4)
		b.add_theme_stylebox_override("normal", face)
		var ink := Style.TEXT if learned or ready or selected else Style.MUTED
		Style.label(b, Rect2(1, 3, 40, 18), route.steps[i], 11, ink, HORIZONTAL_ALIGNMENT_CENTER)
		Style.label(b, Rect2(1, 20, 40, 17), "+%d%s" % [route.gains[i], route.unit], 10,
			color if learned or ready or selected else Style.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		if learned:
			UI.rect(b, Rect2(10, 37, 22, 2), color)
		row.append(b)
	_nodes[path] = row


func _details() -> void:
	var stats := GameState.player_skills
	var route: Dictionary = Growth.TRAITS[_path]
	var rank: int = stats.ranks[_path]
	var learned := rank >= _tier
	var detail := Style.frame(self, Rect2(0, 178, 286, 79), Style.DARK)
	var title := "%s · %s    第 %d 阶" % [route.title, route.steps[_tier - 1], _tier]
	Style.label(detail, Rect2(9, 4, 188, 22), title, 13, COLORS[_path])
	var effect := "%s +%d%s" % [route.stat, route.gains[_tier - 1], route.unit]
	if _tier == Growth.TIERS and rank >= Growth.TIERS - 1:
		var total: int = stats.bonus(_path) + (0 if learned else route.gains[_tier - 1])
		effect += "   (共 +%d%s)" % [total, route.unit]
	Style.label(detail, Rect2(9, 26, 192, 20), effect, 11)
	var line := "当前累计 +%d%s" % [stats.bonus(_path), route.unit]
	if _tier == Growth.TIERS:
		line = "满阶额外效果  ·  " + route.mastery
	elif _tier > rank + 1:
		line += "    ·    先学习「%s」" % route.steps[_tier - 2]
	elif not learned:
		line += "    →    学习后 +%d%s" % [stats.bonus(_path) + route.gains[_tier - 1], route.unit]
	Style.label(detail, Rect2(9, 52, 270, 20), line, 10, Style.MUTED)
	var action := "学习  1 点"
	if learned:
		action = "已学会"
	elif _locked():
		action = "战斗中"
	elif _tier > rank + 1:
		action = "前置未学"
	elif stats.points == 0:
		action = "点数不足"
	_learn_button = Style.button(detail, Rect2(194, 12, 83, 30), action, _learn, true, 11)
	_learn_button.disabled = _locked() or not stats.can_learn(_path, _tier)
	if _locked():
		hint.emit("战斗和竞技场挑战期间只能查看技能，脱战后可学习或重置。")
	elif stats.level == Growth.MAX_LEVEL:
		hint.emit("已达到等级上限。可以免费重置加点，重新分配所有技能点。")
	else:
		hint.emit("击败野怪可获得玩家经验，每升 1 级获得 1 点。沿任一路线从左向右学习，满阶解锁额外效果。")


func _confirmation() -> void:
	var box := Style.frame(self, Rect2(0, 178, 286, 79), Style.DARK, Style.GOLD)
	var points := GameState.player_skills.spent()
	Style.label(box, Rect2(4, 5, 278, 26), "清空三条路线，返还 %d 点技能点？" % points, 12, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	Style.button(box, Rect2(12, 38, 123, 29), "取消", _toggle_moves.bind(false))
	_confirm_button = Style.button(box, Rect2(148, 38, 126, 29), "确认重置", _reset, true)
	hint.emit("等级和经验保留。生命值按当前比例换算，重置免费。")


func _abilities() -> void:
	var id := GameState.equipped_weapon
	# 徒手沿用短剑的回旋斩。
	var weapon: Dictionary = GameState.WEAPONS.get(id, GameState.WEAPONS.tide_sword)
	var skills := [
		[id if id == "twin_lance" else "power", weapon.skill, InputConfig.primary_text("skill"), weapon.skill_text],
		["guard", "闪避", InputConfig.primary_text("dash"), "冲刺躲避攻击，完美闪避可积攒潮汐。"],
		["tide", "涨潮", "自动", "潮汐蓄满时提高移动速度和攻击伤害。"]
	]
	for i in skills.size():
		var info: Array = skills[i]
		var row := Style.frame(self, Rect2(0, 32 + 77 * i, 286, 70), Style.DARK)
		Style.icon(row, Rect2(10, 14, 42, 42), info[0])
		Style.label(row, Rect2(63, 8, 125, 24), info[1], 14, Style.GOLD)
		Style.label(row, Rect2(176, 8, 99, 24), info[2], 11, Style.SEA, HORIZONTAL_ALIGNMENT_RIGHT)
		Style.label(row, Rect2(63, 33, 217, 28), info[3], 11)
	hint.emit("战技随武器切换。在行囊的装备页选择武器，点击「装备」即可更换。")
