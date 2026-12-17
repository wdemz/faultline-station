extends SceneTree
## godot --path . --headless --fixed-fps 60 --script res://tests/knight_combo_test.gd

var player
var knight
var starts: Array[int] = []
var contacts: Array[Rect2] = []
var failed := false


func _initialize() -> void:
    _run.call_deferred()


func _check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        push_error(message)


func _frames(count: int) -> void:
    for i in count:
        await physics_frame


func _tap(action := &"attack") -> void:
    Input.action_press(action)
    await physics_frame
    Input.action_release(action)
    await physics_frame


func _contact(clip: StringName, column: int) -> void:
    var before := contacts.size()
    for i in 28:
        await physics_frame
        if contacts.size() > before:
            break
    _check(contacts.size() == before + 1 and contacts.back().is_equal_approx(player.attack_bounds()),
        "missing, extra or misplaced contact for %s" % clip)
    _check(knight.animation == clip and knight.frame_coords == Vector2i(column, 15),
        "wrong contact pose for %s, got %s %s" % [clip, knight.animation, knight.frame_coords])


func _run() -> void:
    var ground := StaticBody2D.new()
    var collider := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(2000, 16)
    collider.shape = shape
    collider.position.y = 8
    ground.add_child(collider)
    root.add_child(ground)
    player = load("res://scenes/player/Player.tscn").instantiate()
    player.position = Vector2(0, -16)
    root.add_child(player)
    player.attack_started.connect(func(): starts.append(Engine.get_physics_frames()))
    player.attack_hit_frame.connect(func(bounds: Rect2): contacts.append(bounds))
    await _frames(4)

    # The old station player has a single, immediate strike and no queue.
    await _tap()
    await _frames(9)
    await _tap()
    await _frames(19)
    _check(starts.size() == 1 and contacts.size() == 1, "legacy player buffered a strike")
    starts.clear()
    contacts.clear()

    var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://config/descent_professions.json"))
    player.tuning = player.tuning.merged(config.professions.knight.tuning, true)
    knight = load("res://scripts/player/Knight.gd").new()
    knight.actor = player
    player.visual.add_child(knight)
    await _tap()
    await _contact(&"attack", 0)
    _check(knight.texture.get_size() == Vector2(264 * 15, 150 * 27), "wrong strike atlas size")
    await _frames(3)
    await _tap()
    await _tap()
    await _contact(&"rising_cut", 3)
    await _frames(15)
    _check(starts.size() == 2 and starts[1] - starts[0] == 27, "late taps must queue just one full swing")

    Input.action_press(&"move_left")
    await _tap()
    Input.action_release(&"move_left")
    await _tap(&"move_right")
    await _contact(&"thrust", 4)
    _check(player.facing == -1.0 and is_equal_approx(contacts.back().end.x, player.position.x),
        "reflected thrust turned mid-swing")
    await _frames(15)
    await _tap()
    await _contact(&"cleave", 6)
    await _frames(15)
    await _tap()
    await _contact(&"finisher", 7)
    await _frames(15)
    Input.action_press(&"attack")
    await _contact(&"attack", 5)
    await _frames(35)
    Input.action_release(&"attack")
    _check(starts.size() == 6 and contacts.size() == 6, "held attack repeated")

    await _tap()
    await _contact(&"attack", 0)
    await _frames(4)
    await _tap()
    player.cancel_actions()
    await _frames(8)
    _check(starts.size() == 7, "queued strike survived cancellation")
    await _tap()
    await _contact(&"attack", 0)
    await _frames(14)
    Input.action_press(&"jump")
    await _tap()
    Input.action_release(&"jump")
    await _contact(&"air_attack", 1)
    await _frames(24)
    await _tap()
    await _contact(&"attack", 0)

    # The tower selects its own strike synchronously on attack_started.
    await _frames(14)
    player.attack_started.connect(func(): player.cue_action(&"bell", player.tuning.attack_time), CONNECT_ONE_SHOT)
    await _tap()
    await _contact(&"bell", 2)
    await _frames(4)
    await _tap()
    await _frames(8)
    _check(player.attack_left == 0.0, "bell queued a follow-up")
    await _tap()
    # Still holding the sword after ringing, but back at step one.
    await _contact(&"attack", 5)
    _check(player.attack_step == 0, "bell did not reset the ground combo")
    Input.action_press(&"move_right")
    await _frames(13)
    _check(player.attack_left == 0.0 and knight.animation == &"run"
        and knight.texture == knight.STANCE_SHEET and knight.frame_coords.x == knight.STANCES.find(&"sheathe"),
        "first stride should tuck the sword without extending the combat clock")
    await _frames(6)
    _check(knight.texture == knight.IDLE_SHEET and knight.animation == &"run", "running sheathe did not clear")
    Input.action_release(&"move_right")

    if not failed:
        print("PASS  knight ground combo, buffered input, timing, turn, reset, jump, bell and legacy player")
    quit(1 if failed else 0)
