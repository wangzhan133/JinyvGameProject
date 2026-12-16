extends "res://tools/monster.gd"
## 潮核是可集火的独立目标。悬停高度仅影响画面，命中中心保持固定。

var _clock := 0.0
var _gem := Sprite2D.new()


func _ready() -> void:
	in_trial = true
	family_id = "tide_core"
	element = "water"
	monster_name = "潮核"
	hit_radius = 18.0
	collision_layer = 0
	collision_mask = 0
	_spotted = true
	add_to_group("monsters")
	_make_bar()
	var title := _label("潮核", 11, Color("ffe5a3"))
	title.position = Vector2(-26, -41)
	title.size.x = 52
	_mark = _label("◆", 11, Color("ffcf7d"))
	_mark.position = Vector2(-26, -30)
	_gem.texture = preload("res://tools/tide_art.gd").equipment_icon("tide_core")
	_gem.position.y = -5
	add_child(_gem)
	PixelStage.mount(self,[_gem,_nameplate])


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	_tick_statuses(delta)
	_mark.visible = GameState.marked_monster == self
	_clock += delta
	_gem.position.y = -5 + roundf(sin(4.*_clock)*2.)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, 10), 0.0, Vector2.ONE)
	draw_circle(Vector2.ZERO, 20, Color("0d2f46a3"))
	draw_arc(Vector2.ZERO, 20, _clock, _clock + TAU * 0.85, 24, Color("ffd87e"), 2.5)


func knockback(_dir: Vector2, _dist: float) -> void:
	pass
