extends RefCounted
## 行囊与技能页共用的铜框、格子和图集。坐标均为 640×360 逻辑尺寸。

const UI := preload("res://tools/harbor_ui.gd")
const Art := preload("res://tools/tide_art.gd")
const SHEET := preload("res://assets/tide/satchel.png")
const HARBOR := preload("res://assets/tide/harbor_dawn.png")
const TEXT := Color("fff0d1")
const GOLD := Color("ffd27a")
const MUTED := Color("d6b48f")
const SEA := Color("8eeacc")
const CORAL := Color("ff9683")
const INK := Color("25151a")
const EDGE := Color("af7542")
const PANEL := Color("40241d")
const DARK := Color("2c1918")
const ICONS := {
	"wood_bow": Rect2(16, 12, 331, 347), "wood_armor": Rect2(398, 31, 288, 331),
	"ball": Rect2(735, 42, 333, 320), "coin": Rect2(1102, 60, 333, 297),
	"jelly": Rect2(28, 398, 316, 306), "sandcrab": Rect2(365, 388, 335, 317),
	"skills": Rect2(716, 407, 372, 299), "bag": Rect2(1099, 391, 337, 315),
	"power": Rect2(9, 722, 334, 342), "guard": Rect2(395, 727, 294, 344),
	"tide": Rect2(730, 745, 337, 321), "compass": Rect2(1091, 728, 351, 346)
}


static func texture(id: String) -> Texture2D:
	if id == "tide_sword":
		return preload("res://assets/tide/tide_sword.png")
	if ICONS.has(id):
		return Art.region(SHEET, ICONS[id])
	if id == "fruit":
		return Art.home_icon(id)
	if id in GameState.CHARMS:
		return Art.harbor_icon(GameState.CHARMS[id].icon)
	return Art.equipment_icon(id)


static func box(fill: Color, edge: Color, radius := 3) -> StyleBoxFlat:
	var style := UI.box(fill, edge, radius)
	style.set_content_margin_all(0)
	return style


static func frame(parent: Node, area: Rect2, fill := PANEL, edge := EDGE) -> Panel:
	var p := UI.card(parent, area, fill, edge)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box(fill, edge))
	UI.rect(p, Rect2(3, 1, area.size.x - 6, 1), edge.darkened(0.32))
	UI.rect(p, Rect2(3, area.size.y - 2, area.size.x - 6, 1), INK)
	return p


static func label(parent: Node, area: Rect2, text: String, fs := 12, color := TEXT,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UI.label(parent, area, text, fs, color, align)
	l.add_theme_constant_override("outline_size", 2)
	l.add_theme_color_override("font_outline_color", Color("200f16c9"))
	return l


static func icon(parent: Node, rect: Rect2, id: String) -> TextureRect:
	UI.icon(parent, rect, texture(id))
	var picture := parent.get_child(-1) as TextureRect
	if id == "tide_sword":
		picture.pivot_offset = rect.size * 0.5
		picture.rotation = -PI / 4
		picture.scale = Vector2.ONE * 1.18
	return picture


static func button(parent: Node, area: Rect2, text: String, callback: Callable,
		active := false, fs := 12) -> Button:
	var b := UI.button(parent, area, text, callback, false, fs)
	style_button(b, active)
	b.add_theme_color_override("font_hover_color", Color("fffce6"))
	b.add_theme_color_override("font_pressed_color", TEXT)
	b.add_theme_color_override("font_disabled_color", Color("bf9d7c"))
	b.add_theme_stylebox_override("hover", box(Color("965227"), GOLD))
	b.add_theme_stylebox_override("pressed", box(Color("512b20"), GOLD))
	b.add_theme_stylebox_override("disabled", box(Color("432d25"), Color("755240")))
	UI.rect(b, Rect2(3, 1, area.size.x - 6, 1), Color("ffdc8855"))
	UI.rect(b, Rect2(2, area.size.y - 3, area.size.x - 4, 2), Color("34161855"))
	return b


static func style_button(b: Button, active: bool) -> void:
	b.add_theme_color_override("font_color", INK if active else GOLD)
	b.add_theme_stylebox_override("normal", box(Color("f8be5f"), Color("ffe198")) if active
		else box(Color("62341f"), Color("ac6c3c")))


static func slot(parent: Node, area: Rect2, callback: Callable, selected := false, worn := false) -> Button:
	var b := UI.button(parent, area, "", callback)
	var rim := GOLD if selected else SEA if worn else Color("9d6236")
	var fill := Color("8c5128") if selected else Color("274842") if worn else Color("5e331f")
	var normal := box(fill, rim)
	if selected:
		normal.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", box(Color("875430"), Color("fff2ac")))
	b.add_theme_stylebox_override("pressed", box(DARK, GOLD))
	UI.rect(b, Rect2(2, 2, area.size.x - 4, 3), Color("23141770"))
	UI.rect(b, Rect2(2, area.size.y * 0.64, area.size.x - 4, area.size.y * 0.36 - 2), Color("ffb55119"))
	return b
