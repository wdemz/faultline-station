extends RefCounted
## 只在实验区运行。逐段试跳建立有向图，再从真实出生点连续跑过可往返的落脚面。

const Edits = preload("res://scripts/pcg/floor/terrain_edits.gd")
const Manager = preload("res://scripts/pcg/floor/floor_pcg_manager.gd")
enum Issue { JUMP, BLOCKED, TRAPPED }
enum Move { LEAP, FALL, DROP }
const LABELS := ["跳不上去", "走不通", "回不来"]
const PROBE := 0
const TOUR := 1
const DONE := 2

var phase := PROBE
var spans: Array[Rect2i] = []
var problems := {}
var barriers: Array[Rect2i] = []
var counts := [0, 0, 0]
var trail := PackedVector2Array()
var visited := {}
## 仅完整走完计划并回到出生点时为真，供修复复测判断是否可提交。
var returned := false
var status := ""
var feet := Vector2.ZERO
var goal := Vector2.ZERO
var _lab: Node2D
var _player: CharacterBody2D
var _doc: Edits
var _unit: int
var _half: Vector2
var _spawn: Vector2
var _speed: float
var _gravity: float
var _jump: float
var _terminal: float
var _dt: float
var _mask: int
var _home := -1
var _links: Array[Dictionary] = []
var _back: Array[Dictionary] = []
var _pairs: Array[Vector2i] = []
var _cursor := 0
var _delay := 2
var _route: Array[int] = []
var _edge := 0
var _motion_tick := -1
var _restored := false
var _tour_steps := 10
var _probe_budget := 5000


## 输入实验场景 lab 与当前编辑文档 doc，接管实验角色，等待图层碰撞同步，无返回值。
func begin(lab: Node2D, doc: Edits) -> void:
	_lab = lab
	_doc = doc
	_player = lab.get_node("Player")
	_unit = doc.size
	_half = _player.get_node("CollisionShape2D").shape.size * 0.5
	_spawn = doc.terrain.spawn_feet
	_speed = _player.tuning.speed
	_gravity = _player.tuning.gravity
	_jump = absf(_player.tuning.jump_force)
	_terminal = _player.tuning.max_fall_speed
	_dt = 1.0 / Engine.physics_ticks_per_second
	_mask = _player.collision_mask
	_lab.process_mode = Node.PROCESS_MODE_ALWAYS
	_lab.set_physics_process(false)
	_player.set_physics_process(false)
	for layer in doc.terrain.get_children():
		if layer is TileMapLayer:
			layer.update_internals()
	status = "正在同步地形碰撞"


## 结束或取消时释放角色控制权，恢复手动试玩状态，无参数、无返回值。
func release() -> void:
	if _restored:
		return
	_restored = true
	_lab.process_mode = Node.PROCESS_MODE_DISABLED
	_player.collision_mask = _mask
	_player.set_physics_process(true)
	_lab.set_physics_process(true)
	_lab.reset_player()
	phase = DONE


## 每个物理帧分批执行碰撞试验或多步连续跑图，不更改全局时间，无参数、无返回值。
func advance() -> void:
	if _delay > 0:
		_delay -= 1
		return
	if phase == PROBE:
		if spans.is_empty():
			_scan()
			if _home < 0:
				_mark(Rect2i(Vector2i((_spawn / _unit).floor()), Vector2i.ONE), Issue.BLOCKED)
				status = "出生点没有安全落脚面"
				release()
				return
		var limit := Time.get_ticks_usec() + _probe_budget
		while _cursor < _pairs.size():
			var pair := _pairs[_cursor]
			_probe(pair.x, pair.y)
			_cursor += 1
			if Time.get_ticks_usec() >= limit:
				break
		status = "试跳与下穿   %d / %d" % [_cursor, _pairs.size()]
		if _cursor == _pairs.size():
			_plan()
	elif phase == TOUR:
		for tick in range(_tour_steps):
			_run_step()
			if phase == DONE:
				break


## 输入格子 cell，返回它是否位于当前测试的可玩范围。
func _inside_map(_cell: Vector2i) -> bool:
	return true


