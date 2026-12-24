class_name FloorPCG
extends RefCounted
## 只做整数网格拼接，不依赖场景树。库中第一项固定为起始模块。

const Port = preload("res://scripts/pcg/floor/connector.gd")
const Data = preload("res://scripts/pcg/floor/module_data.gd")
const Placed = preload("res://scripts/pcg/floor/placed_module.gd")
const Pattern = preload("res://scripts/pcg/floor/platform_pattern.gd")
const Routes = preload("res://scripts/pcg/floor/platform_routes.gd")
var routes := Routes.new()

var module_library: Array[Data] = []
var max_failures := 12
var slot_size: Vector2i
var stop_reason := ""
var consecutive_failures := 0
## 管理器根据角色参数写入保守的整格跳跃范围。
var max_rise := 2
var max_gap := 4
var max_climb_shift := 2

var _rng := RandomNumberGenerator.new()
var _allowed := {}
var _occupied := {}
var _records: Array[Placed] = []
## 队列元素的两个整数分别为放置记录下标和世界方向。
var _queue: Array[Vector2i] = []
## 按资源缓存能放入统一格位的朝向，每种朝向只计算一次接口。
var _orientations := {}
var _ledges := {}


## 以 seed 为随机种子、target_count 为数量上限，返回按放置顺序排列且已封口的记录。
@warning_ignore("shadowed_global_identifier")
func generate(seed: int, target_count: int) -> Array[Placed]:
	_records = []
	_queue.clear()
	_occupied.clear()
	_allowed = {}
	_orientations.clear()
	_ledges.clear()
	consecutive_failures = 0
	stop_reason = ""
	_rng.seed = seed
	routes = Routes.new()
	if target_count <= 0:
		stop_reason = "达到数量上限"
		return _records
	if not _prepare_library():
		stop_reason = "配置无效"
		return _records

	# 第一步：先固定轮廓，再把起始模块放在原点，将可扩张接口入队。
	_build_outline(target_count)
	_place(module_library[0], Vector2i.ZERO, 0)
	var cursor := 0
	while _records.size() < target_count and cursor < _queue.size() and consecutive_failures < max_failures:
		# 第二步：先进先出。另一方向已经完成的接缝不再参与抽取。
		var entry := _queue[cursor]
		cursor += 1
		var source := _records[entry.x]
		var side := entry.y
		if not source.open_connectors.has(side):
			continue
		var center := _next_center(source.grid_position, side)
		# 第三步：筛选相对接口和所有已放邻边，拒绝重叠、越界和孤立放置。
		var choices := _candidates(center, source, side)
		if choices.is_empty():
			consecutive_failures += 1
			continue
		# 第四步：先按模块权重抽取，再在它的合法朝向之间等概率抽取。
		var data := _pick_module(choices)
		var rotations: Array = choices[data]
		var angle: int = rotations[_rng.randi_range(0, rotations.size() - 1)]
		_place(data, center, angle)
		consecutive_failures = 0

	# 第五步：记录退出原因，便于区分自然耗尽和模块库无法继续拼接。
	if _records.size() >= target_count:
		stop_reason = "达到数量上限"
	elif consecutive_failures >= max_failures:
		stop_reason = "连续匹配失败"
	else:
		stop_reason = "待填队列耗尽"
	# 第六步：包括先前失败、超出轮廓以及尚未出队的所有边。
	_fixup()
	routes.compile(_records)
	return _records


## 检查库、建立旋转缓存，无参数。配置有效时返回真，否则报告错误并返回假。
func _prepare_library() -> bool:
	if module_library.is_empty() or module_library[0] == null or max_failures < 1:
		push_error("需要有效的起始模块，连续失败上限至少为 1")
		return false
	slot_size = module_library[0].size
	if slot_size.x < 2 or slot_size.y < 2 or slot_size.y % 2 != 0 or max_rise < 2:
		push_error("格位宽度至少两格，高度为正偶数，角色必须能跳上两格")
		return false
	var ids := {}
	for data in module_library:
		if data == null:
			push_error("模块库中有空项")
			return false
		var problem := data.validation_error()
		if not problem.is_empty() or ids.has(data.id):
			push_error("模块 %s 配置错误：%s" % [data.id, problem if problem else "编号重复"])
			return false
		ids[data.id] = true
		var variants := {}
		var instance := data.scene.instantiate()
		if not instance is Pattern:
			instance.free()
			push_error("模块根节点需要挂载平台图样脚本：" + data.id)
			return false
		var pattern := instance as Pattern
		_ledges[data] = {}
		for turn in range(1 if data.rotation_symmetric else 4):
			var angle := turn * 90
			if not (data.rotation_mask & (1 << turn)) or data.size_for(angle) != slot_size:
				continue
			var steps := pattern.rotated_ledges(data.size, angle)
			if not _valid_pattern(steps):
				continue
			variants[angle] = data.edges_for(angle)
			_ledges[data][angle] = steps
		pattern.free()
		if variants.is_empty():
			push_error("模块 %s 没有符合尺寸和跳跃范围的可用朝向" % data.id)
			return false
		_orientations[data] = variants
	if not _orientations[module_library[0]].has(0):
		push_error("起始模块必须支持零度放置")
		return false
	return true


