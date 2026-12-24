extends SceneTree
## 二维平台接缝、可达性、重建和真实角色移动回归测试。

const Manager = preload("res://scripts/pcg/floor/floor_pcg_manager.gd")
const Port = preload("res://scripts/pcg/floor/connector.gd")
const Data = preload("res://scripts/pcg/floor/module_data.gd")
const Generator = preload("res://scripts/pcg/floor/floor_pcg.gd")
const Pattern = preload("res://scripts/pcg/floor/platform_pattern.gd")
const Plain = preload("res://scenes/pcg/floor/modules/plain.tres")

var errors := 0


## 延迟至自动加载节点可用时启动测试，无参数、无返回值。
func _initialize() -> void:
	_run.call_deferred()


## 接收条件 ok 与错误说明 reason，记录测试失败次数，无返回值。
func _check(ok: bool, reason: String) -> void:
	if not ok:
		errors += 1
		if errors <= 10:
			push_error(reason)


## 输入放置列表 items，返回可比较的完整拼接结果。
func _snapshot(items: Array) -> Array:
	var result := []
	for item in items:
		result.append([item.module_id, item.grid_position, item.rotation, item.edges,
			item.platforms, item.open_connectors, item.sealed_connectors, item.interior_walls])
	return result


## 对默认模块库生成的 items 检查无重叠、逐步连通、接口和边界，无返回值。
func _verify(items: Array) -> void:
	var occupied := {}
	for item in items:
		var p: Vector2i = item.grid_position
		_check(not occupied.has(p) and p % Vector2i(4, 4) == Vector2i.ZERO, "重叠或错格")
		_check(item.platforms.size() in [1, 2] and item.open_connectors.is_empty(), "落脚面或封口记录不完整")
		var connected := occupied.is_empty() and p == Vector2i.ZERO
		for side in range(4):
			var other = occupied.get(p + Port.STEPS[side] * 4)
			if other != null:
				_check(item.edges[side] == other.edges[(side + 2) % 4], "接口冲突")
				if item.edges[side] != Port.Type.WALL:
					connected = true
		_check(connected, "存在孤立块")
		occupied[p] = item
	for item in items:
		for side in range(4):
			var outside := not occupied.has(item.grid_position + Port.STEPS[side] * 4)
			_check(item.sealed_connectors.has(side) == outside, "封口与边界不一致")


## 输入模块编号 key 和四边种类 types，返回测试用配置。
func _fixture(key: String, types: Array) -> Data:
	var data := Data.new()
	data.id = key
	data.scene = Plain.scene
	for side in range(types.size()):
		var port := Port.new()
		port.direction = side
		port.type = types[side]
		data.connectors.append(port)
	return data


## 验证矩形旋转、错误朝向、孤立、队列耗尽和失败中止，无参数、无返回值。
func _edge_cases() -> void:
	var gen := Generator.new()
	var mixed := _fixture("mixed", [0, 1, 2, 3])
	_check(mixed.edges_for(90) == [3, 0, 1, 2] and mixed.edges_for(270) == [1, 2, 3, 0], "接口旋转错误")
	var pattern := Pattern.new()
	pattern.ledges = [Rect2i(1, 2, 1, 3)]
	_check(pattern.rotated_ledges(Vector2i(4, 6), 90) == [Rect2i(1, 1, 3, 1)], "矩形平台旋转错误")
	pattern.free()
	gen.module_library = [_fixture("closed", [])]
	_check(gen.generate(1, 0).is_empty(), "零上限不应放置")
	var closed := gen.generate(3, 35)
	_check(closed.size() == 1 and gen.stop_reason == "待填队列耗尽", "错误地穿墙扩张")
	_verify(closed)
	gen.module_library = [_fixture("horizontal", [2, 0, 2, 0])]
	gen.max_gap = 0
	gen.max_failures = 1
	var limited := gen.generate(1, 35)
	_check(limited.size() == 1 and gen.stop_reason == "连续匹配失败", "未拒绝不可跳达的邻边")
	_verify(limited)


## 等待指定物理帧数 count，无返回值。
func _frames(count: int) -> void:
	for tick in range(count):
		await physics_frame


## 按当前位置与目标横坐标 x 之差模拟方向键，返回是否已经对准。
func _steer(player: CharacterBody2D, x: float) -> bool:
	var dx := x - player.position.x
	Input.action_release("move_left")
	Input.action_release("move_right")
	if absf(dx) <= 2.2:
		return true
	Input.action_press("move_right" if dx > 0 else "move_left")
	return false


