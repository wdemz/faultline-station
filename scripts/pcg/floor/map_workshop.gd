extends Control
## 当前地图用原地形图层，实验地图用独立二维世界。暂停期间只有实验角色可以活动。

const Edits = preload("res://scripts/pcg/floor/terrain_edits.gd")
const RouteCheck = preload("res://scripts/pcg/floor/route_check.gd")
const Repair = preload("res://scripts/pcg/floor/route_repair.gd")
const Assembly = preload("res://scripts/pcg/floor/map_assembly.gd")
const WorldCheck = preload("res://scripts/pcg/floor/world_route_check.gd")
const WorldRepair = preload("res://scripts/pcg/floor/world_route_repair.gd")
const EditTarget = preload("res://scripts/pcg/floor/world_edit_target.gd")
const SeamTrial = preload("res://scripts/pcg/floor/seam_trial.gd")
const RED := Color("#ff525c")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const Demo = preload("res://scenes/pcg/floor/test_floor_pcg.tscn")
const DIRECTORY := "user://floor-pcg/"
const TOOLS := ["擦除", "平台", "地面", "墙体", "还原"]
var live: Edits
var document: Edits
var lab: Node2D
var preview: SubViewport
var assembly: Assembly
var edit_target: EditTarget
var _pick_seam := false
var _first_panel := -1
var _center_document: Edits
var _center_scale: float
var _center_offset: Vector2
var _editor_preview: SubViewport
var _editor_lab: Node2D
var _test_preview: SubViewport
const WORLD_UNIT := 3
const WORLD_ORIGIN := Vector2i(41, 49) - Assembly.WORLD.position * WORLD_UNIT
var playing := false
var trial: SeamTrial
var _last_side := 0
var check: RouteCheck
var repair: Repair
var seam_repair: WorldRepair
var _changed := {}
var _result := ""
var _check_grid: Control
var slot := 1
var storage := DIRECTORY
var _was_paused := false
var _from_level := false
var _actor: CharacterBody2D
var _tool := Edits.PLATFORM
var _mouse := Vector2.ZERO
var _buttons := {}
var _stroke := {}
var _previous := Vector2i.ZERO
var _brush := 0
var _notice := ""
var _confirm := ""
var _timeout := 0
var _scale := 1.0
var _offset := Vector2.ZERO


## 接收关卡 level、地形配置 data 与分区编号 id，安装当前地图的可恢复修改，无返回值。
func setup(level: Node, data: Dictionary, id: String) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_to_group("terrain_workshop")
	hide()
	_actor = level.get_node_or_null("Player")
	var terrain := level.get_node_or_null("Terrain")
	if "--floor-workshop" in OS.get_cmdline_user_args() and level.has_node("Title"):
		open_lab.call_deferred()
	if terrain and terrain.has_node("Ground") and terrain.has_node("Walls") and _actor:
		live = Edits.new()
		live.bind(terrain, int(data.get("tile_size", 32)), storage + "level-" + id.validate_filename() + ".json")
		if not live.edits.is_empty():
			_actor.collision_mask |= 32


## 打开当前地图，记住进入前的暂停状态，无参数、无返回值。
func open_level() -> void:
	if not live:
		open_lab()
		return
	_was_paused = get_tree().paused
	get_tree().paused = true
	document = live
	_notice = ""
	_confirm = ""
	show()
	queue_redraw()


## 启动新的独立物理世界，保存当前场景的编辑上下文，无参数、无返回值。
func open_lab() -> void:
	_from_level = visible and document == live and live != null
	if not visible:
		_was_paused = get_tree().paused
	get_tree().paused = true
	_create_preview()
	_open_slot()
	show()
	queue_redraw()


## 创建独立视口和原版角色，避免拼图试玩与单图编辑使用同一组碰撞，无参数、无返回值。
func _create_preview() -> void:
	preview = SubViewport.new()
	preview.size = Vector2i(size)
	preview.disable_3d = true
	preview.world_2d = World2D.new()
	preview.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(preview)
	lab = Demo.instantiate()
	lab.get_node("Player/Camera2D").process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	lab.process_mode = PROCESS_MODE_DISABLED
	preview.add_child(lab)


## 载入当前实验槽位的种子和局部修改，并调整全图取景，无参数、无返回值。
func _open_slot() -> void:
	_clear_check()
	var terrain := lab.get_node("Terrain")
	if document and document != live:
		document.apply({"seed": 6720 + slot, "tiles": {}})
	elif slot != 1:
		terrain.seed = 6720 + slot
		terrain.regenerate()
	document = Edits.new()
	document.bind(terrain, terrain.tile_size, storage + "lab-%d.json" % slot)
	_notice = ""
	_confirm = ""
	_fit()


## 根据实际场景边界计算缩放和图心，重置实验角色，无参数、无返回值。
func _fit() -> void:
	_clear_check()
	var area: Rect2i = lab.get_node("Terrain").bounds
	_scale = minf((size.x - 36) / area.size.x, (size.y - 76) / area.size.y)
	_offset = (size * 0.5 - Vector2(area.get_center()) * _scale).round()
	lab.reset_player()


## 接收工具栏操作 action，对可能丢失草稿的操作进行二次确认，返回是否继续。
func _confirmed(action: String) -> bool:
	if document.snapshot() == document.saved or (_confirm == action and Time.get_ticks_msec() < _timeout):
		_confirm = ""
		return true
	_confirm = action
	_message("尚未保存，再按一次放弃改动，或 Ctrl+S 保存")
	return false


## 退出实验或当前编辑，恢复进入前的场景与暂停状态，无参数、无返回值。
func _leave() -> void:
	if lab:
		if not _confirmed("leave"):
			return
		_clear_check()
		preview.queue_free()
		preview = null
		lab = null
		document = live
		if _from_level:
			_notice = ""
			queue_redraw()
			return
	hide()
	get_tree().paused = _was_paused


## 输入反馈文本 text，展示短时提示，无返回值。
func _message(text: String) -> void:
	_notice = text
	_timeout = Time.get_ticks_msec() + 3500
	queue_redraw()


## 输入屏幕坐标 point，返回地形局部格坐标。
func _cell(point: Vector2) -> Vector2i:
	var p := (point - _offset) / _scale if lab else document.terrain.get_global_transform_with_canvas().affine_inverse() * point
	return Vector2i((p / document.size).floor())


## 输入地形格坐标 at，返回当前取景下的屏幕矩形。
func _box(at: Vector2i) -> Rect2:
	var rect := Rect2(Vector2(at * document.size), Vector2.ONE * document.size)
	if lab:
		return Rect2(rect.position * _scale + _offset, rect.size * _scale)
	return document.terrain.get_global_transform_with_canvas() * rect


