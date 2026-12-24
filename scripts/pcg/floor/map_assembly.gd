extends RefCounted
## 九块实验地形的独立快照。图槽用于导入，拼接、替换与试玩均不写回原图。

const Edits = preload("res://scripts/pcg/floor/terrain_edits.gd")
const TerrainScene = preload("res://scenes/pcg/floor/pcg_terrain.tscn")
const CENTER := 4
# 实验模板的中央井在横坐标 2，左右环的宽度随种子变化。每列为最宽的一侧留足空间。
const PANEL := Rect2i(-29, -19, 62, 29)
const WORLD := Rect2i(-91, -48, 186, 87)
const HOME := Vector2i(2, 3)
const SIDE_Y := -1
const TOP_Y := -13
var parts: Array = []
var saved: Array = []
var selected := 0
var cells := {}
var seams: Array[Rect2i] = []
var neighbors: Array[Vector2i] = []
## 接缝编号对应局部格子覆盖表，任何修改都不写回原始图块。
var patches := {}
var _saved_patches := {}
var _history: Array[Dictionary] = []
var _future: Array[Dictionary] = []
var _directory: String
var _path: String


## 输入图块序号 index，返回其相对中央井的整数格偏移。
static func offset(index: int) -> Vector2i:
	return Vector2i(index % 3 - 1, floori(index / 3.0) - 1) * PANEL.size


## 输入图块序号 index，返回不包含接缝的实际地形边界。
func region(index: int) -> Rect2i:
	return Rect2i(offset(index) + Vector2i(parts[index].x, PANEL.position.y), Vector2i(parts[index].w, PANEL.size.y))


## 输入实验文档 doc 和来源图槽 slot，按行保存所有实际格子，模板不兼容时返回空字典。
func _capture(doc: Edits, slot: int) -> Dictionary:
	var bounds: Rect2i = doc.terrain.bounds
	var area := Rect2i(bounds.position / doc.size, bounds.size / doc.size)
	if not PANEL.encloses(area) or area.size.y != PANEL.size.y or doc.terrain.spawn_feet != HOME * doc.size:
		return {}
	var tiles := PackedStringArray()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			tiles.append(str(doc.kind(Vector2i(x, y))))
	return {"slot": slot, "seed": doc.layout_seed, "x": area.position.x, "w": area.size.x, "tiles": "".join(tiles)}


## 从图槽 slot 读取地形，零表示用种子 value 新建，返回快照或空字典。
func _source(slot: int, value: int) -> Dictionary:
	var path := _directory + "lab-%d.json" % slot if slot else ""
	if slot and not FileAccess.file_exists(path):
		return {}
	var temp := TerrainScene.instantiate()
	temp.seed = value
	temp.regenerate()
	var doc := Edits.new()
	doc.bind(temp, temp.tile_size, path)
	var part := _capture(doc, slot) if not slot or doc.is_saved() else {}
	temp.free()
	return part


## 输入中心文档 doc、槽号 slot 和存储目录 directory，恢复独立快照或首次配齐八邻图，返回错误码。
func open(doc: Edits, slot: int, directory: String) -> Error:
	if not doc.is_saved():
		return ERR_UNCONFIGURED
	_directory = directory
	_path = directory + "world-%d.json" % slot
	var center := _capture(doc, slot)
	if center.is_empty():
		return ERR_INVALID_DATA
	if FileAccess.file_exists(_path):
		if not _load_world(slot):
			return ERR_FILE_CORRUPT
		saved = parts.duplicate()
		_saved_patches = patches.duplicate(true)
		_sync_center(center)
		parts[CENTER] = center
	else:
		var source := 1
		for i in range(9):
			if i == CENTER:
				parts.append(center)
				continue
			if source == slot:
				source += 1
			var part := _source(source, 6720 + source)
			if part.is_empty():
				part = _source(0, doc.layout_seed + i + 1)
			if part.is_empty():
				return ERR_INVALID_DATA
			parts.append(part)
			source += 1
	_build()
	return OK


