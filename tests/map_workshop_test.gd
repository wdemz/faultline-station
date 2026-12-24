extends SceneTree
## 从实际游戏封面驱动键盘和鼠标，保存到独立临时目录，避免写入用户地图。

var failures := 0
var workshop
var folder := "user://floor-pcg-test-%d/" % Time.get_ticks_usec()


## 延迟到自动加载节点就绪后启动，无参数、无返回值。
func _initialize() -> void:
	_run.call_deferred()


## 检查条件 ok，失败时输出 reason，无返回值。
func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


## 输入 key 键位和 ctrl 修饰键，按下并松开一次，无返回值。
func _tap(key: Key, ctrl := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		event.ctrl_pressed = ctrl
		root.push_input(event, true)
	await process_frame


## 输入格坐标 cell，向实际视口发送鼠标点击，无返回值。
func _click(cell: Vector2i) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = workshop._box(cell).get_center()
		event.pressed = down
		event.button_index = MOUSE_BUTTON_LEFT
		root.push_input(event, true)
	await process_frame


## 在图形测试中以名称 name 保存一帧，其他情况跳过，无返回值。
func _shot(name: String) -> void:
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		for frame in range(4):
			await process_frame
		await RenderingServer.frame_post_draw
		var path := ProjectSettings.globalize_path("res://output/floor_pcg")
		DirAccess.make_dir_recursive_absolute(path)
		root.get_texture().get_image().save_png(path.path_join(name + ".png"))


## 依次测试封面入口、编辑、换种子、存取、试玩和原关卡回退，无参数、以进程状态返回结果。
func _run() -> void:
	change_scene_to_file("res://scenes/levels/SkyBelfry.tscn")
	for frame in range(12):
		await process_frame
	workshop = get_first_node_in_group("terrain_workshop")
	if not workshop:
		push_error("未安装地图编辑器")
		quit(1)
		return
	workshop.storage = folder
	if "--floor-workshop" in OS.get_cmdline_user_args():
		_check(paused and workshop.visible and workshop.lab != null, "快捷入口未打开实验图")
		print("快捷入口测试完成，错误数：", failures)
		quit(0 if failures == 0 else 1)
		return
	_check(paused and not workshop.visible, "封面初始状态错误")
	await _shot("title")
	await _tap(KEY_F2)
	if not workshop.lab:
		push_error("封面未进入新地图实验")
		quit(1)
		return
	await _shot("workshop")
	# 真实封面下树已暂停，点击工具栏也必须能在实验视口内跑完并回到编辑状态。
	if "--run-map" in OS.get_cmdline_user_args():
		for down in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = Vector2(198, 344)
			root.push_input(click, true)
		if not workshop.check:
			push_error("鼠标点击跑图按钮未启动")
			quit(1)
			return
		for tick in range(2400):
			await physics_frame
			if workshop.check.phase == workshop.check.DONE:
				break
		_check(workshop.check.visited.size() == workshop.check.spans.size() and workshop.check.phase == workshop.check.DONE, "封面内跑图未走完")
		_check(workshop.check.problems.is_empty() and paused, "跑图误报或改变封面暂停状态")
	await _tap(KEY_ENTER)
	for frame in range(10):
		await physics_frame
	await _shot("lab_play")
	await _tap(KEY_ESCAPE)
	var first := Vector2i(3, 0)
	await _tap(KEY_2)
	await _click(first)
	_check(workshop.document.kind(first) == 2, "鼠标绘制失败")
	_check(workshop.check == null, "笔画没有使上次的检测过期")
	await _tap(KEY_Z, true)
	_check(workshop.document.kind(first) == 0, "撤销失败")
	await _tap(KEY_Y, true)
	await _tap(KEY_S, true)
	_check(FileAccess.file_exists(folder + "lab-1.json"), "地图保存失败")
	_check(workshop.document.save() == OK, "地图二次保存失败")
	await _tap(KEY_N)
	_check(workshop.document.layout_seed == 6722 and workshop.document.edits.is_empty(), "新地图未更新")
	await _tap(KEY_Z, true)
	_check(workshop.document.kind(first) == 2 and workshop.document.layout_seed == 6721, "未恢复上一张地图")
	await _tap(KEY_TAB)
	_check(workshop.slot == 2 and workshop.document.edits.is_empty(), "图槽混用")
	for i in range(8):
		await _tap(KEY_TAB)
	_check(workshop.document.kind(first) == 2, "地图重载失败")
	await _tap(KEY_ENTER)
	var actor: CharacterBody2D = workshop.lab.get_node("Player")
	for frame in range(12):
		await physics_frame
	_check(actor.is_on_floor() and workshop.playing, "实验地图未正常启动")
	var x := actor.position.x
	Input.action_press("move_left")
	for frame in range(8):
		await physics_frame
	Input.action_release("move_left")
	_check(actor.position.x < x - 15, "试玩角色未移动")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_ESCAPE)
	_check(paused and not workshop.visible and current_scene.has_node("Title"), "没有正确回到封面")
	current_scene.get_node("Title").queue_free()
	await process_frame
	paused = false
	await _tap(KEY_F2)
	_check(paused and workshop.visible and workshop.document == workshop.live, "原关卡未进入编辑")
	await _shot("level_editor")
	var origin: Vector2 = current_scene.get_node("Player").position
	var spot: Vector2i = workshop._cell(Vector2(222, 110))
	var previous: int = workshop.document.kind(spot)
	await _tap(KEY_1)
	await _click(spot)
	_check(workshop.document.kind(spot) == 1, "原关卡未更新地形")
	await _tap(KEY_Z, true)
	_check(workshop.document.kind(spot) == previous, "原图层还原失败")
	await _tap(KEY_N)
	_check(workshop.lab != null, "关卡内打开实验失败")
	await _tap(KEY_ESCAPE)
	_check(workshop.document == workshop.live and paused, "没有从实验返回原关卡编辑")
	_check(current_scene.get_node("Player").position == origin, "编辑过程中角色被移动")
	await _tap(KEY_ESCAPE)
	_check(not paused and not workshop.visible, "退出后未恢复关卡")
	await _tap(KEY_F3)
	await _tap(KEY_F2)
	_check(workshop.visible and paused, "未从美术面板转到地形编辑")
	await _tap(KEY_ESCAPE)
	DirAccess.remove_absolute(folder + "lab-1.json")
	DirAccess.remove_absolute(folder)
	print("游戏内地图编辑测试完成，错误数：", failures)
	quit(0 if failures == 0 else 1)
