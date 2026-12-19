extends Control
## 对一个精灵配置四格。先查看招式，再点明确的费用按钮学习，最后选择要替换的一格。
const S := preload("res://tools/duel/style.gd")
const Book := S.Book
const UI := S.UI
signal close
var pet: Dictionary
var selected := ""
var notice := ""


func show_pet(record: Dictionary) -> void:
	pet = record
	selected = Book.equipped(pet)[0]
	notice = ""
	show()
	refresh()


func _focus(id: String) -> void:
	selected = id
	notice = ""
	refresh()


func _learn() -> void:
	if not is_visible_in_tree(): return
	notice = Book.change(GameState,pet,selected)
	if notice.is_empty():
		notice = "已学会「%s」，点击下方一格替换" % Book.move(selected).name
		Combat.cue("forge")
	refresh()


func _equip(slot: int) -> void:
	if not is_visible_in_tree(): return
	var old := Book.equipped(pet)
	if slot<0 or slot>=old.size(): return
	if not Book.unlocked(pet,selected) or selected in old:
		_focus(old[slot])
		return
	notice = Book.change(GameState,pet,selected,slot)
	if notice.is_empty():
		notice = "已装备「%s」，原招式仍可换回" % Book.move(selected).name
		Combat.cue("equip")
	refresh()


func refresh() -> void:
	UI.clear(self)
	S.line(self,0,0,640,360,S.INK)
	S.header(self,"招式修习")
	S.text(self,131,1,400,31,"回合对战专用    ·    每只精灵独立配招",12,S.MUTED)
	S.button(self,541,4,88,26,"返回选阵",close.emit,true)
	var slots := Book.equipped(pet)
	var family: String = pet.family_id
	var available := Book.pool(pet)
	for i in available.size():
		var id: String = available[i]
		var row := Book.move(id)
		var owned := Book.unlocked(pet,id)
		var badge := "已学会"
		var tint := S.SEA
		if id in slots:
			badge = "已装备  %d" % (slots.find(id)+1)
			tint = S.GOLD
		elif not owned:
			if row.has("material"):
				badge = "%s ×%d" % [Book.MATERIAL_NAMES[row.material],row.cost]
				tint = S.GOLD
			else:
				badge = "Lv.%d 解锁" % row.level
				tint = S.MUTED
		var tile := S.button(self,10+(i%3)*124,43+(i/3)*51,120,47,"",_focus.bind(id),selected==id)
		tile.set_meta("skill",id)
		S.skill_icon(tile,6,10,26,id,family)
		S.text(tile,37,3,79,21,row.name,13,S.IVORY if owned else S.TEXT)
		S.text(tile,37,23,80,19,badge,10,tint)
	var detail := S.panel(self,386,43,244,201)
	UI.icon(detail,Rect2(9,5,40,40),S.Art.portrait(family,PetData.form_index(pet)))
	S.text(detail,53,4,181,20,"%s  Lv.%d" % [pet.form_name,pet.level],13,S.IVORY)
	S.text(detail,53,24,181,17,"经验 %d / %d" % [pet.exp,GameState.exp_need(pet)],10,S.MUTED)
	S.bar(detail,53,43,176,4,pet.exp,GameState.exp_need(pet),S.SEA)
	S.line(detail,9,55,226)
	var move := Book.move(selected)
	var signature: bool = move.get("special",false)
	var element := Book.element(selected,family)
	var name_text: String = "专属 · " + move.name if signature else str(move.name)
	S.text(detail,11,58,167,25,name_text,15,S.GOLD if signature else S.IVORY)
	var element_name: String = PetData.ELEMENT_NAMES.get(element,"无")
	S.text(detail,172,60,60,23,element_name+"属性",11,S.COLORS[element],S.RIGHT)
	var scope := "敌方全体" if move.get("all",false) else "敌方单体"
	var cooldown := "怒气 100" if signature else ("冷却 %d 轮" % move.cd if move.cd else "无冷却")
	S.text(detail,11,85,228,19,"威力 %d   ·   %s   ·   %s" % [move.power,scope,cooldown],11)
	S.text(detail,11,105,226,20,Book.description(selected),11,S.SEA)
	if signature:
		S.text(detail,11,133,225,55,"固定在第五格。\n满怒时可用，施放后清空怒气。",11,S.GOLD)
	elif Book.unlocked(pet,selected):
		var hint := "选中另一招，再点下方技能格替换" if selected in slots else "点击下方 1–4 格中的任意一格装备"
		S.text(detail,11,142,221,34,hint,11,S.MUTED,S.MID)
	elif move.has("material"):
		var mat: String = move.material
		var count := Book.balance(GameState,mat)
		S.text(detail,11,128,224,20,"%s   ·   持有 %d" % [Book.SOURCES[mat],count],10,S.MUTED)
		var buy := S.action(detail,9,155,226,35,"消耗%s ×%d 学习" % [Book.MATERIAL_NAMES[mat],move.cost],_learn)
		buy.disabled = count<int(move.cost)
	else:
		S.text(detail,8,144,228,33,"精灵升到 Lv.%d 时自动领悟" % move.level,12,S.GOLD,S.MID)
	var swapping := Book.unlocked(pet,selected) and selected not in slots
	S.text(self,12,249,119,26,"已装备  4 / 4",13,S.IVORY)
	var note := "点击下方一格替换" if swapping else "数字键 1–4 选格，第五格为本族专属技"
	S.text(self,144,249,484,26,notice if not notice.is_empty() else note,11,S.SEA if swapping else S.MUTED,S.RIGHT)
	for i in 5:
		var id: String = Book.special(pet) if i==4 else slots[i]
		var button := S.button(self,10+i*124,280,120,67,"",_focus.bind(id) if i==4 else _equip.bind(i),
			selected==id or (i<4 and swapping))
		button.set_meta("slot",i)
		S.skill_icon(button,9,9,24,id,family)
		S.text(button,39,8,76,24,Book.move(id).name,12,S.GOLD if i==4 else S.IVORY)
		var role := "专属 · 需满怒" if i==4 else ("替换此格" if swapping else str(Book.SHORT[Book.move(id).effect]))
		S.text(button,6,35,108,22,"%d   %s" % [i+1,role],11,S.GOLD if i==4 else S.SEA,S.MID)


func key(code: int) -> void:
	if code in [KEY_1,KEY_2,KEY_3,KEY_4]: _equip(code-KEY_1)
	elif code==KEY_5: _focus(Book.special(pet))
