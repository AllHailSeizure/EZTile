extends RefCounted

## Pure grid math for Tile Select. Independent of Pixelorama so it can be
## tested with a headless Godot script.


static func pos_to_cell(pos: Vector2, grid_size: Vector2i) -> Vector2i:
	if grid_size.x <= 0 or grid_size.y <= 0:
		return Vector2i.ZERO
	return Vector2i(floori(pos.x / float(grid_size.x)), floori(pos.y / float(grid_size.y)))


static func cell_to_rect(cell: Vector2i, grid_size: Vector2i) -> Rect2i:
	return Rect2i(cell * grid_size, grid_size)


static func snap_to_grid(pos: Vector2, grid_size: Vector2i) -> Vector2i:
	return pos_to_cell(pos, grid_size) * grid_size


static func cells_bounding_box(cells: Array[Vector2i], grid_size: Vector2i) -> Rect2i:
	if cells.is_empty():
		return Rect2i()
	var min_cell := cells[0]
	var max_cell := cells[0]
	for cell in cells:
		min_cell.x = mini(min_cell.x, cell.x)
		min_cell.y = mini(min_cell.y, cell.y)
		max_cell.x = maxi(max_cell.x, cell.x)
		max_cell.y = maxi(max_cell.y, cell.y)
	return Rect2i(min_cell * grid_size, (max_cell - min_cell + Vector2i.ONE) * grid_size)


static func cells_in_rect(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var min_x := mini(a.x, b.x)
	var max_x := maxi(a.x, b.x)
	var min_y := mini(a.y, b.y)
	var max_y := maxi(a.y, b.y)
	for x in range(min_x, max_x + 1):
		for y in range(min_y, max_y + 1):
			cells.append(Vector2i(x, y))
	return cells


static func merge_unique(base: Array[Vector2i], extra: Array[Vector2i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = base.duplicate()
	for cell in extra:
		if cell not in result:
			result.append(cell)
	return result
