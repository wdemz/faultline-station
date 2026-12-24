extends "res://tests/world_seam_test.gd"
## 驱动双图编辑视口的真实角色，覆盖就地落脚、连续往返、草稿碰撞以及编辑状态恢复。

const Trial = preload("res://scripts/pcg/floor/seam_trial.gd")


## 等待物理帧数 count，让碰撞和角色接地状态同步，无返回值。
func _settle(count := 6) -> void:
	for tick in range(count):
		await physics_frame


## 输入端点编号 side，检查角色实际站稳在当前端，无返回值。
func _at_bank(side: int) -> void:
	await _settle()
	var actor := editor.lab.get_node("Player") as CharacterBody2D
	var feet: Vector2 = actor.position + Vector2.DOWN * actor.body_half_height()
	_expect(editor.playing and editor.trial.side == side and editor.trial.stage == Trial.Stage.OUTBOUND, "换端状态错误")
	_expect(actor.is_on_floor() and feet.distance_to(editor.trial.points[side]) < 1, "角色未在本端落稳 " + str(feet))
	_expect(editor.preview.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "试玩画面未刷新")


## 输入横向动作 command 和预期阶段 stage，使用真实移动直到达标或超时，无返回值。
func _walk_to(command: String, stage: int) -> void:
	Input.action_press(command)
	for tick in range(400):
		await physics_frame
		if editor.trial.stage == stage:
			break
	Input.action_release(command)
	_expect(editor.trial.stage == stage, "横桥未按实际落地更新进度 " + str(editor.trial.points))


## 输入预期阶段 stage，按住下穿直到接近目标，再松开并稳定着陆，无返回值。
func _descend(stage: int) -> void:
	var actor := editor.lab.get_node("Player") as CharacterBody2D
	var low: Vector2 = editor.trial.points[1]
	Input.action_press("move_down")
	for tick in range(110):
		await physics_frame
		if actor.position.y + actor.body_half_height() > low.y - 30:
			break
	Input.action_release("move_down")
	await _settle(10)
	_expect(editor.trial.stage == stage and actor.is_on_floor(), "竖井向下通行失败 " + str(actor.position))


## 输入预期阶段 stage，使用原角色在竖井连续单跳，上升过程中不传送，无返回值。
func _ascend(stage: int) -> void:
	var actor := editor.lab.get_node("Player") as CharacterBody2D
	for jump in range(12):
		if editor.trial.stage == stage:
			break
		Input.action_press("jump")
		await physics_frame
		Input.action_release("jump")
		for tick in range(60):
			await physics_frame
			if tick > 3 and actor.is_on_floor():
				break
		await _settle(2)
	_expect(editor.trial.stage == stage and actor.is_on_floor(), "竖井向上通行失败 " + str(actor.position))


## 输入当前接缝 id，验证双向出发、重来、实跑、返回和相机取景，无返回值。
func _cross(id: int) -> void:
	var world := editor.assembly as World
	var seam := world.seams[id]
	_key(KEY_J)
	_click_at(editor._world_box(seam).get_center())
	_key(KEY_R)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	motion.relative = Vector2(17, -10)
	motion.position = Vector2(340, 180)
	root.push_input(motion, true)
	var view := [editor._scale, editor._offset, editor._tool, editor.edit_target, editor.document, editor.preview]
	var doc := editor.document as Edits
	var before := doc.snapshot()
	var saved := world.snapshot()
	var shaft := world.neighbors[id].y - world.neighbors[id].x == 3
	await _trigger("first", KEY_ENTER)
	if not editor.trial:
		push_error("就地试玩未启动 " + editor._notice)
		quit(1)
		return
	await _at_bank(0)
	await _capture("trial_shaft_top" if shaft else "trial_bridge_left")
	if shaft:
		await _descend(Trial.Stage.RETURNING)
		await _ascend(Trial.Stage.COMPLETE)
	else:
		await _walk_to("move_right", Trial.Stage.RETURNING)
		await _walk_to("move_left", Trial.Stage.COMPLETE)
	await _capture("trial_shaft_ok" if shaft else "trial_bridge_ok")
	await _trigger("switch", KEY_TAB)
	await _at_bank(1)
	await _capture("trial_shaft_bottom" if shaft else "trial_bridge_right")
	if shaft:
		await _ascend(Trial.Stage.RETURNING)
		await _descend(Trial.Stage.COMPLETE)
	else:
		await _walk_to("move_left", Trial.Stage.RETURNING)
		await _walk_to("move_right", Trial.Stage.COMPLETE)
	await _trigger("retry", KEY_R)
	await _at_bank(1)
	await _trigger("back", KEY_ESCAPE)
	_expect(not editor.playing and not editor.trial and not editor.lab.can_process(), "未停用试玩物理")
	_expect(view == [editor._scale, editor._offset, editor._tool, editor.edit_target, editor.document, editor.preview], "返回后取景或编辑上下文变化")
	_expect(before == doc.snapshot() and world.snapshot() == saved, "就地试玩影响拼图或编辑草稿")
	await _trigger("second", KEY_ENTER)
	await _at_bank(1)
	_key(KEY_ENTER)
	_key(KEY_ESCAPE)
	print("已验证接缝 ", id, " ", seam)