## 输入目标格 at，避免越过实验边界、遮住角色或移除出生支点，无返回值。
func _paint(at: Vector2i) -> void:
	var cell := Rect2i(at * document.size, Vector2i.ONE * document.size)
	if edit_target and edit_target.mode == EditTarget.Mode.SEAM:
		if not assembly.can_paint_seam(edit_target.seam, at):
			return
	elif lab:
		var terrain = lab.get_node("Terrain")
		if not terrain.bounds.grow(-document.size).encloses(cell):
			return
		if cell.intersects(Rect2i(terrain.spawn_feet - Vector2i(12, 36), Vector2i(24, 40))):
			return
	elif _actor:
		var center := document.terrain.to_local(_actor.global_position)
		if Rect2(cell).intersects(Rect2(center - Vector2(12, 17), Vector2(24, 35))):
			return
	if document.paint(at, _brush):
		if not edit_target:
			_clear_check()
		if not lab and _brush == Edits.PLATFORM:
			_actor.collision_mask |= 32


## 输入鼠标目标格 at，沿前后采样点之间的直线补齐连续笔画，无返回值。
func _line(at: Vector2i) -> void:
	var delta := (at - _previous).abs()
	var steps := maxi(1, maxi(delta.x, delta.y))
	for i in range(1, steps + 1):
		_paint(Vector2i(Vector2(_previous).lerp(at, float(i) / steps).round()))
	_previous = at


## 结束当前笔画，按一次拖动记一项撤销，无参数、无返回值。
func _finish() -> void:
	if not _stroke.is_empty():
		document.remember(_stroke)
		_stroke = {}
		_confirm = ""


## 同步当前地形并启动完整角色跑图，复测时沿用缓存画布，无参数、无返回值。
func _start_check() -> void:
	_notice = ""
	_confirm = ""
	_result = ""
	if not _check_grid:
		_check_grid = Control.new()
		_check_grid.mouse_filter = MOUSE_FILTER_IGNORE
		_check_grid.show_behind_parent = true
		_check_grid.draw.connect(_draw_grid.bind(_check_grid))
		add_child(_check_grid)
	_check_grid.queue_redraw()
	check = RouteCheck.new()
	check.begin(lab, document)


## 使用最近一次有效报告试放补丁，有改动才自动复跑，无参数、无返回值。
func _repair() -> void:
	if not check or check.phase != RouteCheck.DONE:
		_message("请先按 T 跑图")
		return
	if check.problems.is_empty():
		_message("没有需要修复的红标")
		return
	repair = Repair.new()
	if not repair.prepare(document, check):
		repair = null
		_message("未找到安全的局部改法")
		return
	_changed = repair.changes
	_start_check()


## 恢复修复前的地形和报告，不写入历史。输入 text 为回退提示，无返回值。
func _rollback(text: String) -> void:
	check.release()
	repair.cancel()
	check = repair.original
	repair = null
	_changed = {}
	_result = ""
	_check_grid.queue_redraw()
	_message(text)


## 对复测结果作取舍，撤回无效组后再次复测，成功的整批修改只占一次撤销，无参数、无返回值。
func _finish_repair() -> void:
	if repair.verify(check):
		_start_check()
	elif repair.changes.is_empty():
		_rollback("复测无改善，已还原")
	else:
		var fixed := repair.original.problems.size() - check.problems.size()
		_result = "修复 %d 处 · 改 %d 格" % [fixed, repair.changes.size()]
		if not check.problems.is_empty():
			_result += " · 余 %d" % check.problems.size()
		repair = null


## 接收命令 action，执行画笔选择、保存、重建、回退和试玩，无返回值。
func _act(action: String) -> void:
	_finish()
	if edit_target:
		_part_action(action)
	elif assembly:
		_world_action(action)
	elif action == "world" and lab:
		var next_world := Assembly.new()
		var error := next_world.open(document, slot, storage)
		if error == OK:
			_clear_check()
			assembly = next_world
			_buttons.clear()
			_confirm = ""
			_notice = ""
		else:
			_message("请先按 Ctrl+S 保存当前图" if error == ERR_UNCONFIGURED else "拼图数据异常，保留原文件")
	elif action == "run" and lab:
		_clear_check()
		_start_check()
	elif action == "repair" and lab:
		_repair()
	elif action.is_valid_int():
		_tool = int(action)
	elif action == "save":
		var result := document.save()
		_message("地图已保存" if result == OK else "保存失败，原文件保留")
	elif action in ["undo", "redo"]:
		if document.undo(action == "redo") and lab:
			_fit()
	elif action in ["new", "reset"]:
		var before := document.snapshot()
		var next := document.layout_seed + 1 if action == "new" else document.layout_seed
		document.apply({"seed": next, "tiles": {}})
		document.remember(before)
		if lab:
			_fit()
	elif action == "lab":
		open_lab()
	elif action == "slot" and _confirmed("slot"):
		slot = slot % 9 + 1
		_open_slot()
	elif action == "play" and lab:
		playing = not playing
		preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS if playing else SubViewport.UPDATE_DISABLED
		lab.process_mode = PROCESS_MODE_ALWAYS if playing else PROCESS_MODE_DISABLED
		if playing:
			lab.reset_player()
	elif action in ["leave", "play"]:
		_leave()
	queue_redraw()


## 输入单图或双图目标 target，打开独立编辑视口，保留之前的报告及原图编辑记录，无返回值。
func _open_part(target: EditTarget) -> void:
	edit_target = target
	_last_side = 0
	_pick_seam = false
	_first_panel = -1
	_center_document = document
	_center_scale = _scale
	_center_offset = _offset
	_editor_preview = preview
	_editor_lab = lab
	if _check_grid:
		_check_grid.hide()
	_create_preview()
	var terrain := lab.get_node("Terrain")
	if target.mode == EditTarget.Mode.SEAM:
		assembly.install(terrain, -1, target.seam)
	else:
		assembly.install(terrain, target.index)
	terrain.seed = assembly.parts[target.index].seed
	document = Edits.new()
	document.bind(terrain, terrain.tile_size, "")
	_notice = ""
	_confirm = ""
	_buttons.clear()
	if target.mode == EditTarget.Mode.ISSUE:
		_focus_part()
	else:
		_zoom_part(0.0)
	queue_redraw()


## 离开局部编辑并归还原图编辑上下文，保留修改前的报告以便取消时直接返回，无参数、无返回值。
func _close_part() -> void:
	preview.queue_free()
	preview = _editor_preview
	lab = _editor_lab
	document = _center_document
	_editor_preview = null
	_editor_lab = null
	_center_document = null
	edit_target = null
	_scale = _center_scale
	_offset = _center_offset
	if _check_grid:
		_check_grid.show()
	_buttons.clear()
	_confirm = ""
	_notice = ""
	queue_redraw()


## 约束图块取景，保证平移缩放时地形不丢出画面，无参数、无返回值。
func _clamp_part_view() -> void:
	var bounds: Rect2i = document.terrain.bounds
	var start := Vector2(bounds.position) * _scale
	var end := Vector2(bounds.end) * _scale
	var margin := Vector2(18, 38)
	for axis in range(2):
		var low := size[axis] - margin[axis] - end[axis]
		var high := margin[axis] - start[axis]
		_offset[axis] = clampf(_offset[axis], low, high) if low <= high else (low + high) * 0.5
	_offset = _offset.round()


