extends Node2D
## 鲸阙皇城。北向承天殿，南穿朱雀门后过望潮桥出城。
const Capital := preload("res://tools/capital.gd")
const Lens := preload("res://tools/pixel/lens.gd")
const UI := preload("res://tools/harbor_ui.gd")

var _hint: Label
var _toast: Label
var _btn: Button
var _pc_ui: Node
var _shop_ui: Node
var _guide: CanvasLayer
var _route: Label
var _toast_t := 0.0
var _showing_intro := false
var _spots: Array = []
var _spawn := Capital.SPAWN


func _ready() -> void:
	y_sort_enabled = true
	var dv := OS.get_environment("WL_SPAWN")
	if dv != "":
		var parts := dv.split(",")
		if parts.size() == 2:
			_spawn = Vector2(float(parts[0]), float(parts[1]))
	Capital.build(self)
	_build_spots()
	_build_uis()
	_build_actors()
	_build_hud()
	if not GameState.return_message.is_empty():
		_show_toast(GameState.return_message, 5.5)
		GameState.return_message = ""
	elif not Lan.active:
		_show_toast("%s / %s 旋转    ·    滚轮缩放    ·    %s 皇城指南    ·    Esc 设置与联机" % [
			InputConfig.primary_text("turn_left"), InputConfig.primary_text("turn_right"),
			InputConfig.primary_text("map_return")], 5.5)
		_showing_intro = true


func _build_spots() -> void:
	for gate in Capital.GATES:
		var spot: Dictionary = Capital.EXIT if gate.action=="arch" else gate
		_spots.append({"pos":spot.at-Capital.FEET, "label":spot.label, "action":spot.action})


func _build_uis() -> void:
	_guide = preload("res://tools/port_guide.gd").new()
	_guide.name = "PortGuide"
	add_child(_guide)

	var pc := CanvasLayer.new()
	pc.name = "PcUI"
	pc.set_script(load("res://tools/pc_ui.gd"))
	add_child(pc)
	_pc_ui = pc

	var shop_ui := CanvasLayer.new()
	shop_ui.name = "ShopUI"
	shop_ui.set_script(load("res://tools/shop_ui.gd"))
	add_child(shop_ui)
	_shop_ui = shop_ui

	add_child(load("res://scenes/bag_ui.tscn").instantiate())


func companion_start(origin: Vector2) -> Vector2:
	var feet := (origin + Capital.FEET)
	for offset in [Vector2(-30, 8), Vector2(30, 8), Vector2.UP * 30, Vector2.DOWN * 30]:
		var end: Vector2 = feet + offset
		var lane := Rect2(feet, Vector2.ZERO).expand(end)
		var clear := true
		for area in Capital.BLOCKS:
			if lane.intersects(area.grow(4.0), true):
				clear = false
				break
		if clear:
			return origin + offset
	return origin


