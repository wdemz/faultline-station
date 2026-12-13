extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/treasury_canon_test.gd

var level
var player
var room
var boss
var initial_scale_mode: Window.ContentScaleMode
var failed := false
var crowns := 0


func _initialize() -> void:
    _run.call_deferred()


func _check(condition: bool, message: String) -> void:
    if not condition:
        failed = true
        push_error("%s | phase %s, t %.3f, key %s, x %.2f" % [
            message, boss.phase, boss._elapsed, room._pressed, boss._room_player().x])
        quit(1)


func _frames(count: int) -> void:
    for i in count:
        await physics_frame


func _until(check: Callable, message: String, limit := 600) -> void:
    for i in limit:
        if check.call():
            return
        await physics_frame
    _check(false, message)


func _walk_to(x: float) -> void:
    var direction := signf(x - boss._room_player().x)
    var action := "move_right" if direction > 0 else "move_left"
    Input.action_press(action)
    await _until(func(): return direction * (x - boss._room_player().x) <= 2.1, "walking")
    Input.action_release(action)
    await physics_frame


func _tap(action: String) -> void:
    Input.action_press(action)
    await physics_frame
    Input.action_release(action)
    await physics_frame


func _stand(key: int) -> void:
    player.global_position = room.to_global(boss._keys[key] - Vector2(0, player.body_half_height()))
    player.velocity = Vector2.ZERO
    await _frames(2)
    _check(room._pressed == key, "key landing %d" % key)


func _run() -> void:
    initial_scale_mode = root.content_scale_mode
    level = load("res://scenes/levels/Treasury.tscn").instantiate()
    root.add_child(level)
    player = level.player
    room = level._treasury
    boss = room._canon
    room.crown_collected.connect(func(): crowns += 1)
    _check(level.profession_id == "knight" and level.get_current_profession()["name"] == "骑士",
        "knight is the default profession")
    var knight = player.visual.get_node("Knight")
    _check(knight.visible and knight.texture == knight.IDLE_SHEET, "knight visible on entry")
    _check(boss.phase == boss.Phase.INTRO and boss._running and boss._core_open(),
        "playable at scene creation without input")
    _check(is_equal_approx(room.dance_focus(), 1.0) and is_equal_approx(boss._core_until, 1.2),
        "full stage view and first window at time zero")
    await _frames(6)
    _check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, "native treasury rendering")
    _check(room._pressed == boss.goal_key and player.is_on_floor(), "start on safe white")
    await _check_direct_start()
    await _check_reminders()
    await _reach_variation()
    await _check_core_route()
    # Exercise the same stop/reset as leaving the room before the finale.
    room.stop_audio_for_quit()
    await _stand(boss._nearest_key(boss._white, boss._pedestal.x + 38))
    await _until(func(): return boss.phase == boss.Phase.INTRO, "re-enter")
    await _reach_variation()
    await _check_dodge_route()
    await _check_finale()
    room.stop_audio_for_quit()
    var deadline := Time.get_ticks_msec() + 240
    while Time.get_ticks_msec() < deadline:
        await process_frame
    quit(1 if failed else 0)


func _check_direct_start() -> void:
    Input.action_press("jump")
    await _tap("attack")
    Input.action_release("jump")
    _check(boss._core_damage == 0 and not player.slash.visible, "wind-up without duplicate slash")
    await _until(func(): return boss._core_damage == 1, "opening jump hit from spawn", 28)
    await _until(func(): return not boss._core_open(), "opening ends", 75)
    await _until(func(): return boss._core_open(), "next exposure without a mistake", 300)
    _check(is_equal_approx(boss._elapsed, boss.PHRASE * boss.Score.TICK_SECONDS),
        "next window on beat six")
    player.position.x = room.position.x - 80.0
    await _frames(3)
    _check(not boss._running and not boss.visible, "leave stage")
    await _stand(boss._nearest_key(boss._white, 555.0))
    _check(absf(boss._room_player().x - boss._pedestal.x) > 3.0 * boss.PIXELS_PER_METER
        and boss.phase == boss.Phase.INTRO and boss._core_open(), "entry outside 3 m")
    print("PASS  direct start, opening jump hit, automatic next window, door entry")


