extends SceneTree
## 使用真实实验视口及地形图层，覆盖双环、跳跃断点、墙体阻隔和单向陷落。

const Check = preload("res://scripts/pcg/floor/route_check.gd")
const Edits = preload("res://scripts/pcg/floor/terrain_edits.gd")
var workshop
var failures := 0


## 等待自动加载节点就绪后执行测试，无参数、无返回值。
func _initialize() -> void:
	_run.call_deferred()


## 记录条件 ok 未满足时的说明 text，无返回值。
func _expect(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		push_error(text)


## 输入键位 key，向编辑器发送一次按键，无返回值。
func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


## 输入图片名称 name，按命令行开关保存界面截图，无返回值。
func _capture(name: String) -> void:
	if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		var path := ProjectSettings.globalize_path("res://output/floor_pcg")
		DirAccess.make_dir_recursive_absolute(path)
		root.get_texture().get_image().save_png(path.path_join(name + ".png"))


## 输入测试名 label，用快捷键启动一次检查，返回测试对象并验证地图未被改写。
func _check_map(label: String) -> Check:
	var before: Dictionary = workshop.document.snapshot()
	var history: int = workshop.document.history.size()
	_key(KEY_T)
	var run := workshop.check as Check
	var frame := 0
	var snapped := false
	while run.phase != Check.DONE and frame < 2400:
		await physics_frame
		frame += 1
		if label == "default" and run.phase == Check.TOUR and run.visited.size() > 10 and not snapped:
			snapped = true
			await _capture("route_running")
	print(label, " 物理帧 ", frame, "  访问 ", run.visited.size(), "/", run.spans.size(), "  ", run.status, "  ", run.counts)
	_expect(run.phase == Check.DONE, "跑图超时")
	_expect(before == workshop.document.snapshot() and history == workshop.document.history.size(), "测试改变了编辑文档")
	_expect(workshop.lab.get_node("Player").is_physics_processing(), "未恢复手动操作")
	return run


## 建立只修改实验区格子的测试现场，输入 doc 为当前画笔文档，无返回值。
func _fixture(doc: Edits) -> void:
	var area: Rect2i = doc.terrain.bounds
	var start := area.position / doc.size
	var end := area.end / doc.size
	for x in range(start.x + 1, end.x - 1):
		for y in range(start.y + 1, end.y - 1):
			doc.paint(Vector2i(x, y), Edits.GROUND if y >= 3 else Edits.ERASE)
	# 起点左侧是过高平台，右侧落坑可以下去却不能回来，右端由通顶墙隔开。
	for x in range(-6, -2):
		doc.paint(Vector2i(x, -1), Edits.PLATFORM)
	for x in range(6, 8):
		for y in range(3, 7):
			doc.paint(Vector2i(x, y), Edits.ERASE)
	for y in range(start.y + 1, 3):
		doc.paint(Vector2i(12, y), Edits.WALL)


## 输入报告 run、测试标签 label 和改动上限 limit，验证一键修复、取消、自动复测和整批撤销，无返回值。
func _repair_case(run: Check, label: String, limit: int) -> void:
	var doc := workshop.document as Edits
	var before := doc.snapshot()
	var history := doc.history.size()
	var saved := doc.saved.duplicate(true)
	var future := doc.future.duplicate(true)
	_key(KEY_F)
	_expect(workshop.repair != null, "未启动修复")
	await physics_frame
	_key(KEY_ESCAPE)
	_expect(workshop.check == run and doc.snapshot() == before, "取消后未恢复红标或原地图")
	_expect(doc.history.size() == history and doc.future == future, "取消污染历史")
	_key(KEY_F)
	var frames := 0
	print(label, " 候选 ", workshop._changed)
	while workshop.repair and frames < 4000:
		await physics_frame
		frames += 1
	var after := doc.snapshot()
	var report := workshop.check as Check
	print(label, " 修复格 ", workshop._changed, " 剩余 ", report.problems, " 帧数 ", frames)
	_expect(report != run and report.returned and report.problems.is_empty(), "复测未走通")
	_expect(after.seed == before.seed and doc.saved == saved, "不应改动种子或存档")
	_expect(not workshop._changed.is_empty() and workshop._changed.size() <= limit, "改动超出上限")
	for p in before.tiles.keys() + after.tiles.keys():
		if before.tiles.get(p) != after.tiles.get(p):
			_expect(workshop._changed.has(p), "标记之外的地形发生变化")
	await _capture("repair_" + label)
	_expect(doc.history.size() == history + 1, "修复必须只占一个撤销步骤")
	if doc.history.size() == history + 1:
		workshop._act("undo")
		_expect(doc.snapshot() == before, "修复未被完整撤销")
		workshop._act("redo")
		_expect(doc.snapshot() == after, "重做与修复结果不符")
		workshop._act("undo")


## 通过编辑器验证无误报、红标分类、撤销后失效及测试取消，无参数，结束时返回进程状态。
func _run() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	workshop = load("res://scripts/pcg/floor/map_workshop.gd").new()
	layer.add_child(workshop)
	workshop.setup(layer, {}, "qa")
	workshop.storage = "user://test-routes-%d/" % Time.get_ticks_usec()
	workshop.open_lab()
	await physics_frame
	var doc := workshop.document as Edits
	_key(KEY_T)
	await physics_frame
	_key(KEY_ESCAPE)
	_expect(workshop.check == null and workshop.visible and paused, "未取消跑图")
	var test := await _check_map("default")
	if not test.problems.is_empty():
		print(test.problems)
	_expect(test.problems.is_empty() and test.visited.size() == test.spans.size(), "默认地图应能全部往返")
	await _capture("route_ok")
	var original := doc.snapshot()
	_key(KEY_F)
	_expect(workshop.repair == null and doc.snapshot() == original and doc.history.is_empty(), "无红标时修复不应写入历史")
	_fixture(doc)
	doc.remember(original)
	test = await _check_map("broken")
	print(test.problems)
	_expect(test.counts[Check.Issue.JUMP] > 0, "未标出过高落脚面")
	_expect(test.counts[Check.Issue.BLOCKED] > 0, "未标出分隔墙")
	_expect(test.counts[Check.Issue.TRAPPED] > 0, "未标出无法返回的深坑")
	await _capture("route_issues")
	await _repair_case(test, "simple", 4)
	workshop._act("undo")
	_expect(workshop.check == null and doc.snapshot() == original, "撤销后保留过期结果")
	# 在原始双环图上新增孤立高台、横路阻挡和深坑，验证绕行不会遮掉局部红标。
	for x in range(10, 13):
		doc.paint(Vector2i(x, -17), Edits.PLATFORM)
	for y in range(-1, 2):
		doc.paint(Vector2i(5, y), Edits.WALL)
	for x in range(10, 12):
		for y in range(3, 8):
			doc.paint(Vector2i(x, y), Edits.ERASE)
	doc.remember(original)
	test = await _check_map("edited")
	print(test.problems)
	_expect(test.problems.get(Rect2i(10, -17, 3, 1)) == Check.Issue.JUMP, "手绘高台没有标红")
	_expect(test.barriers.has(Rect2i(5, -1, 1, 3)), "局部绕行掩盖了直接封路的墙")
	_expect(test.problems.get(Rect2i(10, 8, 2, 1)) == Check.Issue.TRAPPED, "缺少深坑返程标记")
	await _capture("route_edited")
	# 贴顶的三格踏板需整体下移，原位三格与新址三格都计入改动。
	await _repair_case(test, "edited", 10)
	workshop._act("undo")
	if "--sweep" in OS.get_cmdline_user_args():
		for value in range(6722, 6734):
			workshop._act("new")
			test = await _check_map(str(value))
			if not test.problems.is_empty():
				print(test.problems)
			_expect(test.problems.is_empty() and test.visited.size() == test.spans.size(), "种子 %d 存在异常" % value)
	workshop._act("leave")
	print("跑图回归测试错误数：", failures)
	quit(0 if failures == 0 else 1)
