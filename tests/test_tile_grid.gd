extends SceneTree

const TileGrid = preload("res://src/Extensions/EZTile/TileGrid.gd")

const GRID := Vector2i(20, 20)
const GRID_32 := Vector2i(32, 16)


func _init() -> void:
	_test_pos_to_cell_origin()
	_test_pos_to_cell_next()
	_test_pos_to_cell_negative()
	_test_pos_to_cell_independent_axes()
	_test_cell_to_rect()
	_test_snap_to_grid()
	_test_cells_bounding_box()
	_test_cells_in_rect()
	_test_merge_unique()
	_test_invalid_grid_size()
	print("EasyTools tile grid math checks passed")
	quit(0)


func _test_pos_to_cell_origin() -> void:
	_assert(TileGrid.pos_to_cell(Vector2(0, 0), GRID) == Vector2i(0, 0), "origin is cell 0,0")
	_assert(TileGrid.pos_to_cell(Vector2(19, 19), GRID) == Vector2i(0, 0), "end of first cell")
	_assert(TileGrid.pos_to_cell(Vector2(19.9, 0), GRID) == Vector2i(0, 0), "just inside first cell")


func _test_pos_to_cell_next() -> void:
	_assert(TileGrid.pos_to_cell(Vector2(20, 0), GRID) == Vector2i(1, 0), "x=20 is next cell")
	_assert(TileGrid.pos_to_cell(Vector2(10, 25), GRID) == Vector2i(0, 1), "y=25 is next row")
	_assert(TileGrid.pos_to_cell(Vector2(40, 60), GRID) == Vector2i(2, 3), "2,3 cell")


func _test_pos_to_cell_negative() -> void:
	_assert(
		TileGrid.pos_to_cell(Vector2(-1, -1), GRID) == Vector2i(-1, -1),
		"just left/above origin is cell -1,-1"
	)
	_assert(
		TileGrid.pos_to_cell(Vector2(-20, 0), GRID) == Vector2i(-1, 0),
		"exact negative multiple is the start of cell -1, not -2"
	)
	_assert(
		TileGrid.pos_to_cell(Vector2(-21, 0), GRID) == Vector2i(-2, 0),
		"one pixel past -20 is cell -2"
	)
	_assert(
		TileGrid.pos_to_cell(Vector2(-40, -20), GRID) == Vector2i(-2, -1),
		"negative multiples on both axes"
	)


func _test_pos_to_cell_independent_axes() -> void:
	_assert(
		TileGrid.pos_to_cell(Vector2(32, 15), GRID_32) == Vector2i(1, 0),
		"32x16 grid: x=32 is next column, y=15 is still first row"
	)
	_assert(
		TileGrid.pos_to_cell(Vector2(31, 16), GRID_32) == Vector2i(0, 1),
		"32x16 grid: x=31 is first column, y=16 is next row"
	)


func _test_cell_to_rect() -> void:
	_assert(
		TileGrid.cell_to_rect(Vector2i(0, 0), GRID) == Rect2i(0, 0, 20, 20),
		"origin cell rect"
	)
	_assert(
		TileGrid.cell_to_rect(Vector2i(1, 2), GRID) == Rect2i(20, 40, 20, 20),
		"cell 1,2 rect"
	)
	_assert(
		TileGrid.cell_to_rect(Vector2i(-1, 0), GRID) == Rect2i(-20, 0, 20, 20),
		"negative cell rect"
	)


func _test_snap_to_grid() -> void:
	_assert(TileGrid.snap_to_grid(Vector2(0, 0), GRID) == Vector2i(0, 0), "origin snap")
	_assert(TileGrid.snap_to_grid(Vector2(19, 7), GRID) == Vector2i(0, 0), "inside first cell")
	_assert(TileGrid.snap_to_grid(Vector2(20, 39), GRID) == Vector2i(20, 20), "next cell origin")
	_assert(TileGrid.snap_to_grid(Vector2(-1, 5), GRID) == Vector2i(-20, 0), "negative snap")


func _test_cells_bounding_box() -> void:
	var empty: Array[Vector2i] = []
	_assert(TileGrid.cells_bounding_box(empty, GRID) == Rect2i(), "empty selection has no bounds")
	_assert(
		TileGrid.cells_bounding_box([Vector2i(2, 3)] as Array[Vector2i], GRID)
		== Rect2i(40, 60, 20, 20),
		"single cell bounding box is that cell"
	)
	_assert(
		TileGrid.cells_bounding_box(
			[Vector2i(0, 0), Vector2i(2, 1)] as Array[Vector2i], GRID
		)
		== Rect2i(0, 0, 60, 40),
		"disjoint cells still use the full bounding box"
	)
	_assert(
		TileGrid.cells_bounding_box(
			[Vector2i(-1, 0), Vector2i(0, 0)] as Array[Vector2i], GRID
		)
		== Rect2i(-20, 0, 40, 20),
		"bounding box includes negative cells"
	)


func _test_cells_in_rect() -> void:
	_assert_cells_equal(
		TileGrid.cells_in_rect(Vector2i(1, 1), Vector2i(1, 1)),
		[Vector2i(1, 1)],
		"single-cell rect"
	)
	_assert_cells_equal(
		TileGrid.cells_in_rect(Vector2i(0, 0), Vector2i(1, 1)),
		[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)],
		"2x2 rect from origin"
	)
	_assert_cells_equal(
		TileGrid.cells_in_rect(Vector2i(2, 3), Vector2i(0, 1)),
		TileGrid.cells_in_rect(Vector2i(0, 1), Vector2i(2, 3)),
		"rect corners are order-independent"
	)


func _test_merge_unique() -> void:
	var base: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0)]
	var extra: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0)]
	_assert_cells_equal(
		TileGrid.merge_unique(base, extra),
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
		"merge keeps order and drops duplicates"
	)
	_assert(base.size() == 2, "merge_unique must not mutate the base array")


func _test_invalid_grid_size() -> void:
	_assert(
		TileGrid.pos_to_cell(Vector2(10, 10), Vector2i(0, 20)) == Vector2i.ZERO,
		"zero-width grid is a no-op"
	)
	_assert(
		TileGrid.pos_to_cell(Vector2(10, 10), Vector2i(20, -4)) == Vector2i.ZERO,
		"negative-height grid is a no-op"
	)


func _assert_cells_equal(actual: Array, expected: Array, message: String) -> void:
	var actual_set := {}
	for cell in actual:
		actual_set[cell] = true
	var expected_set := {}
	for cell in expected:
		expected_set[cell] = true
	_assert(
		actual.size() == expected.size(),
		"%s (size mismatch: got %d, expected %d)" % [message, actual.size(), expected.size()]
	)
	for cell in expected_set.keys():
		_assert(actual_set.has(cell), "%s (missing cell %s)" % [message, cell])
	for cell in actual_set.keys():
		_assert(expected_set.has(cell), "%s (unexpected cell %s)" % [message, cell])


func _assert(condition: bool, message: String) -> void:
	assert(condition, message)