## 将目标格或整段接缝放大，保留两端地形作为参照，无参数、无返回值。
func _focus_part() -> void:
	var center := Vector2(edit_target.focus) + Vector2.ONE * 0.5
	var pixels := 20.0
	if edit_target.mode == EditTarget.Mode.SEAM:
		var area := Rect2(assembly.seam_area(edit_target.seam))
		center = area.get_center()
		pixels = floorf(minf((size.x - 40) / (area.size.x + 4), (size.y - 76) / (area.size.y + 2)))
	_scale = pixels / document.size
	_offset = size * 0.5 - center * pixels
	_clamp_part_view()


## 输入滚轮倍率 factor，围绕鼠标所在的地形位置调整缩放，无返回值。
func _zoom_part(factor: float) -> void:
	var bounds: Rect2i = document.terrain.bounds
	var minimum := minf((size.x - 36) / bounds.size.x, (size.y - 76) / bounds.size.y)
	var at := (_mouse - _offset) / _scale
	_scale = clampf(_scale * factor, minimum, 40.0 / document.size)
	_offset = _mouse - at * _scale
	_clamp_part_view()


## 输入端点编号 side，从未保存的双图地形开始试玩。复用编辑视口，保留原取景和撤销栈，无返回值。
func _start_trial(side: int) -> void:
	var next := SeamTrial.new(assembly, edit_target.seam, document)
	if not next.points[side].is_finite():
		_message(next.label(side) + "附近无安全落点，请检查地形")
		return
	for layer in document.terrain.get_children():
		if layer is TileMapLayer:
			layer.update_internals()
	trial = next
	playing = true
	_confirm = ""
	_notice = ""
	_buttons.clear()
	preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	lab.process_mode = PROCESS_MODE_ALWAYS
	trial.restart(side)


## 结束本轮试玩，仅关闭角色物理和画面刷新，不重建文档，不改变编辑位置，无参数、无返回值。
func _stop_trial() -> void:
	_last_side = trial.side
	playing = false
	trial = null
	lab.process_mode = PROCESS_MODE_DISABLED
	preview.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_buttons.clear()
	_notice = ""
	queue_redraw()


## 接收试玩输入 event 与键位 key，允许换端、重来和返回，编辑操作在试玩期间停用，无返回值。
func _trial_input(event: InputEvent, key: Key) -> void:
	if event is InputEventMouse:
		_mouse = event.position
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for action in _buttons:
			if _buttons[action].has_point(event.position):
				key = {"switch": KEY_TAB, "retry": KEY_R, "back": KEY_ESCAPE}.get(action, KEY_NONE)
				break
	if key in [KEY_ESCAPE, KEY_ENTER, KEY_F2]:
		_stop_trial()
	elif key in [KEY_TAB, KEY_R]:
		var side := 1 - trial.side if key == KEY_TAB else trial.side
		if trial.restart(side):
			_notice = ""
		else:
			_message(trial.label(side) + "附近无安全落点")


## 输入局部编辑命令 action。成功保存后自动返回九宫格复测，写入失败保留草稿，无返回值。
func _part_action(action: String) -> void:
	if action in ["play", "first", "second"] and edit_target.mode == EditTarget.Mode.SEAM:
		_start_trial(_last_side if action == "play" else int(action == "second"))
	elif action.is_valid_int():
		_tool = int(action)
	elif action in ["undo", "redo"]:
		document.undo(action == "redo")
		_confirm = ""
	elif action == "focus":
		_focus_part()
	elif action == "fit":
		_zoom_part(0.0)
	elif action == "leave":
		if _confirmed("leave"):
			_close_part()
	elif action == "slot" and edit_target.mode == EditTarget.Mode.ISSUE and edit_target.seam >= 0:
		if not document.edits.is_empty():
			_message("请先保存，或按 Esc 放弃草稿")
			return
		var target := edit_target
		_close_part()
		target.other_bank()
		_open_part(target)
	elif action == "save":
		var count := document.edits.size()
		var index := edit_target.index
		var pair_edit := edit_target.mode == EditTarget.Mode.SEAM
		var error := assembly.save_seam(edit_target.seam, document.edits) if pair_edit else assembly.save_part(index, document.edits)
		if error != OK:
			_message("保存失败，已保留编辑草稿")
			return
		_close_part()
		_clear_check()
		_start_world_check()
		_result = "%s已同步 · 改 %d 格" % ["接缝" if pair_edit else EditTarget.NAMES[index] + "图", count]


## 用独立的拼图视口测试真实角色，原图和手动试玩状态不受影响，无返回值。
func _start_world_check() -> void:
	if not _check_grid:
		_check_grid = Control.new()
		_check_grid.mouse_filter = MOUSE_FILTER_IGNORE
		_check_grid.show_behind_parent = true
		_check_grid.draw.connect(_world_base.bind(_check_grid))
		add_child(_check_grid)
	_check_grid.queue_redraw()
	var single_lab := lab
	var single_preview := preview
	_create_preview()
	_test_preview = preview
	var run := WorldCheck.new()
	run.start(lab, assembly)
	check = run
	lab = single_lab
	preview = single_preview
	_buttons.clear()


## 释放本次跨图测试使用的角色及碰撞，无参数、无返回值。
func _free_test_preview() -> void:
	if _test_preview:
		_test_preview.queue_free()
		_test_preview = null


## 对当前拼图报告中受阻的接缝做临时修复，启动全量复测，无参数、无返回值。
func _repair_world() -> void:
	var report := check as WorldCheck
	if not report or report.phase != WorldCheck.DONE:
		_message("请先按 T 跑图")
		return
	if report.problems.is_empty():
		_message("所有接缝均可往返" if report.surfaces.is_empty() else "接缝正常，图内红标请回单图修复")
		return
	var pending := WorldRepair.new()
	if not pending.prepare(report):
		_message("接缝内无安全改法，请检查单图")
		return
	seam_repair = pending
	_changed = pending.changes
	_start_world_check()


## 输入提示 text，取消大地图临时修复并恢复原有报告，无返回值。
func _cancel_world_repair(text: String) -> void:
	check.release()
	_free_test_preview()
	seam_repair.cancel()
	check = seam_repair.original
	seam_repair = null
	_changed = {}
	_result = ""
	_check_grid.queue_redraw()
	_message(text)


## 复测完成后撤回无效组、复跑或提交整批接缝修改，无参数、无返回值。
func _finish_world_repair() -> void:
	var report := check as WorldCheck
	if seam_repair.verify(report):
		_start_world_check()
	elif seam_repair.changes.is_empty():
		_cancel_world_repair("复测未改善，已还原")
	else:
		var fixed := seam_repair.original.problems.size() - report.problems.size()
		_result = "恢复往返 %d 处 · 改 %d 格 · 可撤销" % [fixed, _changed.size()]
		seam_repair = null


