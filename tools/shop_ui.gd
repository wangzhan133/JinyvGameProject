extends CanvasLayer
## 潮汐商店。免费补给只补足基本库存，批量购买和防具由 GameState 统一扣款。

const UI := preload("res://tools/harbor_ui.gd")
const Art := preload("res://tools/tide_art.gd")

var _panel: Panel
var _qty := 1
var _qty_label: Label
var _msg: Label
var _coins_label: Label
var _buy_button: Button
var _armor_button: Button
var _free_button: Button
var _minus: Button
var _plus: Button
var _close_button: Button
var _supplies: Control
var _equipment: Control
var _gear_buttons := {}
var _page_button: Button


func _ready() -> void:
	_panel = UI.modal(self, Vector2(484, 310))
	UI.label(_panel, Rect2(16, 10, 110, 28), "潮汐商店", 17)
	_coins_label = UI.label(_panel, Rect2(130, 10, 330, 28), "", 12, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_page_button = UI.button(_panel, Rect2(16, 44, 452, 27), "", _switch_page, true, 11)
	_supplies = Control.new()
	_supplies.position.y = 33
	_panel.add_child(_supplies)
	var supply := UI.card(_supplies, Rect2(16, 48, 452, 98))
	UI.label(supply, Rect2(12, 9, 240, 20), "捕捉球", 14)
	UI.label(supply, Rect2(12, 33, 240, 18), "每个 %d 能量币 · 投空自动回收" % GameState.BALL_PRICE, 11, UI.MUTED)
	_minus = UI.button(supply, Rect2(246, 12, 28, 28), "−", _change_qty.bind(-1), false, 14)
	_qty_label = UI.label(supply, Rect2(277, 12, 46, 28), "", 13, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_plus = UI.button(supply, Rect2(326, 12, 28, 28), "+", _change_qty.bind(1), false, 14)
	UI.button(supply, Rect2(360, 12, 77, 28), "最大", _max_qty, false, 11)
	_free_button = UI.button(supply, Rect2(12, 59, 162, 26),
		"免费补至 %d 个" % GameState.FREE_SUPPLY, _free, false, 11)
	_buy_button = UI.button(supply, Rect2(246, 55, 191, 30), "", _buy, true)
	var armor := UI.card(_supplies, Rect2(16, 156, 452, 62))
	UI.label(armor, Rect2(12, 6, 204, 24), "简易的木制防具", 13)
	UI.label(armor, Rect2(12, 30, 246, 22), "胸甲  ·  防御 +5  ·  减伤 20%", 11, UI.MUTED)
	_armor_button = UI.button(armor, Rect2(246, 16, 191, 30), "", _buy_armor, true)
	_equipment = Control.new()
	_panel.add_child(_equipment)
	for i in GameState.REEF_SET.size():
		var id: String = GameState.REEF_SET[i]
		var gear: Dictionary = GameState.GEAR[id]
		var row := UI.card(_equipment, Rect2(16, 79 + i * 60, 452, 55))
		UI.icon(row, Rect2(10, 6, 43, 43), Art.equipment_icon(id))
		UI.label(row, Rect2(64, 5, 224, 22), gear.name + "    " + gear.effect, 12)
		var info: String = {"reef_helm": "头盔", "reef_mail": "胸甲 · 收集野外材料后在铁砧铺打造", "reef_boots": "护腿"}[id]
		UI.label(row, Rect2(64, 26, 218, 22), info, 10, UI.MUTED)
		var action := _visit_smith if id == "reef_mail" else _buy_gear.bind(id)
		_gear_buttons[id] = UI.button(row, Rect2(290, 12, 150, 31), "", action, true, 11)
	_msg = UI.label(_panel, Rect2(16, 266, 366, 28), "", 11, UI.SEA)
	_close_button = UI.button(_panel, Rect2(390, 266, 78, 28), "", _escape, false, 11)


func toggle() -> void:
	if _panel.visible:
		_escape()
	elif GameState.open_panel(self):
		_qty = 1
		_supplies.show()
		_equipment.hide()
		_msg.text = ""
		_panel.show()
		_refresh()


func _input(event: InputEvent) -> void:
	if _panel.visible and InputConfig.pressed_event(event, "interact"):
		_escape()
		get_viewport().set_input_as_handled()


func _escape() -> void:
	_panel.hide()
	GameState.close_panel(self)


func _change_qty(d: int) -> void:
	_qty = clampi(_qty + d, 1, 99)
	_msg.text = ""
	_refresh()


func _max_qty() -> void:
	_qty = clampi(floori(GameState.gold / float(GameState.BALL_PRICE)), 1, 99)
	_refresh()


func _free() -> void:
	GameState.restock()
	_msg.text = "捕捉球已补足，祝你满载而归。"
	_refresh()


func _buy() -> void:
	if GameState.buy_balls(_qty):
		_msg.text = "获得捕捉球 ×%d" % _qty
		_qty = 1
	else:
		_msg.text = "能量币不足"
	_refresh()


func _buy_armor() -> void:
	_buy_gear("wood_armor")


func _switch_page() -> void:
	_equipment.visible = not _equipment.visible
	_supplies.visible = not _equipment.visible
	_msg.text = "三件套 · 完美闪避恢复 5 点生命，每次闪避触发一次。" if _equipment.visible else ""
	_refresh()


func _visit_smith() -> void:
	_escape()
	get_parent().call("_do_action", "smith", {})


func _buy_gear(id: String) -> void:
	if GameState.buy_gear(id):
		_msg.text = "获得%s，按 %s 在行囊「人物」页穿戴。" % [GameState.GEAR[id].name, InputConfig.primary_text("bag")]
	else:
		_msg.text = "购买未完成，余额已保留。"
	_refresh()


func _refresh() -> void:
	_page_button.text = "返回补给与木甲" if _equipment.visible else "查看潮鳞套装    ·    头盔 / 胸甲 / 护腿"
	for id in _gear_buttons:
		var button: Button = _gear_buttons[id]
		var owned: bool = id in GameState.owned_gear
		if owned:
			button.text = "已拥有"
			button.disabled = true
		elif id == "reef_mail":
			button.text = "前往铁砧铺打造" if GameState.gear_unlocked(id) else "查看打造配方"
			button.disabled = false
		else:
			var cost: int = GameState.GEAR[id].price
			button.disabled = GameState.gold < cost
			button.text = "%s  ·  %d 能量币" % ["余额不足" if button.disabled else "购买", cost]
	var price := _qty * GameState.BALL_PRICE
	_qty_label.text = "×%d" % _qty
	_minus.disabled = _qty <= 1
	_plus.disabled = _qty >= 99
	_free_button.disabled = GameState.balls >= GameState.FREE_SUPPLY
	_buy_button.disabled = GameState.gold < price
	var label := "余额不足" if _buy_button.disabled else "购买"
	_buy_button.text = "%s  ·  %d 能量币" % [label, price]
	_armor_button.disabled = GameState.armor_owned or GameState.gold < GameState.ARMOR_PRICE
	_armor_button.text = "已拥有" if GameState.armor_owned else "购买  ·  %d 能量币" % GameState.ARMOR_PRICE
	_coins_label.text = "能量币  %d     捕捉球  %d" % [GameState.gold, GameState.balls]
	_close_button.text = "关闭  " + InputConfig.primary_text("interact")
