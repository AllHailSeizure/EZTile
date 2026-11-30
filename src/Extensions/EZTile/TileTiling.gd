extends Node

## Turns on Pixelorama's selection wrap-strokes (Select > Wrap Strokes)
## while a Tile Select selection exists. Drawing tools then wrap inside
## the selection bounding box — the same behavior as canvas tiling, but
## scoped to the selection.

var _active := false
var _wrap_was_on := false


func activate(_bounds: Rect2i = Rect2i()) -> void:
	var selection := _selection_node()
	if selection == null:
		return
	if not _active:
		_wrap_was_on = bool(selection.flag_tilemode)
	selection.flag_tilemode = true
	_active = true
	_sync_wrap_menu(true)


func deactivate() -> void:
	if not _active:
		return
	var selection := _selection_node()
	if selection != null and not _wrap_was_on:
		selection.flag_tilemode = false
		_sync_wrap_menu(false)
	_active = false
	_wrap_was_on = false


func _selection_node() -> Node:
	var global = ExtensionsApi.general.get_global()
	if global == null or global.canvas == null:
		return null
	return global.canvas.selection


func _sync_wrap_menu(enabled: bool) -> void:
	var global = ExtensionsApi.general.get_global()
	if global == null:
		return
	var top = global.get("top_menu_container")
	if top == null:
		return
	var menu = top.get("select_menu")
	if menu == null or not menu.has_method("get_item_count"):
		return
	for i in menu.get_item_count():
		var text := String(menu.get_item_text(i))
		if text == "Wrap Strokes" or text == tr("Wrap Strokes"):
			menu.set_item_checked(i, enabled)
			return
