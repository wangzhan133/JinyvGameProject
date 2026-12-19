extends Node
## 出战精灵始终指向背包中的同一份记录。旧档中的独立副本只在读取时合并。

signal rewarded(message: String)
## 仅实际击败、捕捉、协助或探索结算时触发。单机与联机共用本机的奖励入口。
signal field_rewarded(objective_complete: bool)
signal save_failed(message: String)
signal player_experience(amount: int, levels: int)
signal skills_changed
signal weapon_changed
signal companions_changed

# 仅在当前会话跨场景使用。花园显示原有伙伴记录，不再写入第二份精灵清单。
var garden_watch: Dictionary = {}
var from_garden := false

const BAG_LIMIT := 6
const BALL_PRICE := 2
const ARMOR_PRICE := 24
const WOOD_DEFENSE := 5
const FREE_SUPPLY := 3
const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 8
const PlayerSkills := preload("res://tools/player_skills.gd")
const REEF_SET := ["reef_helm", "reef_mail", "reef_boots"]
# 初始武器由所有旅人持有。行囊和战技页共用这份说明。
const WEAPONS := {
	"twin_lance": {"name": "双月长枪", "attack": 25, "skill": "破晓",
		"skill_text": "向前突刺，命中前方直线上的敌人。"},
	"wood_bow": {"name": "木弓", "attack": 18, "skill": "箭雨",
		"skill_text": "向前方扇形区域射出五支箭。"},
	"tide_sword": {"name": "潮汐短剑", "attack": 25, "skill": "回旋斩",
		"skill_text": "对周围敌人造成 120% 攻击伤害。"}
}
# 以精灵族为键，普通野怪和同族追猎精英掉落相同的材料。
const REEF_RECIPE := {
	"jelly": {"name": "水母凝珠", "area": "河流", "need": 1},
	"sandcrab": {"name": "沙蟹甲片", "area": "沙滩", "need": 1}
}
const GEAR := {
	"wood_armor": {"slot": "chest", "name": "简易的木制防具", "price": ARMOR_PRICE,
		"defense": WOOD_DEFENSE, "effect": "防御 +5"},
	"reef_helm": {"slot": "helmet", "name": "潮鳞冠", "price": 32,
		"health": 20, "effect": "生命上限 +20"},
	"reef_mail": {"slot": "chest", "name": "潮鳞甲",
		"defense": 10, "effect": "防御 +10"},
	"reef_boots": {"slot": "legs", "name": "潮鳞靴", "price": 28,
		"speed": 12, "effect": "移动速度 +12"}
}
# 配方键沿用竞技场难度 ID，旧通关记录自动解锁。
const CHARMS := {
	"calm": {"name": "潮纹坠", "icon": "tide", "price": 60, "effect": "潮汐获取量 +20%"},
	"rising": {"name": "回响铃", "icon": "bell", "price": 120, "effect": "伙伴力竭时间降至 5 秒"},
	"spring": {"name": "鲸尾徽", "icon": "fin", "price": 200, "effect": "伙伴直接伤害 +12%"}
}
const SEED_PRICE := 8
const FRUIT_PRICE := 18
const FRUIT_HEAL := 35

var player_skills := PlayerSkills.new()
var world_seed := randi_range(1, 0x7fffffff)
var sky := preload("res://tools/sky_clock.gd").new()
var hunts_unlocked := false
var trial_tier := 0  # 仅用于本次跨场景传递，战斗强化由场景持有。
var trial_records: Dictionary = {}
var charms: Array = []
var equipped_charm := ""
var dewfruit := 0
var gold := 0
var balls := 5
var pokedex: Dictionary = {}
var caught: Array = []
var storage: Array = []
var pet_inst: Dictionary = {}
var pet_index := -1
var marked_monster: Node
var equipped_weapon := "wood_bow":
	set(value):
		var next := value if value in WEAPONS else "none"
		if next != equipped_weapon:
			equipped_weapon = next
			weapon_changed.emit()
