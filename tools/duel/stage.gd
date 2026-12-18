extends Control
## 一次行动只播放一个快照。动画读事件并画出移动轨迹，不向战斗模型写入伤害。
const Court := preload("res://tools/duel/court.gd")
const Style := preload("res://tools/duel/style.gd")
const Book := Style.Book
const Art := Style.Art
const INK := Color("122033")
const GLINT := Color("fff4ce")
var lobby := false
var units: Array = []
var active := -1
var targets: Array = []
var event := {}
var progress := 0.
# 按七族最高手绘姿态留出头部、跳跃和姓名条间隙。
const HEIGHTS := {"watercat":[20,24,29], "emberfox":[22,25,29],"grass":[28,33,38],
	"rock":[18,18,25],"treant":[27,29,34],"jelly":[27,31,35],"sandcrab":[18,22,26]}
var _time := 0.
var _offset := 14
var _image: Texture2D


func _init(preview := false) -> void:
	lobby = preview
	_offset = 22 if lobby else 14
	size = Vector2(640,149 if lobby else 188)
	position = Vector2(0,35)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_image = Court.new().background()


func place(i: int) -> Vector2:
	if units.size() <= 2:
		return Vector2(159 if i==0 else 481,104 if lobby else 154)
	var x: int = [94,222,418,546][i]
	var y := 104. if lobby else (161. if i in [0,3] else 153.)
	return Vector2(x,y)


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_time += delta
	queue_redraw()


func _draw() -> void:
	draw_texture_rect_region(_image,Rect2(Vector2.ZERO,size),Rect2(Vector2(0,_offset),size))
	_ambient()
	var special: bool = not event.is_empty() and Book.move(event.move).get("special",false) == true
	if special:
		draw_rect(Rect2(Vector2.ZERO,size),Color("111633",sin(progress*PI)*.54))
	for i in units.size(): _pad(i)
	for i in units.size(): _pet(i)
	if not event.is_empty():
		for hit in event.hits: _effect(hit,special)


func _ambient() -> void:
	for i in 17:
		var x := fposmod(241.*i+_time*5.6,640.)
		var y := fposmod(43.*i+_time*6.5,164.)-8.
		var pos := Vector2(x+8.*sin(_time+i),y).round()
		draw_rect(Rect2(pos,Vector2(2,1)),Color("ffdf8a"))
		draw_rect(Rect2(pos+Vector2(1,-1),Vector2.ONE),Color("fff6be"))
	for i in 12:
		var x := 260. + fposmod(_time*10.+i*71.,120.)
		var y := 94+i%9-_offset
		draw_rect(Rect2(x,y,3.+5.*absf(cos(i+_time*1.8)),1.),Color("ffefbd"))
	for x in [55,584]:
		for i in 4:
			draw_circle(Vector2(x,63-_offset),12+4*i,Color(1.,.64,.1,.047+.012*sin(_time*2.)))


func _pad(i: int) -> void:
	var pos := place(i)
	var unit: Dictionary = units[i]
	var halo := Style.SEA if unit.side==0 else Style.RED
	var chosen := i == active or i in targets
	var radius := 43. if units.size() > 2 else 50.
	if unit.hp == 0: return
	draw_set_transform(pos,0,Vector2(1,.31))
	draw_circle(Vector2.ZERO,radius+3.,Color("152a39a2"))
	draw_circle(Vector2.ZERO,radius,Color(halo,.37 if chosen else .08))
	draw_arc(Vector2.ZERO,radius,0,TAU,64,halo if chosen else Color(halo,.65),3.)
	if chosen:
		var t := _time * 2.3
		for j in 4:
			var start := t+PI*.5*j
			draw_arc(Vector2.ZERO,radius-5.,start,start+.87,10,GLINT,2.)
	draw_circle(Vector2(0,1),radius*.61,Color("11223283"))
	draw_set_transform(Vector2.ZERO)
	if not lobby and unit.rage>=Book.FULL_RAGE:
		for n in 11:
			var t := fposmod(_time*.87+n*.369,1.)
			var angle := n*2.4
			var spark := pos+Vector2((radius-3.)*sin(angle+t*.3),cos(angle)*10.-t*44.)
			var size_px := 2. if n%2==0 else 1.
			draw_rect(Rect2(spark.round(),Vector2(size_px,2*size_px)), Color(Style.GOLD,sin(t*PI)))


