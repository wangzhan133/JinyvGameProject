extends Control
## 出阵只暂存对精灵个体的引用，不改变随身槽、仓库或出战状态。
const S := preload("res://tools/duel/style.gd")
const Stage := preload("res://tools/duel/stage.gd")
const Battle := preload("res://tools/duel/battle.gd")
const Book := S.Book
const UI := S.UI
const MAX_PAGE := 6
signal requested(left: Array, right: Array, hotseat: bool)
signal edit(pet: Dictionary)
signal close
signal rules

var teams := [[],[]]
var loans := []
var party_size := 1
var hotseat := false
var side := 0
var seat := 0
var tab := 0
var page := 0
var rival := 0
var stage: Stage
var menu: Control
var _groups := []


func _ready() -> void:
	size = Vector2(640,360)
	S.line(self,0,0,640,360,S.INK)
	stage = Stage.new(true)
	add_child(stage)
	menu = S.layer(self)
	var friends := []
	for group in [GameState.caught,GameState.storage]:
		var list := []
		for pet in group:
			if not Book.special(pet).is_empty():
				list.append(pet)
				friends.append(pet)
		_groups.append(list)
	if friends.size()>1 and GameState.pet_index>0:
		for i in friends.size():
			if is_same(friends[i],GameState.pet_inst):
				friends.push_front(friends.pop_at(i))
				break
	var level := int(friends[0].level) if not friends.is_empty() else 5
	for f in PetData.families():
		loans.append(_borrow(f.id,level))
	_groups.append(loans)
	teams[0].append(friends[0] if not friends.is_empty() else loans[0])
	teams[0].append(friends[1] if friends.size()>1 else loans[3])
	while _groups[tab].is_empty(): tab += 1
	_rivals()
	refresh()


func _borrow(family: String, level: int) -> Dictionary:
	var p := PetData.make_instance(family,0,level,"renzhen")
	PetData.refresh_growth(p)
	return p


func _rivals() -> void:
	teams[1].clear()
	for i in 2:
		var index := (1+rival+i)%loans.size()
		var rival_pet := _borrow(loans[index].family_id,int(teams[0][i].level))
		# 高等级陪练会换上已领悟的本族技能，同样只能带四招。
		if not hotseat:
			var pool := Book.pool(rival_pet)
			var slots := Book.equipped(rival_pet)
			for pair in [[4,1],[6,2],[7,0],[8,3]]:
				var id: String = pool[pair[0]]
				if Book.unlocked(rival_pet,id):
					slots[pair[1]] = id
			rival_pet.duel = {"slots":slots}
		teams[1].append(rival_pet)


func shift_rivals() -> void:
	if hotseat: return
	rival = (rival+1)%loans.size()
	_rivals()
	refresh()


func team_size(n: int) -> void:
	if n not in [1,2]: return
	party_size = n
	seat = 0
	refresh()


func mode(two: bool) -> void:
	if hotseat == two: return
	hotseat = two
	side = 0
	seat = 0
	_rivals()
	refresh()


func select_seat(index: int) -> void:
	if index<0 or index>=party_size*(2 if hotseat else 1): return
	side = index/party_size
	seat = index%party_size
	refresh()


func _source(index: int) -> void:
	tab = index
	page = 0
	refresh()


func _turn(step: int) -> void:
	var pages := ceili(float(_groups[tab].size())/MAX_PAGE)
	page = clampi(page+step,0,maxi(0,pages-1))
	refresh()


func assign(pet: Dictionary) -> void:
	# 同队选择已经上场的精灵，交换两名队员。相同族群的两个个体仍然可以一起上场。
	var team: Array = teams[side]
	if is_same(team[1-seat],pet):
		team[1-seat] = team[seat]
	team[seat] = pet
	if not hotseat: _rivals()
	refresh()


func start() -> void:
	if Lan.active or not is_visible_in_tree(): return
	if not hotseat: _rivals()
	requested.emit(teams[0].slice(0,party_size),teams[1].slice(0,party_size),hotseat)


func refresh() -> void:
	UI.clear(menu)
	var preview := Battle.new()
	preview.setup(teams[0].slice(0,party_size),teams[1].slice(0,party_size))
	stage.units = preview.fighters
	stage.active = side*party_size+seat
	S.header(menu,"精灵对战")
	S.button(menu,121,4,57,26,"1v1",team_size.bind(1),party_size==1,14)
	S.button(menu,180,4,57,26,"2v2",team_size.bind(2),party_size==2,14)
	S.button(menu,261,4,78,26,"人机切磋",mode.bind(false),not hotseat)
	S.button(menu,341,4,78,26,"同屏双人",mode.bind(true),hotseat)
	S.button(menu,502,4,56,26,"规则",rules.emit)
	S.button(menu,561,4,69,26,"返回",close.emit)
	var vs := S.text(menu,286,68,68,38,"VS",24,S.IVORY,S.MID)
	vs.add_theme_constant_override("outline_size",6)
	vs.add_theme_color_override("font_outline_color",S.INK)
	for i in preview.fighters.size():
		var member: Dictionary = preview.fighters[i]
		var p: Dictionary = teams[member.side][i%party_size]
		var x := int(stage.place(i).x)
		var allowed: bool = hotseat or member.side==0
		var selected := stage.active == i
		var tint := S.SEA if member.side==0 else S.RED
		var width := 120 if party_size==2 else 168
		var who := S.side_name(member.side,hotseat)
		if party_size==2:
			who = ("甲" if member.side==0 else "乙") + str(i%2+1) if hotseat else ("我" if member.side==0 else "敌") + str(i%2+1)
		var plate := S.panel(menu,x-width/2,147,width,26,Color("175257") if selected else S.DARK,S.GOLD if selected else S.EDGE)
		S.text(plate,3,1,width-6,23,"%s  %s Lv.%d" % [who,member.name,member.level],10 if width<150 else 12,S.IVORY if selected else tint,S.MID)
		if allowed:
			S.area(menu,x-width/2,47,width,126,select_seat.bind(i)).tooltip_text = "点击调整这个位置的精灵"
			if not Book.owns(GameState,p):
				var flag := S.panel(menu,x-23,38,46,19,S.INK,S.EDGE)
				S.text(flag,0,0,46,19,"陪练",10,S.GOLD,S.MID)
	if not hotseat:
		S.button(menu,288,149,64,23,"换对手",shift_rivals,false,11)
	else:
		var label := S.panel(menu,289,149,62,23,S.INK,S.EDGE)
		S.text(label,0,0,62,23,"同屏",11,S.IVORY,S.MID)
	S.line(menu,0,180,640,1,S.GOLD)
	_roster()
	_profile(teams[side][seat])
	S.line(menu,10,318,620,1,S.EDGE)
	var pos := "%s %d 号位" % [S.side_name(side,hotseat),seat+1]
	var tip := "双方轮流选招，不计经验" if hotseat else "胜利后，参战的自有精灵各获 50 经验"
	if not Book.owns(GameState,teams[side][seat]): tip = "陪练临时出场，不存入收藏或获得经验"
	S.text(menu,13,323,475,28,"正在选  %s    ·    %s" % [pos,tip],11,S.MUTED)
	S.action(menu,493,322,137,33,"开始对战",start)


