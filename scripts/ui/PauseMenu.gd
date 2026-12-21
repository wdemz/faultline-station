extends CanvasLayer
## Pause input and menu buttons remain active while level physics is suspended.
@onready var panel: Control = $Overlay
@onready var heading: Label = $Overlay/Center/Card/Menu/Heading
@onready var message: Label = $Overlay/Center/Card/Menu/Message
@onready var resume_button: Button = $Overlay/Center/Card/Menu/Resume
@onready var save_button: Button = $Overlay/Center/Card/Menu/Save
@onready var load_button: Button = $Overlay/Center/Card/Menu/Load
var completed := false
var pause_hint := ""
var ending_heading := "Uplink restored"
var ending_message := "You reached the station exit."
var quit_action: Callable
var pending_action := ""
var previous_message := ""

func _input(event: InputEvent) -> void:
    if not panel.visible or panel.has_node("Preferences") or not event is InputEventKey or not event.pressed or event.echo:
        return
    var current := get_viewport().gui_get_focus_owner()
    if not current is Button: return
    match event.physical_keycode:
        KEY_W, KEY_S:
            var buttons: Array = resume_button.get_parent().get_children().filter(
                func(item): return item is Button and item.visible and not item.disabled)
            var index := buttons.find(current)
            if index < 0: return
            buttons[posmod(index+(-1 if event.physical_keycode == KEY_W else 1),buttons.size())].grab_focus()
        KEY_E:
            get_viewport().set_input_as_handled()
            current.pressed.emit()
            return
        KEY_ESCAPE:
            if pending_action.is_empty(): return
            _reset_action()
        _: return
    get_viewport().set_input_as_handled()

func _reset_action() -> void:
    if not pending_action.is_empty():
        pending_action = ""
        message.text = previous_message

func _confirm(action: String) -> bool:
    if completed or not LevelManager.current_level.hud.descent_labels:
        return true
    if pending_action == action:
        _reset_action()
        return true
    _reset_action()
    previous_message = message.text
    pending_action = action
    message.text = "未保存的进度将丢失。\n再次选择「%s」确认，Esc 取消。" % action
    return false

func return_to_title() -> void:
    if not _confirm("返回封面"): return
    var tree := get_tree()
    var result := tree.change_scene_to_file("res://scenes/levels/SkyBelfry.tscn")
    if result != OK: message.text = "暂时无法返回封面。"

func _ready() -> void:
    resume_button.pressed.connect(_close)
    save_button.pressed.connect(_save)
    load_button.pressed.connect(_load)
    $Overlay/Center/Card/Menu/Quit.pressed.connect(_quit)
    EventBus.level_completed.connect(_on_completed)

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("pause") and not completed and (panel.visible or not get_tree().paused):
        get_viewport().set_input_as_handled()
        if panel.visible:
            _close()
        else:
            _open()

func _open() -> void:
    message.text = pause_hint
    load_button.disabled = not SaveSystem.exists()
    panel.show()
    get_tree().paused = true
    if not completed:
        resume_button.grab_focus()
    elif not load_button.disabled:
        load_button.grab_focus()
    else:
        $Overlay/Center/Card/Menu/Quit.grab_focus()

func _close() -> void:
    _reset_action()
    panel.hide()
    get_tree().paused = false

func _save() -> void:
    _reset_action()
    var result: Error = LevelManager.current_level.save_progress()
    message.text = "Progress saved." if result == OK else "Save unavailable (%s)." % error_string(result)
    if LevelManager.current_level.hud.descent_labels:
        message.text = "进度已保存" if result == OK else "暂时无法存档，请稍后重试。"
    load_button.disabled = not SaveSystem.exists()

func _load() -> void:
    if not _confirm("读取存档"): return
    var result := SaveSystem.continue_game()
    if result == ERR_FILE_CORRUPT:
        var level := LevelManager.current_level
        if is_instance_valid(level) and level.hud.descent_labels:
            message.text = "存档损坏或与当前游戏不匹配。"
        else:
            message.text = "The save is corrupt or belongs to a different game."
    elif result != OK:
        message.text = "读档失败，请检查存档。" if LevelManager.current_level.hud.descent_labels else "Load failed (%s)." % error_string(result)

func _quit() -> void:
    if not _confirm("退出游戏"): return
    if quit_action.is_valid():
        quit_action.call()
    else:
        get_tree().quit()

func _on_completed() -> void:
    completed = true
    heading.text = ending_heading
    resume_button.hide()
    save_button.hide()
    _open()
    message.text = ending_message


