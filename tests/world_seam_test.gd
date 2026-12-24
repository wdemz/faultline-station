extends "res://tests/world_edit_test.gd"
## 真实鼠标点击九个图块、横桥与竖井，覆盖拼图未跑过和已出报告两种状态。

const Target = preload("res://scripts/pcg/floor/world_edit_target.gd")


## 输入图块序号 index，返回该格在九宫格总览中的屏幕中心。
func _panel_center(index: int) -> Vector2:
	return editor._world_box(Rect2i(World.offset(index) + World.PANEL.position, World.PANEL.size)).get_center()


## 输入当前拼图 world 和接缝编号 id，逐格确认画布显示实际地形并覆盖两端，无返回值。
func _verify_pair(world: World, id: int) -> void:
	_expect(editor.edit_target.mode == Target.Mode.SEAM and editor.edit_target.seam == id, "打开的接缝不正确")
	var doc := editor.document as Edits
	var bounds := world.pair_bounds(id)
	_expect(doc.terrain.bounds == Rect2i(bounds.position * doc.size, bounds.size * doc.size), "双图边界未对齐")
	_expect(Rect2(0, 30, 640, 300).encloses(editor._edit_box(bounds)), "未完整展示两图")
	for i in [world.neighbors[id].x, world.neighbors[id].y]:
		var rect := world.region(i)
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var cell := Vector2i(x, y)
				_expect(doc.kind(cell) == world.cells.get(cell, 0), "两图接驳错位 " + str(cell))


## 输入接缝编号 id 和保存前快照 before，验证整体撤销重做和磁盘重载，无返回值。
func _verify_save(id: int, before: Dictionary) -> void:
	var world := editor.assembly as World
	var after := world.snapshot()
	var actual := world.cells.duplicate()
	_expect(not world.dirty() and after.parts == before.parts, "修改接缝污染了单图或未写入磁盘")
	for i in before.patches:
		if i != id:
			_expect(world.patches.get(i) == before.patches[i], "改动了其他接缝")
	_key(KEY_Z, true)
	_expect(world.snapshot() == before and world.dirty(), "未整批撤销接缝编辑")
	_key(KEY_Y, true)
	_expect(world.snapshot() == after and world.cells == actual and not world.dirty(), "未重做接缝编辑")
	_key(KEY_ESCAPE)
	_key(KEY_G)
	_expect(editor.assembly != null and editor.assembly.snapshot() == after and editor.assembly.cells == actual, "重载丢失接缝")