## 输入落脚面序号 i 和 j，返回是否需要尝试两者之间的物理移动。
func _candidate(i: int, j: int) -> bool:
	return i != j


## 扫描实际格子及头顶净空，把等高且能平走相通的连续格合为一个落脚面，无参数、无返回值。
func _scan() -> void:
	var bounds: Rect2i = _doc.terrain.bounds
	var start := bounds.position / _unit
	var end := bounds.end / _unit
	var clearance := ceili(2.0 * _half.y / _unit)
	for y in range(start.y + 1, end.y):
		var left := start.x
		for x in range(start.x, end.x + 1):
			var cell := Vector2i(x, y)
			var free := x < end.x and _doc.kind(cell) != Edits.ERASE and _inside_map(cell)
			if free:
				for h in range(1, clearance + 1):
					if _doc.kind(cell + Vector2i.UP * h) >= Edits.GROUND:
						free = false
						break
			if not free and _doc.kind(cell) == Edits.PLATFORM:
				_mark(Rect2i(cell, Vector2i.ONE), Issue.BLOCKED)
			if free:
				continue
			if x > left:
				var surface := Rect2i(left, y, x - left, 1)
				if surface.has_point(Vector2i((_spawn / _unit).floor())):
					_home = spans.size()
				spans.append(surface)
				_links.append({})
				_back.append({})
			left = x + 1
	# 只排除理论上不可能够到的组合，其余交给角色本体测试，包含跨多层的下落。
	for i in range(spans.size()):
		for j in range(spans.size()):
			if not _candidate(i, j):
				continue
			var a := spans[i]
			var b := spans[j]
			var dy := (b.position.y - a.position.y) * _unit
			var discriminant := _jump * _jump + 2.0 * _gravity * dy
			if discriminant < 0:
				continue
			var gap := maxi(a.position.x - b.end.x, b.position.x - a.end.x) * _unit
			var duration := (_jump + sqrt(discriminant)) / _gravity + maxf(0.0, dy / _terminal)
			if gap <= _speed * duration + _half.x:
				_pairs.append(Vector2i(i, j))


## 输入实际水平目标 x、是否起跳 leap 和是否穿过单向平台 down，执行一次原生物理步，无返回值。
func _step(x: float, leap: bool, down: bool) -> void:
	var dx := x - _player.position.x
	_player.set_collision_mask_value(Manager.PLATFORM_LAYER, not down)
	_player.velocity.x = clampf(dx / _dt, -_speed, _speed)
	_player.velocity.y = minf(_terminal, _player.velocity.y + _gravity * _dt)
	if leap and _player.is_on_floor():
		_player._apply_jump()
	_player.move_and_slide()
	feet = _player.position + Vector2.DOWN * _half.y


## 输入预备脚底位置 pos，重置独立试验并重新取得真实地面接触，返回是否站稳。
func _stand(pos: Vector2) -> bool:
	_player.position = pos - Vector2.DOWN * (_half.y + 0.1)
	_player.velocity = Vector2.ZERO
	_step(pos.x, false, false)
	return _player.is_on_floor() and absf(feet.y - pos.y) < 1.0


## 输入落脚面 s，返回角色当前是否已在该面稳定着陆。
func _on(s: Rect2i) -> bool:
	return _player.is_on_floor() and absf(feet.y - s.position.y * _unit) < 1.0 and feet.x >= s.position.x * _unit and feet.x < s.end.x * _unit


## 输入飞行方案 plan、目标 b 与帧号 tick，返回落地成功、仍在飞行或失败的状态值。
func _fly(plan: Vector3, b: Rect2i, tick: int) -> int:
	var dy := b.position.y * _unit - feet.y
	var descending := _player.velocity.y >= 0 and tick > 0
	var ignore := (tick > 0 or plan.z == Move.DROP) and not (descending and dy < _unit * 0.8)
	_step(plan.y, tick == 0 and plan.z == Move.LEAP, ignore)
	if _on(b):
		return 1
	if tick > 120 or (descending and feet.y > b.position.y * _unit + 2):
		return -1
	if tick > 3 and _player.is_on_floor() and plan.z == Move.LEAP:
		return -1
	if tick > 6 and _player.is_on_floor() and absf(_player.velocity.x) < 0.1:
		return -1
	return 0


