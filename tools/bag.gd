extends CanvasLayer
## 左侧角色和穿戴常驻。右侧按 ID 索引物品，精灵则按背包槽号区分同族个体。

const UI := preload("res://tools/harbor_ui.gd")
const Art := preload("res://tools/tide_art.gd")
const Style := preload("res://tools/bag_style.gd")
const Items := preload("res://tools/bag_inventory.gd")
const SkillPage := preload("res://tools/bag_skills.gd")
const Growth := preload("res://tools/player_skills.gd")
enum Page { PETS, EQUIPMENT, ITEMS, DEX, ALL, SKILLS }
const TABS := {Page.ALL: "全部", Page.EQUIPMENT: "装备", Page.ITEMS: "道具", Page.PETS: "精灵", Page.DEX: "图鉴"}
const HABITATS := {
	"watercat": "平原、森林、丛林", "emberfox": "平原、沙漠", "grass": "平原、森林、丛林", "rock": "平原、沙漠", "treant": "森林、丛林"
}

var _panel: Panel
var _body: Control
var _profile: Control
var _hint: Label
var _money: Label
var _balls: Label
var _count: Label
var _skills: Button
var _skill_icon: TextureRect
var _section: Label
var _tree_page: SkillPage
var _back_tab: int = Page.ALL
var _tabs := {}
var _cur: int = Page.ALL
var _selected := 0
var _pending_release := -1
var _confirm_until := 0
var _equip_slot := "weapon"
var _item := ""
var _empty_slot := ""
var _cells := {}
var _equip_button: Button
var _hp_text: Label
var _tide_text: Label
var _dex_index := 0


