extends RefCounted
## 每份地图只保存种子与改动过的格子。原关卡的贴图、图块替代编号及碰撞可完整还原。

const Manager = preload("res://scripts/pcg/floor/floor_pcg_manager.gd")
const ERASE := 0
const PLATFORM := 1
const GROUND := 2
const WALL := 3
const RESTORE := 4
const COLORS := [Color("#d6817a"), Color("#85e6ce"), Color("#79a6c4"), Color("#c194b7")]
var terrain: Node2D
var path: String
var size: int
var layout_seed: int
var edits := {}
var saved := {}
var history: Array[Dictionary] = []
var future: Array[Dictionary] = []
var _base: Array[TileMapLayer] = []
var _paint: Array[TileMapLayer] = []
var _original := {}
var _protected := false


## 输入地形节点 target、格宽 unit 和保存路径 file，建立图层引用并恢复已有修改，无返回值。
func bind(target: Node2D, unit: int, file: String) -> void:
	terrain = target
	size = unit
	path = file
	if target is Manager:
		layout_seed = target.seed
	for layer_name in ["Platforms", "Ground", "Walls"]:
		_base.append(target.get_node_or_null(layer_name))
	saved = snapshot()
	if not path.is_empty() and FileAccess.file_exists(path):
		var state := _read()
		_protected = state.is_empty()
		if not _protected:
			apply(state)
			saved = snapshot()


## 检查当前图槽是否具有有效且与编辑内容相符的存档，无参数，返回检查结果。
func is_saved() -> bool:
	return not _protected and not path.is_empty() and FileAccess.file_exists(path) and snapshot() == saved


## 输入格坐标 at，返回当前位置的实际地形类型，空格返回零。
func kind(at: Vector2i) -> int:
	if edits.has(at):
		return edits[at]
	for i in range(_base.size()):
		if _base[i] != null and _base[i].get_cell_source_id(at) >= 0:
			return i + 1
	return ERASE


## 首次绘制时创建独立图层，沿用关卡物理层，避免污染原图集。无参数、无返回值。
func _ensure_layers() -> void:
	if not _paint.is_empty():
		return
	var factory := Manager.new()
	var masks := [Manager.PLATFORM_MASK, 1, 2]
	for i in range(3):
		var layer_name: String = ["EditedPlatforms", "EditedGround", "EditedWalls"][i]
		var existing := terrain.get_node_or_null(layer_name) as TileMapLayer
		if existing:
			_paint.append(existing)
			continue
		var layer := TileMapLayer.new()
		layer.name = layer_name
		layer.tile_set = factory._make_tile_set(size, masks[i], COLORS[i + 1].darkened(0.58), COLORS[i + 1], null)
		layer.z_index = 2
		terrain.add_child(layer)
		_paint.append(layer)
	factory.free()


## 在 at 格使用指定工具 tool，捕获被遮盖的原始地形，返回格子是否改变。
func paint(at: Vector2i, tool: int) -> bool:
	if tool == RESTORE and not edits.has(at):
		return false
	if tool != RESTORE and kind(at) == tool:
		return false
	# 画回原始内容等同于还原，避免保存没有实际差异的覆盖格，确保撤销再重做时快照一致。
	if _original.has(at):
		var old: Array = _original[at]
		var base_kind := ERASE if old.is_empty() else _base.find(old[0][0]) + 1
		if tool == base_kind:
			tool = RESTORE
	_ensure_layers()
	if not _original.has(at):
		var previous := []
		for layer in _base:
			if layer != null and layer.get_cell_source_id(at) >= 0:
				previous.append([layer, layer.get_cell_source_id(at), layer.get_cell_atlas_coords(at), layer.get_cell_alternative_tile(at)])
				layer.erase_cell(at)
		_original[at] = previous
	for layer in _paint:
		layer.erase_cell(at)
	if tool == RESTORE:
		for tile in _original[at]:
			tile[0].set_cell(at, tile[1], tile[2], tile[3])
		_original.erase(at)
		edits.erase(at)
	else:
		edits[at] = tool
		if tool != ERASE:
			_paint[tool - 1].set_cell(at, 0, Vector2i.ZERO)
	return true


## 返回当前种子和编辑副本，无参数。
func snapshot() -> Dictionary:
	return {"seed": layout_seed, "tiles": edits.duplicate()}


## 接收编辑前快照 before，将整次笔画或换图记为一步，无返回值。
func remember(before: Dictionary) -> void:
	if before == snapshot():
		return
	history.append(before)
	if history.size() > 60:
		history.pop_front()
	future.clear()


## 根据 redo 标志向前重做或向后撤销，返回是否成功。
func undo(redo := false) -> bool:
	var source := future if redo else history
	var destination := history if redo else future
	if source.is_empty():
		return false
	destination.append(snapshot())
	apply(source.pop_back())
	return true


## 恢复传入的快照 state，只允许在实验地图中按种子重新生成，无返回值。
func apply(state: Dictionary) -> void:
	for at in edits.keys():
		paint(at, RESTORE)
	if terrain is Manager and layout_seed != state.seed:
		layout_seed = state.seed
		terrain.seed = layout_seed
		terrain.regenerate()
	for at in state.tiles:
		paint(at, state.tiles[at])


## 从文件加载并验证每个坐标、工具编号和版本，无参数，错误时返回空字典。
func _read() -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 4194304:
		return {}
	var raw: Variant = JSON.parse_string(file.get_as_text())
	if not raw is Dictionary or raw.get("version") != 1 or raw.get("size") != size:
		return {}
	if typeof(raw.get("seed")) not in [TYPE_INT, TYPE_FLOAT] or not raw.get("tiles") is Array:
		return {}
	var tiles := {}
	for entry in raw.tiles:
		if not entry is Array or entry.size() != 3:
			return {}
		for n in entry:
			if typeof(n) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(n) or absf(n) > 100000 or n != int(n):
				return {}
		if entry[2] < 0 or entry[2] > WALL:
			return {}
		tiles[Vector2i(entry[0], entry[1])] = int(entry[2])
	return {"seed": int(raw.seed), "tiles": tiles}


## 将本图修改写入临时文件，再原子替换独立地图文件，无参数，返回写入状态。
func save() -> Error:
	if _protected:
		return ERR_FILE_CORRUPT
	var tiles := []
	for at in edits:
		tiles.append([at.x, at.y, edits[at]])
	var error := write_json(path, {"version": 1, "size": size, "seed": layout_seed, "tiles": tiles})
	if error == OK:
		saved = snapshot()
	return error


## 将内容 data 写入指定文件 path，临时文件成功关闭后再替换原件，返回写入状态。
static func write_json(path: String, data: Dictionary) -> Error:
	var dir := ProjectSettings.globalize_path(path.get_base_dir())
	var error := DirAccess.make_dir_recursive_absolute(dir)
	if error != OK:
		return error
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data))
	file.flush()
	error = file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(path + ".tmp", path)
	return error
