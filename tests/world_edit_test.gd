extends "res://tests/world_route_test.gd"
## 从红标点击到局部保存和自动复测的完整输入回归，全程使用独立测试目录。


## 输入屏幕位置 pos 与鼠标按钮 button，向工作台发送完整点击，无返回值。
func _click_at(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = pos
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


## 在目标地形的格子 cell 上用按钮 button 绘制，确保当前取景能直接编辑，无返回值。
func _paint_at(cell: Vector2i, button := MOUSE_BUTTON_RIGHT) -> void:
	var point: Vector2 = editor._box(cell).get_center()
	_expect(Rect2(0, 30, 640, 300).has_point(point), "定位点在视野外 " + str(cell))
	_click_at(point, button)


## 准备带竖井、桥头故障的实图，通过鼠标进入地图，验证保存、撤销与重载，无参数，返回进程状态。
func _run() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	editor = load("res://scripts/pcg/floor/map_workshop.gd").new()
	layer.add_child(editor)
	editor.setup(layer, {}, "qa")
	editor.storage = "user://test-world-edit-%d/" % Time.get_ticks_usec()
	editor.open_lab()
	await physics_frame
	var doc := editor.document as Edits
	var edge: int = doc.terrain.bounds.end.x / doc.size - 1
	for y in range(-18, 9):
		doc.paint(Vector2i(edge - 4, y), Edits.WALL)
	for x in range(4):
		doc.paint(Vector2i(x, -11), Edits.ERASE)
	_key(KEY_S, true)
	_key(KEY_G)
	var world := editor.assembly as World
	var bridge := world.neighbors.find(Vector2i(4, 5))
	var shaft := world.neighbors.find(Vector2i(1, 4))
	_key(KEY_T)
	var first := await _wait_report("初始")
	_click_at(editor._world_box(world.seams[shaft]).get_center())
	if not editor.edit_target:
		push_error("竖井未进入局部编辑")
		quit(1)
		return
	_expect(editor.edit_target.index == 4 and editor.edit_target.focus == Vector2i(1, -11), "返程缺失踏板定位错误")
	_key(KEY_1)
	_paint_at(editor.edit_target.focus, MOUSE_BUTTON_LEFT)
	_key(KEY_ESCAPE)
	_expect(editor.edit_target != null, "误丢未保存草稿")
	_key(KEY_ESCAPE)
	_expect(editor.edit_target == null and editor.check == first and editor.document == doc, "放弃后未恢复报告及源图")
	_key(KEY_F)
	await _wait_report("保存已有修复")
	_key(KEY_S, true)
	var saved_patches := world.patches.duplicate(true)
	_expect(saved_patches.has(shaft) and saved_patches.has(bridge), "没有设置好已有修复")
	_key(KEY_ESCAPE)
	# 在修好的桥头后面增加第二面障碍，保留井口及原桥头的补丁。
	for y in range(-18, 9):
		doc.paint(Vector2i(edge - 6, y), Edits.WALL)
	_key(KEY_S, true)
	var original := doc.snapshot()
	_key(KEY_G)
	world = editor.assembly
	var before := world.snapshot()
	var old_cells := world.cells.duplicate()
	_key(KEY_T)
	var broken := await _wait_report("二次改图")
	_expect(broken.passed[bridge] == 0 and world.patches == saved_patches, "旧修复丢失或未发现深层阻断")
	_click_at(editor._world_box(world.seams[bridge]).get_center())
	if not editor.edit_target:
		push_error("未进入桥头编辑")
		quit(1)
		return
	var focus := Vector2i(edge - 6, -2)
	_expect(editor.edit_target.index == 4 and editor.edit_target.focus == focus, "定位到错误的桥头或格子")
	_expect(editor.document.kind(Vector2i(1, -11)) == Edits.PLATFORM and editor.document.kind(Vector2i(edge - 4, -2)) == 0, "编辑器没有包含原接缝修复")
	await _capture("world_edit_focus")
	_key(KEY_TAB)
	_expect(editor.edit_target.index == 5 and world.parts[5].slot == 0, "无法切换到种子图")
	_key(KEY_TAB)
	_expect(editor.edit_target.focus == focus, "切换另一端后定位丢失")
	var step: float = editor._scale
	_click_at(editor._box(focus).get_center(), MOUSE_BUTTON_WHEEL_UP)
	_expect(editor._scale > step, "滚轮未放大")
	_key(KEY_R)
	_paint_at(focus)
	_key(KEY_Z, true)
	_expect(editor.document.edits.is_empty(), "局部撤销失败")
	_key(KEY_Y, true)
	_paint_at(focus + Vector2i.UP)
	_expect(editor.document.edits.size() == 2 and world.cells == old_cells, "局部草稿污染了原图")
	await _capture("world_edit_changes")
	# 使用无效父目录模拟写盘失败，不应丢失草稿或写入撤销记录。
	var real_path: String = world._path
	world._path = doc.path + "/invalid.json"
	_key(KEY_S, true)
	world._path = real_path
	_expect(editor.edit_target != null and editor.document.edits.size() == 2 and world.snapshot() == before, "写入失败未回退")
	if DisplayServer.get_name() != "headless":
		await _trigger("save", KEY_S)
	else:
		_key(KEY_S, true)
	_expect(editor.edit_target == null and editor.check != null and editor.check.phase != Check.DONE, "保存未自动返回并复测")
	var fixed := await _wait_report("局部编辑后复测")
	await _capture("world_edit_result")
	_expect(fixed.problems.is_empty() and fixed.returned, "手动修复后仍有断路")
	_expect(editor.document == doc and doc.snapshot() == original and world.patches == saved_patches and not world.dirty(), "原图或已有修复被意外改写")
	var saved := world.snapshot()
	var final_cells := world.cells.duplicate()
	old_cells.erase(focus)
	old_cells.erase(focus + Vector2i.UP)
	_expect(final_cells == old_cells, "变更扩散到手绘以外的格子")
	for i in range(9):
		if i != 4:
			_expect(before.parts[i] == world.parts[i], "其他图块发生变化")
	_key(KEY_Z, true)
	_expect(world.snapshot() == before and world.dirty(), "大图撤销未恢复")
	_key(KEY_Y, true)
	_expect(world.snapshot() == saved and not world.dirty(), "大图重做未恢复")
	_key(KEY_ESCAPE)
	_key(KEY_G)
	world = editor.assembly
	if world == null:
		push_error("重载失败 " + editor._notice)
		quit(1)
		return
	_expect(world.snapshot() == saved and world.cells == final_cells and not world.dirty(), "重新打开时丢失局部编辑")
	if "--sweep" in OS.get_cmdline_user_args():
		# 同一来源同时出现在下方和右下角，只修复下方那一份，不修改右下角和中心原件。
		for index in [7, 8]:
			editor._act("panel%d" % index)
			_key(KEY_1)
		var duplicate := world.snapshot()
		var lower := world.neighbors.find(Vector2i(4, 7))
		_key(KEY_T)
		var repeated := await _wait_report("重复引用同一图槽")
		_expect(repeated.passed[lower] == Check.FORWARD, "未标出下方返程故障")
		_click_at(editor._world_box(world.seams[lower]).get_center())
		_expect(editor.edit_target != null and editor.edit_target.index == 7, "竖井进入了错误实例")
		_key(KEY_1)
		_paint_at(Vector2i(1, -11), MOUSE_BUTTON_LEFT)
		_key(KEY_S, true)
		var updated := await _wait_report("下方实例独立修复")
		_expect(updated.passed[lower] == Check.BOTH, "下方实例的修复没有生效")
		for i in range(9):
			if i != 7:
				_expect(duplicate.parts[i] == world.parts[i], "重复引用时误改图块 %d" % i)
		_expect(world.patches == duplicate.patches and doc.snapshot() == original, "同步影响了其他接缝或原图")
		var modified := world.snapshot()
		_key(KEY_ESCAPE)
		_key(KEY_G)
		world = editor.assembly
		_expect(world.snapshot() == modified, "重载后局部改动或其他同源图丢失")
		# 在自动生成图内模拟孤立落点，点击短线后验证坐标转换和编辑内容。
		var point := Vector2i(8, -16)
		_expect(world.parts[2].slot == 0 and world.save_part(2, {point: Edits.PLATFORM, point + Vector2i.UP: Edits.WALL}) == OK, "自动生成图未能保存")
		_key(KEY_T)
		var problem := await _wait_report("种子图内落点")
		var surface := Rect2i(World.offset(2) + point, Vector2i.ONE)
		_expect(problem.surfaces.has(surface), "图内受阻落脚面丢失")
		_click_at(editor._world_box(surface).get_center())
		_expect(editor.edit_target != null and editor.edit_target.index == 2 and editor.edit_target.focus == point, "图内落点坐标定位错误")
		_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	for name in ["lab-1.json", "world-1.json"]:
		DirAccess.remove_absolute(editor.storage + name)
	DirAccess.remove_absolute(editor.storage)
	print("红标定位编辑错误数 ", failures)
	quit(0 if failures == 0 else 1)