## 输入玩家 player、起止落脚面 a 和 b，调用实际移动、跳跃及下穿输入，返回是否落在指定面。
func _travel(player: CharacterBody2D, a: Rect2i, b: Rect2i) -> bool:
	var vertical := a.position.x < b.end.x and b.position.x < a.end.x
	var right := a.position.x < b.position.x
	var start := (a.position.x + a.size.x * 0.5) * 32
	var goal := (b.position.x + b.size.x * 0.5) * 32
	if not vertical:
		start = a.end.x * 32 - 15 if right else a.position.x * 32 + 15
		goal = b.position.x * 32 + 15 if right else b.end.x * 32 - 15
	for tick in range(40):
		if _steer(player, start):
			break
		await physics_frame
	if not player.is_on_floor():
		return false
	var drop := vertical and b.position.y > a.position.y
	if drop:
		Input.action_press("move_down")
	else:
		Input.action_press("jump")
	for tick in range(72):
		if tick == 1:
			Input.action_release("jump")
		_steer(player, goal)
		if player.velocity.y > 0 and player.position.y + 16 > b.position.y * 32 - 40:
			Input.action_release("move_down")
		elif tick > 0:
			Input.action_press("move_down")
		await physics_frame
		if tick > 3 and player.is_on_floor():
			break
	Input.action_release("move_down")
	Input.action_release("jump")
	Input.action_release("move_left")
	Input.action_release("move_right")
	return player.is_on_floor() and absf(player.position.y + 16 - b.position.y * 32) < 1.0 and player.position.x >= b.position.x * 32 and player.position.x <= b.end.x * 32


## 输入一条环路 path 和格位表 blocks，返回含井内中间踏板的实际移动顺序。
func _stops(path: Array, blocks: Dictionary) -> Array[Rect2i]:
	var stops: Array[Rect2i] = [blocks[path[0]].platforms[-1]]
	for i in range(1, path.size()):
		var previous = blocks[path[i - 1]]
		var current = blocks[path[i]]
		if path[i].y < path[i - 1].y:
			stops.append(previous.platforms[0])
		elif path[i].y > path[i - 1].y:
			stops.append(current.platforms[0])
		stops.append(current.platforms[-1])
	return stops


## 输入地形 terrain 和现有角色 player，正反各走两条环路，不传送、不修改速度，无返回值。
func _play(terrain: Manager, player: CharacterBody2D) -> void:
	var blocks := {}
	for item in terrain.records:
		blocks[item.grid_position] = item
	var routes = terrain.generator.routes
	_check(routes.ready and routes.loops.size() == 2, "缺少双环")
	var moves := 0
	for path in routes.loops:
		var steps := _stops(path, blocks)
		for direction in range(2):
			for i in range(1, steps.size()):
				if not await _travel(player, steps[i - 1], steps[i]):
					_check(false, "种子 %d 未走通 %s → %s，实际脚底 %s" % [terrain.seed, steps[i - 1], steps[i], player.position + Vector2(0, 16)])
					return
				moves += 1
			steps.reverse()
	print("种子 %d 双环往返通过，共 %d 次移动" % [terrain.seed, moves])


## 输入地形 terrain，检查生成器、图层重建和确定性，无返回值。
func _logic(terrain: Manager) -> void:
	var gen := terrain.generator
	var original := _snapshot(terrain.records)
	var used := {}
	for item in terrain.records:
		used[item.module_id] = true
		if item.module_id == "turn":
			_check(item.rotation == 90 and item.edges == [3, 1, 3, 1], "旋转预制件未正确入图")
	_check(used.size() == 4, "默认种子未出现全部四种预制件")
	_check(original != _snapshot(gen.generate(terrain.seed + 1, 35)), "不同种子得到相同结果")
	for value in range(64):
		var items := gen.generate(value, 35)
		_check(items.size() == 35, "默认轮廓未填满")
		_verify(items)
		for item in items:
			_check(gen.routes.cells.has(item.grid_position) and gen.routes.ready, "未生成双环轮廓")
		_check(_snapshot(items) == _snapshot(gen.generate(value, 35)), "种子复现失败")
	for count in range(1, 66):
		var items := gen.generate(91, count)
		_check(items.size() == count, "数量不符：" + str(count))
		_verify(items)
	_edge_cases()
	terrain.target_count = 1
	terrain.regenerate()
	_check(terrain.get_node("Platforms").get_used_cells().size() == 2, "重建后残留旧平台")
	terrain.target_count = 35
	_check(_snapshot(terrain.regenerate()) == original, "重建未复现原始地形")


## 载入项目试玩场景，执行全部检查，可选保存一帧画面，无参数，返回进程状态。
func _run() -> void:
	var demo: Node = load("res://scenes/pcg/floor/test_floor_pcg.tscn").instantiate()
	root.add_child(demo)
	var terrain := demo.get_node("Terrain") as Manager
	var player := demo.get_node("Player") as CharacterBody2D
	_logic(terrain)
	await _frames(12)
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var path := ProjectSettings.globalize_path("res://output/floor_pcg")
		DirAccess.make_dir_recursive_absolute(path)
		_check(root.get_texture().get_image().save_png(path.path_join("preview.png")) == OK, "截图保存失败")
	await _play(terrain, player)
	if "--sweep" in OS.get_cmdline_user_args():
		for value in range(12) + range(6722, 6734):
			terrain.seed = value
			terrain.regenerate()
			player.respawn(Vector2(terrain.spawn_feet) - Vector2(0, 16))
			await _frames(6)
			await _play(terrain, player)
	print("横版平台测试完成，错误数：", errors)
	quit(0 if errors == 0 else 1)