## 从落脚面 i 向 j 测试近端、居中及边缘起跳，只有真实着陆才记录有向边，无返回值。
func _probe(i: int, j: int) -> void:
	var a := spans[i]
	var b := spans[j]
	var ax := (a.position.x + 0.5 * a.size.x) * _unit
	var bx := (b.position.x + 0.5 * b.size.x) * _unit
	var margin := minf(_unit * 0.5, _half.x + 3)
	var target := clampf(ax, b.position.x * _unit + margin, b.end.x * _unit - margin)
	var launch := clampf(target, a.position.x * _unit + margin, a.end.x * _unit - margin)
	var starts := [launch, ax, clampf(bx, a.position.x * _unit + 1, a.end.x * _unit - 1)]
	var lower := b.position.y > a.position.y
	if lower:
		# 同一台地可能由实体与单向格共同组成，补测可下穿的部分。
		for x in range(a.position.x, a.end.x):
			if _doc.kind(Vector2i(x, a.position.y)) == Edits.PLATFORM:
				starts.append((x + 0.5) * _unit)
	var tested := {}
	for from_x: float in starts:
		if tested.has(from_x):
			continue
		tested[from_x] = true
		var moves := [Move.LEAP]
		if lower:
			moves.push_front(Move.DROP if _doc.kind(Vector2i(floori(from_x / _unit), a.position.y)) == Edits.PLATFORM else Move.FALL)
		for mode in moves:
			if not _stand(Vector2(from_x, a.position.y * _unit)):
				continue
			var plan := Vector3(from_x, target, mode)
			for tick in range(123):
				var result := _fly(plan, b, tick)
				if result > 0:
					_links[i][j] = plan
					_back[j][i] = true
					return
				if result < 0:
					break


## 输入有向图 graph 和起点 origin，返回各可达节点的前驱表。
func _search(graph: Array[Dictionary], origin: int) -> Dictionary:
	var parents := {origin: -1}
	var pending: Array[int] = [origin]
	var index := 0
	while index < pending.size():
		var here := pending[index]
		index += 1
		for other in graph[here]:
			if not parents.has(other):
				parents[other] = here
				pending.append(other)
	return parents


## 输入问题矩形 rect 和类别 reason，记录红色标记并统计，无返回值。
func _mark(rect: Rect2i, reason: int) -> void:
	if not problems.has(rect):
		problems[rect] = reason
		counts[reason] += 1


## 输入落脚面 surface，返回本次试跳中与其相互连通的落脚面，便于一处修复连带解决多个红标。
func connected_surfaces(surface: Rect2i) -> Array[Rect2i]:
	var index := spans.find(surface)
	var result: Array[Rect2i] = []
	if index < 0:
		return result
	var back := _search(_back, index)
	for i in _search(_links, index):
		if back.has(i):
			result.append(spans[i])
	return result


## 输入不可达目标 b 和去程可达集合 reachable，区分高差、断口及墙体阻隔，返回问题类别。
func _reason(b: Rect2i, reachable: Dictionary) -> int:
	var best := INF
	var reason := Issue.BLOCKED
	for i in reachable:
		var a := spans[i]
		var gap := maxi(0, maxi(b.position.x - a.end.x, a.position.x - b.end.x))
		var rise := a.position.y - b.position.y
		var distance := float(gap * gap + rise * rise)
		if distance >= best:
			continue
		best = distance
		reason = Issue.JUMP if rise > 0 or gap * _unit > 2 * _speed * _jump / _gravity else Issue.BLOCKED
		var left := mini(a.end.x, b.end.x)
		for x in range(left, left + gap):
			if _doc.kind(Vector2i(x, a.position.y - 1)) >= Edits.GROUND:
				reason = Issue.BLOCKED
				break
	return reason


