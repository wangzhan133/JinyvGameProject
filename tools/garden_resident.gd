extends Node2D
## 寄养与随身成员只创建展示节点，不复制战斗逻辑、不修改原记录。
const Walk := preload("res://tools/world/garden_walk.gd")
const Cycle := preload("res://tools/companion_walk.gd")
const Park := preload("res://tools/world/garden.gd")
var instance: Dictionary
var route := Walk.new()
var gait := Cycle.new()
var sprite := Sprite2D.new()
var span := 0
var _phase := 0.
var _offscreen_time := 0.
var _is_jelly := false
var _upright: Node2D


func setup(record: Dictionary,point: Vector2,ordinal: int,radius: float) -> void:
	instance=record
	position=point-Park.FEET
	var family := str(record.get("family_id","watercat"))
	_is_jelly=family=="jelly"
	var form := PetData.form_index(record)
	span=30+form*7
	route.setup(point,family,ordinal,radius)
	_phase=ordinal*.781
	add_child(sprite)
	_upright=PixelStage.mount(self,[sprite])
	_upright.set_meta("garden_resident",true)
	_upright.draw.connect(_shade.bind(_upright))
	gait.setup(sprite,family,form,span,position)


func _shade(visual: Node2D) -> void:
	visual.draw_set_transform(Park.FEET,0.,Vector2(.36,.15)*span)
	visual.draw_circle(Vector2.ZERO,1.,Color("1c343753"))


func _process(delta: float) -> void:
	_offscreen_time+=delta
	if not _upright.visible:
		# 视野以外仍然散步，转向时从刚才的位置继续。
		if _offscreen_time<.12: return
	delta=_offscreen_time
	_offscreen_time=0.
	position=route.step(position+Park.FEET,delta)-Park.FEET
	if not _upright.visible: return
	gait.advance(position,delta)
	_phase+=delta*2.6
	if _is_jelly:
		sprite.offset.y=roundf(2.*sin(_phase))-2.
	elif route.rest>0.:
		sprite.offset.y=roundf(.7*sin(_phase))
	else:
		sprite.offset.y=0.
