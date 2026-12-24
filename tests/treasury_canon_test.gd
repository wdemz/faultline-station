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
    # 直接进入钢琴房需要空进度，入场后再固定普通剑，以便检查机关的命中次数。
    player.equip_weapon(preload("res://scripts/weapon/WeaponGenerator.gd").generate(45))
    level.journey.book.combat_rng.seed = 45 ^ 0x41B723F5
    room = level._treasury
    boss = room._canon
    room.crown_collected.connect(func(): crowns += 1)
    _check(level.profession_id == "knight" and level.get_current_profession()["name"] == "骑士",
        "knight is the default profession")
    var knight = player.visual.get_node("Knight")
    _check(knight.visible and knight.texture == preload("res://assets/descent/player/knight_held.png")
        and knight.weapon_hand.visible and knight.weapon_hand.get_node("WeaponVisual").get_child_count() == 3,
        "equipped knight visible on entry")
    var cell := Vector2i(knight.texture.get_size()) / Vector2i(knight.hframes, knight.vframes)
    var idle: Image = knight.texture.get_image().get_region(Rect2i(Vector2i.ZERO, cell))
    # Measure the helmet above the body. The animated soul behind the head
    # can rise several pixels above the crest without affecting standing height.
    var helmet := idle.get_region(Rect2i(int(knight.FOOT.x) - 14, 0, 30, cell.y))
    var height: float = knight.FOOT.y - helmet.get_used_rect().position.y
    var dancer_height: float = (boss.Ballerina.FEET.y - 471) * boss.Ballerina.ART_SCALE * boss.DANCER_SCALE + 5
    _check(absf(height - dancer_height) <= 3.0, "standing heights match, including crest and key")
    _check(boss.phase == boss.Phase.INTRO and boss._running and boss._core_open(),
        "playable at scene creation without input")
    _check(is_equal_approx(room.dance_focus(), 1.0) and is_equal_approx(boss._core_until, 1.2),
        "full stage view and first window at time zero")
    await _frames(6)
    _check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, "native treasury rendering")
    _check(room._pressed == boss.goal_key and player.is_on_floor(), "start on safe white")
    _check_score()
    await _check_direct_start()
    await _check_cuts()
    await _check_reminders()
    await _reach_variation()
    await _check_core_route()
    await _check_dialogue(true)
    # Simulate a second fresh run for the independent dodge route.
    room.stop_audio_for_quit()
    level.progress.erase(boss.YIELDED_FLAG)
    level.progress.erase(boss.DIALOGUE_STEP)
    await _stand(boss._nearest_key(boss._white, boss._pedestal.x + 38))
    await _until(func(): return boss.phase == boss.Phase.INTRO, "re-enter")
    await _reach_variation()
    await _check_dodge_route()
    await _check_dialogue(false)
    await _check_finale()
    room.stop_audio_for_quit()
    var deadline := Time.get_ticks_msec() + 240
    while Time.get_ticks_msec() < deadline:
        await process_frame
    quit(1 if failed else 0)


func _check_score() -> void:
    var score = boss.Score
    _check(score.MEASURES.size() == score.BAR_COUNT, "complete piano score")
    for bar in score.MEASURES:
        var duration := 0
        for index in range(0, bar.size(), 2):
            _check(bar[index] >= -1 and bar[index] < boss._sounds.size(), "playable pitch")
            duration += int(bar[index + 1])
        _check(duration == score.TICKS_PER_BEAT * score.BEATS_PER_BAR, "bar alignment")
    for beat in [0, 2, 3, 4]:
        _check(not boss._score.has(beat * boss.BEAT) and score.bass_key(beat) == -1,
            "leave the two wind-ups and releases audible")
    _check(boss._score.has(boss.INTRO_EXPOSURE), "gear motif on beat six")
    print("PASS  original forty-bar score, piano range, attack accents")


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
    _check(is_equal_approx(player.health, 4.4), "one 6 percent graze per cut")
    player.set_health(5)
    player.position.x = room.position.x - 80.0
    await _frames(3)
    _check(not boss._running and not boss.visible, "leave stage")
    await _stand(boss._nearest_key(boss._white, 555.0))
    _check(absf(boss._room_player().x - boss._pedestal.x) > 3.0 * boss.PIXELS_PER_METER
        and boss.phase == boss.Phase.INTRO and boss._core_open(), "entry outside 3 m")
    print("PASS  direct start, opening jump hit, automatic next window, door entry")