## 输入局部落脚面 steps，返回是否每两行有一处可站立且可跳达下一层的平台。
func _valid_pattern(steps: Array[Rect2i]) -> bool:
	if steps.size() * 2 != slot_size.y:
		return false
	for i in range(steps.size()):
		var step := steps[i]
		if step.position.y != 2 * i + 1 or step.size.y != 1 or step.size.x < 2:
			return false
		if i > 0 and absi(step.get_center().x - steps[i - 1].get_center().x) > max_climb_shift:
			return false
	return true


## 根据数量 count 预建回环。小样本和非标准格位使用紧凑轮廓，无返回值。
func _build_outline(count: int) -> void:
	if count >= 12 and slot_size == Vector2i(4, 4) and max_gap >= 2 and max_climb_shift >= 2:
		_allowed = routes.outline(count, _rng.seed)
		return
	var height := maxi(1, roundi(sqrt(count / 3.0)))
	@warning_ignore("integer_division")
	var width := count / height
	for row in range(height):
		var length := width + 1 if row < count % height else width
		for column in range(length):
			var slot := Vector2i(column - (length >> 1), -row)
			_allowed[slot * slot_size] = true


## 接收格位 center 和方向 side，返回相邻模块的整数格坐标。
func _next_center(center: Vector2i, side: int) -> Vector2i:
	return center + Port.STEPS[side] * slot_size


## 输入目标格位 center、来源记录 source 和来源方向 side，返回模块到合法旋转角列表的映射。
func _candidates(center: Vector2i, source: Placed, side: int) -> Dictionary:
	var choices := {}
	if not _allowed.has(center) or _occupied.has(center):
		return choices
	if _occupied.get(source.grid_position) != source or source.edges[side] == Port.Type.WALL:
		return choices
	if _next_center(center, Port.opposite(side)) != source.grid_position:
		return choices
	for data in module_library:
		var valid: Array[int] = []
		for angle in _orientations[data]:
			var edges: Array[int] = _orientations[data][angle]
			if edges[Port.opposite(side)] != source.edges[side]:
				continue
			if _matches_neighbors(center, edges, _ledges[data][angle]):
				valid.append(angle)
		if not valid.is_empty():
			choices[data] = valid
	return choices


## 输入格位 center、接口 edges 和局部平台 steps，返回四邻接缝是否匹配且可移动。
func _matches_neighbors(center: Vector2i, edges: Array[int], steps: Array[Rect2i]) -> bool:
	for side in range(4):
		var neighbor: Placed = _occupied.get(_next_center(center, side))
		if neighbor == null:
			continue
		if neighbor.edges[Port.opposite(side)] != edges[side]:
			return false
		if edges[side] == Port.Type.WALL:
			continue
		if side == Port.Direction.N or side == Port.Direction.S:
			var up := side == Port.Direction.N
			var here := steps[0 if up else -1].get_center().x + center.x
			var there := neighbor.platforms[-1 if up else 0].get_center().x
			if absi(here - there) > max_climb_shift:
				return false
		else:
			for i in range(steps.size()):
				var a := steps[i]
				var b := neighbor.platforms[i]
				var gap := maxi(b.position.x - center.x - a.end.x, center.x + a.position.x - b.end.x)
				if gap > max_gap:
					return false
	return true


## 输入合法候选 choices，按库中固定顺序累计权重，返回抽中的模块资源。
func _pick_module(choices: Dictionary) -> Data:
	var weights := PackedFloat32Array()
	var candidates: Array[Data] = []
	for data in module_library:
		if choices.has(data):
			candidates.append(data)
			weights.append(data.weight)
	return candidates[_rng.rand_weighted(weights)]


## 将资源 data 按角度 angle 记入格位 center，双向消耗接缝并添加待填边，无返回值。
func _place(data: Data, center: Vector2i, angle: int) -> void:
	var item := Placed.new(data, center, angle, _orientations[data][angle])
	for rect: Rect2i in _ledges[data][angle]:
		item.platforms.append(Rect2i(center + rect.position, rect.size))
	var index := _records.size()
	_records.append(item)
	_occupied[center] = item
	for side in range(4):
		var adjacent := _next_center(center, side)
		var neighbor: Placed = _occupied.get(adjacent)
		if neighbor != null:
			item.open_connectors.erase(side)
			neighbor.open_connectors.erase(Port.opposite(side))
			if item.edges[side] == Port.Type.WALL:
				item.interior_walls.append(side)
		elif item.edges[side] != Port.Type.WALL and _allowed.has(adjacent):
			_queue.append(Vector2i(index, side))


## 将所有剩余接口转为封口记录，类型由对应方向的接口表保留，无参数、无返回值。
func _fixup() -> void:
	for item in _records:
		item.sealed_connectors.assign(item.open_connectors)
		item.open_connectors.clear()
