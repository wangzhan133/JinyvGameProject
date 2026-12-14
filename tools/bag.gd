extends CanvasLayer
## 左侧选中精灵、右侧查看成长和操作。只有槽号决定出战与放生对象。

const UI := preload("res://tools/harbor_ui.gd")
const Art := preload("res://tools/tide_art.gd")
const TABS := ["精灵", "人物", "物品", "图鉴"]
const HABITATS := {
	"watercat": "平原、树林", "emberfox": "平原", "grass": "树林", "rock": "平原", "treant": "树林"
}

var _panel: Panel
var _body: Control
var _header: Label
var _hint: Label
var _tabs: Array[Button] = []
var _cur := 0
var _selected := 0
var _pending_release := -1
var _confirm_until := 0
var _equip_slot := "weapon"


func _ready() -> void:
	_panel = UI.modal(self, Vector2(604, 332))
	UI.label(_panel, Rect2(16, 9, 116, 25), "行囊", 18)
	_header = UI.label(_panel, Rect2(115, 9, 378, 25), "", 12, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.button(_panel, Rect2(510, 10, 78, 24), "关闭  Esc", _escape, false, 11)
	for i in TABS.size():
		var b := UI.button(_panel, Rect2(16 + i * 92, 42, 86, 26), TABS[i], _on_tab.bind(i))
		_tabs.append(b)
	_body = Control.new()
	_body.position = Vector2(16, 78)
	_panel.add_child(_body)
	_hint = UI.label(_panel, Rect2(16, 302, 572, 23), "", 11, UI.MUTED)


func _input(event: InputEvent) -> void:
	if PauseMenu.is_open() or Lan.typing():
		return
	if InputConfig.pressed_event(event, "bag"):
		if Lan.in_field():
			Lan.notify("组队探索中，请回港后整理行囊。")
			get_viewport().set_input_as_handled()
			return
		if _panel.visible:
			_escape()
		elif GameState.open_panel(self):
			_selected = maxi(GameState.pet_index, 0)
			_panel.show()
			_refresh()
		get_viewport().set_input_as_handled()
		return
	if not _panel.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var k: int = event.physical_keycode if event.physical_keycode else event.keycode
	if k >= KEY_1 and k <= KEY_6:
		_try_switch(k - KEY_1)
		get_viewport().set_input_as_handled()


func _escape() -> void:
	_pending_release = -1
	_panel.hide()
	GameState.close_panel(self)


func _process(_delta: float) -> void:
	if _pending_release >= 0 and Time.get_ticks_msec() >= _confirm_until:
		_pending_release = -1
		_refresh()


func _on_tab(i: int) -> void:
	_cur = i
	_pending_release = -1
	_refresh()


func _pick(i: int) -> void:
	_selected = i
	_pending_release = -1
	_refresh()


func _try_switch(i: int) -> void:
	if i < 0 or i >= GameState.caught.size():
		return
	GameState.select_pet(i)
	_cur = 0
	_pick(i)


func _toggle_active() -> void:
	if _selected == GameState.pet_index:
		GameState.select_pet(-1)
	else:
		GameState.select_pet(_selected)
	_pending_release = -1
	_refresh()


func _on_release_pressed() -> void:
	if _selected == GameState.pet_index or _selected >= GameState.caught.size():
		return
	var now := Time.get_ticks_msec()
	if _pending_release == _selected and now < _confirm_until:
		GameState.release_pet(_selected)
		_selected = maxi(0, mini(_selected, GameState.caught.size() - 1))
		_pending_release = -1
	else:
		_pending_release = _selected
		_confirm_until = now + 3000
	_refresh()


func _refresh() -> void:
	UI.clear(_body)
	_header.text = "精灵  %d / 6      能量币  %d      捕捉球  %d" % [
		GameState.bag_count(), GameState.gold, GameState.available_balls()
	]
	for i in _tabs.size():
		_tabs[i].add_theme_color_override("font_color", UI.SEA if _cur == i else UI.MUTED)
		var style := UI.box(Color("17494e"), UI.SEA) if _cur == i else UI.box(UI.CARD, UI.EDGE)
		_tabs[i].add_theme_stylebox_override("normal", style)
	match _cur:
		0:
			_pet_page()
		1:
			_character_page()
		2:
			_items_page()
		3:
			_dex_page()


func _pet_page() -> void:
	if GameState.caught.is_empty():
		UI.label(_body, Rect2(0, 68, 572, 32), "背包里还没有精灵", 16, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		UI.label(_body, Rect2(0, 106, 572, 24), "去野外捕捉，或在潮生研究所取回伙伴。", 12, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		_hint.text = "平原在鲸落港南面，树林在北面。"
		return
	_selected = clampi(_selected, 0, GameState.caught.size() - 1)
	for i in GameState.caught.size():
		var inst: Dictionary = GameState.caught[i]
		var y := i * 36
		var row := UI.button(_body, Rect2(0, y, 244, 32), "", _pick.bind(i), i == _selected)
		var active := GameState.pet_index == i
		var number := ("★ " if active else "   ") + str(i + 1)
		UI.label(row, Rect2(7, 0, 29, 32), number, 11, UI.GOLD if active else UI.MUTED)
		_portrait(row, inst, Rect2(35, 3, 27, 26))
		UI.label(row, Rect2(66, 0, 173, 32), UI.pet_text(inst), 11, UI.SEA if i == _selected else UI.TEXT)
	var selected: Dictionary = GameState.caught[_selected]
	_pet_details(selected)
	if _pending_release >= 0:
		_hint.text = "再次点击确认放生「%s」 · 3 秒后取消" % selected.get("form_name", "")
	elif selected.family_id == "jelly":
		_hint.text = "%s 切换指令   ·   跟随治疗队友，进攻保护主人，驻守定点治疗   ·   涨潮发动鲸灯群疗" % InputConfig.primary_text("pet_cmd")
	elif selected.family_id == "sandcrab":
		_hint.text = "%s 切换指令   ·   进攻潜沙突袭，驻守原地伏击   ·   涨潮发动沙暴，束缚并破甲" % InputConfig.primary_text("pet_cmd")
	else:
		_hint.text = "1–6 快速出战  ·  ★ 当前伙伴  ·  满员后新精灵会送到潮生研究所的仓库"


func _portrait(parent: Node, inst: Dictionary, area: Rect2) -> void:
	var family := str(inst.get("family_id", ""))
	UI.icon(parent, area, Art.portrait(family, PetData.form_index(inst)))


func _pet_details(inst: Dictionary) -> void:
	var detail := UI.card(_body, Rect2(256, 0, 316, 212))
	var family := str(inst.get("family_id", ""))
	var combat := PetData.get_combat(family)
	var role := str(combat.get("role", "游击"))
	var element := str(PetData.ELEMENT_NAMES.get(PetData.element(family), ""))
	var title := "%s   Lv.%d" % [inst.get("form_name", ""), int(inst.get("level", 1))]
	UI.label(detail, Rect2(14, 7, 170, 24), title, 15)
	UI.label(detail, Rect2(175, 7, 127, 24), element + "  ·  " + role, 11, UI.SEA, HORIZONTAL_ALIGNMENT_RIGHT)
	var exp_now := int(inst.get("exp", 0))
	var need := GameState.exp_need(inst)
	var next := PetData.next_evolution(inst)
	var stage := "最终形态" if next.is_empty() else "Lv.%d 进化为%s" % [next.level, next.name]
	UI.label(detail, Rect2(14, 36, 142, 18), "经验  %d / %d" % [exp_now, need], 11, UI.MUTED)
	UI.label(detail, Rect2(150, 36, 152, 18), stage, 11, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.rect(detail, Rect2(14, 58, 288, 4), UI.INK)
	UI.rect(detail, Rect2(14, 58, 288 * clampf(float(exp_now) / need, 0.0, 1.0), 4), UI.SEA)
	var stats: Dictionary = inst.get("stats", {})
	var form := PetData.get_form(family, PetData.form_index(inst))
	var base := PetData.calc_stats(form, int(inst["level"]), {}) if not form.is_empty() else {}
	var names := ["生命", "攻击", "防御", "速度"]
	var keys := ["hp", "atk", "def", "spd"]
	for i in keys.size():
		var value := int(stats.get(keys[i], 0))
		var change := value - int(base.get(keys[i], value))
		var delta_text := "  (%+d)" % change if change != 0 else ""
		var area := Rect2(14 + (i % 2) * 146, 70 + floori(i / 2.0) * 24, 144, 21)
		UI.label(detail, area, "%s  %d%s" % [names[i], value, delta_text], 12)
	var skills: Array[String] = []
	for id in combat.get("skills", []):
		skills.append(str(SkillData.get_skill(id).get("name", id)))
	var skill_text := "近身游击" if skills.is_empty() else " / ".join(skills)
	UI.label(detail, Rect2(14, 122, 290, 19), "招式   " + skill_text, 11, UI.SEA)
	UI.label(detail, Rect2(14, 144, 290, 19), "性格   %s   ·   括号内为性格修正" % inst.get("nature_name", ""), 11, UI.MUTED)
	var active := GameState.pet_index == _selected
	UI.button(detail, Rect2(14, 173, 142, 28), "卸下" if active else "出战", _toggle_active, true)
	var release := UI.button(detail, Rect2(166, 173, 136, 28), "确认放生" if _pending_release >= 0 else "放生", _on_release_pressed)
	release.disabled = active
	if _pending_release >= 0:
		release.add_theme_color_override("font_color", UI.CORAL)


func _character_page() -> void:
	var hero := get_parent().get_node_or_null("Player")
	var bow := GameState.equipped_weapon == "wood_bow"
	var locked := hero != null and bool(hero.call("in_combat"))
	var left := UI.card(_body, Rect2(0, 0, 253, 212))
	var portrait := TextureRect.new()
	portrait.texture = Art.hero_frame(0, 1)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.position = Vector2(18, 23)
	portrait.size = Vector2(65, 116)
	left.add_child(portrait)
	if hero:
		var lines := [
			"生命   %d / %d" % [ceili(hero.hp), ceili(hero.max_hp)],
			"攻击   %d" % (18 if bow else int(hero.atk)),
			"防御   %d" % GameState.player_defense(),
			"速度   %d" % int(hero.speed)
		]
		for i in lines.size():
			UI.label(left, Rect2(96, 23 + i * 28, 150, 24), lines[i], 13)
	UI.rect(left, Rect2(14, 151, 225, 1), UI.EDGE)
	UI.label(left, Rect2(16, 162, 223, 32), "远程  ·  箭雨" if bow else "近战  ·  回旋斩", 13, UI.SEA)
	var slots := [
		["weapon", "武器", "木弓" if bow else "空"],
		["helmet", "头盔", "空"],
		["chest", "胸甲", "空"],
		["legs", "护腿", "空"],
		["accessory", "饰品", GameState.CHARMS.get(GameState.equipped_charm, {}).get("name", "空")]
	]
	for i in slots.size():
		var slot: Array = slots[i]
		var id: String = GameState.worn_gear.get(slot[0], "")
		if not id.is_empty():
			var gear: Dictionary = GameState.GEAR[id]
			slot[2] = gear.name + "    " + gear.effect
		var b := UI.button(_body, Rect2(265, i * 34, 307, 29), "    %s     %s" % [slot[1], slot[2]],
			_pick_equip.bind(str(slot[0])), _equip_slot == slot[0])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if id in GameState.REEF_SET:
			UI.icon(b, Rect2(274, 2, 25, 25), Art.equipment_icon(id))
	if _equip_slot == "accessory":
		left.hide()
		_charm_list(locked)
		return
	if locked:
		var text := "挑战结束后可换装" if hero.in_trial else "脱战后可换装"
		UI.button(_body, Rect2(265, 179, 307, 33), text, _do_equip).disabled = true
	elif _equip_slot == "weapon":
		UI.button(_body, Rect2(265, 179, 307, 33), "卸下木弓" if bow else "装备木弓", _do_equip, true)
	else:
		var choices := GameState.GEAR.keys().filter(func(id): return GameState.GEAR[id].slot == _equip_slot)
		var width := (307.0 - 7 * (choices.size() - 1)) / choices.size()
		for i in choices.size():
			var id: String = choices[i]
			var owned := id in GameState.owned_gear
			var name_text: String = "木甲" if id == "wood_armor" else GameState.GEAR[id].name
			var action := "卸下" if GameState.worn_gear.get(_equip_slot) == id else "装备"
			var text := action + name_text if owned else name_text + " · 未获得"
			UI.button(_body, Rect2(265 + i * (width + 7), 179, width, 33), text, _do_equip.bind(id), true, 11).disabled = not owned
	_hint.text = "潮鳞套装 %d/3   ·   穿齐后完美闪避恢复 5 点生命   ·   冠和靴在商店购买，甲在铁砧铺打造" % GameState.reef_count()
	if _equip_slot == "weapon":
		_hint.text = "卸下木弓切换近战。   " + _hint.text
	elif _equip_slot == "chest" and "reef_mail" not in GameState.owned_gear:
		_hint.text = "前往平原，在河里击败灯水母、在沙滩击败沙蟹。集齐材料后到铁砧铺打造潮鳞甲。"


func _charm_list(locked: bool) -> void:
	var row := 0
	for id in GameState.CHARMS:
		var charm: Dictionary = GameState.CHARMS[id]
		var worn: bool = id == GameState.equipped_charm
		var owned: bool = id in GameState.charms
		var panel := UI.card(_body, Rect2(0, row * 72, 253, 66))
		UI.icon(panel, Rect2(8, 11, 40, 42), Art.harbor_icon(charm.icon))
		UI.label(panel, Rect2(54, 6, 122, 23), charm.name, 12, UI.GOLD if worn else UI.TEXT)
		UI.label(panel, Rect2(54, 32, 147, 22), charm.effect, 10, UI.MUTED)
		var text := "卸下" if worn else "佩戴"
		if not owned:
			text = "未打造"
		var callback := _wear_charm.bind("" if worn else id)
		UI.button(panel, Rect2(193, 16, 54, 32), text, callback, worn, 10).disabled = locked or not owned
		row += 1
	UI.button(_body, Rect2(265, 179, 307, 33), "返回人物属性", _pick_equip.bind("weapon"))
	_hint.text = "战斗结束后可切换饰品。" if locked else "每档竞技场首次通关解锁一件饰品，在鲸落港的铁砧铺打造。"


func _wear_charm(id: String) -> void:
	var hero := get_parent().get_node_or_null("Player")
	if hero and hero.call("in_combat"):
		return
	if GameState.equip_charm(id):
		_refresh()


func _pick_equip(slot: String) -> void:
	_equip_slot = slot
	_refresh()


func _do_equip(id := "wood_armor") -> void:
	var hero := get_parent().get_node_or_null("Player")
	if hero and hero.call("in_combat"):
		return
	if _equip_slot == "weapon":
		GameState.equipped_weapon = "none" if GameState.equipped_weapon == "wood_bow" else "wood_bow"
		GameState.save()
	elif GameState.GEAR.get(id, {}).get("slot") == _equip_slot and GameState.toggle_gear(id):
		if hero:
			hero.refresh_gear()
	_refresh()


func _items_page() -> void:
	var lines := [
		["道具", "捕捉球 ×%d" % GameState.available_balls(), "投空会飞回，命中才消耗。"],
		["补给", "潮露果 ×%d" % GameState.dewfruit, "按 %s 回复 %d 生命 · 每次出港或挑战限用 1 个" % [
			InputConfig.primary_text("heal"), GameState.FRUIT_HEAL]],
		["武器", "木弓", "远程普攻 18 点，战技为箭雨。"]
	]
	for id in GameState.GEAR:
		var gear: Dictionary = GameState.GEAR[id]
		var slot: String = {"helmet": "头盔", "chest": "胸甲", "legs": "护腿"}[gear.slot]
		var state := "已拥有" if id in GameState.owned_gear else "未获得"
		if GameState.worn_gear.get(gear.slot) == id:
			state = "穿戴中"
		lines.append([slot, gear.name, gear.effect + "    ·    " + state, id])
	for i in lines.size():
		var row := UI.card(_body, Rect2(0, i * 26, 572, 24))
		UI.label(row, Rect2(14, 0, 62, 24), lines[i][0], 11, UI.SEA)
		if lines[i].size() > 3 and lines[i][3] in GameState.REEF_SET:
			UI.icon(row, Rect2(62, 1, 22, 22), Art.equipment_icon(lines[i][3]))
		UI.label(row, Rect2(93, 0, 152, 24), lines[i][1], 12)
		UI.label(row, Rect2(250, 0, 312, 24), lines[i][2], 11, UI.MUTED)
	var x := 0
	for family in GameState.REEF_RECIPE:
		var material: Dictionary = GameState.REEF_RECIPE[family]
		var row := UI.card(_body, Rect2(x, lines.size() * 26 + 2, 283, 32))
		UI.label(row, Rect2(14, 0, 46, 32), "材料", 11, UI.SEA)
		UI.icon(row, Rect2(61, 4, 24, 24), Art.portrait(family))
		UI.label(row, Rect2(93, 0, 110, 32), "%s ×%d" % [material.name, GameState.material_count(family)], 12)
		UI.label(row, Rect2(183, 0, 90, 32), "%s · %s" % [material.area, PetData.get_family(family).name],
			10, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		x += 289
	_hint.text = "野外击败对应精灵可获得材料，集齐后到铁砧铺打造潮鳞甲。潮露果可在药草堂购买或在家种植。"


func _dex_page() -> void:
	var count := 0
	var families := PetData.families()
	for i in families.size():
		var family: Dictionary = families[i]
		var found := GameState.pokedex.has(family.id)
		if found:
			count += 1
		var row := UI.card(_body, Rect2(0, i * 28, 572, 26))
		var line: Array[String] = []
		for form in family.forms:
			line.append(form.name)
		for j in family.forms.size():
			_portrait(row, {"family_id": family.id, "form_id": family.forms[j].id}, Rect2(6 + 29 * j, 1, 24, 24))
		UI.label(row, Rect2(100, 0, 58, 26), "已结识" if found else "未捕捉", 10, UI.SEA if found else UI.MUTED)
		UI.label(row, Rect2(155, 0, 24, 26), PetData.ELEMENT_NAMES.get(family.element, ""), 11, UI.GOLD)
		UI.label(row, Rect2(185, 0, 270, 26), "  →  ".join(line), 11)
		var area: String = GameState.REEF_RECIPE.get(family.id, {}).get("area", HABITATS.get(family.id, ""))
		UI.label(row, Rect2(455, 0, 100, 26), area, 11, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.label(_body, Rect2(0, 196, 572, 24), "已结识 %d / %d 族    ·    水 → 火 → 草 → 岩 → 水    克制 ×1.5，逆向 ×0.67" % [
		count, families.size()
	], 12, UI.SEA)
	_hint.text = "%s 标记后伙伴会留血，%s 朝鼠标投球。湿润让捕捉率额外增加 10 个百分点。" % [
		InputConfig.primary_text("mark"), InputConfig.primary_text("catch")
	]
