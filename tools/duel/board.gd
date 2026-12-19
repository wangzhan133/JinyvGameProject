extends Control
## 双方先独立选招，操作完成才把本轮交给规则层。回放、战报与结算用同一串事件。
const S := preload("res://tools/duel/style.gd")
const Stage := preload("res://tools/duel/stage.gd")
const Contest := preload("res://tools/duel/contest.gd")
const Battle := Contest.Battle
const Book := S.Book
const UI := S.UI
signal leave
signal rules

var contest := Contest.new()
var battle := contest.battle
var stage: Stage
var menu: Control
var overlay: Control
var panel := ""
var phase := ""
var aim := -1
var slot := 0
var actor := -1
var speed := 1
var history: Array[String] = []
var outcome: Array[String] = []
var _log_page := 0
var _events: Array = []
var _frame := 0
var _hit := false
var _view_round := 1
var _last := ""


func _ready() -> void:
	size = Vector2(640,360)
	S.line(self,0,0,640,360,S.INK)
	stage = Stage.new()
	add_child(stage)
	menu = S.layer(self)
	overlay = S.layer(self)
	overlay.hide()


func begin(left: Array, right: Array, hotseat: bool) -> bool:
	if not contest.begin(left,right,hotseat):
		return false
	history.clear()
	outcome.clear()
	_last = ""
	aim = -1
	_view_round = 1
	close_popup()
	plan()
	Music.duel(true)
	return true


func plan() -> void:
	phase = "pick"
	actor = contest.actor()
	var living := battle.live(1-contest.planning_side)
	if aim not in living: aim = living[0]
	slot = 0
	while slot < Book.SLOT_COUNT and not battle.can_cast(actor,slot): slot += 1
	stage.units = battle.fighters.duplicate(true)
	stage.event = {}
	stage.progress = 0.
	stage.active = actor
	_view_round = battle.round_no
	render()


func target(index: int) -> void:
	if phase != "pick" or panel!="" or index not in battle.live(1-contest.planning_side): return
	aim = index
	render()


func select(index: int) -> void:
	if phase != "pick" or panel!="" or index<0 or index>4: return
	slot = index
	render()


func confirm() -> void:
	if phase!="pick" or panel!="" or not battle.can_cast(actor,slot): return
	match contest.pick(slot,aim):
		"next": plan()
		"pass":
			phase = "pass"
			aim = -1
			stage.active = -1
			stage.targets.clear()
			render()
		"ready":
			_events = contest.play_round()
			if _events.is_empty():
				plan()
				return
			phase = "play"
			_frame = 0
			_start_event()


func undo() -> void:
	if panel=="" and phase=="pick" and contest.undo():
		plan()


func _start_event() -> void:
	var ev: Dictionary = _events[_frame]
	stage.event = ev
	stage.active = ev.actor
	stage.targets = ev.hits.map(func(hit): return hit.target)
	stage.progress = 0.
	_hit = false
	Combat.cue("tide" if Book.move(ev.move).get("special",false) else "rush")
	render()


func _process(delta: float) -> void:
	if phase!="play" or panel!="" or not is_visible_in_tree(): return
	var force: bool = Book.move(stage.event.move).get("special",false)
	stage.progress = minf(1.,stage.progress + speed*delta/(1.18 if force else .82))
	if not _hit and stage.progress>=.43:
		_apply_event()
	if stage.progress>=1.:
		_frame+=1
		if _frame>=_events.size(): _finish_round()
		else: _start_event()


func _summary(ev: Dictionary) -> String:
	var parts := PackedStringArray()
	for hit in ev.hits:
		var message := "%s −%d" % [_who(hit.target),hit.loss]
		if hit.block>0: message += " 挡%d" % hit.block
		if hit.down: message += " 倒下"
		parts.append(message)
	return "%s · %s%s  →  %s" % [_who(ev.actor),Book.move(ev.move).name," 转火" if ev.redirect else ""," / ".join(parts)]


func _apply_event() -> void:
	if _hit: return
	_hit = true
	var ev: Dictionary = _events[_frame]
	stage.units = ev.after
	_last = _summary(ev)
	history.append("%02d   %s" % [_view_round,_last])
	var sounds := {"water":"bolt","fire":"slam","grass":"sprout","rock":"knock","":"hit"}
	Combat.cue("whale" if Book.move(ev.move).get("special",false) else sounds[Book.element(ev.move,battle.fighters[ev.actor].family)])
	render()


