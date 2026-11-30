extends Node

const TileGrid = preload("res://src/Extensions/EZTile/TileGrid.gd")

var is_moving := false
var kname: String
var tool_slot = null
var cursor_text := ""

var grid_size := Vector2i(20, 20)
var _selected_cells: Array[Vector2i] = []
var _hover_cell := Vector2i.ZERO
var _canvas: Node2D

var _is_selecting := false
var _is_moving_content := false
var _is_shift_rect := false
var _pre_shift_cells: Array[Vector2i] = []
var _shift_min := Vector2i.ZERO
var _shift_max := Vector2i.ZERO
var _move_start_pos := Vector2i.ZERO
var _undo_data: Dictionary = {}

var _width_spin: SpinBox
var _height_spin: SpinBox


func _ready() -> void:
	kname = name.replace(" ", "_").to_lower()
	if tool_slot != null:
		if tool_slot.name == "Left tool":
			$ColorRect.color = ExtensionsApi.general.get_global().left_tool_color
		else:
			$ColorRect.color = ExtensionsApi.general.get_global().right_tool_color

	var width_label := Label.new()
	width_label.text = "Grid Width (px):"
	add_child(width_label)
	_width_spin = SpinBox.new()
	_width_spin.min_value = 1
	_width_spin.max_value = 512
	_width_spin.value = grid_size.x
	_width_spin.suffix = "px"
	_width_spin.value_changed.connect(_on_width_changed)
	add_child(_width_spin)

	var height_label := Label.new()
	height_label.text = "Grid Height (px):"
	add_child(height_label)
	_height_spin = SpinBox.new()
	_height_spin.min_value = 1
	_height_spin.max_value = 512
	_height_spin.value = grid_size.y
	_height_spin.suffix = "px"
	_height_spin.value_changed.connect(_on_height_changed)
	add_child(_height_spin)

	var hint := Label.new()
	hint.text = "Click a cell to select it. Drag across cells to add them. Shift-click adds; Shift-drag selects the rectangle of the drag's extremities. Drawing tools wrap inside the selection."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(hint)

	_canvas = ExtensionsApi.general.get_canvas()
	load_config()
	var main := _main()
	if main != null:
		_selected_cells = main.selected_cells.duplicate()
		main.notify_tool_entered(grid_size)


func _exit_tree() -> void:
	var main := _main()
	if main != null:
		main.notify_tool_exited()


func save_config() -> void:
	if tool_slot == null:
		return
	ExtensionsApi.general.get_config_file().set_value(tool_slot.kname, kname, get_config())


func load_config() -> void:
	if tool_slot == null:
		return
	var value = ExtensionsApi.general.get_config_file().get_value(tool_slot.kname, kname, {})
	set_config(value)
	update_config()


func get_config() -> Dictionary:
	return {"grid_width": grid_size.x, "grid_height": grid_size.y}


func set_config(config: Dictionary) -> void:
	grid_size.x = config.get("grid_width", grid_size.x)
	grid_size.y = config.get("grid_height", grid_size.y)


func update_config() -> void:
	if _width_spin:
		_width_spin.set_value_no_signal(grid_size.x)
	if _height_spin:
		_height_spin.set_value_no_signal(grid_size.y)


func draw_start(pos: Vector2i) -> void:
	is_moving = true
	var cell := TileGrid.pos_to_cell(pos, grid_size)
	var add_held := _is_add_held()
	var project = ExtensionsApi.project.current_project
	if project == null or not project.has_selection:
		_selected_cells.clear()

	if cell in _selected_cells and not add_held:
		_start_content_move(pos)
		return

	_is_moving_content = false
	_is_selecting = true
	_begin_selection_edit()
	if add_held:
		_start_shift_rect(cell)
		var extra: Array[Vector2i] = [cell]
		_selected_cells = TileGrid.merge_unique(_pre_shift_cells, extra)
	else:
		_is_shift_rect = false
		_pre_shift_cells.clear()
		_selected_cells = [cell]
	_paint_selection_map()


func draw_move(pos: Vector2i) -> void:
	if _is_moving_content:
		_move_content(pos)
		return
	if not _is_selecting:
		return
	var cell := TileGrid.pos_to_cell(pos, grid_size)
	var add_held := _is_add_held()
	if add_held and not _is_shift_rect:
		_start_shift_rect(cell)
	if _is_shift_rect and add_held:
		_shift_min = Vector2i(mini(_shift_min.x, cell.x), mini(_shift_min.y, cell.y))
		_shift_max = Vector2i(maxi(_shift_max.x, cell.x), maxi(_shift_max.y, cell.y))
		_selected_cells = TileGrid.merge_unique(
			_pre_shift_cells, TileGrid.cells_in_rect(_shift_min, _shift_max)
		)
		_paint_selection_map()
	elif not add_held:
		_is_shift_rect = false
		if cell not in _selected_cells:
			_selected_cells.append(cell)
			_paint_selection_map()