func _pet(i: int) -> void:
	var unit: Dictionary = units[i]
	var rank: int = unit.form
	var family: String = unit.family
	var pos := place(i)
	var side := 1. if unit.side==0 else -1.
	var alive: bool = unit.hp > 0
	var attacking: bool = not event.is_empty() and i==event.actor
	var taking := i in targets and not event.is_empty()
	var phase := 0
	var tint := Color.WHITE
	var zoom := 3. if rank==0 or rank==1 and units.size()==2 and not lobby else 2.
	var extent: int = HEIGHTS[family][rank]
	if extent*zoom > (79. if lobby else 84.): zoom = 2.
	if not alive and not taking:
		draw_circle(pos+Vector2(0,-8),11,Color("152437a0"))
		draw_line(pos+Vector2(-4,-12),pos+Vector2(4,-4),Style.MUTED,2.)
		draw_line(pos+Vector2(4,-12),pos+Vector2(-4,-4),Style.MUTED,2.)
		return
	pos.y += roundf(sin(_time*3.2+i*2.)) * (3. if family=="jelly" else 1.)
	if attacking:
		var p := smoothstep(.13,.37,progress)-smoothstep(.52,.93,progress)
		var charge := sin(PI*clampf(progress/.25,0.,1.))
		var leap := sin(PI*clampf((progress-.14)/.60,0.,1.))
		var clearance := clampf(pos.y-62.-extent*zoom,3.,12.)
		pos.x += side*(31.*p-9.*charge)
		pos.y += 4.*charge-clearance*leap
		phase = int(progress*12.)%6
		tint = Color.WHITE.lerp(GLINT,.45*charge)
	elif taking and progress>.43:
		var shake := sin((progress-.43)*44.)*(1.-smoothstep(.43,.81,progress))
		pos.x -= side*(10.*shake)
		if progress < .57: tint = Color(2.8,1.55,1.35)
		if not alive:
			tint.a = 1.-smoothstep(.61,.96,progress)
			pos.y += 12.*(1.-tint.a)
	if unit.shield>0:
		draw_circle(pos+Vector2(0,-25),33.,Color("94e8ff42"))
		draw_arc(pos+Vector2(0,-25),33.,0,TAU,40,Color("c4ffff"),1.8)
	var span := 34+rank*5
	var art := Art.gait(family,rank,span)[phase]
	draw_set_transform(pos.round(),0.,Vector2(-side*zoom,zoom))
	draw_texture(art,Vector2(-floorf(span*.5),3.-span),tint)
	draw_set_transform(Vector2.ZERO)
	if not event.is_empty() or not alive: return
	if lobby: return
	if i==active or i in targets:
		var ink := Style.GOLD if i==active else Style.RED
		var x := pos.x
		var y := pos.y + 11. + roundf(2.*sin(_time*4.))
		draw_colored_polygon(PackedVector2Array([Vector2(x-8,y+7),Vector2(x,y-2),Vector2(x+8,y+7)]),INK)
		draw_colored_polygon(PackedVector2Array([Vector2(x-5,y+6),Vector2(x,y),Vector2(x+5,y+6)]),ink)