## 输入双图接缝编辑命令，验证普通图块编辑、保护、局部撤销及自动复测，无参数，返回进程状态。
func _run() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	editor = load("res://scripts/pcg/floor/map_workshop.gd").new()
	layer.add_child(editor)
	editor.setup(layer, {}, "qa")
	editor.storage = "user://test-seam-%d/" % Time.get_ticks_usec()
	editor.open_lab()
	await physics_frame
	_key(KEY_S, true)
	var source: Dictionary = editor.document.snapshot()
	_key(KEY_G)
	var world := editor.assembly as World
	for i in range(9):
		_click_at(_panel_center(i))
		if not editor.edit_target:
			push_error("无报告时无法直接编辑图块 " + str(i))
			quit(1)
			return
		_expect(editor.edit_target.index == i and editor.edit_target.mode == Target.Mode.PANEL, "选错了图块")
		_key(KEY_ESCAPE)
	_click_at(_panel_center(8), MOUSE_BUTTON_RIGHT)
	_expect(editor.edit_target == null and world.selected == 8, "右键未保留原有换图选择")
	_click_at(_panel_center(2))
	_key(KEY_1)
	_paint_at(Vector2i(2, 0), MOUSE_BUTTON_LEFT)
	_key(KEY_S, true)
	var healthy := await _wait_report("普通图块保存")
	_expect(healthy.returned and healthy.problems.is_empty() and world.parts[2].has("local"), "单图修改未同步或自动复测失败")
	_click_at(_panel_center(4))
	_expect(editor.edit_target != null and editor.edit_target.index == 4, "跑图后正常图不能点开")
	_key(KEY_ESCAPE)
	_expect(editor.check == healthy, "浏览图块清除了报告")
	await _trigger("pick_seam", KEY_J)
	_expect(editor._pick_seam, "无法启动接缝模式")
	await _capture("seam_picker")
	_click_at(_panel_center(4))
	_click_at(_panel_center(8))
	_expect(editor._first_panel == 4 and not editor.edit_target, "错误接受对角地图")
	_click_at(_panel_center(5))
	var bridge := world.neighbors.find(Vector2i(4, 5))
	_verify_pair(world, bridge)
	await _capture("seam_bridge")
	var initial := world.snapshot()
	var box := world.seams[bridge]
	var x := box.get_center().x
	_key(KEY_R)
	_key(KEY_3)
	_paint_at(Vector2i(x, box.position.y - 1), MOUSE_BUTTON_LEFT)
	_expect(editor.document.edits.is_empty(), "越过金框改写了地形")
	for y in range(box.position.y, box.end.y - 1):
		_paint_at(Vector2i(x, y), MOUSE_BUTTON_LEFT)
	_expect(editor.document.edits.size() == 3 and world.snapshot() == initial, "临时画笔改动未隔离")
	_key(KEY_Z, true)
	_expect(editor.document.edits.size() == 2, "无法撤销最后一笔")
	_key(KEY_Y, true)
	_expect(editor.document.edits.size() == 3, "无法重做最后一笔")
	await _capture("seam_bridge_zoom")
	var path: String = world._path
	world._path = editor._center_document.path + "/invalid.json"
	_key(KEY_S, true)
	_expect(editor.edit_target != null and world.snapshot() == initial and editor.document.edits.size() == 3, "保存失败时未保护原图或草稿")
	world._path = path
	if DisplayServer.get_name() == "headless":
		_key(KEY_S, true)
	else:
		await _trigger("save", KEY_S)
	var blocked := await _wait_report("横桥封堵")
	_expect(blocked.passed[bridge] == 0 and world.patches[bridge].size() == 3, "未检测到横桥修改")
	_verify_save(bridge, initial)
	world = editor.assembly
	var shaft := world.neighbors.find(Vector2i(1, 4))
	var before := world.snapshot()
	_key(KEY_J)
	_click_at(editor._world_box(world.seams[shaft]).get_center())
	_verify_pair(world, shaft)
	await _capture("seam_shaft")
	var channel := world.seams[shaft]
	_paint_at(channel.position)
	_expect(editor.document.edits.is_empty(), "移除了上图出生支点")
	_key(KEY_R)
	for col in range(channel.position.x, channel.end.x):
		_paint_at(Vector2i(col, channel.position.y + 4))
	_expect(editor.document.edits.size() == 2, "竖井跨边界格子无法编辑")
	await _capture("seam_shaft_zoom")
	_key(KEY_S, true)
	var damaged := await _wait_report("竖井断层")
	_expect(damaged.passed[shaft] == Check.FORWARD and damaged.passed[bridge] == 0, "单向竖井或既有桥头状态错误")
	_verify_save(shaft, before)
	_key(KEY_T)
	await _wait_report("接缝重载")
	_key(KEY_F)
	var repaired := await _wait_report("一键修复手绘接缝")
	_expect(repaired.returned and repaired.problems.is_empty(), "手绘接缝没有通过复测")
	_expect(editor.document.snapshot() == source, "原始图槽发生变化")
	_key(KEY_S, true)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	for name in ["lab-1.json", "world-1.json"]:
		DirAccess.remove_absolute(editor.storage + name)
	DirAccess.remove_absolute(editor.storage)
	print("双图接缝编辑错误数 ", failures)
	quit(0 if failures == 0 else 1)
