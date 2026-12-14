extends CanvasLayer
## 潮汐商店。免费补给只补足基本库存，批量购买和防具由 GameState 统一扣款。

const UI := preload("res://tools/harbor_ui.gd")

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


func _ready() -> void:
	_panel = UI.modal(self, Vector2(484, 272))
	UI.label(_panel, Rect2(16, 10, 110, 28), "潮汐商店", 17)
	_coins_label = UI.label(_panel, Rect2(130, 10, 330, 28), "", 12, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	var supply := UI.card(_panel, Rect2(16, 48, 452, 98))
	UI.label(supply, Rect2(12, 9, 240, 20), "捕捉球", 14)
	UI.label(supply, Rect2(12, 33, 240, 18), "每个 %d 能量币 · 投空自动回收" % GameState.BALL_PRICE, 11, UI.MUTED)
	_minus = UI.button(supply, Rect2(246, 12, 28, 28), "−", _change_qty.bind(-1), false, 14)
	_qty_label = UI.label(supply, Rect2(277, 12, 46, 28), "", 13, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_plus = UI.button(supply, Rect2(326, 12, 28, 28), "+", _change_qty.bind(1), false, 14)
	UI.button(supply, Rect2(360, 12, 77, 28), "最大", _max_qty, false, 11)
	_free_button = UI.button(supply, Rect2(12, 59, 162, 26),
		"免费补至 %d 个" % GameState.FREE_SUPPLY, _free, false, 11)
	_buy_button = UI.button(supply, Rect2(246, 55, 191, 30), "", _buy, true)
	var armor := UI.card(_panel, Rect2(16, 156, 452, 62))
	UI.label(armor, Rect2(12, 6, 204, 24), "简易的木制防具", 13)
	UI.label(armor, Rect2(12, 30, 246, 22), "胸甲  ·  防御 +5  ·  减伤 20%", 11, UI.MUTED)
	_armor_button = UI.button(armor, Rect2(246, 16, 191, 30), "", _buy_armor, true)
	_msg = UI.label(_panel, Rect2(16, 228, 366, 28), "", 11, UI.SEA)
	_close_button = UI.button(_panel, Rect2(390, 228, 78, 28), "", _escape, false, 11)


func toggle() -> void:
	if _panel.visible:
		_escape()
	elif GameState.open_panel(self):
		_qty = 1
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
	if GameState.buy_armor():
		_msg.text = "已购买防具，按 %s 打开行囊，在人物页装备。" % InputConfig.primary_text("bag")
	_refresh()


func _refresh() -> void:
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
