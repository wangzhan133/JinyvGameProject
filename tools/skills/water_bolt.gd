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
	var shot := Sprite2D.new()
	var kind := skill_id if skill_id in ["glow_bubble","water_bolt"] else "seed_bolt"
	shot.texture = preload("res://tools/tide_art.gd").equipment_icon(kind)
	shot.position.y = -6
	add_child(shot)
	PixelStage.mount(self,[shot]).set_meta("effect",true)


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
