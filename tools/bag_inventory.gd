extends RefCounted
## 物品格只保存物品 ID。数量、装备状态和来源均从实际存档及配方表读取。

const SLOTS := {"helmet": "头盔", "chest": "胸甲", "legs": "护腿", "weapon": "武器", "accessory": "饰品"}
const SUPPLIES := ["ball", "fruit", "jelly", "sandcrab"]


static func slot(id: String) -> String:
	if id in GameState.WEAPONS:
		return "weapon"
	if id in GameState.CHARMS:
		return "accessory"
	return GameState.GEAR.get(id, {}).get("slot", "")


static func worn(key: String) -> String:
	match key:
		"weapon":
			return GameState.equipped_weapon if GameState.equipped_weapon in GameState.WEAPONS else ""
		"accessory":
			return GameState.equipped_charm
		_:
			return GameState.worn_gear.get(key, "")


static func count(id: String) -> int:
	match id:
		"ball":
			return GameState.available_balls()
		"fruit":
			return GameState.dewfruit
		"jelly", "sandcrab":
			return GameState.material_count(id)
		_:
			return int(id in GameState.WEAPONS or id in GameState.owned_gear or id in GameState.charms)


static func equipment() -> Array:
	return GameState.WEAPONS.keys() + GameState.GEAR.keys() + GameState.CHARMS.keys()


static func owned(ids: Array) -> Array:
	return ids.filter(func(id): return count(id) > 0)


static func title(id: String) -> String:
	if id in GameState.WEAPONS:
		return GameState.WEAPONS[id].name
	match id:
		"ball":
			return "捕捉球"
		"fruit":
			return "潮露果"
		"jelly", "sandcrab":
			return GameState.REEF_RECIPE[id].name
		_:
			return GameState.GEAR[id].name if id in GameState.GEAR else GameState.CHARMS[id].name


static func effect(id: String) -> String:
	if id in GameState.WEAPONS:
		var weapon: Dictionary = GameState.WEAPONS[id]
		return "基础攻击 %d 点，战技为%s" % [weapon.attack, weapon.skill]
	match id:
		"ball":
			return "命中才消耗，投空自动飞回"
		"fruit":
			return "恢复 %d 点生命" % GameState.FRUIT_HEAL
		"jelly", "sandcrab":
			return "潮鳞甲的专属打造材料"
		_:
			return GameState.GEAR[id].effect if id in GameState.GEAR else GameState.CHARMS[id].effect


static func source(id: String) -> String:
	if id in GameState.WEAPONS:
		return "初始武器 · 卸下后可徒手战斗"
	match id:
		"ball":
			return "按 %s 投球，潮汐杂货可补给" % InputConfig.primary_text("catch")
		"fruit":
			return "按 %s 使用，每次冒险限用 1 个" % InputConfig.primary_text("heal")
		"jelly", "sandcrab":
			return "%s · 击败%s掉落" % [GameState.REEF_RECIPE[id].area, PetData.get_family(id).name]
		"reef_mail":
			return "铁砧铺 · 水母凝珠 %d/1  甲片 %d/1" % [count("jelly"), count("sandcrab")]
		_:
			if id in GameState.CHARMS:
				return "铁砧铺 · 同时只能佩戴一件饰品"
			return "潮汐杂货 · %d 能量币" % GameState.GEAR[id].price
