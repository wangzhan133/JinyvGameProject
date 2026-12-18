extends RefCounted
## 纯回合规则。每边 1 或 2 位，双方在相同的回合初始状态下锁定指令，然后一次结算。
## 过程返回独立的画面快照，跳过动画或重绘界面都不会再次扣血。
const Book := preload("res://tools/duel/book.gd")
const DRAW := 2
const ONGOING := -1
const ROUND_LIMIT := 30

var fighters: Array[Dictionary] = []
var round_no := 1
var winner := ONGOING


func setup(left: Array, right: Array) -> bool:
	if left.size() not in [1,2] or left.size() != right.size():
		return false
	var next: Array[Dictionary] = []
	for side in 2:
		var team: Array = left if side == 0 else right
		for pet in team:
			if not pet is Dictionary or Book.special(pet).is_empty():
				return false
			var slots := Book.equipped(pet)
			if slots.size() != Book.SLOT_COUNT:
				return false
			slots.append(Book.special(pet))
			var record: Dictionary = pet.duplicate(true)
			PetData.refresh_growth(record)
			next.append({
				"id":next.size(), "side":side, "family":record.family_id,
				"name":record.form_name, "form":PetData.form_index(record),
				"level":record.level, "element":PetData.element(record.family_id),
				"stats":record.stats, "hp":int(record.stats.hp), "rage":0, "shield":0,
				"marked":false, "slots":slots, "ready":[1,1,1,1,1]
			})
	fighters = next
	winner = ONGOING
	round_no = 1
	return true


func live(side: int) -> Array[int]:
	var ids: Array[int] = []
	for unit in fighters:
		if unit.side == side and unit.hp > 0:
			ids.append(unit.id)
	return ids


func can_cast(actor: int, slot: int) -> bool:
	if winner != ONGOING or actor < 0 or actor >= fighters.size():
		return false
	var unit := fighters[actor]
	if unit.hp <= 0 or slot < 0 or slot >= unit.slots.size():
		return false
	if slot == Book.SLOT_COUNT:
		return unit.rage == Book.FULL_RAGE
	return round_no >= unit.ready[slot]


func order(actor: int, slot: int, target: int) -> Dictionary:
	if not can_cast(actor,slot) or target < 0 or target >= fighters.size():
		return {}
	var unit := fighters[actor]
	if unit.side == fighters[target].side or fighters[target].hp <= 0:
		return {}
	return {"actor":actor, "slot":slot, "target":target, "round":round_no}


func _priority(cmd: Dictionary) -> int:
	var unit := fighters[cmd.actor]
	var skill := Book.move(unit.slots[cmd.slot])
	return 1 if skill.effect == "first" else 0


func _faster(a: Dictionary, b: Dictionary) -> bool:
	if _priority(a) != _priority(b):
		return _priority(a) > _priority(b)
	var x := fighters[a.actor]
	var y := fighters[b.actor]
	if x.stats.spd != y.stats.spd:
		return x.stats.spd > y.stats.spd
	# 同速轮换先手，队内同速按出阵顺序。
	if x.side != y.side:
		return x.side == (round_no - 1) % 2
	return x.id < y.id


func _damage(unit: Dictionary, victim: Dictionary, id: String) -> int:
	var move := Book.move(id)
	var element := Book.element(id,unit.family)
	var bonus := PetData.multiplier(element,victim.element)
	var armor := float(victim.stats.def)
	if move.effect == "pierce": armor *= .5
	if victim.marked: bonus *= 1.3
	if move.effect == "execute" and victim.hp * 2 <= victim.stats.hp: bonus *= 1.5
	var strike: float = 4. + unit.stats.atk * .69 + unit.level * .40
	var value: float = strike * move.power * .01 * bonus * 40. / (40. + armor)
	return maxi(1,roundi(value))


func estimate(actor: int, slot: int, target: int) -> int:
	if order(actor,slot,target).is_empty():
		return 0
	var unit := fighters[actor]
	var victim := fighters[target]
	var id: String = unit.slots[slot]
	var amount := _damage(unit,victim,id)
	if Book.move(id).effect != "pierce":
		amount -= int(victim.shield)
	return clampi(amount,0,int(victim.hp))


