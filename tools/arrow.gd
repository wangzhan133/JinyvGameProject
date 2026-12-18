extends Node2D
## 箭头是碰撞点。弓、飞箭和联机回放使用同一条世界射线和同一份高度曲线。
const Shot := preload("res://tools/combat/shot.gd")
var dir := Vector2.RIGHT
var speed := Shot.SPEED
var life := Shot.LIFETIME
var damage := 18.0
var archer: Node
var origin := Vector2.INF
var path := Vector2.ZERO
var _previous: Vector2
var _shaft := Node2D.new()
var _point: Node2D
var show_point := false


func _ready() -> void:
	if not origin.is_finite(): origin=position
	_previous=origin
	_shaft.name="Shaft"
	_shaft.draw.connect(paint.bind(_shaft))
	add_child(_shaft)
	var pivot := PixelStage.mount(self,[_shaft])
	pivot.set_meta("effect",true)
	pivot.set_meta("projectile",true)
	var local_shot: bool = not is_instance_valid(archer) or archer.peer_id==1
	if local_shot and show_point and path.x>Shot.START and path.x<=Shot.REACH:
		_point=Node2D.new()
		_point.draw.connect(_draw_point)
		pivot.add_child(_point)
	var lens=PixelStage.lens
	project_flight(lens.world_to_view,lens.zoom)


func project_flight(view: Transform2D,zoom: float) -> void:
	var travel := position.distance_to(origin)
	var ground := Transform2D(view.x/zoom,view.y/zoom,Vector2.ZERO)
	var forward := Shot.view_dir(dir,ground,path,travel)
	_shaft.position=Shot.CHEST+Vector2.DOWN*Shot.drop(path,travel)-forward*Shot.TIP
	_shaft.rotation=forward.angle()
	if _point:
		# 松弦后标记随瞄准的世界位置移动。箭尖经过它就隐去，不跟踪新的鼠标位置。
		_point.visible=travel<path.x
		_point.position=Shot.CHEST+Vector2.DOWN*path.y+ground.basis_xform(origin+dir*path.x-position)


func _draw_point() -> void:
	for j in 4:
		var axis := Vector2.from_angle(j*PI*.5)
		_point.draw_line(axis*4.,axis*7.,Color("152438b9"),2.)
		_point.draw_line(axis*4.,axis*7.,Color("ffe29ecc"),1.)


static func paint(canvas: Node2D, tint := Color.WHITE) -> void:
	canvas.draw_line(Vector2(-10, 0), Vector2(12, 0), Color("392338") * tint, 2.0)
	canvas.draw_line(Vector2(-10, 0), Vector2(12, 0), Color("ffdc89") * tint, 0.85)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-11, -2), Vector2(-6, -1),
		Vector2(-4, 0), Vector2(-6, 1), Vector2(-11, 2), Vector2(-10, 0)]), Color("65e5cf") * tint)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(10, -2.5), Vector2(16, 0),
		Vector2(10, 2.5), Vector2(11, 0)]), Color("e4ffff") * tint)
	canvas.draw_line(Vector2(11, 1), Vector2(15, 0), Color("55afce") * tint, 1.0)


func _physics_process(delta: float) -> void:
	var dt := minf(delta,maxf(life,0.))
	life-=delta
	var next := position+dir*speed*dt
	var length := _previous.distance_to(next)
	var best := INF
	var victim: Node2D
	for enemy in Lan.members(self,"monsters"):
		if not enemy.is_visible_in_tree() or enemy.is_queued_for_deletion() or enemy.hp<=0.: continue
		var at := Shot.entry(_previous,dir,length,enemy.global_position,enemy.hit_radius)
		if at<best:
			best=at
			victim=enemy
	if victim:
		position=_previous+dir*best
		victim.take_hit(damage,global_position)
		if is_instance_valid(archer): archer.add_tide(4.0)
		queue_free()
		return
	position=next
	_previous=position
	if life<=0.: queue_free()
