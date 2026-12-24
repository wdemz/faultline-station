extends RefCounted
## 局部修复事务。先对报告附近的格子做临时修改，复跑成功后才写入一条撤销记录。

const Check = preload("res://scripts/pcg/floor/route_check.gd")
const Edits = preload("res://scripts/pcg/floor/terrain_edits.gd")
const RANGE := 8
const LIMIT := 16
const MAX_STEPS := 3
const MAX_OPENING := 4

var original: Check
var before: Dictionary
var changes := {}
var _doc: Edits
var _groups: Array[Dictionary] = []
var _safe: Array[Vector2i] = []
var _handled := {}
var _rise: int
var _stride: int
var _clearance: int


## 输入当前文档 doc 和完整报告 report，试放局部修复，返回是否需要自动复跑。
func prepare(doc: Edits, report: Check) -> bool:
	if report.phase != Check.DONE or report.problems.is_empty():
		return false
	_doc = doc
	original = report
	before = doc.snapshot()
	var terrain = doc.terrain
	_rise = mini(2, terrain.generator.max_rise)
	_stride = mini(3, terrain.generator.max_climb_shift)
	_clearance = ceili(terrain.get_parent().get_node("Player").body_half_height() * 2.0 / doc.size)
	if _rise < 1 or _stride < 1:
		return false
	for i in report.visited:
		var span := report.spans[i]
		if not report.problems.has(span):
			for x in range(span.position.x, span.end.x):
				_safe.append(Vector2i(x, span.position.y))
	# 先处理墙脚。整片被墙隔开的区域只需要一个出口。
	for barrier in report.barriers:
		_open_wall(barrier)
	for surface: Rect2i in report.problems:
		if _handled.has(surface) or changes.size() >= LIMIT:
			continue
		if _doc.kind(surface.position) == Edits.PLATFORM and _clear_head(surface):
			continue
		if report.problems[surface] == Check.Issue.BLOCKED and not report.spans.has(surface):
			continue
		var group := _component(surface)
		var best := {}
		for target: Rect2i in group:
			var proposal := _steps(target)
			if not proposal.is_empty() and (best.is_empty() or proposal.size() < best.size()):
				best = proposal
			if best.size() == 1:
				break
		_add(group, best)
	return not changes.is_empty()


## 输入红标 surface，返回与它共用往返路线的红标集合。
func _component(surface: Rect2i) -> Dictionary:
	var targets := {surface: true}
	for other in original.connected_surfaces(surface):
		if original.problems.has(other):
			targets[other] = true
	return targets


## 输入待修改格 p，返回是否避开出生点、地图外壳以及已被其他修复占用的格子。
func _allowed(p: Vector2i) -> bool:
	var cell := Rect2i(p * _doc.size, Vector2i.ONE * _doc.size)
	var area: Rect2i = _doc.terrain.bounds
	var spawn: Vector2i = _doc.terrain.spawn_feet
	return not changes.has(p) and area.grow(-_doc.size).encloses(cell) and not cell.intersects(
		Rect2i(spawn - Vector2i(12, 36), Vector2i(24, 40)))


## 输入目标集合 targets 和格子补丁 patch，整组临时应用，不单独记入历史，无返回值。
func _add(targets: Dictionary, patch: Dictionary) -> void:
	if patch.is_empty() or targets.is_empty() or changes.size() + patch.size() > LIMIT:
		return
	for p in patch:
		if not _allowed(p):
			return
	for p in patch:
		_doc.paint(p, patch[p])
	changes.merge(patch)
	_handled.merge(targets)
	_groups.append({"targets": targets, "patch": patch})


## 输入检测到的封路墙 barrier，沿墙脚只打开容纳角色的通道，保留墙顶，无返回值。
func _open_wall(barrier: Rect2i) -> void:
	var row := barrier.end.y - 1
	var left := barrier.position.x
	var right := left
	while _doc.kind(Vector2i(left - 1, row)) >= Edits.GROUND:
		left -= 1
	while _doc.kind(Vector2i(right + 1, row)) >= Edits.GROUND:
		right += 1
	if right - left + 1 > MAX_OPENING:
		return
	var patch := {}
	var targets := {}
	for span: Rect2i in original.problems:
		if span.position.y == row + 1 and (span.end.x == left or span.position.x == right + 1):
			targets.merge(_component(span))
		elif barrier.has_point(span.position):
			targets[span] = true
	for x in range(left, right + 1):
		# 只移除手绘的封路部分，不能沿着岩体继续挖掘。
		for dy in range(_clearance + 1):
			var p := Vector2i(x, row - dy)
			if _doc.kind(p) >= Edits.GROUND:
				if not _doc.edits.has(p):
					return
				patch[p] = Edits.ERASE
	_add(targets, patch)


## 输入有单向踏板的红标 surface，只清走贴住头顶的手绘实体，返回是否属于净空问题。
func _clear_head(surface: Rect2i) -> bool:
	var patch := {}
	for h in range(1, _clearance + 1):
		var p := surface.position + Vector2i.UP * h
		if _doc.kind(p) >= Edits.GROUND:
			if not _doc.edits.has(p):
				return true
			patch[p] = Edits.ERASE
	if patch.is_empty():
		return false
	_add({surface: true}, patch)
	return true


