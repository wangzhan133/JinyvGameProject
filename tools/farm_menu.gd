extends CanvasLayer

const UI := preload("res://tools/harbor_ui.gd")
const Art := preload("res://tools/tide_art.gd")
var _panel: Panel
var _body: Control
var _amount := 1


func _ready() -> void:
	_panel = UI.modal(self, Vector2(488, 276))
	UI.label(_panel, Rect2(16, 10, 160, 24), "安澜居 · 农田管理", 16)
	UI.button(_panel, Rect2(392, 10, 80, 25), "关闭  Esc", _escape, false, 11)
	_body = Control.new()
	_panel.add_child(_body)


func open() -> void:
	if GameState.open_panel(self):
		_amount = 1
		_panel.show()
		_refresh()


func _escape() -> void:
	_panel.hide()
	GameState.close_panel(self)


func _input(event: InputEvent) -> void:
	if _panel.visible and InputConfig.pressed_event(event, "bag"):
		get_viewport().set_input_as_handled()
		_escape()


func _refresh(message := "") -> void:
	UI.clear(_body)
	var empty := GameState.farm_plots("").size()
	var growing := GameState.farm_plots("growing").size()
	var ripe := GameState.farm_plots("ripe").size()
	var limit := mini(empty, floori(float(GameState.gold) / GameState.SEED_PRICE))
	_amount = clampi(_amount, 1, limit) if limit > 0 else 0
	UI.label(_body, Rect2(175, 10, 203, 24), "能量币 %d    潮露果 %d" % [
		GameState.gold, GameState.dewfruit], 11, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 3:
		var tile := UI.card(_body, Rect2(16 + 154 * i, 47, 148, 77))
		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.texture = Art.home_icon(["farm", "growing", "ripe"][i])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(9, 10)
		icon.size = Vector2(61, 57)
		tile.add_child(icon)
		UI.label(tile, Rect2(75, 10, 67, 21), ["空闲", "生长中", "可收获"][i], 11, UI.MUTED)
		UI.label(tile, Rect2(75, 32, 67, 31), "%d 块" % [empty, growing, ripe][i], 15, UI.SEA if i == 2 else UI.TEXT)
	UI.label(_body, Rect2(16, 133, 228, 24), "播种数量   ·   每块 %d 币" % GameState.SEED_PRICE, 12)
	UI.button(_body, Rect2(250, 131, 33, 29), "−", _change.bind(-1)).disabled = _amount <= 1
	UI.label(_body, Rect2(283, 131, 66, 29), str(_amount), 13, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(_body, Rect2(349, 131, 33, 29), "+", _change.bind(1)).disabled = _amount >= limit
	UI.button(_body, Rect2(390, 131, 82, 29), "最大", _change.bind(limit - _amount)).disabled = _amount >= limit
	UI.button(_body, Rect2(16, 175, 222, 34), "播种 · 共 %d 币" % (_amount * GameState.SEED_PRICE),
		_sow, true).disabled = _amount == 0
	UI.button(_body, Rect2(249, 175, 223, 34), "全部收获 · %d 颗" % ripe, _harvest, true).disabled = ripe == 0
	if message.is_empty():
		if empty + growing + ripe == 0:
			message = "按 B 开启建造，选 5 放置农田。"
		elif empty > 0 and limit == 0:
			message = "能量币不足，完成野外探索可获得更多能量币。"
		else:
			message = "按放置顺序播种，完成一次野外探索或赢下竞技场后成熟。"
	UI.label(_body, Rect2(16, 217, 456, 40), message, 11, UI.SEA, HORIZONTAL_ALIGNMENT_CENTER)


func _change(step: int) -> void:
	_amount += step
	_refresh()


func _sow() -> void:
	if GameState.sow_plots(_amount):
		var count := _amount
		_amount = 1
		get_parent().refresh_farms()
		_refresh("已播种 %d 块，花费 %d 能量币。" % [count, count * GameState.SEED_PRICE])


func _harvest() -> void:
	var count := GameState.harvest_all()
	if count > 0:
		get_parent().refresh_farms()
		_refresh("收获潮露果 ×%d" % count)
