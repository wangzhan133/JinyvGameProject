extends SceneTree
## 打开暂停菜单，截主菜单和设置页两张图。
## godot --path "F:\Game porject\whale_realm" --script res://tools/menu_shot.gd


func _initialize() -> void:
	await process_frame
	var city: Node = load("res://scenes/city.tscn").instantiate()
	root.add_child(city)
	await process_frame
	await process_frame
	var pm := root.get_node_or_null("PauseMenu")
	if pm:
		pm.call("open_menu")
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("F:\\Game porject\\whale_realm\\tmp_preview\\menu_main.png")
	if pm:
		pm.call("_on_settings")
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("F:\\Game porject\\whale_realm\\tmp_preview\\menu_settings.png")
	print("saved menu_main.png / menu_settings.png")
	if pm:
		pm.call("close_menu")
	await process_frame
	quit(0)