## 根据大地图命令 action 切换图块或试玩视口，独立管理拼图的存取和历史，无返回值。
func _world_action(action: String) -> void:
	if action == "pick_seam" or (_pick_seam and action == "leave"):
		_pick_seam = not _pick_seam
		_first_panel = -1
		_notice = ""
		_confirm = ""
		return
	_pick_seam = false
	_first_panel = -1
	if action == "leave":
		if assembly.dirty() and (_confirm != action or Time.get_ticks_msec() >= _timeout):
			_confirm = action
			_message("再按 Esc 放弃未保存拼图")
			return
		_clear_check()
		assembly = null
		_buttons.clear()
		_notice = ""
		_confirm = ""
		return
	_confirm = ""
	_notice = ""
	if action == "run":
		_clear_check()
		_start_world_check()
	elif action == "repair":
		_repair_world()
	elif action == "play":
		playing = not playing
		if playing:
			_editor_lab = lab
			_editor_preview = preview
			_create_preview()
			assembly.install(lab.get_node("Terrain"))
			lab.reset_player()
			lab.process_mode = PROCESS_MODE_ALWAYS
			preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		else:
			preview.queue_free()
			preview = _editor_preview
			lab = _editor_lab
			_editor_preview = null
			_editor_lab = null
	elif action == "save":
		_message("大地图已保存" if assembly.save() == OK else "保存失败，原文件保留")
	elif action in ["undo", "redo"]:
		_clear_check()
		assembly.undo(action == "redo")
	elif action.begins_with("panel"):
		var index := int(action.substr(5))
		if index == Assembly.CENTER:
			_message("中心图可编辑，不能替换")
		else:
			assembly.selected = index
			if _check_grid:
				_check_grid.queue_redraw()
	elif action == "new" or action.is_valid_int():
		if not assembly.replace(0 if action == "new" else int(action)):
			_message("此图槽尚未保存或无法读取")
		else:
			_clear_check()


## 接受大地图界面的按键 key 与组合键 ctrl，返回对应命令名称，未绑定时返回空字符串。
func _world_key(key: Key, ctrl: bool) -> String:
	if key >= KEY_1 and key <= KEY_9:
		return str(key - KEY_1 + 1)
	if ctrl:
		return {KEY_S: "save", KEY_Z: "undo", KEY_Y: "redo"}.get(key, "")
	return {KEY_J: "pick_seam", KEY_T: "run", KEY_F: "repair", KEY_ENTER: "play", KEY_N: "new", KEY_ESCAPE: "leave", KEY_G: "leave"}.get(key, "")


## 输入鼠标位置 point，返回可点击的通道编号，未命中时返回负一。
func _seam_at(point: Vector2) -> int:
	for i in range(assembly.seams.size()):
		var rect := _world_box(assembly.seams[i])
		if rect.grow(4).has_point(point) or rect.get_center().distance_to(point) <= 9:
			return i
	return -1


## 输入接缝编号 id，打开按整数格位置拼合的相邻两图，无返回值。
func _open_seam(id: int) -> void:
	var target := EditTarget.new()
	target.select_seam(assembly, id)
	_open_part(target)


## 输入鼠标事件 event，处理九宫格选图、直接编辑和相邻配对，返回是否已消费点击。
func _world_click(event: InputEventMouseButton) -> bool:
	if event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return false
	var at := (_mouse - Vector2(WORLD_ORIGIN)) / WORLD_UNIT
	var cell := Vector2i(at.floor())
	if not Assembly.WORLD.has_point(cell):
		return false
	var pos := cell - Assembly.WORLD.position
	var panel := floori(float(pos.y) / Assembly.PANEL.size.y) * 3 + floori(float(pos.x) / Assembly.PANEL.size.x)
	if event.button_index == MOUSE_BUTTON_RIGHT:
		_act("panel%d" % panel)
		return true
	if _pick_seam:
		var id := _seam_at(_mouse)
		if id >= 0:
			_open_seam(id)
		elif _first_panel == -1 or _first_panel == panel:
			_first_panel = panel if _first_panel == -1 else -1
			_notice = ""
		else:
			id = assembly.neighbors.find(Vector2i(mini(_first_panel, panel), maxi(_first_panel, panel)))
			if id >= 0:
				_open_seam(id)
			else:
				_message("请选择上下或左右相邻的图块")
		return true
	var target := EditTarget.new()
	if not check or not target.locate(check as WorldCheck, at):
		target.select_panel(assembly, panel, cell)
	_open_part(target)
	return true


## 接收游戏输入 event，编辑时拦截关卡操作，试玩时继续使用角色原有按键，无返回值。
func _input(event: InputEvent) -> void:
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	if not visible:
		if key == KEY_F2 and not get_tree().paused:
			get_viewport().set_input_as_handled()
			open_level()
		return
	get_viewport().set_input_as_handled()
	if check and check.phase != RouteCheck.DONE:
		var undo_repair: bool = (repair != null or seam_repair != null) and key == KEY_Z and event.ctrl_pressed
		if undo_repair or key in [KEY_ESCAPE, KEY_T] or (event is InputEventMouseButton and event.pressed and Rect2(523, size.y - 27, 110, 24).has_point(event.position)):
			if seam_repair:
				_cancel_world_repair("已取消修复并还原")
			elif repair:
				_rollback("已取消修复并还原")
			else:
				_clear_check()
				_message("已停止跑图")
		return
	if playing:
		if trial:
			_trial_input(event, key)
		elif key in [KEY_ESCAPE, KEY_F2, KEY_ENTER]:
			_act("play")
		elif key == KEY_R:
			lab.reset_player()
		return
	if event is InputEventMouse:
		_mouse = event.position
		queue_redraw()
	if event is InputEventMouseButton:
		if not event.pressed:
			_finish()
			return
		if edit_target and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_finish()
			_zoom_part(1.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8)
			return
		if assembly and not edit_target and _world_click(event):
			return
		for action in _buttons:
			if _buttons[action].has_point(_mouse) and event.button_index == MOUSE_BUTTON_LEFT:
				_act(action)
				return
		if assembly and not edit_target:
			return
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and _mouse.y > 30 and _mouse.y < size.y - 30:
			_stroke = document.snapshot()
			_brush = Edits.ERASE if event.button_index == MOUSE_BUTTON_RIGHT else _tool
			_previous = _cell(_mouse)
			_paint(_previous)
	elif edit_target and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		_finish()
		_offset += event.relative
		_clamp_part_view()
	elif event is InputEventMouseMotion and not _stroke.is_empty():
		if _mouse.y > 30 and _mouse.y < size.y - 30:
			_line(_cell(_mouse))
	elif key != KEY_NONE:
		if assembly and not edit_target:
			var command := _world_key(key, event.ctrl_pressed)
			if command:
				_act(command)
			return
		match key:
			KEY_R:
				if edit_target: _act("focus")
			KEY_G:
				if lab: _act("world")
			KEY_F:
				if lab: _act("repair")
			KEY_T:
				if lab: _act("run")
			KEY_ESCAPE: _act("leave")
			KEY_F2, KEY_ENTER: _act("play")
			KEY_S:
				if event.ctrl_pressed: _act("save")
			KEY_Z:
				if event.ctrl_pressed: _act("undo")
			KEY_Y:
				if event.ctrl_pressed: _act("redo")
			KEY_N: _act("new" if lab else "lab")
			KEY_TAB:
				if lab: _act("slot")
			KEY_1, KEY_2, KEY_3: _act(str(key - KEY_1 + 1))
			KEY_4: _act("0")
			KEY_5: _act("4")