func skip() -> void:
	if phase!="play" or panel!="": return
	while _frame<_events.size():
		_apply_event()
		_frame+=1
		_hit = false
	_finish_round()


func _finish_round() -> void:
	_events.clear()
	stage.event = {}
	stage.targets = []
	stage.active = -1
	stage.units = battle.fighters.duplicate(true)
	if battle.winner==Battle.ONGOING:
		plan()
		return
	phase = "over"
	outcome = contest.settle(GameState)
	var victory := contest.local_two or battle.winner==0
	Music.duel(false,victory and battle.winner!=Battle.DRAW)
	Combat.cue("win" if victory else "lose")
	render()


func _who(i: int) -> String:
	var unit := battle.fighters[i]
	var side := S.side_name(unit.side,contest.local_two)
	var place := "·%d " % (i%2+1) if battle.fighters.size()==4 else " "
	return "%s%s%s" % [side,place,unit.name]


func render() -> void:
	UI.clear(menu)
	S.header(menu,"精灵对战")
	var n := battle.fighters.size()/2
	S.text(menu,126,2,112,29,"%dv%d  ·  %s" % [n,n,"同屏" if contest.local_two else "人机"],12,S.MUTED)
	S.text(menu,243,1,154,31,"第 %02d 回合" % _view_round,16,S.GOLD,S.MID)
	S.button(menu,411,5,49,24,"规则",rules.emit,false,11)
	S.button(menu,462,5,51,24,"战报",log_open,false,11)
	S.button(menu,515,5,45,24,"×%d" % speed,_speed,true,12)
	S.button(menu,562,5,69,24,"选阵" if phase=="over" else "退出",escape,false,11)
	if phase=="pick":
		var skill := Book.move(battle.fighters[actor].slots[slot])
		stage.targets = battle.live(1-contest.planning_side) if skill.get("all",false) else [aim]
	for i in stage.units.size(): _status(i)
	S.line(menu,0,222,640,1,Color("b68755"))
	match phase:
		"pick": _choices()
		"pass":
			S.text(menu,0,236,640,29,"甲方指令已锁定",17,S.SEA,S.MID)
			S.text(menu,0,267,640,24,"请交给乙方选招，双方确认后一起行动",12,S.MUTED,S.MID)
			S.action(menu,238,304,164,35,"乙方准备好了",plan)
		"play": _playback()
		"over": _result()


func _status(i: int) -> void:
	var f: Dictionary = stage.units[i]
	var duo := stage.units.size()==4
	var x: int = [9,158,338,487][i] if duo else [12,417][i]
	var width := 144 if duo else 211
	var aimable: bool = phase=="pick" and f.side!=contest.planning_side and f.hp>0
	var tint := S.SEA if f.side==0 else S.RED
	var edge := S.GOLD if i==stage.active else S.EDGE
	if i in stage.targets: edge = S.RED
	var card := S.panel(menu,x,39,width,55,Color("102534f7"),edge)
	var title := "%s Lv.%d" % [f.name,f.level]
	var effect := ""
	var emblem: String = PetData.ELEMENT_NAMES[f.element]
	if f.shield>0: effect += "盾%d" % f.shield
	if f.marked: effect += "破"
	if effect.is_empty(): effect = "速%d" % f.stats.spd
	if f.hp==0: effect = "倒下"
	S.text(card,5,1,13,18,emblem,10,S.COLORS[f.element])
	S.text(card,19,1,width-52,18,title,10 if duo else 11,tint if f.hp>0 else S.MUTED)
	S.text(card,width-44,1,39,18,effect,9 if effect.length()>3 else 10,S.GOLD if f.shield>0 or f.marked else S.MUTED,S.RIGHT)
	var w := width - 80
	S.text(card,6,18,23,16,"生命",10,S.MUTED)
	S.bar(card,30,23,w,7,f.hp,f.stats.hp,Color("56d399") if f.hp*4>f.stats.hp else S.RED)
	S.text(card,width-51,18,46,16,"%d/%d" % [f.hp,f.stats.hp],9,S.TEXT,S.RIGHT)
	S.text(card,6,34,23,16,"怒气",10,S.MUTED)
	S.bar(card,30,39,w,7,f.rage,Book.FULL_RAGE,S.GOLD)
	S.text(card,width-51,34,46,16,"满怒" if f.rage==100 else "%d/100" % f.rage,10,S.GOLD,S.RIGHT)
	if aimable:
		var area := S.area(menu,x,39,width,55,target.bind(i))
		area.tooltip_text = "选择目标 · %s" % title
		var feet := stage.place(i)
		S.area(menu,int(feet.x)-49,95,98,int(feet.y)-40,target.bind(i))


