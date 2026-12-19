extends RefCounted
## 双方选招、撤回和整轮提交，战斗中只保存精灵的副本。战后按出场个体发经验。
const Book := preload("res://tools/duel/book.gd")
const Battle := preload("res://tools/duel/battle.gd")
const WIN_XP := 50
var battle := Battle.new()
var local_two := false
var participants: Array = []
var _commands: Array = []
var _claimed := false
var planning_side := 0


func begin(left: Array, right: Array, hotseat := false) -> bool:
	for team in [left,right]:
		if team.size() == 2 and is_same(team[0],team[1]):
			return false
	if not battle.setup(left,right):
		return false
	participants = left.duplicate()
	local_two = hotseat
	_commands.clear()
	_claimed = false
	planning_side = 0
	return true


func planned() -> int:
	var count := 0
	for cmd in _commands:
		if battle.fighters[cmd.actor].side == planning_side:
			count += 1
	return count


func actor() -> int:
	if battle.winner != Battle.ONGOING: return -1
	var alive := battle.live(planning_side)
	var step := planned()
	return alive[step] if step < alive.size() else -1


func previous_order() -> String:
	if planned() == 0: return ""
	var cmd: Dictionary = _commands.back()
	var unit := battle.fighters[cmd.actor]
	var skill := Book.move(unit.slots[cmd.slot])
	var target := battle.fighters[cmd.target]
	var name_text := "敌方全体" if skill.get("all",false) else "%d号 %s" % [target.id%2+1,target.name]
	return "%s · %s → %s" % [unit.name,skill.name,name_text]


func undo() -> bool:
	if planned() == 0: return false
	_commands.pop_back()
	return true


func pick(slot: int, target: int) -> String:
	var cmd := battle.order(actor(),slot,target)
	if cmd.is_empty(): return "invalid"
	_commands.append(cmd)
	if actor() != -1: return "next"
	if local_two and planning_side == 0:
		planning_side = 1
		return "pass"
	return "ready"


func play_round() -> Array:
	if actor() != -1 or battle.winner != Battle.ONGOING:
		return []
	if local_two and planning_side != 1:
		return []
	var orders := _commands.duplicate()
	if not local_two:
		for i in battle.live(1):
			orders.append(battle.computer(i))
	var events := battle.resolve(orders)
	_commands.clear()
	planning_side = 0
	return events


func settle(game: Node) -> Array[String]:
	var report: Array[String] = []
	if _claimed or battle.winner == Battle.ONGOING: return report
	_claimed = true
	if local_two or battle.winner != 0: return report
	var before := []
	var hunts: bool = game.hunts_unlocked
	for pet in participants:
		if not Book.owns(game,pet): continue
		before.append([pet,pet.duplicate(true)])
		var old_level := int(pet.level)
		var growth: String = game._gain_exp(WIN_XP,pet)
		var text := "%s  经验 +%d" % [pet.form_name,WIN_XP]
		if not growth.is_empty():
			text += "  ·  Lv.%d" % pet.level
			for id in Book.pool(pet):
				var level := int(Book.move(id).get("level",0))
				if old_level < level and level <= int(pet.level):
					text += "  领悟「%s」" % Book.move(id).name
		report.append(text)
	if before.is_empty(): return report
	if not game.save():
		for entry in before:
			entry[0].clear()
			entry[0].merge(entry[1],true)
		game.hunts_unlocked = hunts
		report.clear()
		report.append("保存失败，经验已还原")
	else:
		game.companions_changed.emit()
	return report
