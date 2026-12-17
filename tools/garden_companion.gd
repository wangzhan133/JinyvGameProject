extends "res://tools/pet.gd"
## 出战伙伴本人也在园内散步。沿用原联机快照，避免重复生成第二只同伴。
const Route := preload("res://tools/world/garden_walk.gd")
const Park := preload("res://tools/world/garden.gd")
var route := Route.new()


func _deploy(record: Dictionary) -> void:
	super(record)
	if record.is_empty(): return
	var lane := 0 if name=="Pet" else 1+absi(hash(name))%3
	var start := [Vector2(645,620),Vector2(748,596),Vector2(560,596),Vector2(665,735)]
	var point: Vector2 = start[lane]
	position=point-Park.FEET
	route.setup(point,str(record.family_id),lane+182,48.)
	_apply_skin()


func _physics_process(delta: float) -> void:
	if not is_same(instance,inventory.pet_inst): _deploy(inventory.pet_inst)
	if instance.is_empty(): return
	var at := position
	position=route.step(position+Park.FEET,delta)-Park.FEET
	velocity=(position-at)/maxf(.001,delta)
