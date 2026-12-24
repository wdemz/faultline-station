extends RefCounted
## 将九宫格点击位置转换为单图、红标或双图接缝编辑目标。

const Check = preload("res://scripts/pcg/floor/world_route_check.gd")
const World = preload("res://scripts/pcg/floor/map_assembly.gd")
const Edits = preload("res://scripts/pcg/floor/terrain_edits.gd")
const NAMES := ["左上", "上方", "右上", "左侧", "中心", "右侧", "左下", "下方", "右下"]
enum Mode { ISSUE, PANEL, SEAM }
var mode := Mode.ISSUE
var index := -1
var seam := -1
var focus := Vector2i.ZERO
var reason := ""
var _world: World
var _report: Check


## 输入拼图 world、图块编号 panel 及世界格 point，记录点击位置并约束到可见图块内部，无返回值。
func select_panel(world: World, panel: int, point: Vector2i) -> void:
	mode = Mode.PANEL
	index = panel
	var rect := world.region(panel).grow(-1)
	focus = point.clamp(rect.position, rect.end - Vector2i.ONE) - World.offset(panel)
	reason = "图块编辑"


## 输入拼图 world 和接缝编号 id，为双图画布记录世界格中心及两端方位，无返回值。
func select_seam(world: World, id: int) -> void:
	mode = Mode.SEAM
	seam = id
	var pair := world.neighbors[id]
	index = pair.x
	focus = world.seams[id].get_center()
	reason = "%s ↔ %s" % [NAMES[pair.x], NAMES[pair.y]]


## 输入完整报告 report 和相对于世界格原点的鼠标位置 point，返回是否命中接缝、红色落脚面或图框。
func locate(report: Check, point: Vector2) -> bool:
	if report == null or report.phase != Check.DONE:
		return false
	_world = report.world
	_report = report
	for i in range(_world.seams.size()):
		var box := Rect2(_world.seams[i])
		if report.passed[i] != Check.BOTH and (box.grow(0.8).has_point(point) or point.distance_to(box.get_center()) <= 2.5):
			seam = i
			_choose_bank(point)
			return true
	for area: Rect2i in report.surfaces:
		if Rect2(area).grow(0.3).has_point(point):
			var p := Vector2i(clampi(floori(point.x), area.position.x, area.end.x - 1), area.position.y)
			for i in range(9):
				if _world.region(i).has_point(p):
					index = i
					focus = p - World.offset(i)
					reason = "落脚面无法返回" if report.surfaces[area] == Check.Issue.TRAPPED else "落脚面受阻"
					return true
	for i in report.inaccessible:
		var rect := Rect2(Vector2(World.offset(i) + World.PANEL.position), Vector2(World.PANEL.size))
		var label := Rect2(rect.position + Vector2.ONE, Vector2(29, 5))
		if not rect.has_point(point) or (rect.grow(-1.5).has_point(point) and not label.has_point(point)):
			continue
		index = i
		reason = "无法返回中心" if report.inaccessible[i] == Check.Issue.TRAPPED else "中心无法到达"
		focus = World.HOME
		var best := INF
		for j in range(_world.neighbors.size()):
			var pair := _world.neighbors[j]
			if index not in [pair.x, pair.y] or report.passed[j] == Check.BOTH:
				continue
			var distance := point.distance_to(Rect2(_world.seams[j]).get_center())
			if distance < best:
				best = distance
				seam = j
		if seam >= 0:
			focus = _mouth()
		return true
	return false


## 输入点击位置 point，横桥优先定位到无法从出生点到达的桥头，竖井优先定位到下图的井口，无返回值。
func _choose_bank(point: Vector2) -> void:
	var pair := _world.neighbors[seam]
	var box := _world.seams[seam]
	var missing := Check.BOTH ^ _report.passed[seam]
	reason = _report.describe(seam, missing) + " 受阻"
	if pair.y - pair.x == 3:
		index = pair.y
		for y in range(box.position.y + 1, _world.region(pair.x).end.y - 1):
			var supported := false
			for x in range(box.position.x, box.end.x):
				var kind: int = _world.cells.get(Vector2i(x, y), 0)
				supported = supported or kind == Edits.PLATFORM
				if kind >= Edits.GROUND:
					index = pair.x
			if (y - box.position.y) % 2 == 0 and not supported:
				index = pair.x
	else:
		var left := _report.connected_mouth(pair.x, Vector2i(box.position.x - 1, box.end.y - 1))
		var right := _report.connected_mouth(pair.y, Vector2i(box.end.x, box.end.y - 1))
		index = pair.x if point.x <= Rect2(box).get_center().x else pair.y
		if left != right:
			index = pair.y if left else pair.x
	focus = _mouth()


## 从当前接缝切换到另一端，重新查找最近受阻格，无参数、无返回值。
func other_bank() -> void:
	var pair := _world.neighbors[seam]
	index = pair.y if index == pair.x else pair.x
	focus = _mouth()


## 通过通道范围、实际墙体与缺失踏板查找受阻位置，无参数，返回当前图块的局部格坐标。
func _mouth() -> Vector2i:
	var pair := _world.neighbors[seam]
	var shift := World.offset(index)
	var box := _world.seams[seam]
	var area := _world.region(index).grow(-1)
	if pair.y - pair.x == 3:
		var start := maxi(box.position.y + 1, area.position.y)
		var end := mini(box.end.y + 8, area.end.y)
		for y in range(start, end):
			var support := false
			for x in range(box.position.x, box.end.x):
				var p := Vector2i(x, y)
				var kind: int = _world.cells.get(p, 0)
				if kind >= Edits.GROUND:
					return p - shift
				support = support or kind == Edits.PLATFORM
			var level := box.position.y if y < box.end.y - 1 else box.end.y - 1
			if (y - level) % 2 == 0 and not support:
				return Vector2i(box.position.x, y) - shift
		return Vector2i(1, 5 if index == pair.x else World.TOP_Y + 2)
	var dir := -1 if index == pair.x else 1
	var edge := box.position.x if index == pair.x else box.end.x - 1
	for step in range(1, 11):
		for h in [2, 3]:
			var p := Vector2i(edge + dir * step, box.end.y - h)
			if _world.cells.get(p, 0) >= Edits.GROUND:
				return p - shift
	return Vector2i(edge + dir * 4, box.end.y - 1) - shift
