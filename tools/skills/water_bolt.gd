extends Node2D
## 水弹与种子弹共用追踪、主人校验和命中逻辑。

var skill_id := "water_bolt"
var target: Node2D
var damage: float = 12.0
var owner_pet: Node
var deploy_id: int
var speed: float = 280.0
var life: float = 1.2


func _ready() -> void:
	z_index = 9
	var ball := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 10:
		var a := TAU * float(i) / 10.0
		pts.append(Vector2(cos(a), sin(a)) * 5.0)
	ball.polygon = pts
	ball.color = Color("72c7ff") if skill_id == "water_bolt" else Color("a7db52")
	if skill_id == "glow_bubble":
		ball.color = Color("8ef4f6")
	add_child(ball)
	var core := Polygon2D.new()
	var pts2 := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0
		pts2.append(Vector2(cos(a), sin(a)) * 2.4)
	core.polygon = pts2
	core.color = Color("d6f5ff") if skill_id == "water_bolt" else Color("fff6a6")
	if skill_id == "glow_bubble":
		core.color = Color("ffaa43")
	add_child(core)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion() \
			or not is_instance_valid(owner_pet) or deploy_id != owner_pet.get("_deploy_id"):
		queue_free()
		return
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var to: Vector2 = target.global_position - global_position
	if to.length() <= 14.0:
		var skill := SkillData.get_skill(skill_id)
		owner_pet.call("_pet_hit", target, damage, str(skill.get("status", "")),
			float(skill.get("status_chance", 0.0)), float(skill.get("status_duration", 0.0)))
		queue_free()
		return
	position += to.normalized() * speed * delta
	rotation = to.angle()
