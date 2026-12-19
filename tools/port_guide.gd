extends CanvasLayer
## 城门、商店和快捷入口使用主城同一套交互。

const Capital := preload("res://tools/capital.gd")
const Clock := preload("res://tools/sky_clock.gd")
const Landscape := preload("res://tools/sky_landscape.gd")
const UI := preload("res://tools/harbor_ui.gd")
const Rules := preload("res://tools/combat/trial_rules.gd")
const Art := preload("res://tools/tide_art.gd")
const Duel := preload("res://tools/duel/hall.gd")
const DESTINATIONS := [
	["wild", "出城 · 旷野", "望潮桥南通往旷野", "河流 · 灯水母  沙滩 · 沙蟹"],
	["notice", "告示坊", "探索与追猎规则"],
	["home", "安澜居", "三种宅院与农田", "按 B 建造，按 1 换样式"],
	["herb", "药草堂", "购买潮露果"],
	["pc", "精灵仓库", "花园寄养与取回"],
	["shop", "潮汐商店", "捕捉球、木甲、潮鳞冠与靴"]
]

var _panel: Panel
var _items: Control
var _page := ""
var _from_guide := false
var _busy := false


func _ready() -> void:
	_panel = UI.modal(self, Vector2(578, 282))
	_items = Control.new()
	_panel.add_child(_items)


