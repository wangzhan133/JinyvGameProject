extends RefCounted
## 逻辑瓦片层只定义可行走区域。渲染器按格心投影，碰撞格本身永远不转动。
const CELL := 16
static var _tiles: TileSet


static func prepare(layer: TileMapLayer) -> void:
	if not _tiles:
		_tiles = TileSet.new()
		_tiles.tile_size = Vector2i(CELL,CELL)
		_tiles.add_physics_layer(0)
		var source := TileSetAtlasSource.new()
		source.texture = ImageTexture.create_from_image(Image.create_empty(CELL*2,CELL,false,Image.FORMAT_RGBA8))
		source.texture_region_size = _tiles.tile_size
		_tiles.add_source(source,0)
		source.create_tile(Vector2i.ZERO)
		source.create_tile(Vector2i.RIGHT)
		var wall := source.get_tile_data(Vector2i.RIGHT,0)
		wall.add_collision_polygon(0)
		wall.set_collision_polygon_points(0,0,PackedVector2Array([
			Vector2(-8,-8), Vector2(8,-8), Vector2(8,8), Vector2(-8,8)
		]))
	layer.tile_set = _tiles
	layer.clear()


static func paint(layer: TileMapLayer, cell: Vector2i, solid: bool) -> void:
	layer.set_cell(cell,0,Vector2i(int(solid),0))