func _choices() -> void:
	var unit := battle.fighters[actor]
	var family: String = unit.family
	var id: String = unit.slots[slot]
	var skill := Book.move(id)
	var all: bool = skill.get("all",false)
	var target_text := "敌方全体" if all else _who(aim)
	S.text(menu,11,224,234,24,"%s  ·  选择招式" % _who(actor),13,S.SEA if unit.side==0 else S.RED)
	var hint := "点击敌方切换目标" if battle.live(1-contest.planning_side).size()>1 and not all else ""
	var bonus := PetData.multiplier(Book.element(id,family),battle.fighters[aim].element)
	if not all and bonus!=1.:
		hint = ("克制 ×1.5" if bonus>1. else "受制 ×0.67") + (" · 可切换" if not hint.is_empty() else "")
	S.text(menu,236,224,393,24,"%s    目标  %s" % [hint,target_text],11,S.IVORY,S.RIGHT)
	for i in 5:
		var chosen: String = unit.slots[i]
		var row := Book.move(chosen)
		var available := battle.can_cast(actor,i)
		var special := i==4
		var tile := S.button(menu,9+124*i,250,120,54,"",select.bind(i),slot==i)
		tile.set_meta("slot",i)
		if special:
			var fill := Color("6b482b") if available else Color("302f39")
			var frame := S.GOLD if available or i==slot else Color("846646")
			tile.add_theme_stylebox_override("normal",UI.box(fill,S.SEA if i==slot else frame,5))
			if available:
				S.line(tile,12,48,96,2,S.GOLD)
		elif not available:
			tile.add_theme_stylebox_override("normal",UI.box(Color("172431"),S.EDGE if slot!=i else S.SEA))
		S.skill_icon(tile,6,5,24,chosen,family)
		var tone := S.GOLD if special else (S.IVORY if available else S.MUTED)
		S.text(tile,34,4,83,22,"%d  %s" % [i+1,row.name],12,tone)
		var caption := "%s  ·  威力 %d" % [Book.SHORT[row.effect],row.power]
		if row.get("all",false): caption = "群攻  ·  威力 %d" % row.power
		if slot == i: S.line(tile,19,49,82,2,S.SEA)
		if not available: caption = "冷却 %d 回合" % (unit.ready[i]-battle.round_no)
		if special: caption = "满怒 · 可释放" if available else "专属  ·  %d / 100 怒" % unit.rage
		S.text(tile,3,28,114,20,caption,10,tone if special else S.MUTED,S.MID)
	var element := Book.element(id,family)
	var estimate := 0
	for i in stage.targets: estimate+=battle.estimate(actor,slot,i)
	var summary := "%s属性   ·   %s" % [PetData.ELEMENT_NAMES.get(element,"无"),Book.description(id)]
	if slot!=Book.SLOT_COUNT and skill.get("cd",0)>0: summary += "   ·   冷却 %d 轮" % skill.cd
	if battle.can_cast(actor,slot):
		summary += "   ·   预计伤害 %d" % estimate
	var info := "本招 +%d 怒气    受伤也可积怒    满 100 可用专属技" % (Book.ATTACK_RAGE+(12 if skill.effect=="charge" else 0))
	if slot==4:
		info = "释放后清空怒气" if unit.rage==100 else "还需 %d 怒气。请先使用普通招式。" % (100-unit.rage)
	elif not battle.can_cast(actor,slot):
		info = "这招正在冷却，请换一招"
	elif contest.planned()>0:
		info = "已选   "+contest.previous_order()
	elif unit.rage==Book.FULL_RAGE:
		info = "怒气已满，按 5 可选「%s」" % Book.move(unit.slots[4]).name
	elif not _last.is_empty():
		info = "上一击   "+_last
	S.text(menu,11,308,417,22,summary,11,S.TEXT)
	S.text(menu,11,330,422,21,info,10,S.GOLD if slot==4 or unit.rage==100 else S.MUTED)
	var remaining := battle.live(contest.planning_side).size()-contest.planned()
	if contest.planned()>0:
		S.button(menu,438,312,67,36,"撤回",undo,false,12)
	var title := "下一只" if remaining>1 else ("换边" if contest.local_two and contest.planning_side==0 else "出招")
	var cast := S.action(menu,510,311,119,38,title+"  ↵",confirm)
	cast.disabled = not battle.can_cast(actor,slot)


