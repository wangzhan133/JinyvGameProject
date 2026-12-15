extends CanvasLayer
## 波间选择、撤退确认与结果面板。阅读强化、查看背包和暂停均不计挑战用时。

const UI := preload("res://tools/harbor_ui.gd")
const Rules := preload("res://tools/combat/trial_rules.gd")
const Art := preload("res://tools/tide_art.gd")
const WHALE = preload("res://assets/tide/whale_spirit.png")
enum Page { CLOSED, CHOICES, EXIT, RESULT, REPORT }

var page := Page.CLOSED
var _panel: Panel
var _items: Control
var _banner: Label
var _return_to_choices := false
var _leaving := false
@onready var arena := get_parent()


func _ready() -> void:
	_panel = UI.modal(self, Vector2(554, 240))
	_items = Control.new()
	_panel.add_child(_items)
	_banner = UI.label(self, Rect2(195, 98, 250, 34), "", 14, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	DisplayConfig.adapt(_banner)
	_banner.add_theme_stylebox_override("normal", UI.box(Color("0c2333e8"), Color("8ca591")))
	_banner.hide()


func announce(wave: int, title: String) -> void:
	_banner.text = "第 %d 波   ·   %s" % [wave, title]
	_banner.show()


func hide_banner() -> void:
	_banner.hide()


func _show(which: int) -> void:
	if page == Page.CLOSED:
		GameState.open_panel(self)
	_banner.hide()
	UI.clear(_items)
	page = which
	_panel.show()


func close() -> void:
	page = Page.CLOSED
	_panel.hide()
	GameState.close_panel(self)


func show_choices() -> void:
	_show(Page.CHOICES)
	UI.label(_items, Rect2(18, 11, 358, 29), "第 %d 波已通过  ·  选择本场强化" % arena.wave, 16)
	UI.label(_items, Rect2(338, 13, 198, 24), "下一波   " + Rules.WAVE_NAMES[arena.wave], 11, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in arena.choices.size():
		var id: String = arena.choices[i]
		var choice: Array = Rules.BOONS[id]
		var button := UI.button(_items, Rect2(18 + 175 * i, 51, 168, 129), "", arena.select_boon.bind(i))
		UI.label(button, Rect2(10, 9, 148, 19), "按 %d 选择" % (i + 1), 10, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		UI.label(button, Rect2(10, 31, 148, 26), choice[0], 17, UI.SEA, HORIZONTAL_ALIGNMENT_CENTER)
		UI.label(button, Rect2(3, 64, 162, 47), choice[1] + "\n" + choice[2], 12, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	var tip := "波间休整最多恢复 %d 生命  ·  选择期间计时暂停" % arena.mode.heal
	if arena.wave == 3:
		tip = "疾风移动快，潮甲带护盾，汲取会在命中时回血。"
	elif arena.wave == 4:
		tip = "鲸影撞壁后反击，鲸歌时进入青圈。"
		if arena.mode.level >= 12:
			tip += " 第二阶段先集火潮核。"
	var health := "生命 %d / %d" % [ceili(arena.hero.hp), ceili(arena.hero.max_hp)]
	if not arena.partner.instance.is_empty():
		health += "    伙伴 %d / %d" % [ceili(arena.partner.hp), ceili(arena.partner.max_hp)]
	UI.label(_items, Rect2(18, 185, 430, 19), health, 11, UI.SEA)
	UI.label(_items, Rect2(18, 205, 440, 21), tip, 10, UI.MUTED)
	UI.button(_items, Rect2(458, 194, 78, 29), "撤退", confirm_exit, false, 11)


func confirm_exit() -> void:
	if page == Page.RESULT or page == Page.EXIT:
		return
	_return_to_choices = page == Page.CHOICES
	_show(Page.EXIT)
	UI.label(_items, Rect2(20, 35, 514, 36), "结束这场挑战？", 20, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(_items, Rect2(20, 81, 514, 52), "撤退将结束本场，并清除临时强化。\n通关后才能领取奖励，已使用的潮露果会消耗。", 12, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(_items, Rect2(100, 163, 166, 36), "继续挑战  Esc", _cancel_exit, true)
	UI.button(_items, Rect2(286, 163, 166, 36), "撤退回城", _leave)


func _cancel_exit() -> void:
	if _return_to_choices:
		show_choices()
	else:
		close()
		if arena.stage == arena.Stage.READY:
			announce(arena.wave, Rules.WAVE_NAMES[arena.wave - 1])


func show_result(won: bool) -> void:
	_show(Page.RESULT)
	var pic := TextureRect.new()
	pic.texture = Art.region(WHALE, Rect2(28, 70, 720, 385))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.position = Vector2(21, 24)
	pic.size = Vector2(155, 100)
	pic.modulate = Color.WHITE if won else Color("8799ab")
	_items.add_child(pic)
	var title := "平定鲸潮" if won else "挑战结束"
	if won and arena.outcome.first:
		title += "  ·  首次通关"
	elif won and arena.outcome.record:
		title += "  ·  分数新高"
	elif won and arena.outcome.faster:
		title += "  ·  最快通关"
	UI.label(_items, Rect2(192, 19, 350, 32), title, 19, UI.GOLD if won else UI.TEXT)
	UI.label(_items, Rect2(193, 55, 350, 24), "%s  ·  %d / 5 波  ·  无伤 %d 波  ·  %s" % [
		arena.mode.name, arena.cleared, arena.perfect, Rules.clock_text(arena.elapsed)], 12, UI.MUTED)
	UI.label(_items, Rect2(193, 82, 340, 28), "本场得分   %d" % arena.score, 16, UI.SEA)
	var summary := "通关后可领取奖励。换个伙伴或强化组合再试一次。"
	if won:
		summary = "能量币 +%d    捕捉球 +%d" % [arena.mode.coins, arena.mode.balls]
		if not GameState.pet_inst.is_empty():
			summary += "    伙伴经验 +%d    %s Lv.%d" % [
				arena.mode.exp, GameState.pet_inst.form_name, arena.outcome.level_after]
		var news: Array[String] = []
		if arena.outcome.player_levels > 0:
			news.append("玩家 Lv.%d  技能点 +%d" % [GameState.player_skills.level, arena.outcome.player_levels])
		elif arena.outcome.player_xp > 0:
			news.append("玩家经验 +%d" % arena.outcome.player_xp)
		if arena.outcome.first:
			news.append("铁砧铺解锁「%s」配方" % GameState.CHARMS[arena.mode.id].name)
		if arena.outcome.harvest > 0:
			news.append("安澜居 · %d 块农田可收获" % arena.outcome.harvest)
		if not news.is_empty():
			summary += "\n" + "    ".join(news)
	UI.rect(_items, Rect2(22, 123, 510, 1), UI.EDGE)
	UI.label(_items, Rect2(18, 130, 518, 43), summary, 11, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(_items, Rect2(20, 186, 136, 34), "逐波战报", _report)
	UI.button(_items, Rect2(165, 186, 175, 34), "再战一场  " + InputConfig.primary_text("interact"), _retry)
	UI.button(_items, Rect2(349, 186, 185, 34), "返回鲸阙皇城  " + InputConfig.primary_text("map_return"), _leave, true)


func _report() -> void:
	_show(Page.REPORT)
	UI.label(_items, Rect2(18, 7, 350, 27), "%s · 逐波战报" % arena.mode.name, 16)
	UI.button(_items, Rect2(426, 9, 110, 24), "返回结算  Esc", _escape, false, 11)
	var columns := [18, 194, 302, 416]
	var headers := ["波次", "战斗用时", "损失生命", "波后强化"]
	for col in columns.size():
		UI.label(_items, Rect2(columns[col], 40, 110, 19), headers[col], 10, UI.MUTED)
	for i in arena.wave_log.size():
		var record: Dictionary = arena.wave_log[i]
		var y: int = 62 + i * 26
		var won: bool = i < arena.cleared
		var title := "%d   %s" % [i + 1, Rules.WAVE_NAMES[i]]
		if not won:
			title += "  ·  未通过"
		var health := "无伤" if is_zero_approx(record.damage) else "%.1f" % record.damage
		var boon := "—"
		if i < arena.selected.size():
			boon = Rules.BOONS[arena.selected[i]][0]
		UI.rect(_items, Rect2(18, y - 1, 518, 1), UI.EDGE)
		UI.label(_items, Rect2(columns[0], y, 174, 25), title, 11, UI.TEXT if won else UI.CORAL)
		UI.label(_items, Rect2(columns[1], y, 98, 25), "%.1f 秒" % record.seconds, 11)
		UI.label(_items, Rect2(columns[2], y, 98, 25), health, 11, UI.SEA if health == "无伤" else UI.CORAL)
		UI.label(_items, Rect2(columns[3], y, 110, 25), boon, 11, UI.GOLD)
	var base: int = arena.cleared * 100
	var bonus: int = arena.perfect * 40
	var points := "过关 %d    无伤 %d    速度 %d    合计 %d 分" % [
		base, bonus, arena.score - base - bonus, arena.score]
	UI.label(_items, Rect2(18, 199, 518, 28), points, 12, UI.SEA)


func _retry() -> void:
	if _leaving:
		return
	_leaving = true
	close()
	get_tree().reload_current_scene()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	close()
	get_tree().change_scene_to_file("res://scenes/city.tscn")


func _escape() -> void:
	match page:
		Page.CHOICES:
			confirm_exit()
		Page.EXIT:
			_cancel_exit()
		Page.RESULT:
			_leave()
		Page.REPORT:
			show_result(arena.stage == arena.Stage.WON)


func _input(event: InputEvent) -> void:
	if page == Page.CLOSED or _leaving:
		return
	if InputConfig.pressed_event(event, "map_return"):
		get_viewport().set_input_as_handled()
		if page in [Page.RESULT, Page.REPORT]:
			_leave()
		elif page == Page.CHOICES:
			confirm_exit()
	elif page == Page.RESULT and InputConfig.pressed_event(event, "interact"):
		get_viewport().set_input_as_handled()
		_retry()
	elif page == Page.CHOICES and event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		if key >= KEY_1 and key <= KEY_3:
			get_viewport().set_input_as_handled()
			arena.select_boon(key - KEY_1)