## 在接缝草稿加墙、切端和撤销，验证就地试玩使用最新碰撞及起点安全策略，无参数、无返回值。
func _draft() -> void:
	var world := editor.assembly as World
	var id := world.neighbors.find(Vector2i(4, 5))
	var seam := world.seams[id]
	_key(KEY_J)
	_click_at(editor._world_box(seam).get_center())
	_key(KEY_R)
	_key(KEY_3)
	var doc := editor.document as Edits
	var original := world.snapshot()
	var x := seam.get_center().x
	for y in range(seam.position.y, seam.end.y - 1):
		_paint_at(Vector2i(x, y), MOUSE_BUTTON_LEFT)
	var capture := [doc.snapshot(), doc.history.duplicate(true), doc.future.duplicate(true), editor._offset, editor._scale, editor._tool]
	await _capture("trial_draft_before")
	_key(KEY_ENTER)
	await _at_bank(0)
	Input.action_press("move_right")
	await _settle(210)
	Input.action_release("move_right")
	var actor := editor.lab.get_node("Player") as CharacterBody2D
	_expect(actor.position.x < x * doc.size and editor.trial.stage == Trial.Stage.OUTBOUND, "角色穿过了未保存的手绘墙")
	await _capture("trial_draft_wall")
	_key(KEY_TAB)
	await _at_bank(1)
	Input.action_press("move_left")
	await _settle(210)
	Input.action_release("move_left")
	_expect(actor.position.x > (x + 1) * doc.size and editor.trial.stage == Trial.Stage.OUTBOUND, "换端后未正确阻挡")
	actor.position.y = doc.terrain.bounds.end.y + 200
	await _at_bank(1)
	_key(KEY_ESCAPE)
	_expect(capture == [doc.snapshot(), doc.history, doc.future, editor._offset, editor._scale, editor._tool], "退出后画笔、取景、历史或草稿变化")
	await _capture("trial_draft_after")
	for i in range(3):
		_key(KEY_Z, true)
	_expect(doc.edits.is_empty() and doc.future.size() == 3, "试玩影响笔画历史")
	_key(KEY_ENTER)
	await _at_bank(1)
	await _walk_to("move_left", Trial.Stage.RETURNING)
	_key(KEY_ESCAPE)
	_expect(doc.future.size() == 3 and world.snapshot() == original, "试跑写入历史或拼图")
	# 用极端草稿封住左侧所有候选落点，不能将角色塞进墙内或传送到另一侧。
	for col in range(seam.position.x - 8, seam.position.x):
		for row in range(seam.end.y - 6, seam.end.y + 2):
			doc.paint(Vector2i(col, row), Edits.WALL)
	editor._act("first")
	_expect(not editor.playing and editor._notice.contains("无安全落点"), "缺少安全落点时误进入试玩")
	editor._act("second")
	await _at_bank(1)
	_key(KEY_TAB)
	await _at_bank(1)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)


## 在独立测试目录运行，默认覆盖一横一竖和草稿碰撞，传入全测选项时覆盖全部接缝，无参数，返回进程状态。
func _run() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	editor = load("res://scripts/pcg/floor/map_workshop.gd").new()
	layer.add_child(editor)
	editor.setup(layer, {}, "qa")
	editor.storage = "user://test-trial-%d/" % Time.get_ticks_usec()
	editor.open_lab()
	await physics_frame
	_key(KEY_S, true)
	_key(KEY_G)
	_key(KEY_S, true)
	var world := editor.assembly as World
	var ids := [world.neighbors.find(Vector2i(4, 5)), world.neighbors.find(Vector2i(1, 4))]
	if "--sweep" in OS.get_cmdline_user_args():
		ids = range(world.seams.size())
	for id in ids:
		await _cross(id)
	await _draft()
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	for name in ["lab-1.json", "world-1.json"]:
		DirAccess.remove_absolute(editor.storage + name)
	DirAccess.remove_absolute(editor.storage)
	print("就地试玩测试错误数 ", failures)
	quit(0 if failures == 0 else 1)