func _playback() -> void:
	var ev: Dictionary = _events[_frame]
	var row := Book.move(ev.move)
	S.skill_icon(menu,36,249,50,ev.move,battle.fighters[ev.actor].family)
	S.text(menu,103,236,500,27,"%s  ·  %s" % [_who(ev.actor),row.name],16,S.GOLD if row.get("special",false) else S.IVORY)
	S.text(menu,103,265,520,25,_last if _hit else Book.description(ev.move),12,S.TEXT)
	S.text(menu,103,302,357,25,"行动 %d / %d    ·    先手招式优先，其余按速度行动" % [_frame+1,_events.size()],11,S.MUTED)
	S.button(menu,500,303,123,33,"跳过本轮",skip,true)


func _result() -> void:
	var title := "平局"
	if battle.winner!=Battle.DRAW:
		if contest.local_two: title = S.side_name(battle.winner,true)+"获胜"
		else: title = "切磋获胜" if battle.winner==0 else "切磋落败"
	S.text(menu,12,230,616,32,title+"    ·    %d 回合" % _view_round,18,S.GOLD,S.MID)
	var note := "同屏友谊赛不计经验" if contest.local_two else "陪练不领取经验"
	if not contest.local_two and battle.winner!=0: note = "本场未获胜，不扣除经验和材料"
	if outcome.is_empty():
		S.text(menu,0,266,640,24,note,12,S.MUTED,S.MID)
	else:
		for j in outcome.size():
			S.text(menu,4,261+j*20,632,21,outcome[j],12,S.SEA,S.MID)
	S.button(menu,163,311,143,34,"查看战报",log_open)
	S.action(menu,322,311,154,34,"返回选阵",leave.emit)


func _speed() -> void:
	speed = 3-speed
	render()


func _dialog(kind: String) -> void:
	UI.clear(overlay)
	panel = kind
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	S.line(overlay,0,0,640,360,Color("04111cca"))
	overlay.show()


func close_popup() -> void:
	panel = ""
	overlay.hide()
	UI.clear(overlay)


func log_open(step := 0) -> void:
	_dialog("log")
	var count := maxi(1,ceili(history.size()/8.))
	_log_page = clampi(_log_page+step if step else count-1,0,count-1)
	var p := S.panel(overlay,41,23,558,314,S.DARK,S.GOLD)
	S.text(p,18,9,270,26,"战报    ·    回合与行动顺序",15,S.IVORY)
	S.button(p,463,8,81,26,"返回",close_popup,true)
	if history.is_empty(): S.text(p,10,125,538,30,"选择招式后，行动记录会显示在这里",12,S.MUTED,S.MID)
	for i in 8:
		var j := _log_page*8+i
		if j>=history.size(): break
		S.line(p,15,42+i*28,527,1,S.EDGE)
		S.text(p,18,43+i*28,525,27,history[j],11,S.TEXT)
	S.button(p,154,273,81,27,"上一页",log_open.bind(-1)).disabled = _log_page<=0
	S.text(p,239,273,80,27,"%d / %d" % [_log_page+1,count],12,S.MUTED,S.MID)
	S.button(p,321,273,81,27,"下一页",log_open.bind(1)).disabled = _log_page+1>=count


func escape() -> void:
	if not panel.is_empty():
		close_popup()
	elif phase=="over":
		leave.emit()
	else:
		_dialog("exit")
		var p := S.panel(overlay,152,105,336,147,S.DARK,S.GOLD)
		S.text(p,0,14,336,27,"要结束本场切磋吗？",16,S.IVORY,S.MID)
		S.text(p,0,47,336,25,"中途退出不结算经验，已学招式保留",12,S.MUTED,S.MID)
		S.button(p,26,89,137,37,"继续对战",close_popup,true)
		S.button(p,175,89,137,37,"返回选阵",leave.emit)


func key(code: int) -> void:
	if not panel.is_empty(): return
	if code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		match phase:
			"pick": confirm()
			"pass": plan()
			"play": skip()
			"over": leave.emit()
	elif phase=="pick":
		if code in [KEY_BACKSPACE,KEY_DELETE]: undo()
		if code>=KEY_1 and code<=KEY_5: select(code-KEY_1)
		if code in [KEY_LEFT,KEY_RIGHT]:
			var team := battle.live(1-contest.planning_side)
			target(team[posmod(team.find(aim)+(1 if code==KEY_RIGHT else -1),team.size())])
