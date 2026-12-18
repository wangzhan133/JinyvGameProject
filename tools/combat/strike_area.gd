extends Node2D
## 只绘制脚下的命中区，使用场景原有的相机变换。命中后短暂定在落点，再淡出。
const Targeting := preload("res://tools/combat/targeting.gd")
const TEAL := Color("66f8f1")
const BLUE := Color("48bef2")
const GOLD := Color("ffe193")
const DARK := Color("0b354b")
const FOOT := Vector2(0,8)
var _hero: Node2D
var _pose: Node2D
var _shape: PackedVector2Array
var _style := ""
var _special := false
var _flash := 0.
var _sweep := 0.
var _amount := 0.
var _sense := 1.
var _landed := false
var _hit_at := Vector2.ZERO
var _contacts := PackedVector3Array()
var _last := -1.


func attach(hero: Node2D,pose: Node2D) -> void:
	name="StrikeArea"
	_hero=hero
	_pose=pose
	z_as_relative=false
	z_index=-3140
	hide()
	hero.add_child(self)


func contact(point: Vector2) -> void:
	_hit_at=point+FOOT
	_contacts.clear()
	_landed=true


func mark(offset: Vector2,radius: float) -> void:
	# 受击脚点取击退前的位置，短亮弧标明朝向来袭武器的碰撞边缘。
	var local := offset.rotated(-_pose.aim.angle())
	_contacts.append(Vector3(local.x,local.y,radius))


func snapshot() -> Array:
	if not _landed or _pose.action==_pose.IDLE or _pose.elapsed>_pose.contact_time()+.16:
		return []
	return [_hit_at,_contacts]


func replay(data: Array) -> void:
	if data.is_empty(): return
	_hit_at=data[0]
	_contacts=data[1]
	_landed=true
	_last=_pose.elapsed


func clear() -> void:
	_landed=false
	_contacts.clear()
	_last=-1.
	hide()


func _process(_delta: float) -> void:
	if _pose.weapon not in ["tide_sword","twin_lance"] or _pose.action==_pose.IDLE:
		if visible or _landed: clear()
		return
	var t: float=_pose.elapsed
	var hit: float=_pose.contact_time()
	var after := t-hit
	var special: bool=_pose.action==_pose.SPECIAL
	if _style!=_pose.weapon or _special!=special:
		_style=_pose.weapon
		_special=special
		_shape=Targeting.outline(_style,special)
	if t<_last or t<hit: _landed=false
	_last=t
	if after>.16:
		hide()
		return
	if not _landed and after>=0.:
		contact(_hero.global_position)
	global_position=_hit_at if _landed else _hero.visual_position()+FOOT
	global_rotation=_pose.aim.angle()
	_amount=(1.-smoothstep(.03,.16,after))*(.40+.60*smoothstep(0.,hit,t))
	_flash=1.-smoothstep(.0,.074,absf(after))
	_sweep=_pose.swing_turn() if _style=="tide_sword" else clampf(t/hit,0.,1.)
	_sense=_pose.sweep_side()
	show()
	queue_redraw()


func _draw() -> void:
	if _shape.is_empty(): return
	var lance := _style=="twin_lance"
	var tint := GOLD if _special else (BLUE if lance else TEAL)
	var edge := Targeting.reach(_style,_special)
	var border := _shape.duplicate()
	border.append(_shape[0])
	var accent := tint.lerp(Color.WHITE,_flash*.72)
	draw_colored_polygon(_shape,Color(DARK,_amount*.24))
	draw_colored_polygon(_shape,Color(tint,(.11+_flash*.16)*_amount))
	draw_polyline(border,Color(DARK,_amount*.92),2.7,true)
	draw_polyline(border,Color(accent,_amount),1.14,true)
	if lance:
		var span := Targeting.half_width(_special)
		var end := edge*(.09+_sweep*.91)
		var head := Vector2(end,0.)
		draw_line(Vector2.ZERO,head,Color(accent,_amount*.76),.94)
		for s: int in [-1,1]:
			var p := Vector2(end,s*span)
			draw_line(Vector2(maxf(0.,end-10.),s*span),p,Color(accent,_amount),1.95)
			draw_line(head,head+Vector2(-minf(6.,end),s*4.),Color(accent,_amount),1.55)
	else:
		var half := PI if _special else Targeting.SWORD_HALF_ANGLE
		var start := 0. if _special else -half
		var angle := _sweep*2.*half
		if angle>.01:
			draw_arc(Vector2.ZERO,edge-2.,start*_sense,(start+angle)*_sense,38,Color(accent,.87*_amount),2.,true)
		for j in range(-2,3):
			var ray := Vector2.from_angle(j*half*.5)
			draw_line(ray*edge,ray*(edge-(4. if j==0 else 2.)),Color(accent,_amount),1.4)
	if _landed:
		for item in _contacts:
			var center := Vector2(item.x,item.y)
			var from := (-center).angle()
			if lance and absf(item.y)>Targeting.half_width(_special):
				var nearest := Vector2(clampf(item.x,0.,edge),signf(item.y)*Targeting.half_width(_special))
				from=center.angle_to_point(nearest)
			var radius := item.z
			draw_arc(center,radius,from-1.35,from+1.35,16,Color(DARK,.88*_amount),3.1,true)
			draw_arc(center,radius,from-1.35,from+1.35,16,Color(GOLD,_amount),1.7,true)
			draw_arc(center,radius,from-.47,from+.47,8,Color(Color.WHITE,_amount),2.4,true)