func _check_cuts() -> void:
    room.stop_audio_for_quit()
    await _stand(boss._correct_white)
    player.facing = 1.0
    await _tap("attack")
    await _frames(30)
    _check(boss.core_remaining() == 9, "standing slash misses high gear")
    await _until(func(): return boss._pose == boss.Pose.WINDUP, "first wind-up")
    _check(is_equal_approx(boss._pose_duration, 1.5), "slow cut takes two beats")
    var target: Vector2 = boss._sweep_target
    await _tap("move_right")
    _check(boss._sweep_target == target, "locked aim")
    await _until(func(): return boss._elapsed >= 3.58, "low pickup")
    await _tap("jump")
    await _until(func(): return boss._pose == boss.Pose.RECOVER, "clear first sweep")
    _check(is_equal_approx(player.health, 5.0), "single jump clears low cut")
    await _until(func(): return boss._pose == boss.Pose.WINDUP, "second wind-up")
    _check(is_equal_approx(boss._pose_duration, 0.75), "fast return takes one beat")
    player.facing = -1.0
    await _until(func(): return boss._elapsed >= 4.95, "counter timing")
    await _tap("attack")
    await _until(func(): return boss._parried, "meet the fast sweep", 24)
    _check(boss._core_open() and boss._pose == boss.Pose.SPOTLIGHT, "lowered gear")
    await _frames(26)
    await _tap("attack")
    await _until(func(): return boss.core_remaining() == 8, "ground counter", 22)
    _check(player.health == 5.0, "counter cancels damage")
    room.stop_audio_for_quit()
    await _stand(boss._nearest_key(boss._white, 555.0))
    print("PASS  slow and fast cuts, locked aim, jump, timed counter and ground riposte")


func _check_reminders() -> void:
    var key = boss._nearest_key(boss._black, boss._pedestal.x)
    await _stand(key)
    await _tap("jump")
    await _frames(42)
    _check(boss._wrong_black_count == 2, "two consecutive black key strikes")
    await _until(func(): return boss._reminder_key == key, "beat eight")
    _check(player.health == 5 and boss._pose == boss.Pose.BOW, "bow before reminder")
    await _until(func(): return boss.dip > 0.0, "next beat kick")
    _check(is_equal_approx(player.health, 4.75) and player.hurt_left == 0, "5 percent, no stagger")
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
    await _until(func(): return boss._pose == boss.Pose.WINDUP, "second pair")
    for cut in 2:
        await _until(func(): return (boss._pose == boss.Pose.WINDUP and
            boss._elapsed >= boss._pose_started + boss._pose_duration - 0.18), "jump cue")
        await _tap("jump")
        await _until(func(): return boss._pose == boss.Pose.SWEEP, "sweep")
    _check(player.health == 5.0, "no damage before the return")
    await _until(func(): return boss._core_open(), "second exposure")
    _check(player.health == 5.0, "two single jumps clear both sweeps")
    Input.action_press("jump")
    await _tap("attack")
    Input.action_release("jump")
    await _until(func(): return boss._core_damage == 3, "third contact during second exposure", 30)
    await _until(func(): return boss.phase == boss.Phase.VARIATION, "variation")
    print("PASS  correction, timing, three jump hits")


func _check_core_route() -> void:
    await _stand(boss._melody_steps[0])
    await _until(func(): return boss._wave_hit, "note grazes black key")
    _check(is_equal_approx(player.health, 4.8) and player.hurt_left == 0, "4 percent graze")
    await _stand(boss._correct_white)
    await _until(func(): return boss._core_open(), "first spotlight")
    player.facing = 1.0
    for hit in 6:
        await _tap("attack")
        await _frames(27)
    _check(boss._core_damage == 6 and not boss._core_open(), "six spotlight hits close the core")
    _check(boss.phase == boss.Phase.YIELDED, "immediate surrender on the core route")
    _check(boss._avoided_waves == 0 and boss._note_projectiles.is_empty(), "no dodge credit")
    player.set_health(0.04)
    player.take_reminder_damage(0.4)
    _check(is_equal_approx(player.health, 0.04), "nonlethal at low health")
    player.set_health(5.0)
    player.take_reminder_damage(0.4)
    _check(is_equal_approx(player.health, 4.7), "6 percent cap")
    player.set_health(5.0)
    print("PASS  black key graze, six spotlight hits, core route, damage limits")


func _check_dodge_route() -> void:
    var paths := []
    for wave in 3:
        var path: Array = boss._melody_steps.duplicate()
        _check(path not in paths and path.size() == 16, "distinct 16-step variations")
        _check(path.all(func(key): return key in boss._black), "black-key landings")
        paths.append(path)
        var window := 0.0
        var launches := 0
        var poses := {}
        for frame in 540:
            poses[boss._pose] = true
            for note in boss._note_projectiles:
                if boss._elapsed - note.born < 0.016:
                    launches += 1
                    _check(is_equal_approx(note.velocity.length(), boss.NOTE_SPEED), "fixed speed")
                    _check(is_zero_approx(note.velocity.y) or is_equal_approx(note.velocity.y, -boss.NOTE_SPEED * 0.5), "launch angle")
            if boss._core_open():
                window += 1.0 / 60.0
                _check(boss._motion_duration == 0.0, "stationary spotlight")
            await physics_frame
        _check(poses.has_all([boss.Pose.JETE, boss.Pose.PIVOT]), "leap and half-turn in each variation")
        _check(launches == 16, "16 eighth notes, got %s" % launches)
        _check(is_equal_approx(window, 3.0), "three seconds")
        _check(boss.core_remaining() == 4 - 2 * wave, "each clean wave drains two units")
    _check(boss.phase == boss.Phase.YIELDED, "three clean waves")
    _check(boss._avoided_waves == 3 and player.health == 5.0, "white-key immunity")
    _check(boss._note_projectiles.is_empty() and not boss._core_open(), "disarm")
    print("PASS  three 16-step variations, leaps, half-turns, 3 s spotlights, dodge route")


