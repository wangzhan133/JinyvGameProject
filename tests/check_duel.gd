extends SceneTree
## 纯回合规则、旧档恢复与训练收益。无需进入实时战斗。
const Book := preload("res://tools/duel/book.gd")
const Battle := preload("res://tools/duel/battle.gd")
const Contest := preload("res://tools/duel/contest.gd")
var passed := 0
var failed := 0
var gs: Node


func _check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ",label)


func _pet(family := "watercat", level := 5) -> Dictionary:
	var p := PetData.make_instance(family,0,level,"renzhen")
	PetData.refresh_growth(p)
	return p


func _initialize() -> void:
	await process_frame
	gs = root.get_node("GameState")
	gs.guest_inventory = true
	gs.sandbox = true
	_catalog()
	_equipment()
	_rounds()
	_duos()
	_progress()
	_specials()
	_matrix()
	print("[check_duel] %d / %d %s" % [passed,passed+failed,"PASS" if failed==0 else "FAIL"])
	quit(0 if failed==0 else 1)


func _catalog() -> void:
	var signatures := []
	for f in PetData.families():
		var p := _pet(f.id,1)
		var skills := Book.pool(p)
		var ult := Book.special(p)
		_check(skills.size()==12 and Book.equipped(p).size()==4,"每族十二选四 "+f.id)
		_check(not ult in skills and not ult in signatures and Book.move(ult).special,"独立专属技 "+f.id)
		signatures.append(ult)
		var names := []
		for id in skills:
			var row := Book.move(id)
			_check(not id in names and row.power>0 and row.cd>=0 and row.cd<=2 and
				Book.EFFECTS.has(row.effect) and not row.get("special",false),"技能定义 "+id)
			names.append(id)
		for level in [1,6,9,12,18,24]:
			p.level = level
			var unlocked := 0
			for id in skills:
				unlocked += int(Book.unlocked(p,id))
			_check(unlocked == 4+[1,6,9,12,18,24].find(level),"等级解锁 "+f.id+str(level))
		_check(Book.special(p)==ult and Book.equipped(p)==skills.slice(0,4),"升级保留槽位 "+f.id)
	_check(signatures.size()==7,"覆盖七族")


func _equipment() -> void:
	var p := _pet()
	var twin := p.duplicate(true)
	gs._restore({"caught":[p,twin],"pet_index":1,"dewfruit":1,"reef_materials":{"jelly":2,"sandcrab":1}})
	var defaults := Book.equipped(p)
	_check(not p.has("duel") and Book.equipped(p).size()==4,"老档无需迁移")
	_check(not Book.change(gs,p,"bud",0).is_empty(),"技能未学不可上阵")
	_check(not Book.change(gs,p,Book.special(p),3).is_empty(),"不能把专属技塞进普通格")
	_check(not Book.change(gs,p,"emberfox_claw",0).is_empty(),"非本族招式不可上阵")
	_check(not Book.change(gs,p,"watercat_eddy",0).is_empty(),"不足等级不能配招")
	_check(not Book.change(gs,p.duplicate(true),"bud").is_empty(),"副本不能扣材料")
	_check(Book.change(gs,p,"bud").is_empty() and gs.dewfruit==0,"扣一次潮露果")
	_check(not Book.change(gs,p,"bud").is_empty() and not Book.change(gs,twin,"bud").is_empty(),"防重复和余额不足")
	_check(Book.change(gs,p,"pearl").is_empty() and gs.material_count("jelly")==1,"凝珠单独扣除")
	_check(Book.change(gs,p,"shell").is_empty() and gs.material_count("sandcrab")==0,"甲片单独扣除")
	_check(Book.change(gs,p,"bud",2).is_empty() and Book.equipped(p)[2]=="bud","替换指定槽位")
	_check(not Book.change(gs,p,"bud",3).is_empty() and Book.equipped(twin)==defaults,"两个同名个体独立")
	_check(gs.store_pet(0) and Book.equipped(gs.storage[0])[2]=="bud","转入花园仍保持")
	var state = JSON.parse_string(JSON.stringify(gs._snapshot()))
	_check(gs._valid_save(state),"版本 8 快照可回读")
	gs._restore(state)
	_check(Book.learned(gs.storage[0]).size()==3 and Book.equipped(gs.storage[0])[2]=="bud","归档与恢复")
	var a := _pet()
	a.duel = {"slots":[Book.special(a),"bad","swift","swift",42,null],"learned":["xxx","watercat_eddy"]}
	_check(Book.equipped(a).size()==4 and Book.equipped(a)[0]=="swift" and Book.learned(a).is_empty(),"清理损坏的技能记录")
	a.duel = "bad"
	_check(Book.equipped(a)==defaults,"损坏字段回退")
	gs.dewfruit = 3
	_block(true)
	var error := Book.change(gs,gs.caught[0],"bud")
	_check(not error.is_empty() and gs.dewfruit==3 and not gs.caught[0].has("duel"),"写档失败退回材料和记录")
	_block(false)