## 在同层相邻台地间寻找手绘的封路墙。即使能从其他环路绕行，也标出直接受阻的位置，无参数、无返回值。
func _walls() -> void:
	var height := floori(_jump * _jump / (2.0 * _gravity * _unit)) + 1
	for i in range(1, spans.size()):
		var left := spans[i - 1]
		var right := spans[i]
		if (right.position.x - left.end.x) * _unit > 2.0 * _speed * _jump / _gravity:
			continue
		if left.position.y != right.position.y or _links[i - 1].has(i) or _links[i].has(i - 1):
			continue
		for x in range(left.end.x, right.position.x):
			var solid := true
			var changed := false
			for dy in range(1, height + 1):
				var cell := Vector2i(x, left.position.y - dy)
				solid = solid and _doc.kind(cell) >= Edits.GROUND
				changed = changed or _doc.edits.has(cell)
			if solid and changed:
				var foot := Rect2i(x, left.position.y - 1, 1, 1)
				barriers.append(Rect2i(x, left.position.y - height, 1, height))
				if problems.get(left, -1) != Issue.BLOCKED and problems.get(right, -1) != Issue.BLOCKED:
					_mark(foot, Issue.BLOCKED)
				break


## 计算从出生点出发及可回出生点的集合，再按最短路串联所有可往返落脚面，无参数、无返回值。
func _plan() -> void:
	var forward := _search(_links, _home)
	var reverse := _search(_back, _home)
	var remaining := {}
	for i in range(spans.size()):
		if not forward.has(i):
			_mark(spans[i], _reason(spans[i], forward))
		elif not reverse.has(i):
			_mark(spans[i], Issue.TRAPPED)
		elif i != _home:
			remaining[i] = true
	_walls()
	_route.append(_home)
	while not remaining.is_empty() or _route[-1] != _home:
		var parents := _search(_links, _route[-1])
		var next := _home
		for index in parents:
			if remaining.has(index):
				next = index
				break
		remaining.erase(next)
		var segment: Array[int] = []
		while next != _route[-1]:
			segment.push_front(next)
			next = parents[next]
		_route.append_array(segment)
	if not _stand(_spawn):
		_mark(spans[_home], Issue.BLOCKED)
		status = "出生点被挡住"
		release()
		return
	trail.append(feet)
	visited[_home] = true
	phase = TOUR


## 输入本段是否成功 ok、失败位置 target 和原因 reason，完成单图测试，无返回值。
func _end_leg(ok: bool, target: Rect2i, reason: int) -> void:
	returned = ok
	if not ok:
		_mark(target, reason)
		status = "实跑在红标处中断"
	else:
		status = "往返通过  %d 处落脚面" % visited.size() if problems.is_empty() else "跑图完成"
	release()


## 在连续实跑中执行一步，起步后全程不重设角色位置，最终走回出生点。无参数、无返回值。
func _run_step() -> void:
	status = "角色实跑   %d / %d 段" % [_edge, _route.size() - 1]
	if _edge + 1 >= _route.size():
		goal = _spawn
		_step(_spawn.x, false, false)
		_motion_tick += 1
		if feet.distance_to(_spawn) < 1.0 or _motion_tick > 500:
			_end_leg(_on(spans[_route[-1]]) and feet.distance_to(_spawn) < 1.0, spans[_route[-1]], Issue.TRAPPED)
		return
	var i := _route[_edge]
	var j := _route[_edge + 1]
	var plan: Vector3 = _links[i][j]
	var target := spans[j]
	goal = Vector2(plan.y, target.position.y * _unit)
	var result := 0
	if _motion_tick < 0:
		_step(plan.x, false, false)
		if not _on(spans[i]) or _player.velocity.x == 0 and absf(feet.x - plan.x) > 0.5:
			result = -1
		elif absf(feet.x - plan.x) <= 0.5:
			_motion_tick = 0
	else:
		result = _fly(plan, target, _motion_tick)
		_motion_tick += 1
	if feet.distance_to(trail[-1]) > 6:
		trail.append(feet)
	if result == 1:
		visited[j] = true
		_edge += 1
		_motion_tick = -1
	elif result < 0:
		_end_leg(false, target, Issue.JUMP if target.position.y < spans[i].position.y else Issue.BLOCKED)