func _effect(hit: Dictionary, special: bool) -> void:
	var unit: Dictionary = units[event.actor]
	var element := Book.element(event.move,unit.family)
	var tint: Color = Style.COLORS[element]
	var hand := place(event.actor) + Vector2(0,-28)
	var center := place(hit.target) + Vector2(0,-25)
	var axis := (center-hand).normalized()
	hand += axis * 26.
	var arc := smoothstep(.18,.46,progress)
	var contact := clampf((progress-.43)/.45,0.,1.)
	var power := 1.5 if special else 1.
	var light := GLINT if special else tint
	if progress < .22:
		var k := progress/.22
		draw_arc(hand,29.-k*19.,k*TAU,k*TAU+5.2,32,Color(light,k),2.)
	if progress >= .18 and progress < .58:
		for z in (3 if special else 1):
			var bend := [-28.,4.,25.][z] as float
			if not special: bend = -12.
			var trail := PackedVector2Array()
			for j in 10:
				var t := maxf(0.,arc-(9-j)*.026)
				trail.append((hand.lerp(center,t)+axis.orthogonal()*sin(t*PI)*bend).round())
			draw_polyline(trail,Color(tint,.38),9.*power)
			draw_polyline(trail,tint,4.*power)
			draw_polyline(trail,GLINT,1.5)
			draw_circle(trail[-1],5.*power,GLINT)
	if progress <= .43: return
	if contact<1.:
		var radius := power*(8.+sqrt(contact)*26.)
		draw_arc(center,radius,0.,TAU,30,Color(light,1.-contact),2.)
		draw_circle(center,radius*.76,Color(tint,(1.-contact)*.28))
		for j in (19 if special else 9):
			var a := j*2.4
			var d := Vector2.from_angle(a)
			var p := center + d*radius*(.7+fmod(j*.273,.54)) + Vector2(0,10.*contact*contact)
			draw_line(p.round(),(p-d*(1.-contact)*10.).round(),Color(GLINT,1.-contact),2.)
		if special: _signature(center,unit.family,tint,contact)
	var fly := center+Vector2(-43,-8-14.*sin(minf(1.,contact)*PI*.6))
	var words := "−%d" % hit.loss if hit.loss>0 else "格挡"
	var color := Style.GOLD if hit.mult>1. else Color.WHITE
	if hit.mult>1.: words += "  克制"
	var font := Style.UI.font()
	draw_string_outline(font,fly,words,HORIZONTAL_ALIGNMENT_CENTER,86,16,5,INK)
	draw_string(font,fly,words,HORIZONTAL_ALIGNMENT_CENTER,86,16,color)


func _signature(center: Vector2, family: String, tint: Color, t: float) -> void:
	var glow := Color(tint,1.-t)
	var core := Color(GLINT,1.-t)
	match family:
		"watercat","sandcrab":
			for s in [-1,1]:
				var pos := center+Vector2(s*40.*(1.-t),0.)
				var a := 0. if s<0 else PI
				if family=="watercat": a += t*PI
				draw_arc(pos,36.,a-1.4,a+1.4,24,glow,8.)
				draw_arc(pos,39.,a-1.4,a+1.4,24,core,2.)
		"emberfox","jelly":
			for i in 7:
				var x := center.x + (i-3)*13.
				var pos := Vector2(x,center.y-28.+sin(i*2.+t*8.)*12.)
				if family=="emberfox":
					draw_line(pos,center,glow,5.)
				else:
					draw_circle(pos,7.,glow)
				draw_line(pos+Vector2(0,-24),pos+Vector2(0,12),core,1.8)
		"grass","treant","rock":
			for i in 7:
				var pos := center+Vector2((i-3)*14.,24.)
				var top := pos+Vector2(9.*cos(i*5.),-(28.+23.*sin(i+1.)+19.*sin(t*PI)))
				if family=="rock":
					draw_colored_polygon(PackedVector2Array([pos+Vector2(-9,0),top,pos+Vector2(9,0)]),glow)
				else:
					draw_polyline(PackedVector2Array([pos,(pos+top)*.5+Vector2(7,0),top]),glow,5.)
					draw_circle(top,5. if family=="grass" else 2.,core)
				draw_line(pos,top,core,1.4)
