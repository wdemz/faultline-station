extends "res://scripts/descent/Descent.gd"
## Standalone rehearsal. Use the real pit, inventory, death and combat rules.
func _level_data() -> Dictionary:
    # Practice skips the drop through the theatre. The lower-floor camera
    # must already be active when Descent builds the spawning view.
    progress[ANATOMY_FLOOR_BROKEN] = true
    var layout := super._level_data()
    var key: Vector2 = Journey.STONES.abyss["10"]
    layout.spawn = [key.x, key.y - Layout.CHECKPOINT_HEIGHT]
    layout.side_bounds = Vector2(key.x - 400, key.x + 400)
    layout.checkpoints = []
    return layout

func _ready() -> void:
    super._ready()
    journey.book.visited.clear()
    $PauseMenu.save_button.hide()
    $PauseMenu.load_button.hide()
    $PauseMenu.pause_hint = "斗兽场练习不存档。继续后按 F6 可重新挑战。"
    journey.tell("斗兽场练习   ·   F 挑战     F6 重来     不写入旅程存档")

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F6:
        get_viewport().set_input_as_handled()
        get_tree().reload_current_scene()
        return
    super._unhandled_input(event)

func _input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and event.physical_keycode == KEY_F5:
        get_viewport().set_input_as_handled()
        journey.tell("练习不存档   ·   F6 重来")

func save_progress() -> Error:
    # Complete the local reward flow without touching the journey on disk.
    return OK