# 只看已公开的生命、克制和技能冷却，不读取玩家本轮的选择。
func computer(actor: int) -> Dictionary:
	if actor < 0 or actor >= fighters.size() or winner != ONGOING:
		return {}
	var unit := fighters[actor]
	var targets := live(1-unit.side)
	var best := {}
	var high := -1.
	for slot in unit.slots.size():
		if not can_cast(actor,slot): continue
		var skill := Book.move(unit.slots[slot])
		for target in targets:
			var score := 0.
			for i in (targets if skill.get("all",false) else [target]):
				var amount := estimate(actor,slot,i)
				score += amount
				if amount >= fighters[i].hp: score += 20.
			if skill.get("special",false): score += 30.
			match skill.effect:
				"charge": score += 2. if unit.rage <= 65 else 0.
				"first": score += 6. if unit.hp < unit.stats.hp * .3 else 0.
				"mark": score += 1.
				"guard","wall": score += unit.stats.hp * .045 if unit.shield == 0 else 0.
				"drain","bloom": score += minf(unit.stats.hp-unit.hp,score*.35)
			if score > high:
				high = score
				best = order(actor,slot,target)
	return best


func resolve(commands: Array) -> Array:
	if winner != ONGOING or fighters.is_empty():
		return []
	var pending := []
	var seen := {}
	for cmd in commands:
		if not cmd is Dictionary or not cmd.has_all(["actor","slot","target","round"]):
			return []
		if not cmd.actor is int or not cmd.slot is int or not cmd.target is int:
			return []
		var valid := order(cmd.actor,cmd.slot,cmd.target)
		if valid.is_empty() or seen.has(cmd.actor) or cmd.round != round_no:
			return []
		seen[cmd.actor] = true
		pending.append(valid)
	if pending.size() != live(0).size() + live(1).size():
		return []
	pending.sort_custom(_faster)
	var events := []
	for cmd in pending:
		var unit := fighters[cmd.actor]
		if unit.hp <= 0: continue
		var enemies := live(1-unit.side)
		if enemies.is_empty(): break
		# 双打中原目标已倒下时，改选仍在场的另一只，不丢失行动。
		var target: int = cmd.target if cmd.target in enemies else enemies[0]
		var id: String = unit.slots[cmd.slot]
		var skill := Book.move(id)
		var targets: Array = enemies if skill.get("all",false) else [target]
		var changes: Array[Dictionary] = []
		if cmd.slot == Book.SLOT_COUNT:
			unit.rage = 0
		else:
			unit.ready[cmd.slot] = round_no + int(skill.cd) + 1
			_rage(unit,Book.ATTACK_RAGE + (12 if skill.effect == "charge" else 0))
		var dealt := 0
		for i in targets:
			var outcome := _hit(unit,fighters[i],id)
			changes.append(outcome)
			dealt += int(outcome.loss)
		_support(unit,skill,dealt)
		events.append({"actor":unit.id, "move":id, "hits":changes,
			"redirect":target != cmd.target, "after":fighters.duplicate(true), "round":round_no})
	if live(0).is_empty(): winner = 1
	elif live(1).is_empty(): winner = 0
	elif round_no >= ROUND_LIMIT:
		var score := 0.
		for unit in fighters:
			score += (1. if unit.side == 0 else -1.) * unit.hp / unit.stats.hp
		winner = DRAW if is_zero_approx(score) else (0 if score > 0 else 1)
	else:
		round_no += 1
	return events


func _hit(unit: Dictionary, victim: Dictionary, id: String) -> Dictionary:
	var move := Book.move(id)
	var element := Book.element(id,unit.family)
	var damage := _damage(unit,victim,id)
	var block := 0 if move.effect == "pierce" else mini(victim.shield,damage)
	var loss := mini(victim.hp,damage-block)
	victim.shield -= block
	victim.hp -= loss
	victim.marked = move.effect == "mark" and victim.hp > 0
	# 只有实际扣血才涨怒，护盾吸收量与溢出伤害都不计入。
	if loss > 0:
		_rage(victim,maxi(1,roundi(float(Book.HIT_RAGE)*loss/victim.stats.hp)))
	return {"target":victim.id, "loss":loss, "block":block,
		"mult":PetData.multiplier(element,victim.element), "down":victim.hp <= 0}


func _support(unit: Dictionary, skill: Dictionary, dealt: int) -> void:
	var special: bool = skill.get("special",false)
	match skill.effect:
		"guard": _guard(unit,.15)
		"drain": _heal(unit,roundi(dealt*.45))
		"wall","bloom","tide":
			for i in live(unit.side):
				var friend := fighters[i]
				if skill.effect == "wall": _guard(friend,.25 if special else .12)
				if skill.effect == "bloom": _heal(friend,roundi(friend.stats.hp*(.26 if special else .09)))
				if skill.effect == "tide":
					if i == unit.id: _guard(friend,.12)
					else: _rage(friend,35)


func _heal(unit: Dictionary, amount: int) -> void:
	unit.hp = mini(unit.stats.hp,unit.hp+amount)


func _guard(unit: Dictionary, proportion: float) -> void:
	unit.shield = maxi(unit.shield,roundi(unit.stats.hp*proportion))


func _rage(unit: Dictionary, amount: int) -> void:
	unit.rage = mini(Book.FULL_RAGE,unit.rage+amount)
