extends RefCounted
## 四个地貌各占图集的一个象限。每格素材为 48 像素，碰撞和寻路统一按 16 世界像素计。

const GRASS := Vector2i(0, 0)
const ROAD := Vector2i(13, 0)
const FOREST := Vector2i(0, 13)
const SEA := Vector2i(13, 13)
const SHEET := preload("res://assets/tide/terrain.png")
static var _tiles: TileSet


static func prepare(layer: TileMapLayer) -> void:
	if not _tiles:
		_tiles = TileSet.new()
		_tiles.tile_size = Vector2i(48, 48)
		_tiles.add_physics_layer(0)
		for source_id in 2:
			var source := TileSetAtlasSource.new()
			source.texture = SHEET
			source.texture_region_size = _tiles.tile_size
			source.margins = Vector2i(3, 3)
			source.use_texture_padding = false
			_tiles.add_source(source, source_id)
			if source_id == 0:
				for y in 26:
					for x in 26:
						source.create_tile(Vector2i(x, y))
			else:
				_add_walls(source)
	layer.tile_set = _tiles
	layer.scale = Vector2.ONE / 3.0
	layer.clear()


static func _add_walls(source: TileSetAtlasSource) -> void:
	for y in 26:
		for x in 13:
			var coord := ROAD + Vector2i(x, y)
			source.create_tile(coord)
			var wall := source.get_tile_data(coord, 0)
			wall.add_collision_polygon(0)
			wall.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-24, -24), Vector2(24, -24), Vector2(24, 24), Vector2(-24, 24)
			]))
			if y < 13:
				wall.modulate = Color("8da6bb")


static func paint(layer: TileMapLayer, cell: Vector2i, region: Vector2i, solid := false) -> void:
	# 交替镜像相邻区块，让采样边缘连续。
	var col := cell.x % 26
	var row := cell.y % 26
	var flip := 0
	if col >= 13:
		col = 25 - col
		flip |= TileSetAtlasSource.TRANSFORM_FLIP_H
	if row >= 13:
		row = 25 - row
		flip |= TileSetAtlasSource.TRANSFORM_FLIP_V
	layer.set_cell(cell, int(solid), region + Vector2i(col, row), flip)