## 清除过期结果或取消进行中的测试，归还实验角色，无参数、无返回值。
func _clear_check() -> void:
	_changed = {}
	_result = ""
	if check:
		check.release()
		check = null
	_free_test_preview()
	if _check_grid:
		_check_grid.hide()
		_check_grid.queue_free()
		_check_grid = null


## 接收固定帧时长 _delta，在物理帧内安全执行角色试跳并刷新进度，无返回值。
func _physics_process(_delta: float) -> void:
	if trial:
		trial.advance()
		return
	if check and check.phase != RouteCheck.DONE:
		check.advance()
		if assembly and check.phase == RouteCheck.DONE:
			_free_test_preview()
			if seam_repair:
				_finish_world_repair()
		if repair and check.phase == RouteCheck.DONE:
			_finish_repair()
		queue_redraw()


## 输入帧时长 delta，刷新提示和试玩画面，实验角色坠出地图时回到起点，无返回值。
func _process(_delta: float) -> void:
	if not visible:
		return
	if playing and not trial and lab.get_node("Player").position.y > lab.get_node("Terrain").bounds.end.y + 96:
		lab.reset_player()
	if not _notice.is_empty() and Time.get_ticks_msec() >= _timeout:
		_notice = ""
		queue_redraw()
	if playing:
		queue_redraw()


## 输入控件标识 id、文字 label、位置 x 和 y、宽度 w 与选中状态 active，绘制可点击命令，无返回值。
func _button(id: String, label: String, x: int, y: int, w: int, active := false) -> void:
	var box := Rect2(x, y, w, 22)
	_buttons[id] = box
	draw_rect(box, Color("#285450") if active else Color("#293c51") if box.has_point(_mouse) else Color("#1c2a3c"))
	if active:
		draw_rect(box, Style.SEA, false)
	Style.caption(self, label, x + w * 0.5, y + 15, 11, Style.SEA if active else Style.PAPER)


## 绘制真实脚底轨迹、当前角色与红色问题标记，无参数，返回鼠标指向的具体问题说明。
func _draw_check() -> String:
	var hover := ""
	for p in _changed:
		var tile := _box(p)
		draw_rect(tile, Color(Style.GOLD, 0.20))
		draw_rect(tile, Style.GOLD, false, 1.2)
		if tile.has_point(_mouse):
			hover = "%s · 格 (%d, %d)" % ["补踏板" if _changed[p] == Edits.PLATFORM else "清障", p.x, p.y]
	if check.phase == RouteCheck.TOUR and check.trail.size() > 1:
		var points := PackedVector2Array()
		for i in range(maxi(0, check.trail.size() - 100), check.trail.size()):
			points.append(check.trail[i] * _scale + _offset)
		draw_polyline(points, Color("#ffda8eae"), 1.6, true)
		var pos := check.feet * _scale + _offset
		draw_circle(check.goal * _scale + _offset, 5, Style.GOLD, false, 1.5, true)
		draw_rect(Rect2(pos - Vector2(4, 11), Vector2(8, 11)), Style.SEA)
		draw_rect(Rect2(pos - Vector2(2, 9), Vector2(6, 3)), Style.INK)
	for wall in check.barriers:
		var block := _box(wall.position).merge(_box(wall.end - Vector2i.ONE))
		draw_rect(block, Color(RED, 0.56))
		draw_rect(block, RED, false)
		if block.has_point(_mouse):
			hover = "此处直行受阻  ·  格 (%d, %d)" % [wall.position.x, wall.end.y - 1]
	for surface: Rect2i in check.problems:
		var kind: int = check.problems[surface]
		var area := _box(surface.position).merge(_box(surface.end - Vector2i.ONE))
		area.position.y -= 3
		area.size.y = 7
		draw_rect(area, RED)
		var center := Vector2(area.get_center().x, area.position.y - 6)
		draw_circle(center, 6, Color("#981e35"))
		Style.caption(self, ["↑", "×", "回"][kind], center.x, center.y + 4, 10, Color.WHITE)
		if area.grow(5).has_point(_mouse) or center.distance_to(_mouse) < 8:
			hover = "%s  ·  格 (%d, %d)" % [RouteCheck.LABELS[kind], surface.position.x, surface.position.y]
	return hover


## 在传入的画布 canvas 上绘制当前真实格子，不包含跑图状态和工具栏，无返回值。
func _draw_grid(canvas: Control) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, size), Style.INK if lab else Color("#07121f80"))
	var first := _cell(Vector2.ZERO)
	var last := _cell(size)
	if lab:
		var area: Rect2i = document.terrain.bounds
		first = first.max(area.position / document.size)
		last = last.min(area.end / document.size - Vector2i.ONE)
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			var at := Vector2i(x, y)
			var rect := _box(at)
			canvas.draw_rect(rect, Color("#91c7de20"), false, 1)
			var kind := document.kind(at)
			if kind != Edits.ERASE:
				var color: Color = Edits.COLORS[kind]
				if kind == Edits.PLATFORM:
					rect.size.y = maxf(2.0, rect.size.y * 0.24)
				canvas.draw_rect(rect, Color(color.darkened(0.42), 1.0 if lab else 0.68))
				canvas.draw_line(rect.position, rect.position + Vector2(rect.size.x, 0), color)


## 输入格子矩形 area，返回其在大地图缩略图上的坐标。
func _world_box(area: Rect2i) -> Rect2:
	return Rect2(WORLD_ORIGIN + area.position * WORLD_UNIT, area.size * WORLD_UNIT)


## 输入绘图控件 canvas，缓存静态拼图地形，进度更新时只重画轨迹等动态内容，无返回值。
func _world_base(canvas: Control) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, size), Style.INK)
	for i in range(9):
		var box := _world_box(Rect2i(Assembly.offset(i) + Assembly.PANEL.position, Assembly.PANEL.size))
		var active := i == assembly.selected
		canvas.draw_rect(box, Color("#153539") if active else Color("#261f25") if i == Assembly.CENTER else Color("#111e2e"))
		canvas.draw_rect(box.grow(-1), Color("#304157"), false, 1)
	for p in assembly.cells:
		var kind: int = assembly.cells[p]
		var tile := _world_box(Rect2i(p, Vector2i.ONE))
		if kind == Edits.PLATFORM:
			tile.size.y = 1
		canvas.draw_rect(tile, Edits.COLORS[kind].darkened(0.42 if kind != Edits.PLATFORM else 0.0))
	for seam in assembly.seams:
		canvas.draw_rect(_world_box(seam), Color(Style.GOLD, 0.29))


