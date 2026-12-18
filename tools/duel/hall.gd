extends CanvasLayer
## 单机皇城内打开的对战厅。复用现有面板互斥与暂停，离开后仍在原来的城中位置。
const S := preload("res://tools/duel/style.gd")
const Lobby := preload("res://tools/duel/lobby.gd")
const Board := preload("res://tools/duel/board.gd")
const Skills := preload("res://tools/duel/skills.gd")
signal closed

var lobby: Lobby
var board: Board
var skills: Skills
var help: Control


func open() -> bool:
	if Lan.active or not GameState.open_panel(self): return false
	layer = 24
	lobby = Lobby.new()
	add_child(lobby)
	lobby.requested.connect(_start)
	lobby.close.connect(_close)
	lobby.edit.connect(_study)
	lobby.rules.connect(_rules)
	skills = Skills.new()
	skills.size = Vector2(640,360)
	add_child(skills)
	skills.hide()
	skills.close.connect(_lobby)
	help = S.layer(self)
	help.mouse_filter = Control.MOUSE_FILTER_STOP
	help.hide()
	return true


func _start(left: Array, right: Array, hotseat: bool) -> void:
	if board or Lan.active or not lobby.visible: return
	board = Board.new()
	add_child(board)
	board.leave.connect(_lobby)
	board.rules.connect(_rules)
	if not board.begin(left,right,hotseat):
		_lobby()
		return
	lobby.hide()


func _study(pet: Dictionary) -> void:
	if not S.Book.owns(GameState,pet) or not lobby.visible: return
	lobby.hide()
	skills.show_pet(pet)


func _lobby() -> void:
	if board:
		Music.duel(false)
		board.hide()
		board.set_process(false)
		board.queue_free()
		board = null
	skills.hide()
	lobby.show()
	if not lobby.hotseat: lobby._rivals()
	lobby.refresh()


func _rules() -> void:
	if help.visible: return
	if board: board.set_process(false)
	move_child(help,-1)
	S.UI.clear(help)
	S.line(help,0,0,640,360,Color("04111cd9"))
	var box := S.panel(help,53,19,534,322,S.DARK,S.GOLD)
	S.text(box,18,10,421,28,"精灵对战  ·  切磋规则",17,S.IVORY)
	S.button(box,444,10,76,26,"返回",_dismiss,true)
	var data := [
		["选阵","单打各出一只，双打各出两只。点场上位置，再选精灵。\n人机胜利时，参战的自有精灵各得 50 经验。陪练与同屏对战不计。"],
		["出招","每只每轮选一招。1–5 选招，点敌方或按左右键切换目标，回车确认。\n双打可撤回首只指令。先手技优先，再比速度，同速轮流先手。"],
		["怒气","普通招式每次加 25，另按实际损失的生命比例积怒，护盾吸收不计。\n每只精灵单独蓄怒，达到 100 后可选择本族专属第五技，用后清空。"],
		["配招","从 12 个普通招式中装备 4 个。升级自动领悟，也能花材料学习。\n水克火、火克草、草克岩、岩克水。克制伤害 ×1.5，受制 ×0.67。"],
		["胜负","倒下的精灵跳过行动，原目标已倒下会自动转火。全队倒下即落败。\n第 30 轮后比较各队剩余生命百分比之和，相等则平局。"]
	]
	for i in data.size():
		var y := 43 + i*54
		S.line(box,18,y,498)
		S.text(box,19,y+5,46,40,data[i][0],13,S.GOLD)
		S.text(box,69,y+2,454,49,data[i][1],11,S.TEXT)
	help.show()


func _dismiss() -> void:
	help.hide()
	if board: board.set_process(true)


func _escape() -> void:
	if help.visible: _dismiss()
	elif board: board.escape()
	elif skills.visible: _lobby()
	else: _close()


func _close() -> void:
	if GameState.active_panel!=self: return
	GameState.close_panel(self)
	hide()
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if GameState.active_panel!=self or not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: int = event.physical_keycode if event.physical_keycode else event.keycode
	get_viewport().set_input_as_handled()
	if code==KEY_ESCAPE or InputConfig.pressed_event(event,"map_return"):
		_escape()
	elif help.visible: return
	elif board: board.key(code)
	elif skills.visible: skills.key(code)
	else: lobby.key(code)
