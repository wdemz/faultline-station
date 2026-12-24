extends "res://scripts/pcg/floor/route_check.gd"
## 从每对相邻图的出生点连续跑到另一图的出生点。两向独立测试，禁止借第三张图绕过接缝。

const Assembly = preload("res://scripts/pcg/floor/map_assembly.gd")
const FORWARD := 1
const BACKWARD := 2
const BOTH := 3
var world: Assembly
var passed: Array[int] = []
var inaccessible := {}
var surfaces := {}
var active_seam := -1
var completed := 0
var _regions: Array[Rect2i] = []
var _channels: Array[Rect2i] = []
var _owners: Array[int] = []
var _homes: Array[int] = []
var _direction := FORWARD
var _routes: Array = []
var _deferred_pairs: Array[Vector2i] = []


## 输入临时场景 lab 和当前拼图 source，以和试玩相同的碰撞、角色及物理步长启动测试，无返回值。
func start(lab: Node2D, source: Assembly) -> void:
	world = source
	var terrain := lab.get_node("Terrain")
	world.install(terrain)
	var doc := Edits.new()
	doc.bind(terrain, terrain.tile_size, "")
	for i in range(9):
		_regions.append(world.region(i))
	for i in range(world.seams.size()):
		_channels.append(world.seam_area(i))
	passed.resize(world.seams.size())
	_tour_steps = 64
	_probe_budget = 8500
	begin(lab, doc)


## 输入格子 cell，排除外壳顶部和桥顶的不可玩空间，返回是否属于地图内部或有效接缝。
func _inside_map(cell: Vector2i) -> bool:
	for seam in _channels:
		if seam.has_point(cell):
			return true
	for area in _regions:
		if area.has_point(cell):
			return cell.y > area.position.y and cell.x > area.position.x and cell.x < area.end.x - 1
	return false


## 输入落脚面索引 index，返回所属图块和接缝的位集合，跨桥长台可属于两个图块。
func _owner(index: int) -> int:
	var mask := 0
	for i in range(9):
		if _regions[i].intersects(spans[index]):
			mask |= 1 << i
	for i in range(_channels.size()):
		if _channels[i].intersects(spans[index]):
			mask |= 1 << (9 + i)
	return mask


## 输入起止落脚面 i、j，返回是否允许在同一图块或同一接缝内试跳。
func _candidate(i: int, j: int) -> bool:
	if _owners.is_empty():
		for index in range(spans.size()):
			_owners.append(_owner(index))
	return i != j and (_owners[i] & _owners[j]) != 0


## 先试相邻踏板，长距离下落和远跳仅在局部路径缺失时补测，无参数、无返回值。
func _scan() -> void:
	super._scan()
	var near: Array[Vector2i] = []
	for pair in _pairs:
		var a := spans[pair.x]
		var b := spans[pair.y]
		var gap := maxi(a.position.x - b.end.x, b.position.x - a.end.x)
		if b.position.y - a.position.y <= 2 and gap <= 3:
			near.append(pair)
		else:
			_deferred_pairs.append(pair)
	_pairs = near


## 输入图块编号 index，返回该图出生点所在的落脚面序号，缺失则返回负一。
func _entry(index: int) -> int:
	var home := Assembly.offset(index) + Assembly.HOME
	for i in range(spans.size()):
		if spans[i].has_point(home):
			return i
	return -1


## 输入起点源序号 source、有向图 graph 和允许范围 mask，返回本范围内可达的落脚面编号集合。
func _local_search(source: int, graph: Array[Dictionary], mask: int) -> Dictionary:
	var seen := {source: true}
	var pending := [source]
	while not pending.is_empty():
		var here: int = pending.pop_back()
		for next in graph[here]:
			if (_owners[next] & mask) != 0 and not seen.has(next):
				seen[next] = true
				pending.append(next)
	return seen


## 输入图块 index 与桥口格 cell，沿该图内部检查出生点和桥口之间能否往返，返回判断结果。
func connected_mouth(index: int, cell: Vector2i) -> bool:
	var home := _homes[index]
	if home < 0:
		return false
	var goal_index := -1
	for i in range(spans.size()):
		if spans[i].has_point(cell):
			goal_index = i
			break
	if goal_index < 0:
		return false
	for graph in [_links, _back]:
		if not _local_search(home, graph, 1 << index).has(goal_index):
			return false
	return true


## 输入接缝编号 index 及方向 direction，在两张相邻图内搜索一条有向路径，返回落脚面序号数组。
func _path(index: int, direction: int) -> Array[int]:
	var pair := world.neighbors[index]
	var from := _homes[pair.x if direction == FORWARD else pair.y]
	var to := _homes[pair.y if direction == FORWARD else pair.x]
	var result: Array[int] = []
	if from < 0 or to < 0:
		return result
	var allowed := (1 << pair.x) | (1 << pair.y) | (1 << (9 + index))
	var parents := {from: -1}
	var pending := [from]
	var cursor := 0
	while cursor < pending.size() and not parents.has(to):
		var here: int = pending[cursor]
		cursor += 1
		for next in _links[here]:
			if (_owners[next] & allowed) == 0 or parents.has(next):
				continue
			parents[next] = here
			pending.append(next)
	if parents.has(to):
		while to != -1:
			result.push_front(to)
			to = parents[to]
	return result