func _check_reminders() -> void:
    var key = boss._nearest_key(boss._black, boss._pedestal.x)
    await _stand(key)
    await _tap("jump")
    await _frames(42)
    _check(boss._wrong_black_count == 2, "two consecutive black key strikes")
    await _until(func(): return boss._reminder_key == key, "beat eight")
    _check(player.health == 5 and boss._pose == boss.Pose.BOW, "bow before reminder")
    await _until(func(): return boss.dip > 0.0, "next beat kick")
    _check(is_equal_approx(player.health, 4.8) and player.hurt_left == 0, "4 percent, no stagger")
    var peak := 0.0
    for frame in 30:
        peak = maxf(peak, room.FLOOR - player.body_half_height() - player.position.y)
        await physics_frame
    _check(absf(peak - 25.6) < 0.2 and player.is_on_floor(), "0.8 m lift: %s" % peak)
    player.facing = -1.0
    await _tap("attack")
    await _until(func(): return boss._feedback_left > 0, "knight contact frame", 24)
    _check(boss._feedback_left > 0 and boss._core_damage == 0, "non-core click")
    var wrong := -1
    for white in boss._white:
        if white != boss.goal_key and absf(boss._keys[white].x - boss._figure.position.x) <= 48:
            wrong = white
    _check(wrong >= 0, "another correction is reachable after a reminder")
    await _stand(wrong)
    await _until(func(): return boss._guiding, "start optional guide", 730)
    await _tap("move_left")
    _check(not boss._guiding and player.hurt_left == 0, "break away")
    room.stop_audio_for_quit()
    await _stand(boss._nearest_key(boss._white, boss._pedestal.x + 38))
    await _until(func(): return boss.phase == boss.Phase.INTRO, "fresh intro")
    player.set_health(5)
    print("PASS  black key reminder, %.2f px lift, non-core feedback, breakaway" % peak)


func _reach_variation() -> void:
    player.facing = 1
    await _until(func(): return boss._guiding, "guide on beat 5", 730)
    _check((boss._next_tick - 1 - boss._section_start) % boss.PHRASE == 4 * boss.BEAT, "contact beat")
    await _until(func(): return boss._core_open(), "release on beat 6")
    _check(absf(boss._room_player().x - boss._keys[boss.goal_key].x) < 0.2, "guided landing")
    _check(player.health == 5 and player.hurt_left == 0, "harmless guidance")
    var release: float = boss._elapsed
    # The knight resolves a swing after its wind-up. Only contacts inside the
    # window count, even when a third swing starts before the gear retracts.
    for frame in 72:
        if frame in [0, 41]:
            Input.action_press("jump")
        if frame in [0, 28, 56]:
            Input.action_press("attack")
        await physics_frame
        Input.action_release("jump")
        Input.action_release("attack")
    _check(not boss._core_open() and is_equal_approx(boss._core_until - release, 1.2), "1.2 s exposure")
    await _frames(18)
    _check(boss._core_damage == 2, "two hits in the first window, late contact ignored")
    await _walk_to(boss._pedestal.x + 38.0)
    await _until(func(): return boss._core_open(), "second exposure")
    Input.action_press("jump")
    await _tap("attack")
    Input.action_release("jump")
    await _until(func(): return boss._core_damage == 3, "third contact during second exposure", 30)
    await _until(func(): return boss.phase == boss.Phase.VARIATION, "variation")
    print("PASS  correction, timing, three jump hits")


func _check_core_route() -> void:
    await _stand(boss._melody_steps[0])
    await _until(func(): return boss._wave_hit, "note grazes black key")
    _check(is_equal_approx(player.health, 4.85) and player.hurt_left == 0, "3 percent graze")
    await _stand(boss._correct_white)
    await _until(func(): return boss._core_open(), "first spotlight")
    player.facing = 1.0
    for hit in 6:
        await _tap("attack")
        await _frames(27)
    _check(boss._core_damage == 6 and boss._core_open(), "six spotlight hits")
    await _until(func(): return boss.phase == boss.Phase.INVITE, "core route")
    _check(boss._avoided_waves == 0 and boss._note_projectiles.is_empty(), "no dodge credit")
    player.set_health(0.04)
    player.take_reminder_damage(0.4)
    _check(is_equal_approx(player.health, 0.04), "nonlethal at low health")
    player.set_health(5.0)
    player.take_reminder_damage(0.4)
    _check(is_equal_approx(player.health, 4.75), "5 percent cap")
    player.set_health(5.0)
    print("PASS  black key graze, six spotlight hits, core route, damage limits")


