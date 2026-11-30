extends Node

const TileGrid = preload("res://src/Extensions/EZTile/TileGrid.gd")
const _SHORTCUTS := [["TileSelect", "tileselect", KEY_3, "Tile Select"]]

var tile_select_scene := "res://src/Extensions/EZTile/TileSelectTool.tscn"

var grid_overlay: Node2D
var tile_tiling: Node
var selected_cells: Array[Vector2i] = []
var grid_size := Vector2i(20, 20)
var _tool_users := 0


func _enter_tree() -> void:
	_install_tool_shortcuts()


	ExtensionsApi.tools.add_tool(
		"TileSelect",
		"Tile Select",
		tile_select_scene,
		[],
		"Grid-based tile selection. Click a cell, drag to add more, Shift to add, Shift-drag for a rectangle. Drawing wraps inside the selection.",
		"tileselect"
	)
	tile_tiling = preload("res://src/Extensions/EZTile/TileTiling.gd").new()
	add_child(tile_tiling)
	set_process(false)
	if ExtensionsApi.signals.has_method("signal_project_switched"):
		ExtensionsApi.signals.signal_project_switched(_on_project_switched)


func _exit_tree() -> void:
	if ExtensionsApi.signals.has_method("signal_project_switched"):
		ExtensionsApi.signals.signal_project_switched(_on_project_switched, true)
	ExtensionsApi.tools.remove_tool("TileSelect")
	_uninstall_tool_shortcuts()
	if tile_tiling != null:
		tile_tiling.queue_free()
		tile_tiling = null
	hide_grid_overlay()


func notify_tool_entered(size: Vector2i) -> void:
	grid_size = size
	_tool_users += 1
	show_grid_overlay(grid_size)


func notify_tool_exited() -> void:
	_tool_users = maxi(_tool_users - 1, 0)
	_refresh_overlay()


func notify_selection(cells: Array[Vector2i], size: Vector2i) -> void:
	selected_cells = cells
	grid_size = size
	if grid_overlay != null:
		grid_overlay.grid_size = size
	if cells.is_empty():
		deactivate_tiling()
	else:
		activate_tiling(TileGrid.cells_bounding_box(cells, size))
	set_process(not cells.is_empty())
	_refresh_overlay()


func show_grid_overlay(size: Vector2i) -> void:
	grid_size = size
	if grid_overlay != null:
		grid_overlay.grid_size = size
		return
	var canvas = ExtensionsApi.general.get_canvas()
	if canvas == null:
		return
	grid_overlay = preload("res://src/Extensions/EZTile/GridOverlay.gd").new()
	grid_overlay.name = "EasyToolsGridOverlay"
	grid_overlay.grid_size = size
	grid_overlay.z_index = 10
	canvas.add_child(grid_overlay)


func hide_grid_overlay() -> void:
	if grid_overlay != null:
		grid_overlay.queue_free()
		grid_overlay = null


func activate_tiling(bounds: Rect2i) -> void:
	if tile_tiling != null:
		tile_tiling.activate(bounds)


func deactivate_tiling() -> void:
	if tile_tiling != null:
		tile_tiling.deactivate()


func _refresh_overlay() -> void:
	if _tool_users > 0 or not selected_cells.is_empty():
		show_grid_overlay(grid_size)
	else:
		hide_grid_overlay()


func _process(_delta: float) -> void:
	if selected_cells.is_empty():
		set_process(false)
		return
	# While Tile Select is the active tool it owns the selection map and may
	# briefly clear it between cells. Only drop state once the user has
	# switched away (e.g. Ctrl+D while drawing).
	if _tool_users > 0:
		return
	var project = ExtensionsApi.project.current_project
	if project == null or not project.has_selection:
		var empty: Array[Vector2i] = []
		notify_selection(empty, grid_size)


func _on_project_switched() -> void:
	hide_grid_overlay()
	var empty: Array[Vector2i] = []
	notify_selection(empty, grid_size)
	if _tool_users > 0:
		show_grid_overlay(grid_size)


func _install_tool_shortcuts() -> void:
	var actions: Array[String] = []
	for entry in _SHORTCUTS:
		var action := "left_%s_tool" % entry[1]
		_bind_key(action, entry[2])
		actions.append(action)
	_install_shortcut_profile(actions)


func _uninstall_tool_shortcuts() -> void:
	for entry in _SHORTCUTS:
		var action := "left_%s_tool" % entry[1]
		if InputMap.has_action(action):
			InputMap.erase_action(action)


func _bind_key(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventKey and existing.keycode == keycode:
			return
	var event := InputEventKey.new()
	event.keycode = keycode
	InputMap.action_add_event(action, event)


func _install_shortcut_profile(our_actions: Array[String]) -> void:
	var keychain := get_node_or_null("/root/Keychain")
	if keychain == null or not ClassDB.class_exists("ShortcutProfile"):
		return
	const PROFILE_NAME := "EZTile"
	const PROFILE_FILE := "eztile.tres"
	for existing in keychain.profiles:
		if existing.name == PROFILE_NAME:
			_write_profile_bindings(existing, our_actions)
			return
	var profile = ClassDB.instantiate("ShortcutProfile")
	profile.name = PROFILE_NAME
	profile.customizable = true
	profile.resource_path = str(keychain.PROFILES_PATH).path_join(PROFILE_FILE)
	if keychain.selected_profile != null:
		profile.bindings = keychain.selected_profile.bindings.duplicate(true)
	profile.fill_bindings(false)
	_write_profile_bindings(profile, our_actions)
	keychain.profiles.append(profile)


func _write_profile_bindings(profile, our_actions: Array[String]) -> void:
	for action in our_actions:
		profile.bindings[StringName(action)] = InputMap.action_get_events(action)
	if profile.customizable:
		profile.save()