func open(page: String, from_guide := false, notice := "") -> void:
	if Lan.active and page == "arena":
		_close()
		get_parent().call("_do_action", "arena", {})
		return
	if not _panel.visible and not GameState.open_panel(self):
		return
	_panel.show()
	_page = page
	_from_guide = from_guide
	UI.clear(_items)
	var name_text := "鲸阙皇城"
	match page:
		"sky":
			name_text = "鲸阙皇城 · 天时"
			_forecast()
		"map":
			name_text = "鲸阙皇城 · 舆图"
			_city_map()
		"arena":
			name_text = "涨潮竞技场"
			_trial()
			UI.button(_items,Rect2(127,11,90,25),"精灵对战",_duel,true,11)
		"smith", "charms":
			name_text = "铁砧铺"
			UI.button(_items, Rect2(92, 11, 82, 25), "潮鳞甲", open.bind("smith", from_guide), page == "smith", 11)
			UI.button(_items, Rect2(180, 11, 72, 25), "饰品", open.bind("charms", from_guide), page == "charms", 11)
			if page == "smith":
				_mail_recipe(notice)
			else:
				_charms(notice)
		"herb":
			name_text = "药草堂"
			_clinic(notice)
		_:
			_destinations()
	UI.label(_items, Rect2(16, 10, 250, 27), name_text, 16)
	UI.label(_items, Rect2(226, 12, 239, 23), "能量币 %d    潮露果 %d" % [
		GameState.gold, GameState.dewfruit], 11, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.button(_items, Rect2(478, 11, 84, 25), "返回  Esc" if _from_guide else "关闭  Esc", _escape, false, 11)


func _city_map() -> void:
	var map := TextureRect.new()
	map.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map.texture = Capital.chart()
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.position = Vector2(16, 46)
	map.size = Vector2(333, 222)
	_items.add_child(map)
	var scale_xy := map.size / Capital.SIZE
	var park := UI.label(map,Rect2(Capital.NORTH*scale_xy+Vector2(28,-8),Vector2(85,18)),"精灵花园",11,UI.SEA)
	park.add_theme_constant_override("outline_size",3)
	park.add_theme_color_override("font_outline_color",UI.INK)
	var player := get_parent().get_node("Player") as Node2D
	var bridge := UI.label(map, Rect2(Capital.BRIDGE_CENTER*scale_xy+Vector2(16,-10),
		Vector2(66,20)), "望潮桥", 12, UI.GOLD)
	bridge.add_theme_constant_override("outline_size",3)
	bridge.add_theme_color_override("font_outline_color",UI.INK)
	var dot := UI.label(map, Rect2((player.position + Capital.FEET) * scale_xy - Vector2(9, 9),
		Vector2(18, 18)), "◆", 13, UI.SEA, HORIZONTAL_ALIGNMENT_CENTER)
	dot.add_theme_constant_override("outline_size", 3)
	dot.add_theme_color_override("font_outline_color", UI.INK)
	UI.label(_items, Rect2(363, 46, 198, 20), "◆ 你的位置    ·    上北下南", 11, UI.SEA)
	var lines := [
		["御道", "承天殿后 · 精灵花园与告示", "南穿朱雀门，过望潮桥出城"],
		["西市", "药草堂    潮汐商店", "告示坊    铁砧铺"],
		["东坊", "精灵仓库    进化祭坛", "安澜居        演武场"]
	]
	for i in lines.size():
		var y := 70 + i * 55
		UI.label(_items, Rect2(363, y, 195, 17), lines[i][0], 11, UI.GOLD)
		UI.label(_items, Rect2(363, y + 16, 199, 36), lines[i][1] + "\n" + lines[i][2], 11)
	UI.label(_items, Rect2(363, 241, 199, 26), "望潮桥南端按 %s 前往旷野" % InputConfig.primary_text("interact"), 11, UI.GOLD)


func _destinations() -> void:
	UI.button(_items, Rect2(101, 11, 82, 25), "查看舆图", open.bind("map", true), true, 11)
	var sky := UI.button(_items, Rect2(191, 11, 82, 25), "天时", open.bind("sky", true), true, 11)
	sky.disabled = Lan.active
	if Lan.active:
		sky.text = "房主授时"
	var arena := UI.button(_items, Rect2(16, 49, 186, 99), "", open.bind("arena", true), true)
	var art := TextureRect.new()
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.texture = Art.whale()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = Vector2(6, 10)
	art.size = Vector2(81, 77)
	arena.add_child(art)
	UI.label(arena,Rect2(86,13,96,23),"涨潮竞技场",14,UI.SEA,HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(arena,Rect2(85,39,98,20),"五波挑战",11,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(arena,Rect2(82,62,103,20),"按 1 选择难度",10,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	var duel := UI.button(_items,Rect2(16,156,186,77),"",_duel,true)
	duel.name = "DuelEntry"
	duel.disabled = Lan.active
	UI.icon(duel,Rect2(8,18,41,41),Art.portrait("emberfox"))
	UI.label(duel,Rect2(55,7,124,23),"精灵对战",15,UI.GOLD)
	UI.label(duel,Rect2(55,30,125,19),"1v1  ·  2v2 回合制",11,UI.TEXT)
	UI.label(duel,Rect2(55,49,124,18),"离房后开放" if Lan.active else "按 2 进入选阵",10,UI.SEA)
	for i in DESTINATIONS.size():
		var data: Array = DESTINATIONS[i]
		var at := Vector2(213 + (i % 2) * 179, 49 + floori(i / 2.0) * 64)
		var b := UI.button(_items, Rect2(at, Vector2(170, 56)), "", _visit.bind(data[0]))
		var badge: Texture2D
		match data[0]:
			"wild": badge = Art.portrait("jelly")
			"notice": badge = Art.home_icon("tree")
			"home": badge = Art.harbor_icon("house")
			"herb": badge = Art.harbor_icon("fruit")
			"pc": badge = Art.portrait("watercat")
			"shop": badge = Art.harbor_icon("bag")
		UI.icon(b,Rect2(6,11,29,32),badge)
		if data.size() > 3:
			UI.label(b, Rect2(38, 2, 129, 19), data[1], 13)
			UI.label(b, Rect2(38, 21, 129, 15), data[2], 10, UI.MUTED)
			UI.label(b, Rect2(38, 36, 129, 16), data[3], 10, UI.SEA)
		else:
			UI.label(b, Rect2(38, 6, 129, 22), data[1], 13)
			UI.label(b, Rect2(38, 28, 129, 20), data[2], 10, UI.MUTED)
	var growing := 0
	var ripe := 0
	for plot in GameState.home_buildings:
		if plot.get("crop") == "growing":
			growing += 1
		elif plot.get("crop") == "ripe":
			ripe += 1
	var tip := "按 %s 整理行囊，选择一只伙伴出战。" % InputConfig.primary_text("bag")
	if not GameState.pet_inst.is_empty():
		tip = "出战   %s   Lv.%d" % [GameState.pet_inst.form_name, GameState.pet_inst.level]
	if growing + ripe > 0:
		tip += "     ·     农田   %d 块生长中，%d 块可收获" % [growing, ripe]
	UI.label(_items,Rect2(16,241,272,26),tip,10,UI.MUTED).clip_text=true
	UI.button(_items,Rect2(293,241,118,28),"精灵花园",_visit.bind("garden"),true,11)
	UI.button(_items, Rect2(418, 241, 144, 28), "铁砧铺 · 潮鳞甲与饰品", open.bind("smith", true), false, 11)


func _forecast() -> void:
	var at := GameState.sky.minutes
	var status := "此刻    %s   %s   ·   %s" % [
		Clock.time_text(at), Clock.PERIODS[Clock.period(at)], Clock.NAMES[Clock.weather(at)]]
	UI.label(_items, Rect2(17, 43, 280, 23), status, 12, UI.GOLD)
	UI.label(_items, Rect2(294, 43, 266, 23), "一昼夜约 %d 分钟    ·    选择时辰休息" % Clock.DAY_MINUTES,
		11, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in Clock.HOURS.size():
		var when := GameState.sky.next_hour(Clock.HOURS[i])
		var day := "明日" if fposmod(when, Clock.DAY) <= fposmod(at, Clock.DAY) else "今日"
		var card := UI.card(_items, Rect2(16 + i * 139, 73, 129, 161))
		var art := Landscape.new()
		art.at = when
		art.position = Vector2(6, 6)
		art.size = Vector2(116, 70)
		card.add_child(art)
		UI.label(card, Rect2(7, 79, 115, 19), "%s  %s" % [day, Clock.time_text(when)],
			12, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		UI.label(card, Rect2(7, 98, 115, 19), Clock.NAMES[Clock.weather(when)],
			11, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		UI.button(card, Rect2(7, 123, 115, 30), "%d  等到%s" % [i + 1, Clock.PERIODS[i]], _rest.bind(i), true, 11)
	UI.label(_items, Rect2(16, 241, 546, 26), "按 1–4 或点击按钮休息。休息不消耗能量币，也不会加快农田生长。",
		11, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)


func _rest(index: int) -> void:
	if _page != "sky" or Lan.active:
		return
	GameState.sky.local_minutes = GameState.sky.next_hour(Clock.HOURS[index])
	_close()
	GameState.save()


func _duel() -> void:
	if Lan.active or not _panel.visible: return
	var page := _page
	var parent := _from_guide
	_close()
	var hall := Duel.new()
	hall.name = "DuelHall"
	get_parent().add_child(hall)
	hall.closed.connect(open.bind(page,parent))
	if not hall.open():
		hall.queue_free()
		open(page,parent)


func _visit(action: String) -> void:
	if action == "herb":
		open(action, true)
		return
	var city := get_parent()
	_close()
	city.call("_do_action", action, {})


func _trial() -> void:
	for i in Rules.MODES.size():
		var mode: Dictionary = Rules.MODES[i]
		var prev: Dictionary = GameState.trial_records.get(mode.id, {})
		var b := UI.button(_items, Rect2(16 + 184 * i, 49, 178, 164), "", _enter.bind(i))
		var color: Color = [UI.SEA, UI.GOLD, UI.CORAL][i]
		UI.label(b, Rect2(13, 9, 152, 27), "%d   %s" % [i + 1, mode.name], 16, color)
		UI.label(b, Rect2(13, 39, 152, 20), "建议伙伴 Lv.%d" % mode.level, 11)
		UI.rect(b, Rect2(13, 66, 150, 1), UI.EDGE)
		UI.label(b, Rect2(13, 73, 152, 37), "经验  玩家 +%d  伙伴 +%d\n能量币 +%d  ·  球 +%d" % [
			mode.player_xp, mode.exp, mode.coins, mode.balls], 10, UI.TEXT)
		var record := "等待首次通关"
		if not prev.is_empty():
			record = "最高 %d 分 · 通关 %d 次\n最快 %s" % [prev.score, prev.wins, Rules.clock_text(prev.time)]
		UI.label(b, Rect2(13, 116, 158, 38), record, 10, UI.MUTED)
	UI.label(_items, Rect2(16, 221, 546, 19), "点击难度或按 1–3 直接参赛  ·  免费入场  ·  五波全胜后领取奖励", 11, UI.SEA)
	var partner := "单人出战" if GameState.pet_inst.is_empty() else "%s Lv.%d" % [
		GameState.pet_inst.form_name, GameState.pet_inst.level]
	UI.label(_items, Rect2(16, 244, 546, 21), "%s    ·    场内标记改为集火，捕捉暂停。每波结束可选一项强化。" % partner, 11, UI.MUTED)


func _enter(index: int) -> void:
	if _busy or index < 0 or index >= Rules.MODES.size():
		return
	_busy = true
	GameState.trial_tier = index
	_close()
	var error := get_tree().change_scene_to_file("res://scenes/arena.tscn")
	if error != OK:
		_busy = false
		open("arena")


func _mail_recipe(notice: String) -> void:
	var gear: Dictionary = GameState.GEAR.reef_mail
	var owned := "reef_mail" in GameState.owned_gear
	var worn := GameState.equipped_armor == "reef_mail"
	var preview := UI.card(_items, Rect2(16, 46, 184, 186))
	UI.icon(preview, Rect2(32, 12, 120, 98), Art.equipment_icon("reef_mail"))
	UI.label(preview, Rect2(8, 113, 168, 29), gear.name, 16, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(preview, Rect2(8, 145, 168, 23), "胸甲   ·   " + gear.effect, 12, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 46
	for family in GameState.REEF_RECIPE:
		var material: Dictionary = GameState.REEF_RECIPE[family]
		var count := GameState.material_count(family)
		var row := UI.card(_items, Rect2(211, y, 351, 61))
		UI.icon(row, Rect2(10, 8, 46, 45), Art.portrait(family))
		UI.label(row, Rect2(66, 6, 175, 24), "%s  ×%d" % [material.name, material.need], 13)
		UI.label(row, Rect2(66, 31, 200, 21), "击败%s的%s" % [
			material.area, PetData.get_family(family).name], 11, UI.MUTED)
		var color := UI.MUTED if owned else (UI.SEA if count >= material.need else UI.CORAL)
		UI.label(row, Rect2(236, 16, 100, 28), "持有 %d" % count, 12, color, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 69
	var enabled := GameState.gear_unlocked("reef_mail")
	var action := "打造潮鳞甲" if enabled else "材料不足"
	if owned:
		action = "卸下潮鳞甲" if worn else "装备潮鳞甲"
	UI.button(_items, Rect2(211, 184, 351, 48), action, _wear_mail if owned else _forge_mail, enabled, 14).disabled = not enabled
	if notice.is_empty():
		notice = "穿齐潮鳞三件套后，完美闪避可恢复 5 点生命。" if owned else "野外击败必掉，捕捉不会掉落。打造只消耗上方两种材料。"
	UI.label(_items, Rect2(16, 238, 546, 28), notice, 11, UI.SEA)


func _forge_mail() -> void:
	if GameState.forge_reef_mail():
		open("smith", _from_guide, "已打造「潮鳞甲」，可在这里装备，也可在行囊的装备页换装。")
	else:
		open("smith", _from_guide, "打造未完成，材料已保留。")


func _wear_mail() -> void:
	var hero := get_parent().get_node("Player")
	if GameState.toggle_gear("reef_mail"):
		hero.refresh_gear()
		var worn := GameState.equipped_armor == "reef_mail"
		open("smith", _from_guide, "已装备「潮鳞甲」，防御 +10。" if worn else "已卸下「潮鳞甲」。")


func _charms(notice: String) -> void:
	for i in Rules.MODES.size():
		var mode: Dictionary = Rules.MODES[i]
		var id := str(mode.id)
		var charm: Dictionary = GameState.CHARMS[id]
		var owned := id in GameState.charms
		var unlocked := GameState.recipe_unlocked(id)
		var row := UI.card(_items, Rect2(16, 46 + 64 * i, 546, 58))
		var icon := TextureRect.new()
		icon.texture = Art.harbor_icon(charm.icon)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(14, 6)
		icon.size = Vector2(45, 45)
		row.add_child(icon)
		UI.label(row, Rect2(73, 5, 152, 22), charm.name, 14, UI.GOLD)
		UI.label(row, Rect2(73, 29, 211, 20), charm.effect, 11, UI.TEXT)
		var condition := "%s首通解锁" % mode.name
		if unlocked:
			condition = "已解锁" if not owned else "已拥有"
		UI.label(row, Rect2(247, 15, 123, 28), condition, 11, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		var text := "打造 · %d 币" % charm.price
		var equipped := GameState.equipped_charm == id
		if owned:
			text = "卸下" if equipped else "佩戴"
		var enabled: bool = owned or (unlocked and GameState.gold >= charm.price)
		var callback := _wear.bind(id) if owned else _forge.bind(id)
		UI.button(row, Rect2(378, 13, 154, 32), text, callback, enabled, 12).disabled = not enabled
	if notice.is_empty():
		notice = "每件饰品只需打造一次。可在行囊的装备页切换，同时佩戴一件。"
	UI.label(_items, Rect2(16, 238, 546, 28), notice, 11, UI.SEA)


func _forge(id: String) -> void:
	if GameState.forge_charm(id):
		open("charms", _from_guide, "已打造「%s」，点击佩戴即可生效。" % GameState.CHARMS[id].name)


func _wear(id: String) -> void:
	var remove := GameState.equipped_charm == id
	if GameState.equip_charm("" if remove else id):
		open("charms", _from_guide, "已%s「%s」" % ["卸下" if remove else "佩戴", GameState.CHARMS[id].name])


func _clinic(notice := "") -> void:
	var card := UI.card(_items, Rect2(16, 50, 546, 123))
	var fruit := TextureRect.new()
	fruit.texture = Art.home_icon("fruit")
	fruit.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fruit.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fruit.position = Vector2(13, 23)
	fruit.size = Vector2(62, 70)
	card.add_child(fruit)
	UI.label(card, Rect2(86, 11, 261, 28), "潮露果", 16, UI.SEA)
	UI.label(card, Rect2(86, 44, 264, 55), "野外或竞技场按 %s 恢复 %d 生命。\n每次出城或挑战限 1 个，满血时不消耗。" % [
		InputConfig.primary_text("heal"), GameState.FRUIT_HEAL], 11)
	var buy := UI.button(card, Rect2(368, 40, 161, 39), "购买 1 个 · %d 币" % GameState.FRUIT_PRICE, _buy, true)
	buy.disabled = GameState.gold < GameState.FRUIT_PRICE
	UI.label(_items, Rect2(17, 184, 544, 22), "也可以去安澜居放置农田，花 %d 能量币播种。" % GameState.SEED_PRICE, 12, UI.TEXT)
	UI.label(_items, Rect2(17, 208, 544, 21), "完成一次野外探索或赢下竞技场后即可收获。", 11, UI.MUTED)
	if buy.disabled and notice.is_empty():
		notice = "能量币不足"
	UI.label(_items, Rect2(17, 238, 351, 26), notice, 11, UI.GOLD)
	UI.button(_items, Rect2(414, 235, 148, 30), "前往安澜居", _visit.bind("home"), false, 11)


func _buy() -> void:
	if GameState.buy_fruit():
		open("herb", _from_guide, "已购买潮露果 ×1")


func _escape() -> void:
	if _from_guide:
		open("guide")
	else:
		_close()


func _close() -> void:
	_panel.hide()
	_page = ""
	GameState.close_panel(self)


func _input(event: InputEvent) -> void:
	if not _panel.visible:
		return
	if InputConfig.pressed_event(event, "map_return") or InputConfig.pressed_event(event, "interact"):
		get_viewport().set_input_as_handled()
		_close()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode if event.physical_keycode else event.keycode
		if k >= KEY_1 and k <= KEY_4 and _page == "sky":
			get_viewport().set_input_as_handled()
			_rest(k - KEY_1)
		elif k == KEY_2 and _page == "guide":
			get_viewport().set_input_as_handled()
			_duel()
		elif k == KEY_1 and _page == "guide":
			get_viewport().set_input_as_handled()
			open("arena", true)
		elif k >= KEY_1 and k <= KEY_3 and _page == "arena":
			get_viewport().set_input_as_handled()
			_enter(k - KEY_1)