## 输入刚加载的中心源图 center，同一种子保留未被源图改写的局部格与接缝，换图时重新接驳，无返回值。
func _sync_center(center: Dictionary) -> void:
	var old: Dictionary = parts[CENTER]
	if old.seed != center.seed or old.x != center.x or old.w != center.w:
		_forget_adjacent(CENTER)
		return
	var local: Dictionary = old.get("local", {}).duplicate()
	for key in local.keys():
		if old.tiles[int(key)] != center.tiles[int(key)]:
			local.erase(key)
	if not local.is_empty():
		center["local"] = local
	if old.tiles == center.tiles:
		return
	var area := region(CENTER)
	for i in patches.keys():
		var overlap := area.intersection(seam_area(i))
		if not overlap.has_area():
			continue
		for p in patches[i].keys():
			if overlap.has_point(p):
				var n: int = (p.y - area.position.y) * area.size.x + p.x - area.position.x
				if old.tiles[n] != center.tiles[n]:
					patches[i].erase(p)
		if patches[i].is_empty():
			patches.erase(i)


## 接收中心槽号 slot，检查文件、边界与格子编码，返回是否完成加载。
func _load_world(slot: int) -> bool:
	var file := FileAccess.open(_path, FileAccess.READ)
	if not file or file.get_length() > 524288:
		return false
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not data is Dictionary or data.get("version") != 1 or not data.get("parts") is Array or data.parts.size() != 9:
		return false
	for part in data.parts:
		if not part is Dictionary or not part.get("tiles") is String:
			return false
		for key in ["slot", "seed", "x", "w"]:
			if typeof(part.get(key)) not in [TYPE_INT, TYPE_FLOAT] or part[key] != int(part[key]):
				return false
			part[key] = int(part[key])
		if part.slot < 0 or part.slot > 9 or part.x < PANEL.position.x or part.x > -5 or part.w > PANEL.size.x or part.x + part.w not in range(9, PANEL.end.x + 1):
			return false
		if part.tiles.length() != part.w * PANEL.size.y:
			return false
		for digit in part.tiles:
			if digit not in "0123":
				return false
		if not part.get("local", {}) is Dictionary:
			return false
		for key in part.get("local", {}):
			if not key.is_valid_int() or str(int(key)) != key or int(key) < 0 or int(key) >= part.tiles.length():
				return false
			var value: Variant = part.local[key]
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or value != int(value) or value < Edits.ERASE or value > Edits.WALL:
				return false
			part.local[key] = int(value)
		parts.append(part)
	if parts[CENTER].slot != slot or not data.get("patches", []) is Array:
		return false
	_build()
	for entry in data.get("patches", []):
		if not entry is Array or entry.size() != 4:
			return false
		for number in entry:
			if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or number != int(number) or absf(number) > 1000:
				return false
		var index := int(entry[0])
		var p := Vector2i(entry[1], entry[2])
		if index < 0 or index >= seams.size() or not can_paint_seam(index, p) or entry[3] < 0 or entry[3] > Edits.WALL:
			return false
		if not patches.has(index):
			patches[index] = {}
		patches[index][p] = int(entry[3])
	return true


## 输入接缝序号 index，返回允许调整的通道和两端少量接驳格。
func repair_area(index: int) -> Rect2i:
	var seam := seams[index]
	if neighbors[index].y - neighbors[index].x == 3:
		return seam.grow_individual(0, 0, 0, 4)
	return seam.grow_individual(5, 0, 5, 0)


## 输入接缝序号 index，返回包含桥头或井壁的手绘区，自动修复仍使用更窄的范围。
func seam_area(index: int) -> Rect2i:
	var pair := neighbors[index]
	if pair.y - pair.x == 3:
		return seams[index].grow_individual(2, 0, 2, 5)
	return seams[index].grow_individual(6, 0, 6, 0)


## 输入接缝编号 index 与世界格 p，返回该格是否在接缝内且避开两张图的出生支点和角色。
func can_paint_seam(index: int, p: Vector2i) -> bool:
	if not seam_area(index).has_point(p):
		return false
	var pair := neighbors[index]
	for panel in [pair.x, pair.y]:
		if Rect2i(offset(panel) + HOME - Vector2i(1, 2), Vector2i(2, 3)).has_point(p):
			return false
	return true


## 接收接缝序号 index，返回两张相邻图在世界格坐标下的合并边界。
func pair_bounds(index: int) -> Rect2i:
	var pair := neighbors[index]
	return region(pair.x).merge(region(pair.y))