## 输入世界格区域 rect，返回编辑视口内的屏幕范围。
func _edit_box(rect: Rect2i) -> Rect2:
	return _box(rect.position).merge(_box(rect.end - Vector2i.ONE))


## 为相邻两图标注方位、两端试玩落点、可绘接缝与鼠标位置，无参数、无返回值。
func _draw_pair() -> void:
	var id := edit_target.seam
	var pair := assembly.neighbors[id]
	var zone := _edit_box(assembly.seam_area(id))
	for i in [pair.x, pair.y]:
		var rect := _edit_box(assembly.region(i))
		var tint := Style.SEA if i == pair.x else Color("#99bfff")
		draw_rect(rect, Color(tint, 0.6), false)
		var label := rect.position + Vector2(3, 3)
		var tag := Rect2(label, Vector2(47, 16))
		if Rect2(0, 30, size.x, size.y - 60).encloses(tag):
			draw_rect(tag, Color("#08101eef"))
			Style.caption(self, EditTarget.NAMES[i] + "图", label.x + 23, label.y + 12, 10, tint)
	draw_rect(zone, Color(Style.GOLD, 0.1))
	draw_rect(zone.grow(0.5), Style.GOLD, false, 1.5)
	var locations := SeamTrial.new(assembly, id, document)
	for side in range(2):
		if locations.points[side].is_finite():
			var landing := locations.points[side] * _scale + _offset
			Style.gem(self, landing - Vector2(0, 4), 3, Style.SEA if side == 0 else Color("#99bfff"), 1.2)
	var hovered := _cell(_mouse)
	if assembly.can_paint_seam(id, hovered):
		draw_rect(_box(hovered), Color.WHITE, false, 1.5)


## 绘制单图或接缝、定位框和局部编辑工具栏，无参数、无返回值。
func _draw_part() -> void:
	_draw_grid(self)
	var pair_edit := edit_target.mode == EditTarget.Mode.SEAM
	if pair_edit:
		_draw_pair()
	else:
		var target := _box(edit_target.focus)
		var color := RED if edit_target.mode == EditTarget.Mode.ISSUE else Style.SEA
		if document.edits.has(edit_target.focus):
			color = Style.GOLD
		draw_rect(target, Color(color, 0.22))
		draw_rect(target.grow(1), color, false, 2)
		for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var point: Vector2 = target.get_center() + dir * (target.size.x * 0.5 + 4)
			draw_line(point, point + dir * 6, color, 2)
		var hovered := _cell(_mouse)
		if document.terrain.bounds.grow(-document.size).has_point(hovered * document.size):
			draw_rect(_box(hovered).grow(-1), Color.WHITE, false)
	for p in document.edits:
		draw_rect(_box(p).grow(-1), Style.GOLD, false, 1)
	draw_rect(Rect2(0, 0, size.x, 30), Style.INK)
	draw_rect(Rect2(0, size.y - 30, size.x, 30), Style.INK)
	var title := "接缝编辑" if pair_edit else "%s图 · 局部" % EditTarget.NAMES[edit_target.index]
	Style.caption(self, title + (" *" if not document.edits.is_empty() else ""), 48, 19, 12, Style.GOLD)
	var tools := [1, 2, 3, 0, 4]
	for i in range(5):
		_button(str(tools[i]), "%d %s" % [i + 1, TOOLS[tools[i]]], 96 + i * 54, 4, 51, _tool == tools[i])
	_button("undo", "撤销", 368, 4, 40)
	_button("redo", "重做", 411, 4, 40)
	_button("save", "保存大图并复测", 454, 4, 102, true)
	_button("leave", "Esc 返回", 559, 4, 74)
	var bottom := int(size.y) - 26
	_button("focus", "R 放大接缝" if pair_edit else "R 定位", 6, bottom, 81 if pair_edit else 53)
	_button("fit", "双图总览" if pair_edit else "全图", 90 if pair_edit else 62, bottom, 72 if pair_edit else 45)
	if edit_target.mode == EditTarget.Mode.ISSUE and edit_target.seam >= 0:
		_button("slot", "Tab 另一端", 110, bottom, 77)
	var hint := "%s  ·  格 (%d, %d)    滚轮缩放  中键拖动  Ctrl+S 保存" % [edit_target.reason, edit_target.focus.x, edit_target.focus.y]
	if pair_edit:
		var pair := assembly.neighbors[edit_target.seam]
		var vertical := pair.y - pair.x == 3
		_button("first", "上端试玩" if vertical else "左端试玩", 168, bottom, 70, _last_side == 0)
		_button("second", "下端试玩" if vertical else "右端试玩", 242, bottom, 70, _last_side == 1)
		hint = "%s   ·   金框内绘制   ·   Enter 就地试玩" % edit_target.reason
	Style.caption(self, _notice if _notice else hint, 475 if pair_edit else 410, bottom + 15, 11, Style.GOLD if _notice else Style.PAPER)


## 在角色相机上绘制目标落点或屏外方向、当前往返进度与操作按钮，无参数、无返回值。
func _draw_trial() -> void:
	var end := trial.destination()
	if trial.stage != SeamTrial.Stage.COMPLETE and trial.points[end].is_finite():
		var point: Vector2 = document.terrain.get_global_transform_with_canvas() * trial.points[end]
		var safe := Rect2(23, 68, size.x - 46, size.y - 103)
		var at := point.clamp(safe.position, safe.end)
		if safe.has_point(point):
			draw_line(point - Vector2(13, 1), point + Vector2(13, -1), Style.GOLD, 2)
			Style.gem(self, point - Vector2(0, 12), 4, Style.GOLD, 1.4)
		else:
			var dir := (point - at).normalized()
			draw_colored_polygon(PackedVector2Array([at + dir * 7, at - dir * 4 + dir.orthogonal() * 6,
				at - dir * 4 - dir.orthogonal() * 6]), Style.GOLD)
		var label := at - Vector2(0, 19)
		draw_rect(Rect2(label - Vector2(18, 12), Vector2(36, 16)), Color("#0b1221df"))
		Style.caption(self, trial.label(end), label.x, label.y, 11, Style.GOLD)
	draw_rect(Rect2(0, 0, size.x, 29), Color("#0b1221ec"))
	Style.caption(self, "就地试玩", 42, 19, 12, Style.SEA)
	Style.caption(self, _notice if _notice else trial.status(), 203, 19, 12, Style.SEA if trial.stage == SeamTrial.Stage.COMPLETE else Style.GOLD)
	_button("switch", "Tab 换到" + trial.label(1 - trial.side), 345, 3, 102, true)
	_button("retry", "R 重来", 451, 3, 69)
	_button("back", "Esc 返回编辑", 524, 3, 109)
	draw_rect(Rect2(0, size.y - 21, size.x, 21), Color("#0b1221d9"))
	Style.caption(self, "A / D 移动    空格跳跃    S 下穿    ·    到达金色标记后原路返回", size.x / 2, size.y - 6, 11, Style.PAPER)


