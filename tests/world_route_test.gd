extends SceneTree
## 用真实拼图、独立存档目录及游戏角色检查大地图双向跑图与接缝修复。

const World = preload("res://scripts/pcg/floor/map_assembly.gd")
const Check = preload("res://scripts/pcg/floor/world_route_check.gd")
const Edits = preload("res://scripts/pcg/floor/terrain_edits.gd")
var editor
var failures := 0


## 等待自动加载节点完成初始化再创建工作台，无参数、无返回值。
func _initialize() -> void:
	_run.call_deferred()


## 输入检查结果 ok 和失败说明 reason，累计错误，无返回值。
func _expect(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


## 输入按键 key 和组合键 ctrl，发送按下和释放事件，无返回值。
func _key(key: Key, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.ctrl_pressed = ctrl
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


## 输入按钮名 action 和键位 key，有画面时点击按钮，无画面时测试快捷键，无返回值。
func _trigger(action: String, key: Key) -> void:
	if DisplayServer.get_name() == "headless":
		_key(key)
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = editor._buttons[action].get_center()
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


## 输入名称 label，等待跨图试验完成，返回本轮报告。
func _wait_report(label: String) -> Check:
	var ticks := 0
	var start := Time.get_ticks_msec()
	while editor.check and editor.check.phase != Check.DONE and ticks < 6000:
		await physics_frame
		ticks += 1
	var report := editor.check as Check
	_expect(report != null and report.completed == 24 and report.phase == Check.DONE, "未完成全部双向实跑")
	print(label, " 帧 ", ticks, " 耗时 ", Time.get_ticks_msec() - start, " 组合 ", report._pairs.size(), " ", report.status, " ", report.passed, " 内部 ", report.surfaces.size())
	if report.surfaces.size() < 15:
		print(report.surfaces)
	return report


## 输入图片名 name，在图形模式将测试界面写入预览目录，无返回值。
func _capture(name: String) -> void:
	if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://output/floor_pcg/" + name + ".png")


## 在独立图槽中创建测试用例并驱动界面，无参数，结束时返回进程状态。
func _run() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	editor = load("res://scripts/pcg/floor/map_workshop.gd").new()
	layer.add_child(editor)
	editor.setup(layer, {}, "qa")
	editor.storage = "user://test-world-routes-%d/" % Time.get_ticks_usec()
	editor.open_lab()
	await physics_frame
	_key(KEY_S, true)
	_key(KEY_G)
	var world := editor.assembly as World
	_key(KEY_F)
	_expect(editor.seam_repair == null, "无报告时启动了修复")
	_key(KEY_T)
	await physics_frame
	_key(KEY_ESCAPE)
	_expect(editor.check == null and editor.assembly == world, "停止测试误退出了拼图")
	await _trigger("run", KEY_T)
	var initial := await _wait_report("正常")
	_expect(initial.returned and initial.problems.is_empty() and initial.surfaces.is_empty(), "默认九宫格误报")
	await _capture("world_route_ok")
	_key(KEY_F)
	_expect(editor.seam_repair == null and world.patches.is_empty(), "正常地图不应修复")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	# 在中心图右桥头封一列墙，抽掉上井口第一层踏板。其余地图仍能提供绕行路径。
	var wall_x := world.region(4).end.x - 5
	for y in range(-18, 9):
		editor.document.paint(Vector2i(wall_x, y), Edits.WALL)
	for x in range(4):
		editor.document.paint(Vector2i(x, -11), Edits.ERASE)
	_key(KEY_S, true)
	var source: Dictionary = editor.document.snapshot()
	_key(KEY_G)
	world = editor.assembly
	_key(KEY_S, true)
	var before := world.snapshot()
	var old_cells := world.cells.duplicate()
	_key(KEY_T)
	var report := await _wait_report("损坏")
	var bridge := world.neighbors.find(Vector2i(4, 5))
	var shaft := world.neighbors.find(Vector2i(1, 4))
	_expect(report.passed[bridge] == 0, "其他图绕行掩盖了封闭桥头")
	_expect(report.passed[shaft] == Check.FORWARD, "未识别只能下穿不能跳回的竖井")
	_expect(world.snapshot() == before and report.returned, "测试改动了原地图或误判中心不可达")
	await _capture("world_route_broken")
	_key(KEY_F)
	await physics_frame
	_key(KEY_Z, true)
	_expect(editor.seam_repair == null and editor.check == report and world.snapshot() == before and world.cells == old_cells, "取消修复未还原")
	await _trigger("repair", KEY_F)
	print("临时补丁 ", world.patches)
	var fixed := await _wait_report("修复")
	print("修复结果 ", world.patches)
	_expect(fixed != report and fixed.problems.is_empty() and fixed.returned, "复测未全部通过")
	_expect(world.dirty() and editor.document.snapshot() == source and world.parts == before.parts, "修复污染原图或未标为待保存")
	await _capture("world_route_fixed")
	var after := world.snapshot()
	var new_cells := world.cells.duplicate()
	for p in old_cells.keys() + new_cells.keys():
		if old_cells.get(p) != new_cells.get(p):
			_expect(editor._changed.has(p) and (world.repair_area(bridge).has_point(p) or world.repair_area(shaft).has_point(p)), "修改超出接缝")
	_key(KEY_Z, true)
	_expect(editor.check == null and not world.dirty() and world.snapshot() == before and world.cells == old_cells, "未整批撤销")
	_key(KEY_Y, true)
	_expect(world.snapshot() == after and world.cells == new_cells, "未整批重做")
	_key(KEY_S, true)
	_key(KEY_ESCAPE)
	_key(KEY_G)
	world = editor.assembly
	_expect(world.snapshot() == after and world.cells == new_cells and not world.dirty(), "接缝保存重载失败")
	editor._act("panel5")
	_key(KEY_N)
	_expect(not world.patches.has(bridge) and world.patches.has(shaft), "换图未正确更新相邻接缝")
	_key(KEY_Z, true)
	_expect(world.snapshot() == after, "撤销换图丢失接缝修改")
	_key(KEY_ESCAPE)
	if "--sweep" in OS.get_cmdline_user_args():
		# 增加一面超出允许修改范围的墙，验证开桥头无效时撤回该组，保留有效的竖井踏板。
		for y in range(-18, 9):
			editor.document.paint(Vector2i(wall_x - 2, y), Edits.WALL)
		_key(KEY_S, true)
		_key(KEY_G)
		world = editor.assembly
		_expect(world.patches == after.patches, "中心其他格变化不应清除已有接缝")
		# 单独复现两条尚未修复的接缝，验证无效修复自动回退。
		world.apply_patches({}, {})
		_key(KEY_T)
		await _wait_report("深处墙体")
		var damaged := world.snapshot()
		_key(KEY_F)
		var partial := await _wait_report("局部可修")
		_expect(partial.passed[bridge] == 0 and partial.passed[shaft] == Check.BOTH, "没有保留仍受阻的接缝")
		_expect(world.patches.has(shaft) and not world.patches.has(bridge), "无效桥头补丁没有被回退")
		_key(KEY_Z, true)
		_expect(world.snapshot() == damaged, "局部修复撤销失败")
		_key(KEY_ESCAPE)
		_key(KEY_ESCAPE)
		# 把两侧都封住且竖井只能下穿的图放在正下方，角色可进入但无路返回中心。
		var left_wall := world.region(4).position.x + 4
		for y in range(-18, 9):
			editor.document.paint(Vector2i(left_wall, y), Edits.WALL)
		_key(KEY_S, true)
		_key(KEY_G)
		editor._act("panel7")
		_key(KEY_1)
		_key(KEY_T)
		var trapped := await _wait_report("无法回到中心")
		_expect(not trapped.returned and trapped.inaccessible.get(7) == Check.Issue.TRAPPED, "没有发现正下方图块无法返回中心")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		var frame: Rect2 = editor._world_box(Rect2i(World.offset(7) + World.PANEL.position, World.PANEL.size))
		click.position = frame.position + Vector2(27, 10)
		click.pressed = true
		root.push_input(click, true)
		click.pressed = false
		root.push_input(click, true)
		_expect(editor.edit_target != null and editor.edit_target.index == 7, "点击无法返回的红色标签未进入对应图块")
		_key(KEY_ESCAPE)
		_expect(editor.check == trapped, "退出局部编辑时报告失效")
		_key(KEY_ESCAPE)
		_key(KEY_ESCAPE)
		for seed_value in [6811, 6925, 7000]:
			editor.document.apply({"seed": seed_value, "tiles": {}})
			_key(KEY_S, true)
			_key(KEY_G)
			for i in range(9):
				if i != World.CENTER:
					editor._act("panel%d" % i)
					_key(KEY_N)
			_key(KEY_T)
			var extra := await _wait_report(str(seed_value))
			_expect(extra.returned and extra.problems.is_empty() and extra.surfaces.is_empty(), "正常拼图误报 " + str(seed_value))
			_key(KEY_ESCAPE)
			_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	for name in ["lab-1.json", "world-1.json"]:
		DirAccess.remove_absolute(editor.storage + name)
	DirAccess.remove_absolute(editor.storage)
	print("大地图跑图错误数 ", failures)
	quit(0 if failures == 0 else 1)