## 输入被替换的图块编号 index，清除该图相关的旧接缝覆盖，无返回值。
func _forget_adjacent(index: int) -> void:
	for i in patches.keys():
		if neighbors[i].x == index or neighbors[i].y == index:
			patches.erase(i)


## 比较九份来源和接缝修改与上次存档的差异，无参数，返回是否需要保存。
func dirty() -> bool:
	return parts != saved or patches != _saved_patches


## 无参数，返回包含换图和接缝状态的独立撤销快照。
func snapshot() -> Dictionary:
	return {"parts": parts.duplicate(), "patches": patches.duplicate(true)}


## 输入操作前快照 before，整批改动记作一次撤销，无返回值。
func remember(before: Dictionary) -> void:
	if before == snapshot():
		return
	_history.append(before)
	if _history.size() > 60:
		_history.pop_front()
	_future.clear()


## 输入操作前接缝表 base 和临时补丁 groups，重新合成试修地形，无返回值。
func apply_patches(base: Dictionary, groups: Dictionary) -> void:
	patches = base.duplicate(true)
	for i in groups:
		if not patches.has(i):
			patches[i] = {}
		patches[i].merge(groups[i], true)
	_build()


## 输入图块序号 index 和单图格子改动 edits。仅覆盖手绘格，整图写入成功后记一次撤销，返回写入状态。
func save_part(index: int, edits: Dictionary) -> Error:
	var before := snapshot()
	var part: Dictionary = parts[index].duplicate(true)
	var area := region(index)
	var local: Dictionary = part.get("local", {})
	for cell in edits:
		var p: Vector2i = cell + offset(index)
		if not area.grow(-1).has_point(p) or edits[cell] not in [Edits.ERASE, Edits.PLATFORM, Edits.GROUND, Edits.WALL]:
			return ERR_INVALID_DATA
		var n := (p.y - area.position.y) * area.size.x + p.x - area.position.x
		local[str(n)] = edits[cell]
	if not local.is_empty():
		part["local"] = local
	parts[index] = part
	# 只有显式改写同一格时才让画笔覆盖旧修复，其余接缝补丁保持不变。
	for i in patches.keys():
		for cell in edits:
			patches[i].erase(cell + offset(index))
		if patches[i].is_empty():
			patches.erase(i)
	return _commit(before)


## 输入接缝编号 index 与世界格改动 edits，保留其他接缝和本接缝未落笔的格子，返回写入状态。
func save_seam(index: int, edits: Dictionary) -> Error:
	if index < 0 or index >= seams.size():
		return ERR_INVALID_PARAMETER
	for p in edits:
		if not can_paint_seam(index, p) or edits[p] not in [Edits.ERASE, Edits.PLATFORM, Edits.GROUND, Edits.WALL]:
			return ERR_INVALID_DATA
	var before := snapshot()
	if not edits.is_empty():
		if not patches.has(index):
			patches[index] = {}
		patches[index].merge(edits, true)
	return _commit(before)


## 输入修改前快照 before，保存后整批记一次撤销，写入失败恢复之前的拼图，返回写入状态。
func _commit(before: Dictionary) -> Error:
	_build()
	var error := save()
	if error == OK:
		remember(before)
	else:
		parts = before.parts
		patches = before.patches
		_build()
	return error


## 输入图槽 slot，零代表局部换种子。只替换选中的外围地形，返回是否成功。
func replace(slot: int) -> bool:
	if selected == CENTER or selected < 0 or selected > 8 or slot < 0 or slot > 9:
		return false
	var value: int = parts[selected].seed + 1
	var part := _source(slot, value)
	if part.is_empty():
		return false
	if part != parts[selected]:
		var before := snapshot()
		_forget_adjacent(selected)
		parts[selected] = part
		_build()
		remember(before)
	return true


## 输入 redo 决定撤销或重做最近一次换图，无返回值。
func undo(redo: bool) -> void:
	var source := _future if redo else _history
	if source.is_empty():
		return
	var destination := _history if redo else _future
	destination.append(snapshot())
	var state: Dictionary = source.pop_back()
	parts = state.parts
	patches = state.patches
	_build()