## 输入跨图报告 report，绘制双向检查结果、角色脚印和受阻方向，返回悬停提示。
func _world_marks(report: WorldCheck) -> String:
	var hint := ""
	for area in report.surfaces:
		draw_rect(_world_box(area), RED)
		if _world_box(area).grow(1).has_point(_mouse):
			hint = "落脚面异常  ·  点击定位编辑"
	for i in range(assembly.seams.size()):
		var box := _world_box(assembly.seams[i])
		if i == report.active_seam:
			draw_rect(box.grow(1), Style.GOLD, false, 2)
		if report.completed < (i + 1) * 2:
			continue
		var missing := WorldCheck.BOTH ^ report.passed[i]
		var color := RED if missing else Style.SEA
		draw_rect(box, Color(color, 0.36))
		draw_rect(box, color, false)
		if missing:
			var center := box.get_center()
			draw_circle(center, 7, Color("#a31c36"))
			Style.caption(self, "×" if missing == WorldCheck.BOTH else "回", center.x, center.y + 4, 11, Color.WHITE)
		if box.grow(5).has_point(_mouse):
			hint = report.describe(i, missing if missing else WorldCheck.BOTH) + ("  走不通  ·  点击定位编辑" if missing else "  往返通过")
	if report.phase == WorldCheck.TOUR:
		var points := PackedVector2Array()
		for i in range(maxi(0, report.trail.size() - 100), report.trail.size()):
			points.append(Vector2(WORLD_ORIGIN) + report.trail[i] * WORLD_UNIT / document.size)
		if points.size() > 1:
			draw_polyline(points, Style.GOLD, 1.6, true)
		if points.size() > 0:
			draw_circle(points[-1], 3.5, Color.WHITE)
	for p in _changed:
		draw_rect(_world_box(Rect2i(p, Vector2i.ONE)).grow(0.5), Style.GOLD, false)
	return hint


## 标出十二处可以点击的接缝，若已选起点则提示其相邻地图，无参数、无返回值。
func _draw_seam_picker() -> void:
	var hover := _seam_at(_mouse)
	for i in range(assembly.seams.size()):
		var pair := assembly.neighbors[i]
		var rect := _world_box(assembly.seams[i])
		var center := rect.get_center()
		var tint := Style.GOLD if _first_panel < 0 or _first_panel in [pair.x, pair.y] else Style.STEEL
		if check and check.problems.has(assembly.seams[i]):
			tint = RED
		if i == hover:
			tint = Color.WHITE
			for index in [pair.x, pair.y]:
				draw_rect(_buttons["panel%d" % index].grow(-2), Style.SEA, false, 2)
		draw_rect(rect.grow(1), tint, false, 1)
		draw_circle(center, 8, Style.INK)
		draw_circle(center, 8, tint, false, 1.3, true)
		var axis := Vector2.RIGHT if pair.y == pair.x + 1 else Vector2.DOWN
		for sign_value: int in [-1, 1]:
			var tip := center + axis * sign_value * 5
			draw_line(center, tip, tint, 1.5)
			for side: int in [-1, 1]:
				draw_line(tip, tip - axis * sign_value * 3 + axis.orthogonal() * side * 3, tint, 1.5)
	if _first_panel >= 0:
		draw_rect(_buttons["panel%d" % _first_panel].grow(-3), Style.SEA, false, 2)


## 绘制九宫格、各图的往返状态与拼图操作按钮，无参数、无返回值。
func _draw_world() -> void:
	var report := check as WorldCheck
	var running := report and report.phase != WorldCheck.DONE
	if playing:
		return
	if not _check_grid:
		_world_base(self)
	Style.caption(self, "九宫格大地图" + ("  *" if assembly.dirty() else ""), 54, 20, 13, Style.GOLD)
	if not running:
		_button("run", "T 跑图测试", 109, 5, 79, true)
		_button("repair", "F 一键修复", 192, 5, 79, report != null and not report.problems.is_empty())
		_button("undo", "撤销", 275, 5, 48)
		_button("redo", "重做", 327, 5, 48)
		_button("save", "保存大地图", 379, 5, 88, true)
		_button("play", "Enter 试玩", 471, 5, 80)
		_button("leave", "Esc 返回", 555, 5, 78)
	for i in range(9):
		var part: Dictionary = assembly.parts[i]
		var box := _world_box(Rect2i(Assembly.offset(i) + Assembly.PANEL.position, Assembly.PANEL.size))
		_buttons["panel%d" % i] = box
		var corner := box.position
		var label := "图槽 %d" % part.slot if part.slot else "种子 %d" % part.seed
		if i == Assembly.CENTER:
			label = "中心  ·  " + label
		if not part.get("local", {}).is_empty():
			label = "中心 %d · 已改" % slot if i == Assembly.CENTER else label + " · 已改"
		var tint := Style.GOLD if i == Assembly.CENTER else Style.SEA if i == assembly.selected else Style.PAPER
		if report and report.inaccessible.has(i):
			tint = RED
			label = "无法返回" if report.inaccessible[i] == RouteCheck.Issue.TRAPPED else "中心不可达"
			draw_rect(box.grow(-1.5), RED, false, 2)
		elif i == assembly.selected or i == Assembly.CENTER:
			draw_rect(box.grow(-1.5), tint, false, 2)
		elif box.has_point(_mouse):
			draw_rect(box.grow(-1), tint, false)
		draw_rect(Rect2(corner + Vector2(3, 3), Vector2(85, 15)), Color("#08101edb"))
		Style.caption(self, label, corner.x + 45, corner.y + 14, 10, tint)
	Style.gem(self, Vector2(WORLD_ORIGIN + Assembly.HOME * WORLD_UNIT) - Vector2(0, 3), 3, Style.GOLD, 1.2)
	var detail := _world_marks(report) if report else ""
	if running:
		var prefix := "修复复测  ·  " if seam_repair else "保存后复测  ·  " if _result else ""
		Style.caption(self, prefix + report.status, 365, 20, 12, Style.GOLD)
		Style.caption(self, "逐条检查横桥与竖井    ·    从相邻两图的出生点双向实跑", 320, 42, 10, Style.STEEL)
		Style.caption(self, "绿色为往返通过    ·    红色为阻断或单向通行", 200, 346, 11, Style.SEA)
		_button("cancel", "Esc 取消修复" if seam_repair else "Esc 停止测试", 523, int(size.y)-26, 110)
		return
	var summary := report.status if report else "左键编辑图块    ·    右键选中外围图块进行替换    ·    J 编辑接缝"
	if report and report.surfaces.size():
		summary += "   ·   异常落脚面 %d" % report.surfaces.size()
	var tint := Style.STEEL
	if report:
		tint = Style.SEA if report.problems.is_empty() and report.surfaces.is_empty() else RED
	if _pick_seam:
		_draw_seam_picker()
		detail = "点击连接箭头，或依次选择两张相邻地图    ·    Esc 取消"
		if _first_panel >= 0:
			detail = "已选%s图    ·    请选择上下或左右相邻的图块    ·    Esc 取消" % EditTarget.NAMES[_first_panel]
		tint = Style.GOLD
	if _notice:
		detail = _notice
		tint = Style.GOLD
	Style.caption(self, detail if detail else summary, 320, 42, 11, tint)
	Style.caption(self, "导入图槽", 39, 336, 11, Style.PAPER)
	for i in range(1, 10):
		_button(str(i), str(i), 45 + 27 * i, 321, 24, FileAccess.file_exists(storage + "lab-%d.json" % i))
	_button("new", "N 换种子", 320, 321, 75, true)
	_button("pick_seam", "J 退出选缝" if _pick_seam else "J 接缝编辑", 399, 321, 82, _pick_seam)
	var footer := "右键选图 · 已选%s" % EditTarget.NAMES[assembly.selected]
	if report and (not report.problems.is_empty() or not report.surfaces.is_empty()):
		footer = "点击红标定位编辑"
	if _result:
		footer = _result
	if _pick_seam:
		footer = "选择接缝"
	Style.caption(self, footer, 559, 336, 10 if footer.length() > 13 else 11, Style.GOLD if _result else Style.SEA)


