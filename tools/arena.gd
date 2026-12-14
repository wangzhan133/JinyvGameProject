extends "res://tools/field.gd"
## 野怪在场内只计波次。胜利时才发一次整场奖励，离开场景时销毁所有临时强化。

const Rules := preload("res://tools/combat/trial_rules.gd")
const Whale := preload("res://tools/combat/whale_spirit.gd")
const POSITIONS := [Vector2(148, 151), Vector2(491, 155), Vector2(319, 133), Vector2(480, 264)]
enum Stage { READY, FIGHT, SELECT, WON, LOST }

var mode: Dictionary
var wave := 1
var stage := Stage.READY
var elapsed := 0.0
var cleared := 0
var perfect := 0
var score := 0
var selected: Array[String] = []
var choices: Array[String] = []
var whale: Node2D
var outcome: Dictionary = {}
var _start_in := 1.4
var _damage_at_start := 0.0
var _time_at_start := 0.0
var wave_log: Array[Dictionary] = []

@onready var hero := $Player
@onready var partner := $Pet
@onready var ui := $TrialUI


func _ready() -> void:
	mode = Rules.MODES[clampi(GameState.trial_tier, 0, Rules.MODES.size() - 1)]
	field_name = mode.name
	$Stage.scale = Vector2(640.0, 360.0) / $Stage.texture.get_size()
	hero.in_trial = true
	hero.pet_cmd = 1
	hero.defeated.connect(_defeat)
	GameState.marked_monster = null
	_make_boundaries()
	_prepare_wave()


func _make_boundaries() -> void:
	var floor_rect := Rules.PLAY_AREA
	var frame := StaticBody2D.new()
	for block in [
		Rect2(0, 0, 640, floor_rect.position.y), Rect2(0, floor_rect.end.y, 640, 38),
		Rect2(0, 0, floor_rect.position.x, 360), Rect2(floor_rect.end.x, 0, 36, 360)
	]:
		var shape := RectangleShape2D.new()
		shape.size = block.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = block.get_center()
		frame.add_child(collider)
	add_child(frame)
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, 40, 23)
	astar.cell_size = Vector2i(16, 16)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for x in 40:
		for y in 23:
			if not floor_rect.grow(-4).has_point(Vector2(x * 16 + 8, y * 16 + 8)):
				astar.set_point_solid(Vector2i(x, y), true)


func _physics_process(delta: float) -> void:
	partner.position = partner.position.clamp(Vector2(44, 72), Vector2(596, 311))
	if stage == Stage.READY:
		_start_in -= delta
		if _start_in <= 0:
			_start_wave()
	elif stage == Stage.FIGHT:
		if monsters_left == 0:
			_finish_wave()
		else:
			elapsed += delta


func _prepare_wave() -> void:
	stage = Stage.READY
	_start_in = 1.4
	hero.position = Vector2(190, 197) if wave == 5 else Vector2(320, 222)
	hero._dash_t = 0.0
	hero._invuln = 0.0
	hero._dash_cd = 0.0
	hero._attack_cd = 0.0
	hero._skill_cd = 0.0
	hero.peaceful = true
	partner.reset_position_for_wave()
	partner._skill_cd = 0.0
	ui.announce(wave, Rules.WAVE_NAMES[wave - 1])


func _start_wave() -> void:
	if stage != Stage.READY:
		return
	stage = Stage.FIGHT
	hero.peaceful = false
	_time_at_start = elapsed
	_damage_at_start = hero.damage_taken
	ui.hide_banner()
	if wave == Rules.WAVE_NAMES.size():
		whale = Whale.new()
		whale.position = Vector2(442, 168)
		whale.tier = Rules.MODES.find(mode)
		whale.max_hp = float(mode.boss_hp)
		whale.hp = whale.max_hp
		whale.atk = 18.0 * float(mode.power)
		_add_opponent(whale)
		return
	var types: Array = Rules.WAVES[wave - 1]
	var effects := Rules.AFFIXES.duplicate()
	effects.shuffle()
	for i in types.size():
		var opponent := _make_monster(POSITIONS[i], types[i])
		opponent.in_trial = true
		if wave == 4:
			opponent.affix = effects[i]
		_add_opponent(opponent)
		opponent.prepare_elite(mode)


func _add_opponent(enemy: Node2D) -> void:
	enemy.connect("resolved", _on_resolved, CONNECT_ONE_SHOT)
	monsters_left += 1
	add_child(enemy)


func _on_resolved() -> void:
	if stage == Stage.FIGHT:
		monsters_left = maxi(0, monsters_left - 1)
		if wave == Rules.WAVE_NAMES.size() and is_instance_valid(whale) and whale.is_queued_for_deletion():
			whale = null


func _log_wave() -> void:
	wave_log.append({
		"seconds": elapsed - _time_at_start,
		"damage": hero.damage_taken - _damage_at_start
	})


func _finish_wave() -> void:
	if stage != Stage.FIGHT or monsters_left != 0 or hero.hp <= 0:
		return
	_log_wave()
	cleared = wave
	if is_equal_approx(_damage_at_start, hero.damage_taken):
		perfect += 1
	score = Rules.score(cleared, elapsed, perfect)
	hero.peaceful = true
	GameState.marked_monster = null
	for effect in get_tree().get_nodes_in_group("wave_effects"):
		if is_ancestor_of(effect):
			effect.queue_free()
	if wave == Rules.WAVE_NAMES.size():
		stage = Stage.WON
		outcome = GameState.record_victory(mode, score, elapsed)
		Combat.cue("win")
		ui.show_result(true)
		return
	stage = Stage.SELECT
	hero.heal(float(mode.heal))
	var pool := Rules.BOONS.keys()
	pool.shuffle()
	choices.clear()
	for id in pool:
		if id in selected or (id == "bond" and GameState.pet_inst.is_empty()):
			continue
		choices.append(id)
		if choices.size() == 3:
			break
	ui.show_choices()


func select_boon(index: int) -> bool:
	if stage != Stage.SELECT or index < 0 or index >= choices.size():
		return false
	var id := choices[index]
	selected.append(id)
	choices.clear()
	Rules.apply_boon(id, hero, partner)
	Combat.cue("boon")
	ui.close()
	wave += 1
	_prepare_wave()
	return true


func _defeat() -> void:
	if stage != Stage.FIGHT:
		return
	_log_wave()
	stage = Stage.LOST
	hero.peaceful = true
	score = 100 * cleared + 40 * perfect
	Combat.cue("lose")
	ui.show_result(false)


func _unhandled_input(event: InputEvent) -> void:
	if InputConfig.pressed_event(event, "map_return"):
		get_viewport().set_input_as_handled()
		ui.confirm_exit()