## 根据全图落脚面双向可达性标出孤立区域，另行规划各接缝的两条独立实跑路径，无参数、无返回值。
func _plan() -> void:
	var forward := _search(_links, _home)
	var reverse := _search(_back, _home)
	if _homes.is_empty():
		for i in range(9):
			_homes.append(_entry(i))
	if not _deferred_pairs.is_empty():
		# 只对方向缺失的接缝及未连通的落脚面补测。已连通的两点无需再试跨层直落。
		var missing := 0
		for i in range(world.neighbors.size()):
			if _path(i, FORWARD).is_empty() or _path(i, BACKWARD).is_empty():
				var pair := world.neighbors[i]
				missing |= (1 << pair.x) | (1 << pair.y) | (1 << (9 + i))
		var known := {}
		for pair in _deferred_pairs:
			var common := _owners[pair.x] & _owners[pair.y]
			if (common & missing) == 0 and forward.has(pair.y) and reverse.has(pair.x):
				continue
			# 同一图块内已有多步路线时，跨层直落不会增加连通性。
			var mask := common & -common
			var key := Vector2i(pair.x, mask)
			if not known.has(key):
				known[key] = _local_search(pair.x, _links, mask)
			if not known[key].has(pair.y):
				_pairs.append(pair)
		_deferred_pairs.clear()
		if _cursor < _pairs.size():
			return
	for i in range(spans.size()):
		if not forward.has(i) or not reverse.has(i):
			surfaces[spans[i]] = Issue.TRAPPED if forward.has(i) else Issue.BLOCKED
	surfaces.merge(problems)
	problems.clear()
	counts = [0, 0, 0]
	for i in range(world.seams.size()):
		for direction in [FORWARD, BACKWARD]:
			_routes.append(_path(i, direction))
	phase = TOUR
	_next_leg()


## 仅在两段独立试验之间重置角色，路径内沿用单图的真实走、跳、下穿逻辑，无参数、无返回值。
func _next_leg() -> void:
	while completed < _routes.size():
		active_seam = completed >> 1
		_direction = FORWARD if completed % 2 == 0 else BACKWARD
		_route = _routes[completed]
		var pair := world.neighbors[active_seam]
		var start := pair.x if _direction == FORWARD else pair.y
		var end := pair.y if _direction == FORWARD else pair.x
		var origin := Vector2((Assembly.offset(start) + Assembly.HOME) * _unit)
		_spawn = Vector2((Assembly.offset(end) + Assembly.HOME) * _unit)
		if not _route.is_empty() and _stand(origin):
			_edge = 0
			_motion_tick = -1
			trail = PackedVector2Array([feet])
			return
		completed += 1
	_summarize()


## 输入本次实跑结果 ok、落脚面 _target 和原因 _reason，记录方向并启动下一段，无返回值。
func _end_leg(ok: bool, _target: Rect2i, _reason: int) -> void:
	if ok:
		passed[active_seam] |= _direction
	completed += 1
	_next_leg()


## 分批驱动单图的物理测试，并将实跑进度换成接缝方向数，无参数、无返回值。
func advance() -> void:
	super.advance()
	if phase == TOUR:
		status = "跨图实跑  %d / %d   ·   %s" % [completed + 1, _routes.size(), describe(active_seam, _direction)]


## 输入接缝编号 index 和方向 direction，返回对应方位和移动方向的文字。
func describe(index: int, direction: int) -> String:
	var names := ["左上", "上方", "右上", "左侧", "中心", "右侧", "左下", "下方", "右下"]
	var pair := world.neighbors[index]
	if direction == BACKWARD:
		pair = Vector2i(pair.y, pair.x)
	return names[pair.x] + (" ↔ " if direction == BOTH else " → ") + names[pair.y]


## 根据实跑成功的方向，从中心正向或反向搜索，输入 reverse 表示是否反向，返回可达图块集合。
func _reachable(reverse: bool) -> Dictionary:
	var links: Array[Dictionary] = []
	for i in range(9):
		links.append({})
	for i in range(passed.size()):
		var pair := world.neighbors[i]
		if (passed[i] & (BACKWARD if reverse else FORWARD)) != 0:
			links[pair.x][pair.y] = true
		if (passed[i] & (FORWARD if reverse else BACKWARD)) != 0:
			links[pair.y][pair.x] = true
	return _search(links, Assembly.CENTER)


## 标出双向阻断、单向受阻以及无法与中心往返的图块，无参数、无返回值。
func _summarize() -> void:
	active_seam = -1
	for i in range(passed.size()):
		if passed[i] != BOTH:
			_mark(world.seams[i], Issue.BLOCKED if passed[i] == 0 else Issue.TRAPPED)
	var forward := _reachable(false)
	var reverse := _reachable(true)
	for i in range(9):
		if not forward.has(i) or not reverse.has(i):
			inaccessible[i] = Issue.TRAPPED if forward.has(i) else Issue.BLOCKED
	status = "接缝往返 %d/12   ·   双向阻断 %d   单向 %d   ·   中心往返 %d/9" % [
		12 - problems.size(), counts[Issue.BLOCKED], counts[Issue.TRAPPED], 9 - inaccessible.size()]
	returned = inaccessible.is_empty()
	release()