var owned_gear: Array[String] = []
var worn_gear := {}
var reef_materials := {}
# 旧存档与现有木甲操作仍通过这两个字段访问同一套装备。
var equipped_armor: String:
	get:
		return worn_gear.get("chest", "")
	set(value):
		if value.is_empty():
			worn_gear.erase("chest")
		elif GEAR.get(value, {}).get("slot") == "chest":
			worn_gear.chest = value
var armor_owned: bool:
	get:
		return "wood_armor" in owned_gear
var home_buildings: Array = []
var sandbox := false
## 房主为每位队友保留一份仅本局使用的装备和消耗品记录。
var guest_inventory := false
var respawn_pos := Vector2(320, 192)  # 演示场景的原地复活点
var return_message := ""
var active_panel: Node
var bag_open: bool:
	get:
		return is_instance_valid(active_panel)
var _reserved_balls := 0
var _loaded_backup := false
var _save_blocked := false
var _extra_fields: Dictionary = {}


func _ready() -> void:
	if guest_inventory:
		return
	if not load_save():
		# 仅全新进度默认持枪。旧档缺少武器字段时仍由 _restore 还原木弓。
		if not _save_blocked:
			equipped_weapon = "twin_lance"
		var starter := PetData.make_instance("watercat", 0, 5, "guzhi")
		caught.append(starter)
		pokedex["watercat"] = true
		_select(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not guest_inventory:
		save()


func open_panel(panel: Node) -> bool:
	if bag_open or get_tree().paused:
		return false
	Combat.cue("open")
	active_panel = panel
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = not Lan.active
	return true


func close_panel(panel: Node) -> void:
	if active_panel != panel:
		return
	Combat.cue("back")
	active_panel = null
	panel.process_mode = Node.PROCESS_MODE_INHERIT
	get_tree().paused = false


func exp_need(record: Dictionary = {}) -> int:
	var pet := pet_inst if record.is_empty() else record
	return 20 * int(pet.get("level", 1))


func player_defense() -> int:
	return gear_bonus("defense")


func gear_bonus(stat: String) -> int:
	var bonus := 0
	for id in worn_gear.values():
		bonus += int(GEAR[id].get(stat, 0))
	return bonus


func reef_count() -> int:
	var count := 0
	for id in REEF_SET:
		if worn_gear.get(GEAR[id].slot) == id:
			count += 1
	return count


func player_damage(amount: float) -> float:
	return maxf(1.0, amount * 20.0 / (20.0 + player_defense()))


func dex_count() -> int:
	var count := 0
	for family in PetData.families():
		if pokedex.has(family.id):
			count += 1
	return count


func _gain_exp(amount: int, recipient: Dictionary = {}) -> String:
	# 回合战的两名队员可分别成长，不切换当前野外跟随者。
	var pet := pet_inst if recipient.is_empty() else recipient
	if pet.is_empty() or amount <= 0:
		return ""
	var old_level := int(pet["level"])
	var old_form := str(pet["form_id"])
	pet["exp"] = int(pet.get("exp", 0)) + amount
	while int(pet["exp"]) >= exp_need(pet):
		pet["exp"] -= exp_need(pet)
		pet["level"] += 1
	if old_level == int(pet["level"]):
		return ""
	PetData.refresh_growth(pet)
	if int(pet.level) >= 12:
		hunts_unlocked = true
	var action := "进化为 " if old_form != pet["form_id"] else ""
	return "%s%s Lv.%d" % [action, pet["form_name"], pet["level"]]


func add_exp(amount: int) -> void:
	reward(amount, 0)


func add_gold(amount: int) -> void:
	reward(0, amount)


func learn_skill(path: String, tier: int) -> bool:
	var before := player_skills.snapshot()
	if not player_skills.learn(path, tier):
		return false
	return _save_skills(before)


func reset_skills() -> bool:
	if not player_skills.spent():
		return false
	var before := player_skills.snapshot()
	player_skills.reset()
	return _save_skills(before)


func _save_skills(before: Dictionary) -> bool:
	if not save():
		player_skills.restore(before)
		return false
	skills_changed.emit()
	return true


# 击败经验与伙伴经验分别结算，但只在本次奖励末尾保存一次。
func _player_xp(amount: int) -> int:
	if sandbox or player_skills.level >= PlayerSkills.MAX_LEVEL:
		return 0
	var levels := player_skills.gain(amount)
	player_experience.emit(amount, levels)
	return levels


func reward_defeat(elite: bool, defeated_family := "") -> void:
	if sandbox:
		return
	field_rewarded.emit(elite)
	_player_xp(PlayerSkills.ELITE_XP if elite else PlayerSkills.WILD_XP)
	var title := "追猎完成" if elite else ""
	if REEF_RECIPE.has(defeated_family):
		var was_locked := not gear_unlocked("reef_mail")
		reef_materials[defeated_family] = material_count(defeated_family) + 1
		if elite:
			title += "  ·  "
		title += "%s +1" % REEF_RECIPE[defeated_family].name
		if was_locked and gear_unlocked("reef_mail"):
			title += "  ·  可打造潮鳞甲"
	reward(120 if elite else 36, 10 if elite else 2, title)


func reward_capture_assist(elite: bool) -> void:
	field_rewarded.emit(elite)
	reward(120 if elite else 36, 10 if elite else 2, "协助捕捉")


func complete_field() -> void:
	field_rewarded.emit(true)
	complete_outing(60, 4, "探索完成")


func reward(experience: int, coins: int, title: String = "") -> void:
	if sandbox:
		return
	var progress := _gain_exp(experience)
	gold += coins
	var parts: Array[String] = []
	if not title.is_empty():
		parts.append(title)
	if coins > 0:
		parts.append("能量币 +%d" % coins)
	if experience > 0 and not pet_inst.is_empty():
		parts.append("伙伴经验 +%d" % experience)
	if not progress.is_empty():
		parts.append(progress)
	save()
	rewarded.emit("  ·  ".join(parts))


func _select(i: int) -> void:
	pet_index = i
	pet_inst = caught[i] if i >= 0 else {}


func select_pet(i: int) -> void:
	if i < -1 or i >= caught.size() or i == pet_index:
		return
	_select(i)
	companions_changed.emit()
	save()


func bag_count() -> int:
	return caught.size()


func catch_pet(family_id: String, inst: Dictionary, elite := false) -> bool:
	if inst.is_empty():
		return false
	field_rewarded.emit(elite)
	var sent_to_storage := caught.size() >= BAG_LIMIT
	if sent_to_storage:
		storage.append(inst)
	else:
		caught.append(inst)
	var new_family := not pokedex.has(family_id)
	pokedex[family_id] = true
	var discovery := ""
	if new_family:
		var total := PetData.families().size()
		discovery = "图鉴集齐！" if dex_count() == total else "图鉴 %d / %d" % [dex_count(), total]
	if elite:
		reward(135, 13, discovery if new_family else "精英捕获")
	else:
		reward(45, 5, discovery)
	companions_changed.emit()
	return sent_to_storage


func take_from_storage(i: int) -> bool:
	if i < 0 or i >= storage.size() or caught.size() >= BAG_LIMIT:
		return false
	caught.append(storage.pop_at(i))
	companions_changed.emit()
	save()
	return true


func store_pet(i: int) -> bool:
	if i < 0 or i >= caught.size() or i == pet_index:
		return false
	storage.append(caught[i])
	release_pet(i)
	return true


func release_pet(i: int) -> void:
	if i < 0 or i >= caught.size():
		return
	caught.remove_at(i)
	if i == pet_index:
		_select(-1)
	elif i < pet_index:
		pet_index -= 1
	companions_changed.emit()
	save()


## 飞行中的球只预留，命中活目标才消耗。切图或投空时释放预留。
func available_balls() -> int:
	return balls - _reserved_balls


func reserve_ball() -> bool:
	if available_balls() <= 0:
		return false
	_reserved_balls += 1
	return true


func finish_throw(hit: bool) -> void:
	if _reserved_balls <= 0:
		return
	_reserved_balls -= 1
	if hit:
		balls -= 1


func buy_balls(count: int) -> bool:
	if count < 1 or count > 99 or count * BALL_PRICE > gold:
		return false
	gold -= count * BALL_PRICE
	balls += count
	save()
	Combat.cue("coins")
	return true


func restock() -> void:
	if balls < FREE_SUPPLY:
		balls = FREE_SUPPLY
		save()


func buy_armor() -> bool:
	return buy_gear("wood_armor")


func material_count(family: String) -> int:
	return reef_materials.get(family, 0)


func gear_unlocked(id: String) -> bool:
	if id == "reef_mail" and id not in owned_gear:
		for family in REEF_RECIPE:
			if material_count(family) < REEF_RECIPE[family].need:
				return false
	return GEAR.has(id)


func forge_reef_mail() -> bool:
	if "reef_mail" in owned_gear or not gear_unlocked("reef_mail"):
		return false
	var before := reef_materials.duplicate()
	for family in REEF_RECIPE:
		reef_materials[family] -= REEF_RECIPE[family].need
	owned_gear.append("reef_mail")
	if save():
		Combat.cue("forge")
		return true
	owned_gear.erase("reef_mail")
	reef_materials = before
	return false


func buy_gear(id: String) -> bool:
	if not GEAR.get(id, {}).has("price") or id in owned_gear:
		return false
	var cost: int = GEAR[id].price
	if gold < cost:
		return false
	gold -= cost
	owned_gear.append(id)
	if save():
		Combat.cue("coins")
		return true
	owned_gear.erase(id)
	gold += cost
	return false


func toggle_weapon(id: String) -> bool:
	if id not in WEAPONS:
		return false
	var before := equipped_weapon
	equipped_weapon = "none" if before == id else id
	if save():
		Combat.cue("equip")
		return true
	equipped_weapon = before
	return false


func toggle_gear(id: String) -> bool:
	if id not in owned_gear or not GEAR.has(id):
		return false
	var slot: String = GEAR[id].slot
	var before := worn_gear.duplicate()
	if worn_gear.get(slot) == id:
		worn_gear.erase(slot)
	else:
		worn_gear[slot] = id
	if save():
		Combat.cue("equip")
		return true
	worn_gear = before
	return false


## 存档与联机都只接受与装备槽对应的物品编号，数值由本地装备表决定。
func restore_gear(slots: Dictionary) -> void:
	worn_gear = {}
	for id in GEAR:
		var slot: String = GEAR[id].slot
		if slots.get(slot) == id and (guest_inventory or id in owned_gear):
			worn_gear[slot] = id


func recipe_unlocked(id: String) -> bool:
	return CHARMS.has(id) and int(trial_records.get(id, {}).get("wins", 0)) > 0


func forge_charm(id: String) -> bool:
	if not recipe_unlocked(id) or id in charms:
		return false
	var cost := int(CHARMS[id].price)
	if gold < cost:
		return false
	gold -= cost
	charms.append(id)
	if save():
		Combat.cue("forge")
		return true
	gold += cost
	charms.erase(id)
	return false


func equip_charm(id: String) -> bool:
	if not id.is_empty() and (not CHARMS.has(id) or id not in charms):
		return false
	var previous := equipped_charm
	equipped_charm = id
	if save():
		Combat.cue("equip")
		return true
	equipped_charm = previous
	return false


func buy_fruit() -> bool:
	if gold < FRUIT_PRICE:
		return false
	gold -= FRUIT_PRICE
	dewfruit += 1
	save()
	Combat.cue("coins")
	return true


func use_fruit() -> bool:
	if dewfruit < 1:
		return false
	dewfruit -= 1
	save()
	return true


## 作物由完整的野外探索或竞技场胜利推进，回城、读档和更改系统时间均不会催熟。
func farm_plots(crop: String) -> Array[Dictionary]:
	var plots: Array[Dictionary] = []
	for entry in home_buildings:
		if entry.get("id") == "farm" and entry.get("crop", "") == crop:
			plots.append(entry)
	return plots


func sow_plots(count: int) -> bool:
	var plots := farm_plots("")
	if count <= 0 or count > plots.size() or count * SEED_PRICE > gold:
		return false
	return _farm_transaction(plots.slice(0, count), false)


func harvest_all() -> int:
	var ripe := farm_plots("ripe")
	if ripe.is_empty() or not _farm_transaction(ripe, true):
		return 0
	return ripe.size()


func _farm_transaction(plots: Array[Dictionary], harvest: bool) -> bool:
	var cost := 0 if harvest else plots.size() * SEED_PRICE
	var yield_count := plots.size() if harvest else 0
	if gold < cost:
		return false
	gold -= cost
	dewfruit += yield_count
	for plot in plots:
		if harvest:
			plot.erase("crop")
		else:
			plot["crop"] = "growing"
	if save():
		Combat.cue("plant")
		return true
	gold += cost
	dewfruit -= yield_count
	for plot in plots:
		if harvest:
			plot["crop"] = "ripe"
		else:
			plot.erase("crop")
	return false


func tend_farm(index: int) -> String:
	if index < 0 or index >= home_buildings.size():
		return ""
	var plot: Dictionary = home_buildings[index]
	if plot.get("id") != "farm":
		return ""
	var status := str(plot.get("crop", ""))
	if status == "growing":
		return "生长中 · 完成一次野外探索或赢下竞技场后成熟"
	var harvest := status == "ripe"
	if not harvest and gold < SEED_PRICE:
		return "播种需要 %d 能量币" % SEED_PRICE
	if not _farm_transaction([plot], harvest):
		return "未能保存农田操作"
	return "收获潮露果 ×1" if harvest else "播种成功 · 完成一次野外探索或赢下竞技场后成熟"


func complete_outing(experience: int, coins: int, title: String) -> int:
	var ripened := 0
	for plot in home_buildings:
		if plot.get("id") == "farm" and plot.get("crop") == "growing":
			plot["crop"] = "ripe"
			ripened += 1
	if ripened > 0:
		title += "  ·  潮露果成熟 ×%d" % ripened
	reward(experience, coins, title)
	return ripened


func record_victory(mode: Dictionary, score: int, seconds: float) -> Dictionary:
	var best: Dictionary = trial_records.get(mode.id, {})
	var first := best.is_empty()
	var record := score > int(best.get("score", 0))
	var speed_record := seconds < float(best.get("time", INF))
	trial_records[mode.id] = {
		"wins": int(best.get("wins", 0)) + 1,
		"score": maxi(score, int(best.get("score", 0))),
		"time": minf(seconds, float(best.get("time", INF)))
	}
	var level_before := int(pet_inst.get("level", 0))
	balls += int(mode.balls)
	var earned: int = mode.player_xp if player_skills.level < PlayerSkills.MAX_LEVEL and not sandbox else 0
	var levels := _player_xp(earned)
	var harvest := complete_outing(mode.exp, mode.coins, "竞技场胜利")
	return {"first": first, "record": record, "faster": speed_record, "harvest": harvest,
		"player_xp": earned, "player_levels": levels,
		"level_before": level_before, "level_after": int(pet_inst.get("level", 0))}


func _snapshot() -> Dictionary:
	var state := _extra_fields.duplicate()
	state.merge({
		"version": SAVE_VERSION, "player_skills": player_skills.snapshot(),
		"sky_minutes": sky.local_minutes, "world_seed": world_seed,
		"gold": gold, "balls": balls, "pokedex": pokedex,
		"trial_records": trial_records, "dewfruit": dewfruit,
		"charms": charms, "equipped_charm": equipped_charm, "hunts_unlocked": hunts_unlocked,
		"caught": caught, "storage": storage, "pet_index": pet_index,
		"equipped_weapon": equipped_weapon, "equipped_armor": equipped_armor,
		"owned_gear": owned_gear, "worn_gear": worn_gear, "reef_materials": reef_materials,
		"armor_owned": armor_owned, "home_buildings": home_buildings
	}, true)
	return state


func save() -> bool:
	if sandbox or guest_inventory:
		return true
	if _save_blocked:
		save_failed.emit("存档无法读取，已保护原文件")
		return false
	var path := ProjectSettings.globalize_path(SAVE_PATH)
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return _save_error()
	var written := file.store_string(JSON.stringify(_snapshot()))
	file.flush()
	var error := file.get_error()
	file.close()
	if not written or error != OK:
		return _save_error()
	# 先写完整临时文件，再轮换备份。读取过备份时保留这份已知有效的数据。
	if FileAccess.file_exists(path) and not _loaded_backup:
		if DirAccess.rename_absolute(path, path + ".bak") != OK:
			return _save_error()
	if DirAccess.rename_absolute(tmp, path) != OK:
		_loaded_backup = true
		return _save_error()
	_loaded_backup = false
	return true


func _save_error() -> bool:
	save_failed.emit("保存失败，请检查磁盘空间与目录权限")
	return false


## 旧版本曾使用正常与乱码两种工程名。只读迁移，两个来源都保留。
func legacy_paths(filename: String) -> Array[String]:
	var result: Array[String] = []
	if OS.get_name() != "Windows" or OS.get_user_data_dir() != OS.get_data_dir().path_join("WhaleRealm"):
		return result
	var base := OS.get_data_dir().path_join("Godot/app_userdata")
	for name in ["鲸域", "椴稿煙"]:
		var path := base.path_join(name).path_join(filename)
		if FileAccess.file_exists(path):
			result.append(path)
	result.sort_custom(func(a, b): return FileAccess.get_modified_time(a) > FileAccess.get_modified_time(b))
	return result


func load_save() -> bool:
	var sources: Array[String] = [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
	if not FileAccess.file_exists(SAVE_PATH) and not FileAccess.file_exists(SAVE_PATH + ".bak"):
		sources.append_array(legacy_paths("save.json"))
	var found := false
	for path in sources:
		if not FileAccess.file_exists(path):
			continue
		found = true
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) != OK or not _valid_save(json.data):
			continue
		_loaded_backup = path != SAVE_PATH and path.begins_with("user://")
		if _loaded_backup:
			return_message = "已从备用存档恢复进度"
		_restore(json.data)
		return true
	if found:
		_save_blocked = true
		return_message = "存档读取失败，已保护原文件。本次进度将无法保存。"
	return false


func _valid_save(data: Variant) -> bool:
	if not data is Dictionary or not (data.has("caught") or data.has("pet_inst")):
		return false
	if data.has("player_skills") and not PlayerSkills.valid(data.player_skills):
		return false
	var buildings = data.get("home_buildings", [])
	if not buildings is Array or not preload("res://tools/world/yard.gd").valid_layout(buildings):
		return false
	for key in ["caught", "storage"]:
		if not data.get(key, []) is Array:
			return false
		for item in data.get(key, []):
			if not item is Dictionary:
				return false
	if not data.get("pet_inst", {}) is Dictionary or not data.get("pokedex", {}) is Dictionary:
		return false
	if not data.get("charms", []) is Array or not data.get("equipped_charm", "") is String:
		return false
	if not data.get("equipped_weapon", "") is String:
		return false
	if not data.get("owned_gear", []) is Array or not data.get("worn_gear", {}) is Dictionary:
		return false
	var materials = data.get("reef_materials", {})
	if not materials is Dictionary:
		return false
	for family in REEF_RECIPE:
		var count = materials.get(family, 0)
		if typeof(count) not in [TYPE_INT, TYPE_FLOAT] or count < 0 or count != int(count):
			return false
	if not data.get("trial_records", {}) is Dictionary:
		return false
	for result in data.get("trial_records", {}).values():
		if not result is Dictionary:
			return false
		for stat in ["wins", "score", "time"]:
			if typeof(result.get(stat, 0)) not in [TYPE_FLOAT, TYPE_INT]:
				return false
	for key in ["gold", "balls", "pet_index", "version", "dewfruit"]:
		if data.has(key) and typeof(data[key]) not in [TYPE_INT, TYPE_FLOAT, TYPE_STRING]:
			return false
	var team: Array = data.get("caught", []) + data.get("storage", [])
	if not data.get("pet_inst", {}).is_empty():
		team.append(data["pet_inst"])
	for inst in team:
		if str(inst.get("family_id", "")).is_empty():
			return false
		for key in ["level", "exp"]:
			if inst.has(key) and typeof(inst[key]) not in [TYPE_INT, TYPE_FLOAT, TYPE_STRING]:
				return false
	return true


func _restore(data: Dictionary) -> void:
	var saved_seed = data.get("world_seed")
	if typeof(saved_seed) in [TYPE_INT, TYPE_FLOAT] and saved_seed>=1 and saved_seed<=0x7fffffff:
		world_seed = int(saved_seed)
	player_skills.restore(data.get("player_skills"))
	sky.restore(data.get("sky_minutes"))
	gold = int(data.get("gold", 0))
	balls = int(data.get("balls", 5))
	_reserved_balls = 0
	dewfruit = maxi(0, int(data.get("dewfruit", 0)))
	trial_records = data.get("trial_records", {})
	charms = []
	for id in data.get("charms", []):
		if CHARMS.has(id) and id not in charms:
			charms.append(id)
	equipped_charm = str(data.get("equipped_charm", ""))
	if equipped_charm not in charms:
		equipped_charm = ""
	pokedex = data.get("pokedex", {})
	caught = data.get("caught", [])
	storage = data.get("storage", [])
	equipped_weapon = str(data.get("equipped_weapon", "wood_bow"))
	owned_gear = []
	for id in data.get("owned_gear", []):
		if id is String and GEAR.has(id) and id not in owned_gear:
			owned_gear.append(id)
	var old_armor := str(data.get("equipped_armor", ""))
	if (bool(data.get("armor_owned", false)) or old_armor == "wood_armor") and not armor_owned:
		owned_gear.append("wood_armor")
	restore_gear(data.get("worn_gear", {"chest": old_armor}))
	reef_materials = {}
	for family in REEF_RECIPE:
		reef_materials[family] = int(data.get("reef_materials", {}).get(family, 0))
	home_buildings = data.get("home_buildings", [])
	_extra_fields = data.duplicate()
	for key in ["version", "sky_minutes", "world_seed", "player_skills", "pet_inst", "pet_index", "caught", "storage", "gold", "balls",
			"pokedex", "equipped_weapon", "equipped_armor", "armor_owned", "owned_gear", "worn_gear",
			"home_buildings", "trial_records", "dewfruit", "reef_materials",
			"charms", "equipped_charm", "hunts_unlocked"]:
		_extra_fields.erase(key)

	var active := int(data.get("pet_index", -1))
	if active < 0 or active >= caught.size():
		active = -1
	var old_pet: Dictionary = data.get("pet_inst", {})
	if not old_pet.is_empty():
		active = _merge_active(old_pet, active)
	elif data.has("pet_inst") and int(data.get("version", 0)) < 2:
		active = -1
	if active >= BAG_LIMIT:
		caught.insert(BAG_LIMIT - 1, caught.pop_at(active))
		active = BAG_LIMIT - 1
	if caught.size() > BAG_LIMIT:
		storage.append_array(caught.slice(BAG_LIMIT))
		caught.resize(BAG_LIMIT)
	hunts_unlocked = data.get("hunts_unlocked", false) == true
	for inst in caught + storage:
		PetData.refresh_growth(inst)
		if int(inst.get("level", 1)) >= 12:
			hunts_unlocked = true
		if inst.has("family_id"):
			pokedex[inst["family_id"]] = true
	_select(active)


func _same_pet(a: Dictionary, b: Dictionary) -> bool:
	return a.get("family_id") == b.get("family_id") and a.get("nature_id") == b.get("nature_id")


func _merge_active(old_pet: Dictionary, i: int) -> int:
	# 数字键换宠的旧档可能带着上一个槽号。优先用族、性格和进度定位。
	if i < 0 or not _same_pet(caught[i], old_pet):
		i = -1
		for j in caught.size():
			if _same_pet(caught[j], old_pet):
				if i == -1:
					i = j
				if int(caught[j].get("level", 1)) == int(old_pet.get("level", 1)) \
						and int(caught[j].get("exp", 0)) == int(old_pet.get("exp", 0)):
					i = j
					break
	if i < 0:
		caught.append(old_pet)
		return caught.size() - 1
	var bag_level := int(caught[i].get("level", 1))
	var active_level := int(old_pet.get("level", 1))
	if active_level > bag_level or (active_level == bag_level \
			and int(old_pet.get("exp", 0)) > int(caught[i].get("exp", 0))):
		caught[i].merge(old_pet, true)
	return i