func _roster() -> void:
	var list: Array = _groups[tab]
	var count := maxi(1,ceili(float(list.size())/MAX_PAGE))
	for j in 3:
		var title := "%s %d" % [["随身","寄养","陪练"][j],_groups[j].size()]
		S.button(menu,10+j*74,185,71,24,title,_source.bind(j),tab==j,11)
	S.button(menu,287,185,26,24,"‹",_turn.bind(-1),false,15).disabled = page<=0
	S.text(menu,313,184,50,25,"%d / %d" % [page+1,count],11,S.MUTED,S.MID)
	S.button(menu,363,185,26,24,"›",_turn.bind(1),false,15).disabled = page+1>=count
	if list.is_empty():
		S.text(menu,13,217,373,40,"这里还没有精灵。先借一只陪练试试。",12,S.MUTED,S.MID)
	if tab!=2 and list.size()<=3:
		if list.size()==1:
			S.text(menu,152,213,227,23,"点场上位置，再选精灵上场",12,S.SEA)
			S.text(menu,152,234,228,22,"野外捕捉后，可在这里配置招式",11,S.MUTED)
		S.line(menu,12,264,374)
		S.text(menu,11,269,69,42,"借用陪练",11,S.GOLD)
		for i in loans.size():
			var friend: Dictionary = loans[i]
			var b := S.button(menu,77+i*45,270,41,40,"",assign.bind(friend),is_same(friend,teams[side][seat]))
			UI.icon(b,Rect2(4,4,33,32),S.Art.portrait(friend.family_id,PetData.form_index(friend)))
			b.tooltip_text = "%s  ·  仅本场使用" % friend.form_name
	for j in MAX_PAGE:
		var idx := j+page*MAX_PAGE
		if idx>=list.size(): break
		var pet: Dictionary = list[idx]
		var active := is_same(pet,teams[side][seat])
		var card := S.button(menu,10+(j%3)*128,213+(j/3)*51,124,48,"",assign.bind(pet),active)
		UI.icon(card,Rect2(5,6,35,35),S.Art.portrait(pet.family_id,PetData.form_index(pet)))
		var color: Color = S.COLORS[PetData.element(pet.family_id)]
		S.text(card,43,4,78,19,pet.form_name,12,S.IVORY)
		var num := ""
		for k in party_size:
			if is_same(teams[side][k],pet): num = "  ◆%d" % (k+1)
		S.text(card,43,23,78,20,"%s  Lv.%d%s" % [PetData.ELEMENT_NAMES[PetData.element(pet.family_id)],pet.level,num],10,color)
		card.tooltip_text = "%s   %s   经验 %d / %d" % [pet.form_name,pet.nature_name,pet.exp,GameState.exp_need(pet)]


func _profile(pet: Dictionary) -> void:
	var p := S.panel(menu,396,185,234,127)
	var mine := Book.owns(GameState,pet)
	S.text(p,9,5,147,22,"%s  Lv.%d" % [pet.form_name,pet.level],13,S.IVORY)
	if mine:
		S.button(p,150,5,76,24,"调整招式",edit.emit.bind(pet),true,11)
	else:
		S.text(p,150,6,74,21,"固定招式",11,S.MUTED,S.MID)
	S.text(p,9,29,219,19,"命 %d    攻 %d    防 %d    速 %d" % [pet.stats.hp,pet.stats.atk,pet.stats.def,pet.stats.spd],10,S.MUTED)
	var slots := Book.equipped(pet)
	for i in slots.size():
		var x := 9 + (i%2)*109
		var y := 50 + (i/2)*22
		S.skill_icon(p,x,y,20,slots[i],pet.family_id)
		S.text(p,x+23,y,84,20,Book.move(slots[i]).name,11)
	S.line(p,10,96,214)
	S.text(p,9,99,217,22,"专属  ·  %s      满怒可用" % Book.move(Book.special(pet)).name,11,S.GOLD)


func key(code: int) -> void:
	if code in [KEY_1,KEY_2]: team_size(code-KEY_1+1)
	elif code in [KEY_ENTER,KEY_KP_ENTER]: start()
	elif code in [KEY_LEFT,KEY_RIGHT]: _turn(-1 if code==KEY_LEFT else 1)
