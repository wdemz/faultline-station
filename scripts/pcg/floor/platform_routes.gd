class_name PlatformRoutes
extends RefCounted
## 以起点为两条环路的交汇处。路径用模块左上角表示，地形用整数格矩形表示。

const Placed = preload("res://scripts/pcg/floor/placed_module.gd")
const SPAN := 4
var loops: Array[Array] = []
var cells := {}
var ground: Array = []
var walls: Array = []
var platforms: Array = []
var bounds := Rect2i()
var ready := false
var _random := RandomNumberGenerator.new()
var _columns := {}
var _bottom := {}
var _top := {}


## 用数量 count 和种子 value 构造有高差的闭合轮廓，返回允许放置的格位集合。
func outline(count: int, value: int) -> Dictionary:
	_random.seed = value
	var side := -1 if _random.randi_range(0, 1) == 0 else 1
	# 单环周长等于宽和最大落差之和的两倍。多余的一块留作井顶瞭望台。
	if count < 27:
		var half := count >> 1
		var fall := int(half >= 7)
		var rise := int(half >= 8)
		var height := 2 + int(half >= 10)
		_ring(side, half - fall - rise - height, height, fall, rise)
	else:
		# 外侧一条沉向低谷，另一条沿高台折返。中央井的共用部分只计一次。
		var rise := int(count >= 29)
		var height := 2 + mini(4, (count - 27 - 2 * rise) >> 3)
		var upper := height + 2
		var shared_cost := 2 * (height + 1 + rise) + 2 * upper - height - 1
		var width := (count - shared_cost) >> 1
		var first := clampi((width >> 1) + _random.randi_range(-1, 1), 4, width - 4)
		_ring(side, first, height, 1, rise)
		_ring(-side, width - first, upper, -1, -1)
	if cells.size() < count:
		var summit := Vector2i.ZERO
		while cells.has(summit):
			summit.y -= SPAN
		cells[summit] = true
	return cells


## 根据左右方向 side、跨度 width、内侧高度 height、谷底落差 fall 和远端抬升 rise 描出闭环，无返回值。
func _ring(side: int, width: int, height: int, fall: int, rise: int) -> void:
	var low_turn := _random.randi_range(2, width - 2)
	var high_turn := _random.randi_range(1, width - 1)
	var points: Array[Vector2i] = [
		Vector2i.ZERO, Vector2i(low_turn, 0), Vector2i(low_turn, fall),
		Vector2i(width, fall), Vector2i(width, -height - rise),
		Vector2i(high_turn, -height - rise), Vector2i(high_turn, -height),
		Vector2i(0, -height), Vector2i.ZERO
	]
	var path: Array[Vector2i] = [Vector2i.ZERO]
	var pos := Vector2i.ZERO
	for target in points:
		var delta := (target - pos).sign()
		while pos != target:
			pos += delta
			var p := pos * Vector2i(side * SPAN, SPAN)
			path.append(p)
			cells[p] = true
	loops.append(path)


## 输入已放记录 items，检查轮廓是否完整，再细化水平段、断层和井内平台，无返回值。
func compile(items: Array[Placed]) -> void:
	if cells.is_empty() or items.size() != cells.size():
		return
	for item in items:
		if not item.interior_walls.is_empty() or item.platforms.size() != 2:
			return
		var p := item.grid_position
		_columns[p] = item
		_bottom[p.x] = maxi(_bottom.get(p.x, p.y), p.y)
		_top[p.x] = mini(_top.get(p.x, p.y), p.y)
	for item in items:
		_shape(item)
	_build_solids()
	ready = true


## 输入记录 item，按实际的上下连接保留攀登踏板或改成单层台地，无返回值。
func _shape(item: Placed) -> void:
	var p := item.grid_position
	var above := cells.has(p + Vector2i.UP * SPAN)
	var below := cells.has(p + Vector2i.DOWN * SPAN)
	var tread := item.platforms[0]
	var deck := item.platforms[1]
	var shaft := above or below
	# 每个水平接缝两侧最多各退一格。纵井踏板保留预制件的左右偏移。
	var width := clampi(deck.size.x + _random.randi_range(0, 1), 2, SPAN)
	var offset := clampi(deck.position.x - p.x, 0, SPAN - width)
	if width == 2:
		offset = 1
	if p == Vector2i.ZERO:
		width = SPAN
		offset = 0
	var level := 3 if shaft else _random.randi_range(2, 3)
	deck = Rect2i(p.x + offset, p.y + level, width, 1)
	item.platforms.clear()
	if above:
		item.platforms.append(tread)
		platforms.append([tread.position.x, tread.position.y, tread.size.x, 1])
	item.platforms.append(deck)
	if below:
		platforms.append([deck.position.x, deck.position.y, width, 1])
	elif p.y != _bottom[p.x]:
		# 上层留下实体岩台和断桥，底部净空至少五格。中间空隙直通下层。
		var lower := p.y + SPAN
		while not cells.has(Vector2i(p.x, lower)):
			lower += SPAN
		var clearance := lower + 2 - deck.position.y - 5
		var depth := _random.randi_range(1, maxi(1, clearance))
		ground.append([deck.position.x, deck.position.y, width, depth])


## 生成有浅坑的下层、边墙与分段顶盖。每个坑可从较低的一侧单跳脱离，无参数、无返回值。
func _build_solids() -> void:
	var columns := _bottom.keys()
	columns.sort()
	var left: int = columns.front()
	var right: int = columns.back() + SPAN
	var base: int = _bottom.values().max() + 6
	var roof: int = _top.values().min() - 3
	var last: Rect2i
	for x: int in columns:
		var bottom: Placed = _columns[Vector2i(x, _bottom[x])]
		var deck := bottom.platforms[-1]
		var y := deck.position.y
		var start := left if x == left else deck.position.x
		var end := right if x == right - SPAN else deck.end.x
		if x != left and start > last.end.x:
			var low := maxi(y, last.position.y)
			var pit := low + 2 if absi(y - last.position.y) <= 1 else low
			ground.append([last.end.x, pit, start - last.end.x, base - pit])
		ground.append([start, y, end - start, base - y])
		last = deck
		# 最高的站立面上方保留四格以上，横跳时不会碰头。
		var ceiling: int = _top[x] - 2
		walls.append([x, roof, SPAN, ceiling - roof])
	walls.append([left - 1, roof, 1, base - roof])
	walls.append([right, roof, 1, base - roof])
	bounds = Rect2i(left - 1, roof, right - left + 2, base - roof)