func draw_end(_pos: Vector2i) -> void:
	if _is_moving_content:
		_end_content_move()
	elif _is_selecting:
		_commit_selection_edit()
	_is_selecting = false
	_is_moving_content = false
	_is_shift_rect = false
	is_moving = false
	cursor_text = ""


func cancel_tool() -> void:
	_is_selecting = false
	_is_moving_content = false
	_is_shift_rect = false
	is_moving = false
	_undo_data = {}
	cursor_text = ""


func cursor_move(pos: Vector2i) -> void:
	_hover_cell = TileGrid.pos_to_cell(pos, grid_size)
	cursor_text = "%s, %s" % [_hover_cell.x, _hover_cell.y]


func draw_indicator(left: bool) -> void:
	if _canvas == null:
		return
	var rect := Rect2(TileGrid.cell_to_rect(_hover_cell, grid_size))
	var global = ExtensionsApi.general.get_global()
	var color: Color = global.left_tool_color if left else global.right_tool_color
	color.a = 0.3
	_canvas.indicators.draw_rect(rect, color, false, 2.0)


func draw_preview() -> void:
	pass


func _start_content_move(pos: Vector2i) -> void:
	_is_moving_content = true
	_is_selecting = false
	_move_start_pos = TileGrid.snap_to_grid(pos, grid_size)
	var selection := _selection_node()
	if selection == null:
		return
	var global = ExtensionsApi.general.get_global()
	if global != null:
		global.transform_content_confirmed.emit()
	if selection.transformation_handles.has_method("begin_transform"):
		selection.transformation_handles.begin_transform()


func _move_content(pos: Vector2i) -> void:
	var snapped := TileGrid.snap_to_grid(pos, grid_size)
	var delta: Vector2i = snapped - _move_start_pos
	if delta == Vector2i.ZERO:
		return
	var selection := _selection_node()
	if selection != null:
		selection.transformation_handles.move_transform(delta)
	_move_start_pos = snapped
	var cell_delta := Vector2i(delta.x / grid_size.x, delta.y / grid_size.y)
	for i in range(_selected_cells.size()):
		_selected_cells[i] += cell_delta
	_notify_main()


func _end_content_move() -> void:
	var global = ExtensionsApi.general.get_global()
	if global != null:
		global.transform_content_confirmed.emit()
	_notify_main()


func _start_shift_rect(cell: Vector2i) -> void:
	_is_shift_rect = true
	_pre_shift_cells = _selected_cells.duplicate()
	_shift_min = cell
	_shift_max = cell


func _begin_selection_edit() -> void:
	var selection := _selection_node()
	if selection == null:
		return
	var global = ExtensionsApi.general.get_global()
	if global != null:
		global.transform_content_confirmed.emit()
	_undo_data = selection.get_undo_data(false)


func _paint_selection_map() -> void:
	var selection := _selection_node()
	var project = ExtensionsApi.project.current_project
	if selection == null or project == null:
		return
	selection.clear_selection(false)
	for cell in _selected_cells:
		selection.select_rect(TileGrid.cell_to_rect(cell, grid_size), 0)
	if project.has_method("selection_map_changed"):
		project.selection_map_changed()
	selection.queue_redraw()
	_notify_main()


func _commit_selection_edit() -> void:
	var selection := _selection_node()
	if selection == null or _undo_data.is_empty():
		_undo_data = {}
		return
	selection.commit_undo("Select", _undo_data)
	_undo_data = {}
	_notify_main()


func _is_add_held() -> bool:
	if InputMap.has_action("selection_add") and Input.is_action_pressed("selection_add", true):
		return true
	return Input.is_key_pressed(KEY_SHIFT)


func _selection_node() -> Node:
	var global = ExtensionsApi.general.get_global()
	if global == null or global.canvas == null:
		return null
	return global.canvas.selection


func _main() -> Node:
	var nodes = ExtensionsApi.get_main_nodes("EZTile")
	if nodes.is_empty():
		return null
	return nodes[0]


func _notify_main() -> void:
	var main := _main()
	if main != null:
		main.notify_selection(_selected_cells.duplicate(), grid_size)


func _on_width_changed(value: float) -> void:
	grid_size.x = int(value)
	update_config()
	save_config()
	_notify_main()


func _on_height_changed(value: float) -> void:
	grid_size.y = int(value)
	update_config()
	save_config()
	_notify_main()
