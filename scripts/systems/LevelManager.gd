extends Node
## Load level data and set up physical keyboard bindings before instantiation.
const Config = preload("res://scripts/utils/ConfigLoader.gd")
const Constants = preload("res://scripts/utils/Constants.gd")
const Descent = preload("res://scripts/descent/DescentLayout.gd")

var current_level: Node
var pending_progress: Dictionary

func _ready() -> void:
    var controls: Dictionary = Config.read(Constants.GAMEPLAY)["controls"]
    for action: String in controls:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
        var event := InputEventKey.new()
        event.physical_keycode = OS.find_keycode_from_string(controls[action])
        InputMap.action_add_event(action, event)
    # 方向键也映射到移动，兼容只用方向键的玩家（配置里原本只有 WASD）
    var arrows := {
        "move_left": KEY_LEFT, "move_right": KEY_RIGHT,
        "move_up": KEY_UP, "move_down": KEY_DOWN,
    }
    for action: String in arrows:
        if InputMap.has_action(action):
            var arrow_event := InputEventKey.new()
            arrow_event.physical_keycode = arrows[action]
            InputMap.action_add_event(action, arrow_event)

## Queue dictionary state for the new scene and release the pause flag.
func load_progress(progress: Dictionary) -> Error:
    var level_id: Variant = progress.get("level")
    if level_id is not String:
        return ERR_FILE_CORRUPT
    var state := progress.duplicate(true)
    var scene_path := Descent.SCENE
    if level_id == Descent.ID:
        if state.get("section", "B1") == "B1":
            state["section"] = Descent.BELFRY
            state.erase("position")
            state.erase("checkpoint")
            state.erase("entry")
        _migrate_heaven_hall(state)
        scene_path = Descent.SCENE_PATHS.get(state.get("section"), scene_path)
    else:
        var level := Config.read(Constants.LEVEL)
        if level_id != level["id"]:
            return ERR_FILE_CORRUPT
        scene_path = level["tilemap"]
    pending_progress = state
    var result := get_tree().change_scene_to_file(scene_path)
    if result == OK:
        get_tree().paused = false
    else:
        pending_progress.clear()
    return result

func _migrate_heaven_hall(state: Dictionary) -> void:
    if state.get("section") != "heaven" or int(state.get("chapter_layout", 0)) >= Descent.HEAVEN_HALL_LAYOUT_VERSION:
        return
    var at: Variant = state.get("position")
    if at is Array and at.size() == 2 and (at[0] is float or at[0] is int):
        if at[0] < 0.0 or at[0] >= Descent.ROOM_WIDTH:
            return
    elif state.get("checkpoint") in ["玫瑰窗", "白石医室"]:
        return
    state["section"] = Descent.HEAVEN_HALL
    state.erase("entry")
    state.erase("checkpoint")

func take_progress() -> Dictionary:
    var progress := pending_progress
    pending_progress = {}
    return progress

