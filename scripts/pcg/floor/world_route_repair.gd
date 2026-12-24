extends RefCounted
## 每条接缝单独试修，整批只记一次历史。保留能增加通行方向且不牺牲原有通路的部分。

const Check = preload("res://scripts/pcg/floor/world_route_check.gd")
const Edits = preload("res://scripts/pcg/floor/terrain_edits.gd")
const Assembly = preload("res://scripts/pcg/floor/map_assembly.gd")
const MAX_PER_SEAM := 12
var original: Check
var changes := {}
var _world: Assembly
var _before: Dictionary
var _groups := {}


## 输入刚完成的跨图报告 report，按失败接缝准备局部补丁，返回是否需要复测。
func prepare(report: Check) -> bool:
	if report.completed != 24 or report.problems.is_empty():
		return false
	original = report
	_world = report.world
	_before = _world.snapshot()
	for i in range(_world.seams.size()):
		if report.passed[i] == Check.BOTH:
			continue
		var pair := _world.neighbors[i]
		var patch := _shaft(i) if pair.y - pair.x == 3 else _bridge(i)
		if patch.is_empty() or patch.size() > MAX_PER_SEAM:
			continue
		var area := _world.repair_area(i)
		var safe := true
		for p in patch:
			if not area.has_point(p):
				safe = false
		if safe:
			_groups[i] = patch
	if _groups.is_empty():
		return false
	_apply()
	return true


## 输入接缝序号 index，返回只修桥面和受阻一侧入口的修改表，桥顶与图内其他通路保持原样。
func _bridge(index: int) -> Dictionary:
	var seam := _world.seams[index]
	var pair := _world.neighbors[index]
	var y := seam.end.y - 1
	var patch := {}
	var left := seam.position.x
	var right := seam.end.x - 1
	var start := left if original.connected_mouth(pair.x, Vector2i(left - 1, y)) else left - 5
	var end := right if original.connected_mouth(pair.y, Vector2i(right + 1, y)) else right + 5
	for x in range(start, end + 1):
		var floor_cell := Vector2i(x, y)
		var inside := x >= left and x <= right
		var blocked := false
		for h in range(1, 3):
			var head := floor_cell + Vector2i.UP * h
			if _world.cells.get(head, 0) >= Edits.GROUND:
				patch[head] = Edits.ERASE
				blocked = true
		if not _world.cells.has(floor_cell):
			if inside:
				patch[floor_cell] = Edits.GROUND
			elif blocked or x in [left - 4, right + 4]:
				patch[floor_cell] = Edits.PLATFORM
	return patch


## 输入竖井序号 index，返回井内及下端四格内的清障、补踏板方案。保留已有的偏移踏板。
func _shaft(index: int) -> Dictionary:
	var seam := _world.seams[index]
	var area := _world.repair_area(index)
	var patch := {}
	for y in range(area.position.y, area.end.y):
		var tread := (y - seam.position.y) % 2 == 0 if y < seam.end.y else (y - seam.end.y + 1) % 2 == 0
		if y == seam.end.y - 1:
			tread = true
		var supported := false
		for x in range(area.position.x, area.end.x):
			var p := Vector2i(x, y)
			var kind: int = _world.cells.get(p, Edits.ERASE)
			if kind == Edits.PLATFORM:
				supported = true
			elif kind >= Edits.GROUND:
				patch[p] = Edits.ERASE
		if tread and not supported:
			patch[Vector2i(area.position.x, y)] = Edits.PLATFORM
	return patch


## 从修复前快照重新应用通过筛选的组，同步界面金色格子，无参数、无返回值。
func _apply() -> void:
	changes.clear()
	for i in _groups:
		changes.merge(_groups[i])
	_world.apply_patches(_before.patches, _groups)


## 丢弃试修改动，保持已有历史及重做栈，无参数、无返回值。
func cancel() -> void:
	_groups.clear()
	_apply()


## 输入复测报告 report，剔除无改善组并拒绝损失旧通路的方案，返回是否还要复测。
func verify(report: Check) -> bool:
	if report.completed != 24:
		cancel()
		return false
	var retry := false
	for i in _groups.keys():
		if (report.passed[i] & original.passed[i]) != original.passed[i] or report.passed[i] == original.passed[i]:
			_groups.erase(i)
			retry = true
	if retry:
		_apply()
		return not _groups.is_empty()
	for i in range(report.passed.size()):
		if (report.passed[i] & original.passed[i]) != original.passed[i]:
			cancel()
			return false
	for index in report.inaccessible:
		if not original.inaccessible.has(index):
			cancel()
			return false
	for span: Rect2i in report.surfaces:
		var known := false
		for old: Rect2i in original.surfaces:
			if old.encloses(span):
				known = true
				break
		if not known:
			cancel()
			return false
	_world.remember(_before)
	return false
