extends RefCounted
## 回合制精灵招式与即时制技能分表。等级招式按当前等级推导，材料和装配记录跟随精灵个体。
const SLOT_COUNT := 4
const FULL_RAGE := 100
const ATTACK_RAGE := 25
const HIT_RAGE := 70
const MATERIAL_NAMES := {"dewfruit":"潮露果", "jelly":"水母凝珠", "sandcrab":"沙蟹甲片"}
const SOURCES := {"dewfruit":"药草堂购买或家园种植", "jelly":"在河流击败灯水母", "sandcrab":"在沙滩击败沙蟹"}
const EFFECTS := {
	"hit":"直接造成伤害", "first":"优先于普通招式行动", "guard":"自身获得 15% 生命护盾",
	"charge":"额外增加 12 怒气", "drain":"回复实际伤害的 45%",
	"execute":"对半血以下目标增伤 50%", "pierce":"无视护盾和一半防御",
	"mark":"破绽使下次受击伤害提高 30%", "bloom":"全队回复 9% 生命",
	"wall":"全队获得 12% 生命护盾", "tide":"自身护盾 12%，队友加 35 怒气"
}
const SHORT := {
	"hit":"强攻","first":"先手","guard":"护盾","charge":"聚气","drain":"吸取",
	"execute":"追击","pierce":"穿甲","mark":"破绽","bloom":"回春","wall":"群盾","tide":"鼓舞"
}
static var _all := {}
static var _pools := {}
static var _specials := {}


static func _load() -> void:
	if not _all.is_empty():
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/duel_skills.json"))
	for move in data.shared:
		_all[move.id] = move
	for family in data.families:
		var moves: Array = data.families[family]
		var ids: Array[String] = []
		for index in moves.size():
			var move: Dictionary = moves[index]
			move.element = PetData.element(family)
			_all[move.id] = move
			if move.get("special", false):
				_specials[family] = move.id
			else:
				ids.append(move.id)
		_pools[family] = [ids[0],"swift","guard","pulse",ids[1],"leech","sweep",ids[2],"pursue","bud","pearl","shell"]


static func move(id: String) -> Dictionary:
	_load()
	return _all.get(id, {})


static func pool(pet: Dictionary) -> Array:
	_load()
	return _pools.get(pet.get("family_id",""), [])


static func special(pet: Dictionary) -> String:
	_load()
	return _specials.get(pet.get("family_id",""), "")


static func element(id: String, family: String) -> String:
	var value: String = move(id).element
	return PetData.element(family) if value == "own" else value


static func description(id: String) -> String:
	var skill := move(id)
	if skill.get("special",false):
		match skill.effect:
			"bloom": return "全队回复 26% 生命"
			"wall": return "全队获得 25% 生命护盾"
	return EFFECTS[skill.effect]


static func _saved(pet: Dictionary, field: String) -> Array:
	var state = pet.get("duel")
	if state is Dictionary and state.get(field) is Array:
		return state[field]
	return []


static func learned(pet: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for id in pool(pet):
		if move(id).has("material") and id in _saved(pet,"learned"):
			ids.append(id)
	return ids


static func unlocked(pet: Dictionary, id: String) -> bool:
	if not id in pool(pet):
		return false
	var skill := move(id)
	if skill.has("material"):
		return id in _saved(pet,"learned")
	return int(pet.get("level",1)) >= int(skill.level)


static func equipped(pet: Dictionary) -> Array[String]:
	var chosen: Array[String] = []
	# 旧档、重复或已下架的槽位由该族的已学招式补足。永不把专属技混进普通槽。
	for id in _saved(pet,"slots") + pool(pet):
		if id is String and not id in chosen and unlocked(pet,id):
			chosen.append(id)
		if chosen.size() == SLOT_COUNT:
			break
	return chosen


static func balance(game: Node, material: String) -> int:
	return game.dewfruit if material == "dewfruit" else game.material_count(material)


static func owns(game: Node, pet: Dictionary) -> bool:
	for group: Array in [game.caught, game.storage]:
		for inst in group:
			if is_same(inst,pet):
				return true
	return false


# 先验证精灵、槽位和费用，再一次写入。保存失败时一起退还材料并还原旧记录。
static func change(game: Node, pet: Dictionary, id: String, slot := -1) -> String:
	if not owns(game,pet) or not id in pool(pet):
		return "请选择自己的精灵与本族普通招式"
	var slots := equipped(pet)
	var studied := learned(pet)
	var skill := move(id)
	var material := ""
	var count := 0
	var had_item := false
	if slot == -1:
		if not skill.has("material") or unlocked(pet,id):
			return "该招式无需学习"
		material = skill.material
		count = balance(game,material)
		if count < int(skill.cost):
			return "%s不足" % MATERIAL_NAMES[material]
		studied.append(id)
		if material == "dewfruit":
			game.dewfruit = count - int(skill.cost)
		else:
			had_item = game.reef_materials.has(material)
			game.reef_materials[material] = count - int(skill.cost)
	else:
		if slot < 0 or slot >= SLOT_COUNT or not unlocked(pet,id) or id in slots:
			return "请选择已解锁且尚未上阵的招式"
		slots[slot] = id
	var old = pet.get("duel")
	var existed := pet.has("duel")
	pet.duel = {"slots":slots,"learned":studied}
	if game.save():
		return ""
	if existed: pet.duel = old
	else: pet.erase("duel")
	if material == "dewfruit": game.dewfruit = count
	elif had_item: game.reef_materials[material] = count
	elif not material.is_empty(): game.reef_materials.erase(material)
	return "保存失败，配招与材料已还原"