func _build_actors() -> void:
	add_child(_make_hero())

	var pet := CharacterBody2D.new()
	pet.name = "Pet"
	pet.position = _spawn + Vector2(-30, 10)
	pet.set_script(load("res://tools/pet.gd"))
	var ps := Sprite2D.new()
	pet.add_child(ps)
	pet.collision_layer = 0
	pet.collision_mask = 0
	add_child(pet)


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(preload("res://tools/hud.gd"))
	var top := UI.card(hud, Rect2(8, 6, 624, 24), Color("102335ee"), UI.EDGE)
	DisplayConfig.adapt(top, Vector2(0.5, 0))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint = UI.label(top, Rect2(10, 0, 305, 24), "", 11, UI.GOLD)
	_route = UI.label(top, Rect2(275, 0, 339, 24), "", 11, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_toast = UI.label(hud, Rect2(78, 272, 484, 41), "", 11, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	DisplayConfig.adapt(_toast, Vector2(0.5, 1))
	_toast.add_theme_stylebox_override("normal", UI.box(Color("0c2234f5"), UI.EDGE))
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.hide()
	_btn = UI.button(hud, Rect2(222, 320, 196, 30), "", _on_button, true)
	DisplayConfig.adapt(_btn, Vector2(0.5, 1))
	_btn.hide()
	add_child(hud)


func _physics_process(delta: float) -> void:
	_toast_t = maxf(0.0, _toast_t - delta)
	_toast.visible = _toast_t > 0.0 and not (_showing_intro and Lan.active)
	if _toast.visible:
		_toast.position.y = 35 if Lan.active else 314 - _toast.size.y
	var near := _nearest($Player.position)
	_btn.visible = not near.is_empty()
	if _btn.visible and _showing_intro:
		_toast_t = 0.0
		_toast.hide()
	var key := InputConfig.primary_text("interact")
	if _btn.visible:
		_btn.text = "%s    %s" % [key, near.label]
	_hint.text = "鲸阙皇城    能量币 %d    捕捉球 %d    图鉴 %d/%d" % [
		GameState.gold, GameState.balls, GameState.dex_count(), PetData.families().size()
	]
	var view := get_canvas_transform()
	var north := Lens.arrow(view.basis_xform(_spots[0].pos - $Player.position))
	var south := Lens.arrow(view.basis_xform(Capital.EXIT.at - $Player.position - Capital.FEET))
	_route.text = "%s 舆图   %s 望潮桥   %s 交互   %s 行囊   %s 指南" % [
		north, south, key, InputConfig.primary_text("bag"), InputConfig.primary_text("map_return")
	]


func _unhandled_input(event: InputEvent) -> void:
	if GameState.bag_open or PauseMenu.is_open() or Lan.typing():
		return
	if InputConfig.pressed_event(event, "map_return"):
		get_viewport().set_input_as_handled()
		_guide.open("guide")
	elif InputConfig.pressed_event(event, "interact"):
		get_viewport().set_input_as_handled()
		_on_button()


func _nearest(pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var bd := 37.0
	for s in _spots:
		if s.action=="wild":
			if Capital.can_depart(pos+Capital.FEET): return s
			continue
		var d := pos.distance_to(s["pos"])
		if d < bd:
			bd = d
			best = s
	return best


func _do_action(action: String, _spot: Dictionary) -> void:
	if Lan.active and action == "wild":
		Lan.travel(action)
		return
	if Lan.active and action in ["home", "arena"]:
		_show_toast("家园与竞技场为单人区域，请先在 Esc 菜单离开房间。", 3.0)
		return
	match action:
		"shop":
			if _shop_ui:
				_shop_ui.call("toggle")
		"pc":
			if _pc_ui:
				_pc_ui.call("toggle")
		"wild":
			GameState.save()
			get_tree().change_scene_to_file("res://scenes/wild.tscn")
		"home":
			get_tree().change_scene_to_file("res://scenes/home.tscn")
		"map":
			_guide.open("map", true)
		"herb", "arena", "smith":
			_guide.open(action)
		"notice":
			_show_toast("每击败或捕捉 6 只完成一次探索。伙伴达到 12 级后可追猎二阶精英。\n%s 标记目标让伙伴留血，%s 朝鼠标方向投球。" % [
				InputConfig.primary_text("mark"), InputConfig.primary_text("catch")], 6.0)
		"altar":
			var active := GameState.pet_inst
			var next := PetData.next_evolution(active)
			if active.is_empty():
				_show_toast("精灵在 12 级和 24 级自动进化。出战的伙伴可以获得经验。", 5.0)
			elif next.is_empty():
				_show_toast("%s 已达到最终形态。" % active.form_name, 5.0)
			else:
				_show_toast("%s  Lv.%d   ·   经验 %d / %d\n达到 %d 级后会自动进化为%s。" % [
					active.form_name, active.level, active.exp, GameState.exp_need(), next.level, next.name], 5.0)


func _on_button() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		return
	var near := _nearest(player.position)
	if not near.is_empty():
		_do_action(String(near["action"]), near)


func _show_toast(text: String, dur: float) -> void:
	if _toast == null:
		return
	_showing_intro = false
	_toast.text = text
	_toast.size.y = 41 if text.contains("\n") else 27
	_toast.position.y = 314 - _toast.size.y
	_toast_t = dur
	_toast.visible = true


# ---------------------------------------------------------------- 玩家

func _make_hero() -> CharacterBody2D:
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.position = _spawn
	player.set_script(load("res://tools/hero.gd"))
	player.set("peaceful", true)
	var anim := AnimatedSprite2D.new()
	anim.name = "AnimatedSprite2D"
	player.add_child(anim)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(10, 6)
	shape.shape = rect
	shape.position = Vector2(0, 8)
	player.add_child(shape)
	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.enabled = true
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(Capital.SIZE.x)
	cam.limit_bottom = int(Capital.SIZE.y)
	cam.position = Vector2(0, -64)
	var zs := OS.get_environment("WL_ZOOM")
	if zs != "":
		cam.zoom = Vector2(float(zs), float(zs))
	player.add_child(cam)
	return player
