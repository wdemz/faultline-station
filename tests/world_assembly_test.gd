extends SceneTree
## 通过真实按键驱动九宫格拼接，并用游戏角色验证十二处接缝可往返。

const World = preload("res://scripts/pcg/floor/map_assembly.gd")
var editor
var failures := 0


## 待自动加载节点就绪再开始，无参数、无返回值。
func _initialize() -> void:
	_run.call_deferred()


## 记录条件 ok 不满足时的提示 message，无返回值。
func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


## 输入按键 key 与控制键 ctrl，向工作台发送一次按键，无返回值。
func _key(key: Key, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.ctrl_pressed = ctrl
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


## 输入按钮名 id 和鼠标键 button，按真实绘制位置点击，无返回值。
func _click(id: String, button := MOUSE_BUTTON_LEFT) -> void:
	await process_frame
	await process_frame
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = editor._buttons[id].get_center()
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


## 输入截图文件名 name，启用图形测试时保存当前界面，无返回值。
func _capture(name: String) -> void:
	if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://output/floor_pcg/" + name + ".png")


## 输入角色 actor、横桥 seam 和方向 dir，从一侧平台出发，返回是否抵达另一侧。
func _walk(actor: CharacterBody2D, seam: Rect2i, dir: int) -> bool:
	var start := seam.position.x - 1 if dir > 0 else seam.end.x + 1
	var goal := seam.end.x + 1 if dir > 0 else seam.position.x - 1
	var y := (seam.end.y - 1) * 32
	actor.respawn(Vector2(start * 32, y - 16))
	for tick in range(5):
		await physics_frame
	var command := "move_right" if dir > 0 else "move_left"
	Input.action_press(command)
	for tick in range(260):
		await physics_frame
		if (actor.position.x - goal * 32) * dir >= 0:
			break
	Input.action_release(command)
	return (actor.position.x - goal * 32) * dir >= 0 and absf(actor.position.y + 16 - y) < 1


## 输入角色 actor 与井口 seam，使用连续跳跃攀升再下穿，返回能否往返。
func _climb(actor: CharacterBody2D, seam: Rect2i) -> bool:
	var low := (seam.end.y - 1) * 32
	var high := seam.position.y * 32
	actor.respawn(Vector2(seam.get_center().x * 32, low - 16))
	for tick in range(5):
		await physics_frame
	for jump in range(9):
		if actor.position.y + 16 <= high + 1:
			break
		Input.action_press("jump")
		await physics_frame
		Input.action_release("jump")
		for tick in range(60):
			await physics_frame
			if tick > 3 and actor.is_on_floor():
				break
	if absf(actor.position.y + 16 - high) > 1:
		print("攀登终点 ", actor.position, " 目标 ", high)
		return false
	Input.action_press("move_down")
	for tick in range(90):
		await physics_frame
		if actor.position.y + 16 > low - 30:
			break
	Input.action_release("move_down")
	for tick in range(8):
		await physics_frame
	return absf(actor.position.y + 16 - low) < 1


## 校验保存限制、中心保护、替换历史、持久化和所有相邻图块的真实移动，无参数，结束时返回进程状态。
func _run() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	editor = load("res://scripts/pcg/floor/map_workshop.gd").new()
	layer.add_child(editor)
	editor.setup(layer, {}, "qa")
	editor.storage = "user://test-world-%d/" % Time.get_ticks_usec()
	editor.open_lab()
	await physics_frame
	_key(KEY_G)
	_expect(editor.assembly == null, "未保存时不应直接进入拼接")
	_key(KEY_S, true)
	_key(KEY_TAB)
	editor.document.paint(Vector2i(7, 0), 1)
	_key(KEY_G)
	_expect(editor.assembly == null, "有未保存修改时进入了拼图")
	_key(KEY_S, true)
	var original: Dictionary = editor.document.snapshot()
	if DisplayServer.get_name() != "headless":
		await _click("world")
	else:
		_key(KEY_G)
	var world := editor.assembly as World
	if not world:
		push_error("九宫格打开失败 " + editor._notice)
		quit(1)
		return
	_expect(world.parts.size() == 9 and world.parts[4].slot == 2 and world.parts[0].slot == 1, "中心或邻图错误")
	_expect(world.cells.get(Vector2i(7, 0)) == 1, "中心手绘内容丢失")
	var before := world.parts.duplicate()
	if DisplayServer.get_name() != "headless":
		await _click("panel4", MOUSE_BUTTON_RIGHT)
		_expect(world.selected != 4, "中心未锁定")
		await _click("panel5", MOUSE_BUTTON_RIGHT)
	else:
		editor._act("panel5")
	_key(KEY_2)
	_expect(world.cells.get(World.offset(5) + Vector2i(7, 0)) == 1, "导入图槽未包含手绘内容")
	_key(KEY_Z, true)
	_expect(world.parts == before, "无法撤销替换")
	_key(KEY_Y, true)
	_expect(world.parts[5].slot == 2, "无法重做替换")
	_key(KEY_N)
	_expect(world.parts[5].slot == 0 and world.parts[4] == before[4], "局部换种子影响中心")
	_key(KEY_ESCAPE)
	_expect(editor.assembly != null, "丢弃未保存拼图缺少确认")
	_key(KEY_S, true)
	_expect(world.saved == world.parts, "保存拼图失败")
	_key(KEY_ESCAPE)
	_key(KEY_G)
	_expect(editor.assembly != null and editor.assembly.cells == world.cells and editor.assembly.parts == world.parts, "拼图重载不一致")
	await _capture("world")
	_key(KEY_ENTER)
	for frame in range(8):
		await physics_frame
	await _capture("world_play")
	var player := editor.lab.get_node("Player") as CharacterBody2D
	_expect(player.is_on_floor() and world.seams.size() == 12, "出生点或接缝异常")
	for seam in world.seams:
		if seam.size.x == 2:
			_expect(await _climb(player, seam), "竖井往返失败 " + str(seam))
		else:
			for dir in [-1, 1]:
				_expect(await _walk(player, seam, dir), "横桥失败 %s 方向 %d" % [seam, dir])
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_expect(not editor.playing and not editor.assembly and editor.document.snapshot() == original and editor.document.is_saved(), "返回后原图发生改变")
	editor.document.paint(Vector2i(7, 0), 3)
	_key(KEY_S, true)
	_key(KEY_G)
	_expect(editor.assembly.cells.get(Vector2i(7, 0)) == 3, "中心图没有同步更新")
	for i in range(9):
		if i != World.CENTER:
			_expect(editor.assembly.parts[i] == world.parts[i], "中心图的改动污染邻图")
	_expect(editor.assembly.parts != editor.assembly.saved, "未提示重新保存中心改动")
	_key(KEY_S, true)
	_key(KEY_ESCAPE)
	var path: String = editor.storage + "world-2.json"
	var invalid := FileAccess.open(path, FileAccess.WRITE)
	invalid.store_string("{}")
	invalid.close()
	_key(KEY_G)
	_expect(not editor.assembly and FileAccess.get_file_as_string(path) == "{}", "损坏的拼图未受到保护")
	_key(KEY_ESCAPE)
	for name in ["lab-1.json", "lab-2.json", "world-2.json"]:
		DirAccess.remove_absolute(editor.storage + name)
	DirAccess.remove_absolute(editor.storage)
	print("九宫格接缝 ", world.seams.size(), "  错误数 ", failures)
	quit(0 if failures == 0 else 1)
