extends RefCounted
## 在双图编辑视口内试玩当前草稿。两端落点仅供本轮试玩使用，不会写入图槽或跑图报告。

const Assembly = preload("res://scripts/pcg/floor/map_assembly.gd")
const Edits = preload("res://scripts/pcg/floor/terrain_edits.gd")
enum Stage { OUTBOUND, RETURNING, COMPLETE }
var side := 0
var stage := Stage.OUTBOUND
var vertical: bool
var points: Array[Vector2] = []
var _doc: Edits
var _actor: CharacterBody2D
var _seam: Rect2i
var _height: int


## 输入拼图 world、接缝编号 id 和编辑文档 doc，从实际草稿地形查找两处落点，无返回值。
func _init(world: Assembly, id: int, doc: Edits) -> void:
	_doc = doc
	_actor = doc.terrain.get_parent().get_node("Player")
	# 留出角色的物理安全边距，避免正好一格高的夹层把角色卡在顶面与地面之间。
	_height = ceili((2.0 * _actor.body_half_height() + _actor.safe_margin) / doc.size)
	_seam = world.seams[id]
	var pair := world.neighbors[id]
	vertical = pair.y - pair.x == 3
	for index in [pair.x, pair.y]:
		var bank := world.region(index).grow(-1)
		var first: bool = index == pair.x
		points.append(_shaft(bank, first) if vertical else _bridge(bank, first))


## 输入端点编号 index，返回该接缝对应的实际方位名称。
func label(index: int) -> String:
	return (["上端", "下端"] if vertical else ["左端", "右端"])[index]


## 输入落脚格 cell，检查支撑面和整个人物高度的实体净空，返回能否站立。
func _safe(cell: Vector2i) -> bool:
	if _doc.kind(cell) == Edits.ERASE:
		return false
	for h in range(1, _height + 1):
		if _doc.kind(cell + Vector2i.UP * h) >= Edits.GROUND:
			return false
	return true


## 输入所在图块边界 bank 和是否左端 left。优先在桥头同高位置落脚，找不到安全格时返回无穷坐标。
func _bridge(bank: Rect2i, left: bool) -> Vector2:
	var edge := _seam.position.x if left else _seam.end.x - 1
	var direction := -1 if left else 1
	for dy: int in [0, -1, 1, -2, 2]:
		for distance: int in [3, 4, 2, 5, 1, 6, 7, 8]:
			var cell := Vector2i(edge + direction * distance, _seam.end.y - 1 + dy)
			if bank.has_point(cell) and _safe(cell):
				return (Vector2(cell) + Vector2(0.5, 0)) * _doc.size
	return Vector2.INF


## 输入所在图块边界 bank 和是否上端 top。下端优先在井口下方一级，保证能测试最后一跳。返回脚底位置或无穷坐标。
func _shaft(bank: Rect2i, top: bool) -> Vector2:
	var lip := _seam.position.y if top else _seam.end.y - 1
	var x := _seam.get_center().x
	var rows := [0, -1, -2, -3, -4] if top else [2, 1, 3, 4, 5, 6, 0]
	for dy: int in rows:
		var row := lip + dy
		var a := Vector2i(x - 1, row)
		var b := Vector2i(x, row)
		if bank.has_point(a) and bank.has_point(b) and _safe(a) and _safe(b):
			return Vector2(x, row) * _doc.size
		for dx: int in [0, -1, 1, -2]:
			var cell := Vector2i(x + dx, row)
			if bank.has_point(cell) and _safe(cell):
				return (Vector2(cell) + Vector2(0.5, 0)) * _doc.size
	return Vector2.INF


## 输入目标端编号 index，重置本轮计数与运动状态。没有落点时保留当前位置，返回是否放置成功。
func restart(index: int) -> bool:
	if not points[index].is_finite():
		return false
	side = index
	stage = Stage.OUTBOUND
	if not vertical:
		_actor.facing = 1.0 if side == 0 else -1.0
	_doc.terrain.get_parent().place_player(points[side])
	return true


## 无参数，返回当前应到达的另一端或返程起点。
func destination() -> int:
	return 1 - side if stage == Stage.OUTBOUND else side


## 只在角色真实落地且越过目标端时记录进度。越出双图范围则重回本轮出发端，无参数、无返回值。
func advance() -> void:
	var feet: Vector2 = _doc.terrain.to_local(_actor.global_position) + Vector2.DOWN * _actor.body_half_height()
	var bounds: Rect2i = _doc.terrain.bounds
	if not Rect2(bounds).grow(_doc.size * 2).has_point(feet):
		restart(side)
		return
	if stage == Stage.COMPLETE or not _actor.is_on_floor():
		return
	var end := destination()
	if not points[end].is_finite():
		return
	var delta := (feet - points[end]) / _doc.size
	var along := delta.y if vertical else delta.x
	var across := delta.x if vertical else delta.y
	if (along if end == 1 else -along) >= -0.45 and absf(across) <= 2.5:
		stage = Stage.RETURNING if stage == Stage.OUTBOUND else Stage.COMPLETE


## 按当前出发端和实际进度生成目标提示，无参数，返回试玩状态文字。
func status() -> String:
	if stage == Stage.COMPLETE:
		return "接缝往返通过"
	var end := destination()
	if not points[end].is_finite():
		return label(end) + "附近无安全落点"
	if stage == Stage.RETURNING:
		return "已到对端  ·  返回" + label(end)
	return label(side) + "出发  ·  前往" + label(end)