func _check_dialogue(reenter: bool) -> void:
    _check(boss.core_remaining() == 0 and boss.visible and boss._figure.is_visible_in_tree(),
        "the dancer stays at zero")
    _check(level._snapshot().get(boss.YIELDED_FLAG, false), "save peaceful state")
    await _frames(80)
    _check(absf(boss._room_player().x - boss._figure.position.x) > 60.0, "kneeling face clear of helmet")
    await _tap("attack")
    await _frames(27)
    _check(boss.phase == boss.Phase.YIELDED and boss._pose == boss.Pose.YIELD, "hold kneel, no further attacks")
    var talk := InputEventAction.new()
    talk.action = "interact"
    talk.pressed = true
    _check(room.handle_canon_choice(talk) and boss.phase == boss.Phase.DIALOGUE, "speak with E")
    for line in boss.LINES.size():
        _check(boss.status_text().begins_with(boss.LINES[line]), "dialogue %d" % line)
        if reenter and line == 2:
            room.stop_audio_for_quit()
            await _stand(boss._correct_white)
            await _frames(80)
            _check(boss.phase == boss.Phase.YIELDED and boss.core_remaining() == 0, "no respawn")
            _check(room.handle_canon_choice(talk) and boss.status_text().begins_with(boss.LINES[line]), "resume dialogue")
        _check(room.handle_canon_choice(talk), "continue %d" % line)
    _check(boss.phase == boss.Phase.INVITE and boss.core_remaining() == 0, "consensual invitation")
    await _frames(16)
    print("PASS  zero health, kneel, peaceful persistence, dialogue and invitation")


func _check_dance_phrase(phrase: int) -> void:
    var knight = player.visual.get_node("Knight")
    var seen := {}
    for frame in 405:
        if boss._duet_count > phrase:
            break
        var dance = boss._figure.duet
        _check(knight.animation == dance.clip and player.facing == -boss._facing, "partner faces and follows")
        _check(knight.frame_coords.x == roundi(dance.amount * (knight.FRAMES - 1)), "pose on score")
        _check(is_equal_approx(dance.weight, sin(PI * dance.amount))
            and is_equal_approx(dance.sweep, sin(TAU * dance.amount)), "partner weight on score")
        if dance.hold == 1.0:
            var palm: Vector2 = knight.to_global(dance.glove_offset())
            _check(palm.distance_to(dance.glove) < 0.01, "mirrored glove target through " + str(dance.clip))
            _check(palm.distance_to(boss._figure.hand_point()) < 1.0, "clasp through " + str(dance.clip))
        seen[dance.clip] = true
        await physics_frame
    _check(boss._duet_count == phrase + 1, "complete duet phrase")
    _check(seen.has_all([&"offer", &"glide", &"lead", &"twirl", &"sway"]), "full ballroom figures")


func _check_finale() -> void:
    await _walk_to(room.to_local(boss._figure.hand_point()).x)
    await _until(func(): return boss.phase == boss.Phase.DUET, "touch hand")
    await _tap("jump")
    await _until(func(): return boss.phase == boss.Phase.INVITE, "leave freely")
    await _walk_to(boss._figure.position.x - 76)
    await _walk_to(room.to_local(boss._figure.hand_point()).x)
    await _until(func(): return boss.phase == boss.Phase.DUET, "rejoin")
    if not boss._duet_step:
        await _walk_to(boss._keys[boss.goal_key].x)
    await _until(func(): return boss._duet_turning and boss._figure.duet.hold == 1.0, "take hand")
    # Walk toward the moving partner. A boundary following her would never
    # release the player on this side of the key.
    var direction: float = player.facing
    await _walk_to(boss._room_player().x + 100 * direction)
    await _until(func(): return boss.phase == boss.Phase.INVITE, "walk out of hold")
    _check(boss._duet_keys.is_empty() and boss._return_route.is_empty()
        and player.motion_action == &"", "cancelled figure released both partners")
    await _walk_to(boss._figure.position.x - 86 * direction)
    await _walk_to(room.to_local(boss._figure.hand_point()).x)
    await _until(func(): return boss.phase == boss.Phase.DUET, "rejoin after walking")
    for phrase in boss.DUET_PHRASES:
        # Approaching the moving hand can already carry us onto the first cue.
        if boss._duet_step:
            _check(boss._duet_keys.back() in boss._white, "landed on white cue")
        else:
            _check(boss.goal_key in boss._white, "white cue")
            await _walk_to(boss._keys[boss.goal_key].x)
        await _until(func(): return boss._duet_turning, "begin partner steps")
        await _check_dance_phrase(phrase)
    _check(boss.phase == boss.Phase.BOW and level.progress.get(boss.CLEARED_FLAG), "bow")
    await _frames(42)
    _check(boss._pose == boss.Pose.BOW and player.visual.get_node("Knight").animation == &"bow",
        "both partners bow together")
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
        if not boss._duet_step:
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
