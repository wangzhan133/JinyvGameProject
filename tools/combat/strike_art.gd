extends RefCounted
## 所有点均为角色的原画像素。武器由握点与刃尖确定，刃尖由实际攻击范围投影得到。
const INK := Color("18162a")
const GOLD := Color("efaa4b")
const JADE := Color("46ffe7")
const ICE := Color("efffff")
const BLUE := Color("277995")
const RED := Color("df4442")
const WHITE := Color("fff4c7")


static func _poly(canvas: CanvasItem,points: Array,color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array(points),color)


static func _ribbon(canvas: CanvasItem,points: PackedVector2Array,width: float,col: Color) -> void:
	canvas.draw_polyline(points,INK,width+1.7)
	canvas.draw_polyline(points,col,width)


static func steel(canvas: CanvasItem,hand: Vector2,tip: Vector2,light: float) -> void:
	var forward := hand.direction_to(tip)
	if forward.is_zero_approx(): return
	var d := (tip-hand).length()
	canvas.draw_set_transform(hand,forward.angle(),Vector2(d/28.,1.))
	# 剑首、缠绳握柄和玉格。
	canvas.draw_line(Vector2(-8,0),Vector2(4,0),INK,4.)
	canvas.draw_line(Vector2(-8,0),Vector2(4,0),Color("883a39"),2.)
	canvas.draw_circle(Vector2(-8,0),2.4,INK)
	canvas.draw_circle(Vector2(-8,0),1.5,GOLD)
	for j in [-1,1]:
		var lip := PackedVector2Array([Vector2(4,0),Vector2(3,4*j),Vector2(5,6*j)])
		_ribbon(canvas,lip,1.6,GOLD)
		canvas.draw_line(Vector2(4,2*j),Vector2(4,4*j),WHITE,.92)
	# 两道刃沿投影后仍共用同一个尖端。
	_poly(canvas,[Vector2(4,-3.5),Vector2(22,-2.5),Vector2(28,0),Vector2(22,2.5),Vector2(4,3.5)],INK)
	_poly(canvas,[Vector2(5,-2.4),Vector2(22,-1.7),Vector2(27,0),Vector2(5,0)],ICE)
	_poly(canvas,[Vector2(5,0),Vector2(27,0),Vector2(22,1.7),Vector2(5,2.4)],Color("47a8ca").lerp(ICE,light))
	canvas.draw_line(Vector2(5,0),Vector2(23,0),Color("187889"),.9)
	canvas.draw_line(Vector2(8,-1),Vector2(18,-1),JADE,.85)
	canvas.draw_circle(Vector2(4,0),2.2,BLUE)
	canvas.draw_circle(Vector2(4,0),1.35,JADE)
	canvas.draw_set_transform(Vector2.ZERO)


static func spear(canvas: CanvasItem,rear: Vector2,front: Vector2,tip: Vector2,special: bool,light: float,flick: float) -> void:
	var forward := front.direction_to(tip)
	if forward.is_zero_approx(): return
	var across := Vector2(-forward.y,forward.x)
	var butt := rear-forward*14.
	var head := tip-forward*minf(17.,front.distance_to(tip)*.72)
	var tail := butt-forward*5.
	canvas.draw_line(butt,head,INK,3.7)
	canvas.draw_line(butt,head,Color("68413c"),1.8)
	canvas.draw_line(butt-across*.68,head-across*.68,Color("cc8f61"),.73)
	canvas.draw_line(tail,butt,INK,3.5)
	canvas.draw_line(tail,butt,Color("9badbd"),1.7)
	for i in [2.,5.,9.]:
		canvas.draw_line(butt+forward*i, butt+forward*(i+1.6),GOLD,3.2)
	var ribbon := head-forward*2.
	for i: int in [-1,1]:
		var base := ribbon+across*i*2.
		var wave := sin(flick*1.55+i)*3.
		var path := PackedVector2Array([base,base-forward*5.+across*(i*2.+wave*.4),
			base-forward*10.+across*(i*3.+wave),base-forward*15.+across*(i*2.+wave*1.4)])
		canvas.draw_polyline(path,Color("762033"),2.5)
		canvas.draw_polyline(path,Color("ffb05a") if i<0 else RED,1.4)
	var cold := Color("78e4ff") if not special else Color("ffcf68")
	var edge := cold.lerp(ICE,light)
	canvas.draw_set_transform(head,forward.angle(),Vector2(head.distance_to(tip)/17.,1.))
	_poly(canvas,[Vector2(-1,-1),Vector2(6,-4),Vector2(17,0),Vector2(6,4),Vector2(-1,1)],INK)
	_poly(canvas,[Vector2(1,0),Vector2(6,-2.7),Vector2(16,0)],ICE)
	_poly(canvas,[Vector2(1,0),Vector2(6,2.7),Vector2(16,0)],edge.darkened(.2))
	for sign_y: int in [-1,1]:
		var wing := PackedVector2Array([Vector2(3,0),Vector2(-1,sign_y*3),Vector2(0,sign_y*5),
			Vector2(4,sign_y*6),Vector2(8,sign_y*5)])
		_ribbon(canvas,wing,1.45,edge)
		canvas.draw_line(wing[2],wing[3],WHITE,1.)
	canvas.draw_line(Vector2(-4.,0),Vector2(0,0),INK,5.)
	canvas.draw_line(Vector2(-3.,0),Vector2(0,0),GOLD,3.)
	canvas.draw_circle(Vector2(3,0),1.6,RED)
	canvas.draw_set_transform(Vector2.ZERO)


static func star(canvas: CanvasItem,p: Vector2,amp: float,tint: Color,radius: float) -> void:
	if amp<.015: return
	canvas.draw_circle(p,radius*amp*.53,Color(tint,amp*.19))
	for i in 4:
		var axis := Vector2.from_angle(i*PI*.5)
		var cross := axis.orthogonal()
		_poly(canvas,[p-cross*amp*1.4,p+axis*radius*amp*(1. if i%2 else .67),p+cross*amp*1.4],
			Color(ICE,amp))
	canvas.draw_circle(p,amp*1.6,Color(WHITE,amp))


## 只连接相邻采样，避免上挑、回旋时交错的刃光产生破面。
static func wake(canvas: CanvasItem,tips: PackedVector2Array,inside: PackedVector2Array,tint: Color,alpha: float) -> void:
	if alpha<.01 or tips.size()<2: return
	for i in range(1,tips.size()):
		var f := float(i)/(tips.size()-1)
		var a := tips[i-1]
		var b := tips[i]
		var c := inside[i]
		var d := inside[i-1]
		var light := Color(tint,alpha*f*(.22+.40*f))
		if absf((b-a).cross(c-a))>.005: _poly(canvas,[a,b,c],light)
		if absf((c-a).cross(d-a))>.005: _poly(canvas,[a,c,d],light)
	canvas.draw_polyline(tips,Color(tint,alpha*.44),3.)
	canvas.draw_polyline(tips,Color(tint,alpha*.96),1.8)
	canvas.draw_polyline(tips.slice(tips.size()/2),Color(ICE,alpha),.95)
