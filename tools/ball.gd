extends Node2D
## 精灵球：朝方向飞行，命中怪物碰撞体后按血量概率捕捉
## 预留的球在投空、回收和切图时原数归还。捕捉率和头顶提示均由怪物计算。

var dir := Vector2.RIGHT
var speed := 340.0
var life := 0.0
var max_life := 1.6
var _reserved := false
var _returning := false
var thrower: Node2D
var _inventory: Node


func _ready() -> void:
	if not thrower:
		thrower = get_parent().get_node_or_null("Player")
	_inventory = thrower.inventory if thrower and thrower.get("inventory") else GameState
	_reserved = _inventory.reserve_ball()
	if not _reserved:
		queue_free()
		return
	z_index = 10
	add_to_group("capture_balls")
	draw_ball(self)


static func draw_ball(parent: Node2D) -> void:
	var top := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 12:
		var a := PI + PI * float(i) / 11.0
		pts.append(Vector2(cos(a), sin(a)) * 5.0)
	top.polygon = pts
	top.color = Color(0.9, 0.25, 0.25)
	parent.add_child(top)
	var bot := Polygon2D.new()
	var pts2 := PackedVector2Array()
	for i in 12:
		var a := PI * float(i) / 11.0
		pts2.append(Vector2(cos(a), sin(a)) * 5.0)
	bot.polygon = pts2
	bot.color = Color(0.92, 0.92, 0.95)
	parent.add_child(bot)
	var band := Polygon2D.new()
	band.polygon = PackedVector2Array([Vector2(-5, -0.8), Vector2(5, -0.8), Vector2(5, 0.8), Vector2(-5, 0.8)])
	band.color = Color(0.15, 0.15, 0.2)
	parent.add_child(band)
	var dot := Polygon2D.new()
	var pts3 := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0
		pts3.append(Vector2(cos(a), sin(a)) * 1.8)
	dot.polygon = pts3
	dot.color = Color(0.92, 0.92, 0.95)
	parent.add_child(dot)


func _exit_tree() -> void:
	if get_parent() and get_parent().has_meta("moving_viewport"):
		return
	if _reserved and is_instance_valid(_inventory):
		_inventory.finish_throw(false)
		_reserved = false


func _physics_process(delta: float) -> void:
	if not _reserved:
		return
	if not is_instance_valid(_inventory) or (Lan.active and not is_instance_valid(thrower)):
		queue_free()
		return
	life += delta
	if _returning:
		var player := thrower
		if player == null or position.distance_to(player.position) < 14.0:
			queue_free()
			return
		position = position.move_toward(player.position, 420.0 * delta)
		return
	var start := global_position
	global_position += dir * speed * delta
	if life > max_life:
		_returning = true
		return
	var closest: Node2D
	var distance := INF
	for m in Lan.members(self, "monsters"):
		if not is_instance_valid(m) or m.is_queued_for_deletion() or m.hp <= 0.0 or m.in_trial:
			continue
		var point := Geometry2D.get_closest_point_to_segment(m.global_position, start, global_position)
		var d := start.distance_squared_to(point)
		if point.distance_to(m.global_position) <= float(m.hit_radius) and d < distance:
			distance = d
			closest = m
	if closest:
		_hit_monster(closest)


func _hit_monster(m: Node2D) -> void:
	if not _reserved or not is_instance_valid(m) or m.is_queued_for_deletion() or m.hp <= 0.0 or m.in_trial:
		return
	var rate: float = m.capture_chance()
	var success := rate >= 1.0 or randf() < rate
	_inventory.finish_throw(true)
	_reserved = false
	var result := "捕捉失败"
	var nature_id := ""
	if success:
		var nature: Dictionary = PetData.natures().pick_random()
		nature_id = str(nature["id"])
		var inst := PetData.make_instance(m.family_id, 1 if m.is_hunt else 0, 12 if m.is_hunt else 5, nature_id)
		var stored: bool = _inventory.catch_pet(m.family_id, inst, m.is_hunt)
		result = "捕捉成功 · " + ("已送仓库" if stored else "已入背包")
	else:
		_inventory.save()
	if Lan.active:
		Lan.throw_result(get_parent(), thrower.peer_id, m.family_id, m.is_hunt, nature_id, rate)
		if thrower.peer_id != 1 and success:
			result = "队友捕捉成功"
	if success:
		m.retire()
		if thrower and thrower.has_method("add_tide"):
			thrower.add_tide(20.0)
	Combat.cue("caught" if success else "miss", self)
	_spawn_flash(m.position, result, success, rate)
	queue_free()


func _spawn_flash(pos: Vector2, result: String, ok: bool, rate: float) -> void:
	var label := Label.new()
	label.text = "%s\n本次概率 %d%%" % [result, roundi(rate * 100.0)]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size.x = 160
	label.position = pos + Vector2(-80, -40)
	label.z_index = 75
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color("0b1a28"))
	label.add_theme_color_override("font_color", Color("97ffca") if ok else Color("ff9b88"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DisplayConfig.adapt(label, Vector2(0.5, 1))
	get_parent().add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 26, 3.0)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 1.0).set_delay(2.0)
	tween.tween_callback(label.queue_free)
