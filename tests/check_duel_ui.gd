extends SceneTree
## 只用独立内存存档，在真实皇城验证键盘、GUI 点击、双打指令和战后成长。
const Book := preload("res://tools/duel/book.gd")
var game: Node
var city: Node
var hall: Node
var guide: Node
var board: Node
var good := 0
var bad := 0


func _check(ok: bool, label: String) -> void:
	if ok: good+=1
	else:
		bad+=1
		printerr("[FAIL] ",label)


func _initialize() -> void:
	await process_frame
	game = root.get_node("GameState")
	game.sandbox = true
	game.guest_inventory = true
	root.get_node("InputConfig").sandbox = true
	root.get_node("InputConfig").reset_defaults()
	root.get_node("Music").set_volume(0)
	root.get_node("Combat").set_volume(0)
	var p := PetData.make_instance("watercat",0,5,"guzhi")
	p.exp = 98
	game._restore({"caught":[p],"pet_index":0,"dewfruit":1,"reef_materials":{"jelly":2},"sky_minutes":720.})
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	await _pump()
	city = current_scene
	guide = city.get_node("PortGuide")
	var start: Vector2 = city.get_node("Player").position
	await _key(KEY_M)
	_check(game.active_panel==guide and paused and guide._page=="guide","M 打开皇城指南")
	await _key(KEY_2)
	hall = city.get_node_or_null("DuelHall")
	if not hall:
		_check(false,"皇城对战入口")
		quit(1)
		return
	_check(game.active_panel==hall and paused and hall.lobby.party_size==1,"精灵对战接管面板")
	await _key(KEY_2)
	_check(hall.lobby.party_size==2 and game.caught.size()==1 and game.storage.is_empty(),"新档可直接双打")
	_check(not Book.owns(game,hall.lobby.teams[0][1]),"陪练不占用收藏")
	await _click(531,14)
	_check(hall.help.visible,"规则可打开")
	await _key(KEY_ESCAPE)
	_check(not hall.help.visible and hall.lobby.visible,"规则层先关闭")
	await _click(581,202)
	_check(hall.skills.visible,"点击进入招式修习")
	await _click(185,219)
	_check(hall.skills.selected=="pearl" and game.reef_materials.jelly==2,"查看材料不扣除")
	await _click(505,214)
	_check(Book.unlocked(p,"pearl") and game.reef_materials.jelly==1,"主动确认学习")
	await _key(KEY_3)
	_check(Book.equipped(p)[2]=="pearl","三号槽换招成功")
	await _key(KEY_5)
	_check(hall.skills.selected==Book.special(p) and Book.equipped(p).size()==4,"专属固定第五格")
	await _key(KEY_ESCAPE)
	await _click(552,339)
	board = hall.board
	_check(board.phase=="pick" and board.battle.fighters.size()==4 and paused,"双打起手")
	_check(root.get_node("Music")._song=="breakers","切换战斗曲")
	await _key(KEY_5)
	await _key(KEY_ENTER)
	_check(board.actor==0 and board.slot==4 and board.history.is_empty(),"低怒不可提交第五格")
	await _click(553,138)
	await _click(431,268)
	_check(board.aim==3 and board.slot==3,"鼠标选目标和招式")
	await _key(KEY_ENTER)
	_check(board.actor==1 and board.contest.planned()==1 and board.contest.previous_order().contains("聚气击"),"第一只确认后提示指令")
	await _key(KEY_BACKSPACE)
	_check(board.actor==0 and board.contest.planned()==0,"第二只前可撤销")
	await _key(KEY_3)
	_check(board.stage.targets.size()==2,"群体技标出两个目标")
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	_check(board.phase=="play" and board.battle.round_no==2,"收齐指令自动结算一轮")
	await _key(KEY_ESCAPE)
	_check(board.panel=="exit" and game.active_panel==hall,"退出前二次确认")
	var progress: float = board.stage.progress
	await _pump()
	_check(board.stage.progress==progress,"退出确认期间暂停动画")
	await _key(KEY_ESCAPE)
	await _key(KEY_SPACE)
	_check(board.phase=="pick" and board.history.size()==4 and board.battle.round_no==2,"跳过回放不重复攻击")
	_check(not board.battle.can_cast(0,2) and board.battle.fighters[0].rage>0,"已使用招式冷却和独立怒气")
	await _click(480,14)
	_check(board.panel=="log","战报可见")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _click(392,213)
	_check(hall.lobby.visible and not hall.board and p.exp==98,"退出不发奖励")
	_check(root.get_node("Music")._song=="court","退出恢复皇城音乐")
	await _single(p)
	await _pair(p)
	await _key(KEY_ESCAPE)
	_check(game.active_panel==guide and guide._page=="guide" and paused,"原路退回指南")
	await _key(KEY_ESCAPE)
	_check(not paused and not game.bag_open and city.get_node("Player").position.distance_to(start)<1.,"退出不换地图、不移动玩家")
	_check(is_same(game.pet_inst,p) and game.caught.size()==1 and game.storage.is_empty(),"出战和收藏未被借用精灵覆盖")
	guide.open("arena")
	guide._duel()
	_check(paused and game.active_panel!=guide,"演武场也能开启对战")
	await _key(KEY_ESCAPE)
	_check(guide._page=="arena","返回竞技场选择")
	await _key(KEY_ESCAPE)
	print("[check_duel_ui] %d / %d %s" % [good,good+bad,"PASS" if bad==0 else "FAIL"])
	quit(0 if bad==0 else 1)