func _check_dodge_route() -> void:
    var window := 0.0
    var launches := 0
    for frame in 540:
        for note in boss._note_projectiles:
            if boss._elapsed - note.born < 0.016:
                launches += 1
                _check(is_equal_approx(note.velocity.length(), boss.NOTE_SPEED), "fixed speed")
                _check(is_zero_approx(note.velocity.y) or is_equal_approx(note.velocity.angle(), -PI / 6), "launch angle")
        if boss._core_open():
            window += 1.0 / 60.0
            _check(boss._motion_duration == 0.0, "stationary spotlight")
        await physics_frame
    _check(launches == 16, "16 eighth notes, got %s" % launches)
    _check(is_equal_approx(window, 3.0), "three seconds")
    await _until(func(): return boss.phase == boss.Phase.INVITE, "three clean waves", 1100)
    _check(boss._avoided_waves == 3 and player.health == 5.0, "white-key immunity")
    _check(boss._note_projectiles.is_empty() and not boss._core_open(), "disarm")
    print("PASS  sixteen eighth notes, 3 s spotlight, dodge route")


func _check_finale() -> void:
    await _walk_to(room.to_local(boss._figure.hand_point()).x)
    await _until(func(): return boss.phase == boss.Phase.DUET, "touch hand")
    await _tap("jump")
    await _until(func(): return boss.phase == boss.Phase.INVITE, "leave freely")
    await _walk_to(boss._figure.position.x - 76)
    await _walk_to(room.to_local(boss._figure.hand_point()).x)
    await _until(func(): return boss.phase == boss.Phase.DUET, "rejoin")
    for phrase in boss.DUET_PHRASES:
        _check(boss.goal_key in boss._white, "white cue")
        await _walk_to(boss._keys[boss.goal_key].x)
        await _until(func(): return boss._duet_turning, "half-turn")
        await _until(func(): return boss._duet_count > phrase, "duet phrase")
    _check(boss.phase == boss.Phase.BOW and level.progress.get(boss.CLEARED_FLAG), "bow")
    await _until(func(): return boss.has_choices(), "crown and choices")
    _check(crowns == 1 and level.progress.get(boss.CROWN_FLAG), "collect once")
    _check(player.health == 5 and is_zero_approx(player.visual.rotation), "peaceful finale")
    print("PASS  invitation, cancel/rejoin, duet, bow, crown")
    await _walk_to(boss._pedestal.x)
    var replay := InputEventAction.new()
    replay.action = "interact"
    replay.pressed = true
    _check(room.handle_canon_choice(replay) and boss.phase == boss.Phase.INVITE, "replay")
    _check(boss._duet_length == 20, "full forty-bar replay")
    await _walk_to(room.to_local(boss._figure.hand_point()).x)
    await _until(func(): return boss.phase == boss.Phase.DUET, "replay invitation")
    for phrase in boss._duet_length:
        await _walk_to(boss._keys[boss.goal_key].x)
        await _until(func(): return boss._duet_count > phrase, "replay phrase %s" % phrase)
    await _until(func(): return boss.has_choices(), "return from replay", 720)
    _check(crowns == 1, "replay cannot duplicate the crown")
    await _walk_to(boss._pedestal.x)
    var leave := InputEventAction.new()
    leave.action = "move_down"
    leave.pressed = true
    _check(room.handle_canon_choice(leave), "exit selected")
    await _until(func(): return not level.transferring and not room.contains(player.position.x), "outside")
    _check(not boss._running and not boss.visible and level.progress.get(boss.CROWN_FLAG), "exit cleanup")
    _check(root.content_scale_mode == initial_scale_mode, "restore rendering mode outside the treasury")
    print("PASS  full replay, single reward, exit to arcade")