## 输入红标 target，从附近能返回起点的落脚面中挑选需新增格数最少、距离最短的方案。
func _steps(target: Rect2i) -> Dictionary:
	if original.problems[target] == Check.Issue.JUMP:
		var lowered := _lower_under_roof(target)
		if not lowered.is_empty():
			return lowered
	var best := {}
	var score := INF
	for safe in _safe:
		var x := clampi(safe.x, target.position.x, target.end.x - 1)
		var at := Vector2i(x, target.position.y)
		var delta := (safe - at).abs()
		if maxi(delta.x, delta.y) > RANGE:
			continue
		var length := maxi(2, maxi(ceili(float(delta.y) / _rise), ceili(float(delta.x) / _stride)))
		if length > MAX_STEPS + 1:
			continue
		var cost := length * 100.0 + delta.length()
		if cost >= score:
			continue
		var patch := _bridge(at, safe, length)
		if not patch.is_empty():
			best = patch
			score = cost
	return best


## 输入红标 target。贴顶且没有越过落点的净空时，只平移短小的手绘踏板，返回平移方案。
func _lower_under_roof(target: Rect2i) -> Dictionary:
	if target.size.x > 4:
		return {}
	var patch := {}
	for x in range(target.position.x, target.end.x):
		var p := Vector2i(x, target.position.y)
		if _doc.edits.get(p) != Edits.PLATFORM or _doc.kind(p + Vector2i.UP * (_clearance + 1)) < Edits.GROUND:
			return {}
		patch[p] = Edits.ERASE
	for drop in range(1, _rise + 1):
		var shift := Vector2i.DOWN * drop
		for p in patch:
			if not _allowed(p + shift) or _doc.kind(p + shift) != Edits.ERASE:
				return {}
		for safe in _safe:
			var dy := safe.y - target.position.y - drop
			var dx := absi(safe.x - clampi(safe.x, target.position.x, target.end.x - 1))
			if dy >= 1 and dy <= _rise and dx <= _stride:
				for p in patch.keys():
					patch[p + shift] = Edits.PLATFORM
				return patch
	return {}


## 输入相邻两级踏板 low 和 high，检查上跳时是否会被井壁或岩台截住，返回有无净空。
func _open_arc(low: Vector2i, high: Vector2i) -> bool:
	for x in range(mini(low.x, high.x), maxi(low.x, high.x) + 1):
		for h in range(1, _clearance + 1):
			if _doc.kind(Vector2i(x, high.y - h)) >= Edits.GROUND:
				return false
	return true


## 输入两个落点 a、b 和分段数 length，优先沿两点之间的空隙增补单向踏板，返回补丁或空字典。
func _bridge(a: Vector2i, b: Vector2i, length: int) -> Dictionary:
	var low := a if a.y >= b.y else b
	var high := b if low == a else a
	var previous := low
	var patch := {}
	for i in range(1, length):
		var point := Vector2i(Vector2(low).lerp(high, float(i) / length).round())
		var found := false
		for shift in [0, -1, 1, -2, 2]:
			var p := point + Vector2i(shift, 0)
			if p.x < mini(a.x, b.x) or p.x > maxi(a.x, b.x):
				continue
			if absi(previous.x - p.x) > _stride or absi(p.x - high.x) > (length - i) * _stride:
				continue
			if not _allowed(p) or _doc.kind(p) != Edits.ERASE or patch.has(p):
				continue
			if not _open_arc(previous, p):
				continue
			patch[p] = Edits.PLATFORM
			previous = p
			found = true
			break
		if not found:
			return {}
	return patch if _open_arc(previous, high) else {}


## 输入临时修改的格子 patch，只恢复这些位置的原始画笔状态，无返回值。
func _revert(patch: Dictionary) -> void:
	for p in patch.keys():
		_doc.paint(p, before.tiles.get(p, Edits.RESTORE))
		changes.erase(p)


## 中止复测，撤回全部未提交的临时格子，保持撤销和重做栈不变，无参数、无返回值。
func cancel() -> void:
	_revert(changes)
	_groups.clear()


## 输入复测结果 report，撤回无效的局部修改。返回真时需要再复跑一次，返回假时已提交或回退。
func verify(report: Check) -> bool:
	if not report.returned:
		cancel()
		return false
	var retry := false
	for group in _groups.duplicate():
		var failed := false
		for issue: Rect2i in report.problems:
			for target: Rect2i in group.targets:
				if issue.intersects(target):
					failed = true
			for p in group.patch:
				if issue.has_point(p):
					failed = true
		if failed:
			_revert(group.patch)
			_groups.erase(group)
			retry = true
	if changes.is_empty():
		return false
	if retry:
		return true
	# 新增红标或问题数未减少时整批撤回，避免用其他地形的损坏换取局部通行。
	for issue: Rect2i in report.problems:
		var known := false
		for old: Rect2i in original.problems:
			if old.encloses(issue) and original.problems[old] == report.problems[issue]:
				known = true
				break
		if not known:
			cancel()
			return false
	if report.problems.size() >= original.problems.size():
		cancel()
	else:
		_doc.remember(before)
	return false