func _ready() -> void:
	_item = GameState.equipped_weapon
	_panel = UI.modal(self, Vector2(624, 344))
	_panel.add_theme_stylebox_override("panel", Style.box(Style.INK, Color("d69955"), 5))
	UI.rect(_panel, Rect2(4, 3, 616, 1), Color("754423"))
	UI.rect(_panel, Rect2(4, 340, 616, 1), Color("754423"))
	Style.icon(_panel, Rect2(12, 7, 30, 30), "bag")
	Style.label(_panel, Rect2(48, 5, 90, 32), "冒险行囊", 19, Style.GOLD)
	Style.frame(_panel, Rect2(148, 10, 93, 23), Style.DARK)
	Style.icon(_panel, Rect2(153, 12, 21, 18), "coin")
	_money = Style.label(_panel, Rect2(178, 10, 58, 22), "", 12, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	Style.frame(_panel, Rect2(247, 10, 55, 23), Style.DARK)
	Style.icon(_panel, Rect2(251, 12, 19, 18), "ball")
	_balls = Style.label(_panel, Rect2(269, 10, 30, 22), "", 11, Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_section = Style.label(_panel, Rect2(319, 6, 68, 30), "物品栏", 15, Style.TEXT)
	_count = Style.label(_panel, Rect2(390, 7, 82, 28), "", 11, Style.MUTED)
	_skills = Style.button(_panel, Rect2(475, 7, 93, 28), "     技能", _toggle_skills, true, 12)
	_skill_icon = Style.icon(_skills, Rect2(5, 3, 21, 22), "skills")
	var close := Style.button(_panel, Rect2(580, 7, 32, 28), "×", _escape, false, 20)
	close.add_theme_stylebox_override("normal", Style.box(Color("9d392a"), Color("f3a464")))
	close.add_theme_color_override("font_color", Style.TEXT)
	var profile_frame := Style.frame(_panel, Rect2(10, 41, 292, 273))
	_profile = Control.new()
	_profile.size = profile_frame.size
	profile_frame.add_child(_profile)
	Style.frame(_panel, Rect2(310, 41, 304, 273))
	var column := 0
	for page in TABS:
		var area := Rect2(319 + column * 58, 49, 54, 25)
		_tabs[page] = Style.button(_panel, area, TABS[page], _on_tab.bind(page))
		column += 1
	_body = Control.new()
	_body.position = Vector2(319, 81)
	_body.size = Vector2(286, 225)
	_panel.add_child(_body)
	_hint = Style.label(_panel, Rect2(14, 315, 596, 24), "", 11, Style.MUTED, HORIZONTAL_ALIGNMENT_CENTER)


func _input(event: InputEvent) -> void:
	if PauseMenu.is_open() or Lan.typing():
		return
	if InputConfig.pressed_event(event, "bag"):
		if _panel.visible:
			_escape()
		elif GameState.open_panel(self):
			_selected = maxi(GameState.pet_index, 0)
			_empty_slot = ""
			if Lan.in_field():
				_cur = Page.EQUIPMENT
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
	if _cur == Page.SKILLS:
		_cur = _back_tab
	GameState.close_panel(self)


func _process(_delta: float) -> void:
	if _panel.visible and Lan.in_field():
		# 联机换装时战斗仍在进行，只刷新状态文字，避免重建按钮打断点击。
		var hero := get_parent().get_node_or_null("Player")
		if hero and is_instance_valid(_hp_text):
			_hp_text.text = "%d / %d" % [ceili(hero.hp), ceili(hero.max_hp)]
			_tide_text.text = "%d / 100" % int(hero.tide)
			_money.text = str(GameState.gold)
			_balls.text = str(GameState.available_balls())
	if _pending_release >= 0 and Time.get_ticks_msec() >= _confirm_until:
		_pending_release = -1
		_refresh()


func _toggle_skills() -> void:
	if _cur == Page.SKILLS:
		_on_tab(_back_tab)
	else:
		_back_tab = _cur
		_on_tab(Page.SKILLS)


func _on_tab(i: int) -> void:
	_empty_slot = ""
	_cur = i
	_pending_release = -1
	_refresh()


func _pick(i: int) -> void:
	_selected = i
	_pending_release = -1
	_refresh()


func _try_switch(i: int) -> void:
	if Lan.in_field() or i < 0 or i >= GameState.caught.size():
		return
	GameState.select_pet(i)
	_cur = Page.PETS
	_pick(i)


func _toggle_active() -> void:
	if Lan.in_field():
		return
	if _selected == GameState.pet_index:
		GameState.select_pet(-1)
	else:
		GameState.select_pet(_selected)
	_pending_release = -1
	_refresh()


func _on_release_pressed() -> void:
	if Lan.in_field() or _selected == GameState.pet_index or _selected >= GameState.caught.size():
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
	UI.clear(_profile)
	_cells.clear()
	_equip_button = null
	_money.text = str(GameState.gold)
	_balls.text = str(GameState.available_balls())
	_tree_page = null
	var skills_open := _cur == Page.SKILLS
	_body.position.y = 49 if skills_open else 81
	_body.size.y = 257 if skills_open else 225
	for page in _tabs:
		_tabs[page].visible = not skills_open
		Style.style_button(_tabs[page], _cur == page)
	_update_header()
	match _cur:
		Page.PETS:
			_pet_page()
		Page.DEX:
			_dex_page()
		Page.SKILLS:
			_tree_page = SkillPage.new()
			_body.add_child(_tree_page)
			_tree_page.changed.connect(_skills_updated)
			_tree_page.hint.connect(_hint.set_text)
			_tree_page.setup(get_parent().get_node_or_null("Player"))
		_:
			_items_page()
	_character_page()
	if Lan.in_field() and _cur in [Page.EQUIPMENT, Page.ALL]:
		_hint.text = "联机换装不会暂停战斗。穿脱装备立即生效，生命按当前比例保留。"


func _update_header() -> void:
	var points := GameState.player_skills.points
	var open := _cur == Page.SKILLS
	_section.text = "技能树" if open else "物品栏"
	_count.text = "可用 %d 点" % points if open else "精灵  %d / %d" % [GameState.bag_count(), GameState.BAG_LIMIT]
	_count.add_theme_color_override("font_color", Style.GOLD if open else Style.MUTED)
	_skills.text = "      回行囊" if open else "     技能"
	if not open and points > 0:
		_skills.text = "      技能 %d点" % points
	_skill_icon.texture = Style.texture("bag" if open else "skills")
	Style.style_button(_skills, points > 0 and not open)


func _skills_updated() -> void:
	_update_header()
	UI.clear(_profile)
	_character_page()


func _character_page() -> void:
	var hero := get_parent().get_node_or_null("Player")
	var bow := GameState.equipped_weapon == "wood_bow"
	var title := Lan.nickname if Lan.active else "鲸阙皇城旅人"
	Style.icon(_profile, Rect2(10, 6, 21, 21), "compass")
	var progress := GameState.player_skills
	Style.label(_profile, Rect2(36, 3, 56, 27), "Lv.%d" % progress.level, 15, Style.GOLD)
	Style.label(_profile, Rect2(89, 3, 104, 27), title, 12, Style.TEXT)
	var weapon: Dictionary = GameState.WEAPONS.get(GameState.equipped_weapon, {"name": "徒手", "skill": "回旋斩"})
	Style.label(_profile, Rect2(185, 3, 95, 27), "%s · %s" % [weapon.name, weapon.skill], 11, Style.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	Style.frame(_profile, Rect2(7, 32, 278, 117), Style.DARK)
	UI.icon(_profile, Rect2(8, 33, 276, 115), Art.equipment_icon("vista"))
	var partner := GameState.pet_inst
	# 有伙伴时给同屏立绘留出持械空间，换装仍固定在同一个脚点。
	var portrait := Rect2(72 if partner.is_empty() else 59, 30, 144, 112)
	var layer := Art.Traveler.LANCE if GameState.equipped_weapon == "twin_lance" else Art.Traveler.UNARMED
	UI.icon(_profile, portrait, Art.hero_frame(1, Art.Stride.STILL, layer))
	var pose := preload("res://tools/combat/weapon_pose.gd").new()
	pose.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pose.scale = Vector2.ONE * portrait.size.y / float(Art.Traveler.SIZE.y)
	pose.position = portrait.position + Art.Traveler.ORIGIN * pose.scale
	_profile.add_child(pose)
	pose.carry(GameState.equipped_weapon, 1, Art.Stride.STILL)
	if not partner.is_empty():
		_portrait(_profile, partner, Rect2(170, 98, 49, 42))
	for i in 6:
		var key: String = ["helmet", "chest", "legs", "weapon", "accessory", "partner"][i]
		var area := Rect2(13 if i < 3 else 246, 37 + (i % 3) * 37, 33, 33)
		if key == "partner":
			var pet_slot := Style.slot(_profile, area, _on_tab.bind(Page.PETS), _cur == Page.PETS)
			if partner.is_empty():
				Style.label(pet_slot, Rect2(0, 0, 33, 33), "精灵", 10, Style.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
			else:
				_portrait(pet_slot, partner, Rect2(3, 3, 27, 27))
			continue
		var worn := Items.worn(key)
		var focus := _cur in [Page.ALL, Page.EQUIPMENT] and (_empty_slot == key or Items.slot(_item) == key)
		var slot := Style.slot(_profile, area, _pick_equip.bind(key), focus, not worn.is_empty())
		if worn.is_empty():
			Style.label(slot, Rect2(0, 0, 33, 33), Items.SLOTS[key], 10, Style.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			Style.icon(slot, Rect2(3, 3, 27, 27), worn)
	if hero:
		var attack: float = (18.0 if bow else hero.atk) * hero.damage_scale()
		var stats := [
			["生命", "%d / %d" % [ceili(hero.hp), ceili(hero.max_hp)]],
			["攻击", str(roundi(attack)) if is_equal_approx(attack, roundf(attack)) else String.num(attack, 1)],
			["防御", str(GameState.player_defense())], ["移速", str(int(hero.speed))],
			["潮汐", "%d / 100" % int(hero.tide)], ["潮鳞套装", "%d / 3" % GameState.reef_count()]
		]
		for i in stats.size():
			var field := Style.frame(_profile, Rect2(8 + (i % 2) * 140, 155 + floori(i / 2.0) * 26, 136, 23), Style.DARK)
			Style.label(field, Rect2(7, 1, 50, 21), stats[i][0], 11, Style.GOLD)
			var value := Style.label(field, Rect2(54, 1, 74, 21), stats[i][1], 12, Style.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
			if i == 0:
				_hp_text = value
			elif i == 4:
				_tide_text = value
	var need := Growth.needed(progress.level)
	var fraction := float(progress.xp) / need if need > 0 else 1.0
	Style.label(_profile, Rect2(10, 235, 69, 27), "玩家经验", 11, Style.GOLD)
	Style.frame(_profile, Rect2(67, 238, 216, 20), Style.INK, Style.EDGE)
	var span := floorf(210 * fraction)
	UI.rect(_profile, Rect2(70, 241, span, 14), Color("b76d23"))
	UI.rect(_profile, Rect2(70, 241, span, 6), Color("edaa3c"))
	var amount := "%d / %d" % [progress.xp, need] if need > 0 else "已满级"
	Style.label(_profile, Rect2(70, 236, 210, 23), amount, 11, Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER)


func _pick_equip(key: String) -> void:
	_cur = Page.EQUIPMENT
	_equip_slot = key
	_item = Items.worn(key)
	if _item.is_empty():
		for id in Items.owned(Items.equipment()):
			if Items.slot(id) == key:
				_item = id
				break
	_empty_slot = key if _item.is_empty() else ""
	_pending_release = -1
	_refresh()


func _select_item(id: String) -> void:
	_empty_slot = ""
	_item = id
	_equip_slot = Items.slot(id)
	_refresh()


func _do_equip(id := "wood_armor") -> void:
	var hero := get_parent().get_node_or_null("Player")
	var saved := false
	if _equip_slot == "weapon":
		saved = GameState.toggle_weapon(id)
	elif id in GameState.CHARMS and _equip_slot == "accessory":
		saved = GameState.equip_charm("" if GameState.equipped_charm == id else id)
	elif id in GameState.GEAR and Items.slot(id) == _equip_slot:
		saved = GameState.toggle_gear(id)
		if saved and hero:
			hero.refresh_gear()
	if saved:
		Lan.sync_equipment()
	_item = id
	_refresh()
	if not saved:
		_hint.text = "未能保存穿戴变更，已保留原有装备。"


func _items_page() -> void:
	var ids := Items.equipment() if _cur != Page.ITEMS else []
	if _cur != Page.EQUIPMENT:
		ids.append_array(Items.SUPPLIES)
	ids = Items.owned(ids)
	if _item not in ids:
		_item = "" if ids.is_empty() or not _empty_slot.is_empty() else ids[0]
	_equip_slot = Items.slot(_item)
	for i in 15:
		var area := Rect2(i % 5 * 58, floori(i / 5.0) * 51, 54, 47)
		if i >= ids.size():
			Style.frame(_body, area, Color("49281d"), Color("744126"))
			continue
		var id: String = ids[i]
		var count := Items.count(id)
		var worn := Items.worn(Items.slot(id)) == id
		var b := Style.slot(_body, area, _select_item.bind(id), _item == id, worn)
		_cells[id] = b
		Style.icon(b, Rect2(8, 4, 38, 38), id)
		if id in Items.SUPPLIES:
			Style.label(b, Rect2(3, 29, 47, 16), str(count), 11, Style.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		elif worn:
			Style.label(b, Rect2(3, 27, 48, 18), "已装备", 10, Style.SEA, HORIZONTAL_ALIGNMENT_RIGHT)
	if _item.is_empty():
		var msg := "暂时没有道具或材料" if _empty_slot.is_empty() else "没有可穿戴的%s" % Items.SLOTS[_empty_slot]
		var empty := Style.frame(_body, Rect2(0, 155, 286, 70), Style.DARK)
		Style.label(empty, Rect2(5, 3, 276, 64), msg, 13, Style.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		_hint.text = "前往鲸阙皇城的商店补给，或出城探索收集材料。"
	else:
		_item_details()


func _item_details() -> void:
	var detail := Style.frame(_body, Rect2(0, 155, 286, 70), Style.DARK)
	Style.label(detail, Rect2(9, 4, 194, 21), Items.title(_item), 13, Style.GOLD)
	Style.label(detail, Rect2(9, 25, 195, 19), Items.effect(_item), 11)
	Style.label(detail, Rect2(9, 45, 267, 19), Items.source(_item), 10, Style.MUTED)
	if _item in Items.SUPPLIES:
		Style.label(detail, Rect2(184, 6, 91, 20), "持有  ×%d" % Items.count(_item), 11, Style.SEA, HORIZONTAL_ALIGNMENT_RIGHT)
		_hint.text = "击败灯水母和沙蟹可获得专属材料。潮露果可以在药草堂购买或在家种植。"
		return
	var worn := Items.worn(_equip_slot) == _item
	var action := "卸下" if worn else "装备"
	_equip_button = Style.button(detail, Rect2(207, 10, 70, 30), action, _do_equip.bind(_item), not worn)
	if _equip_slot == "weapon":
		_hint.text = "长枪突刺、木弓远射、短剑挥砍。按 %s 施放对应战技。" % InputConfig.primary_text("skill")
	elif _equip_slot == "accessory":
		_hint.text = "竞技场首次通关可解锁饰品配方。前往鲸阙皇城的铁砧铺打造，每次只能佩戴一件。"
	elif _item == "reef_mail":
		_hint.text = "河流的灯水母掉落凝珠，沙滩的沙蟹掉落甲片。集齐后可在铁砧铺打造潮鳞甲。"
	else:
		_hint.text = "点击左侧穿戴槽或右侧物品查看详情。集齐潮鳞三件套，完美闪避时恢复 5 点生命。"


func _portrait(parent: Node, inst: Dictionary, area: Rect2) -> void:
	UI.icon(parent, area, Art.portrait(inst.family_id, PetData.form_index(inst)))


func _pet_page() -> void:
	_selected = clampi(_selected, 0, maxi(GameState.caught.size() - 1, 0))
	for i in GameState.BAG_LIMIT:
		var area := Rect2(i * 48, 0, 45, 45)
		if i >= GameState.caught.size():
			var empty := Style.frame(_body, area, Style.DARK, Color("774326"))
			Style.label(empty, Rect2(0, 0, 45, 45), str(i + 1), 12, Color("987354"), HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var b := Style.slot(_body, area, _pick.bind(i), _selected == i, GameState.pet_index == i)
		_cells[i] = b
		_portrait(b, GameState.caught[i], Rect2(5, 4, 36, 35))
		Style.label(b, Rect2(4, 26, 37, 17), str(i + 1), 10)
		if GameState.pet_index == i:
			Style.label(b, Rect2(4, 26, 37, 17), "★", 11, Style.SEA, HORIZONTAL_ALIGNMENT_RIGHT)
	if GameState.caught.is_empty():
		Style.label(_body, Rect2(0, 97, 286, 25), "还没有同行的精灵", 15, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		Style.label(_body, Rect2(0, 130, 286, 24), "去野外捕捉，或在东坊精灵仓库取回伙伴。", 12, Style.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		_hint.text = "南穿朱雀门，过望潮桥出城，也可从皇城指南直达旷野。"
		return
	var selected: Dictionary = GameState.caught[_selected]
	_pet_details(selected)
	if Lan.in_field():
		_hint.text = "组队探索中可以换装。请回皇城后调整出战伙伴或放生精灵。"
	elif _pending_release >= 0:
		_hint.text = "再次点击确认放生「%s」 · 3 秒后取消" % selected.form_name
	elif selected.family_id == "jelly":
		_hint.text = "%s 切换指令   ·   跟随治疗队友，进攻保护主人，驻守定点治疗   ·   涨潮发动鲸灯群疗" % InputConfig.primary_text("pet_cmd")
	elif selected.family_id == "sandcrab":
		_hint.text = "%s 切换指令   ·   进攻潜沙突袭，驻守原地伏击   ·   涨潮发动沙暴，束缚并破甲" % InputConfig.primary_text("pet_cmd")
	else:
		_hint.text = "1–6 快速出战  ·  ★ 当前伙伴  ·  满员后新精灵会送到东坊精灵仓库"


func _pet_details(inst: Dictionary) -> void:
	var detail := Style.frame(_body, Rect2(0, 51, 286, 140), Style.DARK)
	var combat := PetData.get_combat(inst.family_id)
	var element: String = PetData.ELEMENT_NAMES.get(PetData.element(inst.family_id), "")
	Style.label(detail, Rect2(9, 3, 159, 22), "%s   Lv.%d" % [inst.form_name, inst.level], 14, Style.GOLD)
	Style.label(detail, Rect2(140, 3, 136, 22), element + "  ·  " + str(combat.get("role", "游击")), 11, Style.SEA, HORIZONTAL_ALIGNMENT_RIGHT)
	var xp := int(inst.get("exp", 0))
	var need := GameState.exp_need(inst)
	var next := PetData.next_evolution(inst)
	var stage := "最终形态" if next.is_empty() else "Lv.%d 进化为%s" % [next.level, next.name]
	Style.label(detail, Rect2(9, 26, 134, 18), "经验  %d / %d" % [xp, need], 10, Style.TEXT)
	Style.label(detail, Rect2(127, 26, 149, 18), stage, 10, Style.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.rect(detail, Rect2(10, 46, 266, 4), Color("100d12"))
	UI.rect(detail, Rect2(10, 46, 266 * clampf(float(xp) / need, 0.0, 1.0), 4), Style.SEA)
	var form := PetData.get_form(inst.family_id, PetData.form_index(inst))
	var base := PetData.calc_stats(form, int(inst.level), {})
	var keys := ["hp", "atk", "def", "spd"]
	for i in keys.size():
		var value := int(inst.stats.get(keys[i], 0))
		var change := value - int(base.get(keys[i], value))
		var correction := "  (%+d)" % change if change != 0 else ""
		var area := Rect2(10 + (i % 2) * 137, 54 + floori(i / 2.0) * 20, 130, 20)
		Style.label(detail, area, "%s  %d%s" % [["生命", "攻击", "防御", "速度"][i], value, correction], 11)
	var skills: Array[String] = []
	for id in combat.get("skills", []):
		skills.append(str(SkillData.get_skill(id).get("name", id)))
	Style.label(detail, Rect2(10, 94, 267, 21), "招式   " + ("近身游击" if skills.is_empty() else " / ".join(skills)), 11, Style.SEA)
	Style.label(detail, Rect2(10, 115, 267, 20), "性格   %s   ·   括号内为性格修正" % inst.nature_name, 10, Style.MUTED)
	var active := GameState.pet_index == _selected
	var deploy := Style.button(_body, Rect2(0, 197, 140, 28), "卸下" if active else "出战", _toggle_active, true)
	deploy.disabled = Lan.in_field()
	var release := Style.button(_body, Rect2(146, 197, 140, 28), "确认放生" if _pending_release >= 0 else "放生", _on_release_pressed)
	release.disabled = active or Lan.in_field()
	if _pending_release >= 0:
		release.add_theme_color_override("font_color", Style.CORAL)


func _pick_family(i: int) -> void:
	_dex_index = i
	_refresh()


func _dex_page() -> void:
	var families := PetData.families()
	for i in families.size():
		var f: Dictionary = families[i]
		var found := GameState.pokedex.has(f.id)
		var row := Style.slot(_body, Rect2(0, i * 24, 286, 22), _pick_family.bind(i), _dex_index == i)
		_cells[i] = row
		UI.icon(row, Rect2(5, 1, 23, 20), Art.portrait(f.id))
		Style.label(row, Rect2(32, 0, 64, 22), f.name, 11)
		Style.label(row, Rect2(95, 0, 24, 22), PetData.ELEMENT_NAMES.get(f.element, ""), 10, Style.GOLD)
		var area: String = GameState.REEF_RECIPE.get(f.id, {}).get("area", HABITATS.get(f.id, ""))
		Style.label(row, Rect2(125, 0, 89, 22), area, 10)
		Style.label(row, Rect2(202, 0, 76, 22), "已结识" if found else "未捕捉", 10, Style.SEA if found else Style.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	var family: Dictionary = families[_dex_index]
	var form_line := Style.frame(_body, Rect2(0, 172, 286, 53), Style.DARK)
	for j in family.forms.size():
		var x: int = 4 + 96 * j
		UI.icon(form_line, Rect2(x + 23, 3, 35, 27), Art.portrait(family.id, j))
		Style.label(form_line, Rect2(x, 30, 86, 20), family.forms[j].name, 11, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		if j < 2:
			Style.label(form_line, Rect2(x + 83, 0, 12, 53), "→", 11, Style.MUTED)
	_hint.text = "已结识 %d / %d 族    ·    水 → 火 → 草 → 岩 → 水    克制 ×1.5，逆向 ×0.67" % [GameState.dex_count(), families.size()]