## 独立保存九份地形的完整格子，周边源文件后续变化不会影响当前拼图，无参数，返回错误码。
func save() -> Error:
	var edits := []
	for index in patches:
		for p in patches[index]:
			edits.append([index, p.x, p.y, patches[index][p]])
	var error := Edits.write_json(_path, {"version": 1, "parts": parts, "patches": edits})
	if error == OK:
		saved = parts.duplicate()
		_saved_patches = patches.duplicate(true)
	return error


## 按整数格复制地形，再只在相邻边界开口，无参数、无返回值。
func _build() -> void:
	cells.clear()
	seams.clear()
	neighbors.clear()
	for i in range(9):
		var area := region(i)
		var tiles: String = parts[i].tiles
		var cursor := 0
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var kind := tiles.unicode_at(cursor) - 48
				if kind:
					cells[Vector2i(x, y)] = kind
				cursor += 1
	for i in range(9):
		if i % 3 < 2:
			neighbors.append(Vector2i(i, i + 1))
			_bridge(i)
		if i < 6:
			neighbors.append(Vector2i(i, i + 3))
			_shaft(i)
	# 局部编辑以打开时的拼接结果为基准，先生成通道，再叠加手绘和后来的修复。
	for i in range(9):
		var area := region(i)
		for key in parts[i].get("local", {}):
			var n := int(key)
			var p := area.position + Vector2i(n % area.size.x, floori(float(n) / area.size.x))
			var value: int = parts[i].local[key]
			if value == Edits.ERASE:
				cells.erase(p)
			else:
				cells[p] = value
	for i in patches:
		for p in patches[i]:
			if patches[i][p] == Edits.ERASE:
				cells.erase(p)
			else:
				cells[p] = patches[i][p]


## 输入左图编号 index，打通两侧井口并铺平桥面，保留可上下穿越的原踏板，无返回值。
func _bridge(index: int) -> void:
	var left := region(index).end.x - 1
	var right := region(index + 1).position.x
	var floor_y := offset(index).y + SIDE_Y
	seams.append(Rect2i(left, floor_y - 3, right - left + 1, 4))
	for x in range(left - 3, right + 4):
		var at := Vector2i(x, floor_y)
		for dy in range(1, 4):
			var head := at + Vector2i.UP * dy
			if cells.get(head) != Edits.PLATFORM:
				cells.erase(head)
		if x >= left and x <= right:
			cells[at] = Edits.GROUND
			cells[at + Vector2i.UP * 4] = Edits.WALL
		elif not cells.has(at):
			cells[at] = Edits.PLATFORM


## 输入上图编号 index，从出生平台中央接到下图井顶，每两格设置一层可下穿踏板，无返回值。
func _shaft(index: int) -> void:
	var start := offset(index) + HOME + Vector2i.LEFT
	var end := offset(index + 3).y + TOP_Y
	seams.append(Rect2i(start.x, start.y, 2, end - start.y + 1))
	for x in range(start.x, start.x + 2):
		for y in range(start.y, end + 1):
			var at := Vector2i(x, y)
			if (y - start.y) % 2 == 0 or y == end:
				cells[at] = Edits.PLATFORM
			else:
				cells.erase(at)


## 输入独立地形 terrain、可选图块 index 或接缝 seam。单图用本地格，双图和整图用世界格，无返回值。
func install(terrain: Node2D, index := -1, seam := -1) -> void:
	var area := WORLD if index < 0 else region(index)
	var shift := Vector2i.ZERO if index < 0 else offset(index)
	var regions: Array[Rect2i] = [area]
	if seam >= 0:
		shift = Vector2i.ZERO
		area = pair_bounds(seam)
		var pair := neighbors[seam]
		regions = [region(pair.x), region(pair.y), seam_area(seam), seams[seam].grow_individual(0, 1, 0, 0)]
	var layers := [terrain.get_node("Platforms"), terrain.get_node("Ground"), terrain.get_node("Walls")]
	for layer in layers:
		layer.clear()
	for p in cells:
		if not area.has_point(p):
			continue
		for rect in regions:
			if rect.has_point(p):
				layers[cells[p] - 1].set_cell(p - shift, 0, Vector2i.ZERO)
				break
	terrain.bounds = Rect2i((area.position - shift) * terrain.tile_size, area.size * terrain.tile_size)
	terrain.spawn_feet = HOME * terrain.tile_size