func _block(state: bool) -> void:
	gs._save_blocked = state
	gs.guest_inventory = not state
	gs.sandbox = not state


func _rounds() -> void:
	var b := Battle.new()
	var c := _pet()
	_check(not b.setup([],[]) and not b.setup([c],[]) and not b.setup([c,c,c],[c,c,c]),"仅允许两种对等规模")
	_check(b.setup([c],[_pet("emberfox")]),"创建单打")
	var before := b.fighters.duplicate(true)
	_check(not b.can_cast(0,4) and b.order(0,4,1).is_empty(),"初始第五槽锁定")
	_check(b.order(0,-1,1).is_empty() and b.order(-1,0,1).is_empty() and b.order(0,0,0).is_empty(),"拒绝越界与打队友")
	var a := b.order(0,0,1)
	var z := b.order(1,0,0)
	_check(b.resolve([a]).is_empty() and b.resolve([a,a]).is_empty() and b.fighters==before,"缺指令、双指令不推进")
	var moves := b.resolve([a,z])
	_check(moves.size()==2 and moves[0].actor==1,"同优先级按速度行动")
	var hit: Dictionary = moves[0].hits[0]
	var rage := maxi(1,roundi(70.*hit.loss/c.stats.hp))
	_check(moves[0].after[0].rage==rage and moves[0].after[1].rage==25,"攻击与实际扣血分别加怒")
	_check(b.fighters[0].rage==25+rage and moves[0].after[0].rage==rage,"快照不可回写")
	_check(b.resolve([a,z]).is_empty() and b.round_no==2,"旧指令不能重放")
	b.fighters[0].rage = 99
	b.fighters[0].shield = 999
	moves = b.resolve([b.order(0,2,1),b.order(1,0,0)])
	_check(moves[0].hits[0].loss==0 and moves[0].after[0].rage==99,"护盾吸收不加怒")
	_check(b.can_cast(0,4) and b.fighters[0].rage==100 and not b.can_cast(0,2),"怒气封顶与冷却")
	moves = b.resolve([b.order(0,4,1),b.order(1,0,0)])
	_check(moves[-1].move==Book.special(c) and moves[-1].after[0].rage==0,"放专属技清空怒气")
	b.setup([c],[_pet("emberfox")])
	moves = b.resolve([b.order(0,1,1),b.order(1,0,0)])
	_check(moves[0].actor==0,"先手技优于速度")
	b.setup([c],[_pet()])
	moves = b.resolve([b.order(0,0,1),b.order(1,0,0)])
	var back := b.resolve([b.order(0,0,1),b.order(1,0,0)])
	_check(moves[0].actor==0 and back[0].actor==1,"同速先手按轮次交换")
	b.setup([c],[_pet()])
	b.round_no = Battle.ROUND_LIMIT
	b.resolve([b.order(0,0,1),b.order(1,0,0)])
	_check(b.winner == Battle.DRAW and not b.can_cast(0,1),"限回合按血量占比判平局")


func _duos() -> void:
	var c := Contest.new()
	var p := _pet()
	var q := _pet("grass")
	_check(not c.begin([p,p],[p,q]),"双打不能重复使用同一个体")
	_check(c.begin([p,q],[_pet("rock"),_pet("rock")],true),"同屏双打")
	var b := c.battle
	b.fighters[2].hp = 1
	_check(c.pick(4,2)=="invalid" and c.pick(1,2)=="next" and c.actor()==1,"两位独立行动")
	_check(c.undo() and c.actor()==0 and c.pick(1,2)=="next","可撤销重选")
	_check(c.pick(0,2)=="pass" and c.actor()==2 and not c.undo(),"换边不能撤销对手指令")
	_check(c.play_round().is_empty() and c.pick(0,0)=="next" and c.pick(0,1)=="ready","双方确认后才开打")
	var events := c.play_round()
	var redirected := false
	for event in events:
		if event.actor==1: redirected = event.redirect and event.hits[0].target==3
	_check(redirected and events.size()==3,"击倒后自动转火，倒下者取消行动")
	_check(b.fighters[2].hp==0 and b.winner==Battle.ONGOING and b.live(1)==[3],"双打剩一只继续")
	_check(c.pick(0,3)=="next" and c.pick(0,3)=="pass" and c.pick(0,1)=="ready","第二轮跳过倒下者")
	c.begin([p,q],[_pet("rock"),_pet("grass")])
	b.fighters[0].rage = 100
	_check(not b.can_cast(1,4) and b.can_cast(0,4),"双打怒气互相独立")
	c.pick(4,2)
	c.pick(0,3)
	var actions := c.play_round()
	for event in actions:
		if event.actor==0:
			_check(event.hits.size()==2 and event.after[0].rage==0,"群攻命中两只，消耗一次")
	_check(c.play_round().is_empty(),"同一轮不能二次结算")