## 根据试玩角色的格坐标，在角落的九宫格中标出当前位置，无参数、无返回值。
func _draw_location() -> void:
	var actor := lab.get_node("Player") as CharacterBody2D
	var cell := actor.position / document.size - Vector2(Assembly.WORLD.position)
	var local := cell / Vector2(Assembly.PANEL.size)
	var index := clampi(floori(local.x), 0, 2) + 3 * clampi(floori(local.y), 0, 2)
	var origin := Vector2(size.x - 62, 26)
	draw_rect(Rect2(origin - Vector2(3, 3), Vector2(59, 35)), Color("#08101edd"))
	for i in range(9):
		var at := origin + Vector2(i % 3 * 18, floori(i / 3.0) * 10)
		draw_rect(Rect2(at, Vector2(17, 9)), Color("#266158") if i == index else Color("#2c3b50"))
		if i == Assembly.CENTER:
			draw_rect(Rect2(at, Vector2(17, 9)), Style.GOLD, false)
	draw_circle(origin + local * Vector2(18, 10), 2, Style.SEA)


## 按实际图层绘制可编辑网格、出生点、工具栏和命令反馈，无参数、无返回值。
func _draw() -> void:
	_buttons.clear()
	if playing:
		draw_texture_rect(preview.get_texture(), Rect2(Vector2.ZERO, size), false)
		if trial:
			_draw_trial()
			return
		draw_rect(Rect2(0, 0, size.x, 20), Color("#0b1221df"))
		if assembly:
			_draw_location()
		var back := "Esc 返回拼图" if assembly else "F2 返回编辑"
		Style.caption(self, "A / D 移动     空格 跳跃     S 下穿     R 回起点     " + back, size.x / 2, 14, 11, Style.SEA)
		return
	if edit_target:
		_draw_part()
		return
	if assembly:
		_draw_world()
		return
	if not _check_grid:
		_draw_grid(self)
	if lab:
		Style.gem(self, Vector2(lab.get_node("Terrain").spawn_feet) * _scale + _offset - Vector2(0, 6), 4, Style.GOLD, 1.4)
	var detail := _draw_check() if check else ""
	if not check or check.phase == RouteCheck.DONE:
		draw_rect(_box(_cell(_mouse)), Style.GOLD, false, 1)
	draw_rect(Rect2(0, 0, size.x, 30), Style.INK)
	draw_rect(Rect2(0, size.y - 30, size.x, 30), Style.INK)
	if check and check.phase != RouteCheck.DONE:
		var phase := "修复复测   ·   " if repair else "跑图测试   ·   "
		var prompt := "金框标出临时改动，复测通过后可一步撤销" if repair else "基础单跳  /  下穿平台  /  返回起点"
		Style.caption(self, phase + check.status, size.x / 2, 20, 13, Style.GOLD)
		Style.caption(self, prompt, 179, size.y - 11, 11, Style.SEA)
		_button("cancel", "Esc  取消修复" if repair else "Esc  停止测试", 523, int(size.y)-26, 110)
		return
	var title := "新地图实验  %d" % document.layout_seed if lab else "当前地图"
	Style.caption(self, title + (" *" if document.snapshot() != document.saved else ""), 66, 19, 12, Style.GOLD)
	var tools := [1, 2, 3, 0, 4]
	for i in range(5):
		_button(str(tools[i]), "%d %s" % [i+1, TOOLS[tools[i]]], 135+i*56, 4, 53, _tool == tools[i])
	_button("undo", "撤销", 417, 4, 36)
	_button("redo", "重做", 456, 4, 36)
	_button("reset", "重置", 495, 4, 36)
	_button("save", "保存", 534, 4, 36, true)
	if lab:
		_button("world", "G 拼大图", 573, 4, 61)
	var bottom := int(size.y) - 26
	if lab:
		_button("slot", "图槽 %d/9" % slot, 6, bottom, 60)
		_button("new", "N 换种子", 70, bottom, 64)
		_button("run", "T 跑图测试", 138, bottom, 74, true)
		_button("repair", "F 一键修复", 216, bottom, 75, check != null and not check.problems.is_empty())
	else:
		_button("lab", "N  新地图实验", 8, bottom, 130)
	var hint := "左键绘制  右键擦除  Ctrl+S 保存"
	var tint := Style.STEEL
	if check:
		tint = Style.SEA if check.problems.is_empty() else RED
		hint = check.status if check.problems.is_empty() else "跳不上 %d   阻断 %d   无返程 %d" % check.counts
		if not check.problems.is_empty() and check.status != "跑图完成":
			hint = check.status
		if not _result.is_empty():
			hint = _result
			tint = Style.GOLD
		if not detail.is_empty():
			hint = detail
	if not lab:
		hint = "编辑格子碰撞  ·  Ctrl+S 保存本区"
	var label := _notice if _notice else hint
	Style.caption(self, label, 382 if lab else 312, bottom+15, 10 if lab and label.length() > 17 else 11, Style.STEEL if _notice else tint)
	_button("play", "Enter 试玩" if lab else "F2 继续", 474, bottom, 80, true)
	_button("leave", "Esc 返回", 558, bottom, 73)
