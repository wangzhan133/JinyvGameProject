extends Node2D
## 孢子菇在原地成熟，范围内有野怪才引爆。蓝绿色圈与敌方红色预警区分。

var caster: Node2D
var deploy_id: int
var damage: float
var _age := 0.0
var _skill := SkillData.get_skill("spore_trap")
var _mature := false


func _ready() -> void:
	add_to_group("spore_traps")
	z_index = 1


func _physics_process(delta: float) -> void:
	_age += delta
	if not is_instance_valid(caster) or not caster.visible or caster.get("_deploy_id") != deploy_id \
			or _age >= float(_skill["duration"]):
		queue_free()
		return
	if not _mature:
		_mature = _age >= float(_skill["delay"])
		queue_redraw()
		if not _mature:
			return
	var radius := float(_skill["radius"])
	var triggered := false
	for enemy in get_tree().get_nodes_in_group("monsters"):
		if not enemy.is_queued_for_deletion() and global_position.distance_to(enemy.global_position) <= radius:
			caster.call("_pet_hit", enemy, damage, _skill["status"], 1.0, _skill["status_duration"])
			triggered = true
	if triggered:
		caster.call("_spawn_ring_fx", position, radius, Color("b7ef86"))
		queue_free()


func _draw() -> void:
	var radius := float(_skill["radius"])
	var progress := minf(1.0, _age / float(_skill["delay"]))
	var tint := Color("b9ef8b") if _mature else Color("fff1aa")
	draw_circle(Vector2.ZERO, radius, Color(tint, 0.14))
	draw_arc(Vector2.ZERO, radius, -PI / 2, TAU * progress - PI / 2, 32, tint, 1.5)
	draw_rect(Rect2(-6, 1, 12, 3), Color("193c3d96"))
	draw_rect(Rect2(-2, -4, 4, 7), Color("ffefbc"))
	draw_rect(Rect2(-7, -7, 14, 4), Color("28503a"))
	draw_rect(Rect2(-6, -9, 12, 5), Color("428b56"))
	draw_rect(Rect2(-4, -11, 8, 3), tint)
	draw_rect(Rect2(-3, -8, 2, 2), Color("fff2c8"))
	draw_rect(Rect2(2, -7, 2, 2), Color("fff2c8"))