func _progress() -> void:
	var c := Contest.new()
	var a := _pet("watercat",11)
	var follower := _pet("grass")
	var stored := _pet("rock")
	a.exp = 215
	stored.exp = 95
	gs._restore({"caught":[a,follower],"storage":[stored],"pet_index":1})
	c.begin([a,stored],[_pet(),_pet()])
	c.battle.winner = 0
	_block(true)
	_check(c.settle(gs)[0].begins_with("保存失败") and a.level==11 and stored.level==5 and not gs.hunts_unlocked,"失败回滚等级、形态和追猎")
	_block(false)
	c.begin([a,stored],[_pet(),_pet()])
	c.battle.winner = 0
	_check(c.settle(gs).size()==2 and a.level==12 and stored.level==6 and gs.hunts_unlocked,"参战个体分别升级")
	_check(a.form_id=="watercat_2" and Book.unlocked(a,"sweep") and Book.unlocked(stored,"rock_quake"),"进化并领悟对应技能")
	_check(is_same(gs.pet_inst,follower) and follower.exp==0,"不切换原野伙伴")
	_check(c.settle(gs).is_empty() and stored.exp==45,"不可重复领奖")
	c.begin([a],[_pet()],true)
	c.battle.winner = 0
	_check(c.settle(gs).is_empty() and a.exp==45,"同屏友谊赛不发经验")
	c.begin([_pet()],[_pet()])
	c.battle.winner = 0
	_check(c.settle(gs).is_empty(),"陪练不领奖")


func _specials() -> void:
	for family in PetData.families():
		var b := Battle.new()
		b.setup([_pet(family.id),_pet()],[_pet("rock",12),_pet("treant",12)])
		b.fighters[0].rage = 100
		b.fighters[0].stats.spd = 200
		b.fighters[0].hp -= 23
		b.fighters[1].hp -= 30
		b.fighters[2].shield = 5
		var result := b.resolve([b.order(0,4,2),b.order(1,0,2),b.order(2,0,0),b.order(3,0,1)])
		var ev: Dictionary = result[0]
		var user: Dictionary = ev.after[0]
		var friend: Dictionary = ev.after[1]
		var target: Dictionary = ev.after[2]
		_check(user.rage==0 and ev.actor==0 and ev.move==Book.special({"family_id":family.id}),"专属归属和耗怒 "+family.id)
		_check(ev.hits[0].loss>0 and target.hp<target.stats.hp,"专属技有伤害 "+family.id)
		match family.id:
			"watercat": _check(user.hp>user.stats.hp-23 and ev.hits.size()==2,"沧海映月双目标吸取")
			"emberfox":
				var above := b._damage(user,target,ev.move)
				target.hp = 1
				_check(b._damage(user,target,ev.move)>above,"九尾焚心残血增伤")
			"grass": _check(user.hp>user.stats.hp-23 and friend.hp>friend.stats.hp-30,"万木逢春全队治疗")
			"rock": _check(user.shield>0 and friend.shield>0,"千峰镇岳全队护盾")
			"treant": _check(target.marked and ev.after[3].marked,"森罗万象全体破绽")
			"jelly": _check(user.shield>0 and friend.rage==35,"鲸灯引潮护盾和友方鼓舞")
			"sandcrab": _check(target.shield==5 and ev.hits[0].block==0,"断岳金钳穿盾")
	var duel := Battle.new()
	var a := _pet()
	a.duel = {"slots":["guard","pulse","bud","pearl"],"learned":["pearl","bud"]}
	duel.setup([a],[_pet("rock")])
	var available := true
	for i in Battle.ROUND_LIMIT:
		duel.fighters[0].hp = 80
		duel.fighters[1].hp = 80
		var moves := []
		for slot in 4:
			if duel.can_cast(0,slot): moves.append(slot)
		if moves.is_empty():
			available = false
			break
		duel.resolve([duel.order(0,moves[0],1),duel.order(1,0,0)])
	_check(available,"四个有冷却的招式也不会全部锁死")


func _matrix() -> void:
	var total := 0
	var ults := 0
	for f in PetData.families():
		for g in PetData.families():
			for level in [5,12,24]:
				for n in [1,2]:
					var b := Battle.new()
					var a := _pet(f.id,level)
					var z := _pet(g.id,level)
					b.setup([a] if n==1 else [a,_pet(g.id,level)], [z] if n==1 else [z,_pet(f.id,level)])
					var ok := true
					for tick in Battle.ROUND_LIMIT:
						var orders := []
						for i in b.live(0)+b.live(1): orders.append(b.computer(i))
						var result := b.resolve(orders)
						if result.is_empty(): ok = false
						for ev in result:
							if Book.move(ev.move).get("special",false): ults += 1
						for u in b.fighters:
							if u.hp < 0 or u.hp > u.stats.hp or u.rage<0 or u.rage>100: ok = false
						if b.winner != Battle.ONGOING: break
					_check(ok and b.winner!=Battle.ONGOING, "完整比赛 %s/%s %d %d" % [f.id,g.id,level,n])
					total += 1
	print("DUEL_SIM matches=",total," specials=",ults)
	_check(ults>total,"常规对局能攒满怒气")