func _single(p: Dictionary) -> void:
	await _key(KEY_1)
	await _key(KEY_ENTER)
	board=hall.board
	_check(board.battle.fighters.size()==2 and board.battle.fighters[0].hp==p.stats.hp,"单打恢复满生命")
	var used := false
	for n in 30:
		if board.phase=="over": break
		if board.battle.can_cast(0,4):
			await _key(KEY_5)
			used = true
		else:
			await _key(KEY_1)
		await _key(KEY_ENTER)
		await _key(KEY_SPACE)
	_check(used and board.history.any(func(s):return "沧海映月" in s),"自然积怒且发动真实专属招式")
	_check(board.phase=="over" and board.battle.winner==0 and p.level==6 and p.exp==48,"胜利升级并结算一次")
	_check(Book.unlocked(p,"watercat_eddy") and Book.equipped(p)[2]=="pearl","领悟技能不自动顶掉原招式")
	await _key(KEY_ESCAPE)
	_check(hall.lobby.teams[1][0].level==6,"下一场陪练匹配成长后的等级")


func _pair(p: Dictionary) -> void:
	await _click(372,16)
	await _key(KEY_2)
	hall.lobby.select_seat(3)
	hall.lobby.assign(hall.lobby.loans[5])
	_check(hall.lobby.hotseat and hall.lobby.teams[1][1].family_id=="jelly","同屏乙方可以调整队伍")
	await _key(KEY_ENTER)
	board = hall.board
	var xp := int(p.exp)
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	_check(board.phase=="pass" and board.history.is_empty() and board.contest.previous_order().is_empty(),"换边不透露甲方指令")
	await _key(KEY_ENTER)
	_check(board.actor==2 and not board.contest.undo(),"甲方指令锁定")
	await _key(KEY_1)
	await _key(KEY_ENTER)
	await _key(KEY_1)
	await _key(KEY_ENTER)
	await _key(KEY_SPACE)
	_check(board.history.size()==4 and board.battle.round_no==2 and board.actor==0,"同屏双打双方完成一回合")
	for step in 140:
		match board.phase:
			"pass": board.plan()
			"pick":
				var chosen: Dictionary = board.battle.computer(board.actor)
				board.slot=chosen.slot
				board.aim=chosen.target
				board.confirm()
			"play": board.skip()
			"over": break
		if board.phase=="over": break
	_check(board.phase=="over" and p.exp==xp,"友谊赛不计经验")
	await _key(KEY_ESCAPE)


func _pump() -> void:
	for i in 2: await process_frame


func _key(code: Key) -> void:
	for state in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = state
		root.push_input(ev,true)
		await _pump()


func _click(x: int, y: int) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(x,y)
	motion.global_position = motion.position
	root.push_input(motion,true)
	await _pump()
	for state in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.position = motion.position
		ev.global_position = ev.position
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = state
		root.push_input(ev,true)
		await _pump()
