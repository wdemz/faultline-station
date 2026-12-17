extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/knight_belfry_test.gd

# Handle the real checkpoint and bell triggers without writing the player's save.
class MemorySave extends Node:
    var snapshot: Dictionary

    func write(progress: Dictionary) -> Error:
        snapshot = progress
        return OK

    func exists() -> bool:
        return not snapshot.is_empty()

    func continue_game() -> Error:
        return ERR_UNAVAILABLE


var level
var player
var knight
var hits := 0


func _initialize() -> void:
    _run.call_deferred()


func _check(condition: bool, message: String) -> void:
    if not condition:
        push_error("%s at %s (%s)" % [message, player.position, player.motion_action])
        quit(1)


func _frames(count: int) -> void:
    for i in count:
        await physics_frame


func _until(condition: Callable, message: String, limit := 140) -> void:
    for i in limit:
        if condition.call():
            return
        await physics_frame
    _check(false, message)


func _walk_to(x: float) -> void:
    var direction := signf(x - player.position.x)
    var action := "move_right" if direction > 0.0 else "move_left"
    Input.action_press(action)
    await _until(func(): return direction * (x - player.position.x) <= 2.1, "walk to %s" % x)
    Input.action_release(action)
    await physics_frame


func _tap(action: String) -> void:
    Input.action_press(action)
    await physics_frame
    Input.action_release(action)
    await physics_frame


func _run() -> void:
    var saves := root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    var entry: String = ProjectSettings.get_setting("application/run/main_scene")
    if entry != "res://scenes/levels/SkyBelfry.tscn":
        push_error("Expected the game to start in SkyBelfry, got " + entry)
        quit(1)
        return
    level = load(entry).instantiate()
    root.add_child(level)
    player = level.player
    _check(player.position == level.Layout.BELFRY_SPAWN, "start on the bridge")
    knight = player.visual.get_node("Knight")
    player.attack_hit_frame.connect(func(_bounds): hits += 1)
    await _frames(4)
    await _check_vines()
    await _cross_gap()
    await _climb_tower()
    await _check_bell()
    _check(saves.snapshot.get(level.BELL_RUNG) == true, "bell progress saved")
    level.bell_chime.stop()
    # Give the audio thread a chance to release the bell sample before shutdown.
    var deadline := Time.get_ticks_msec() + 200
    while Time.get_ticks_msec() < deadline:
        await process_frame
    quit()


func _check_vines() -> void:
    await _walk_to(141.0)
    await _tap("attack")
    player.immunity_left = 0.25
    Input.action_press("move_up")
    await _frames(20)
    _check(player.motion_action == &"climb" and not player.is_grounded(), "grip from ground")
    _check(knight.animation == &"climb", "vine animation")
    _check(knight.frame_coords.x >= knight.CLIMB_START, "climb cycle after catch")
    _check(hits == 0 and player.attack_left == 0.0 and player.immunity_left == 0.0, "cancel attack and tick immunity")
    Input.action_release("move_up")
    var held: Vector2 = player.position
    await _frames(4)
    _check(player.position == held and player.velocity == Vector2.ZERO, "hold still on vine")
    _check(knight.frame_coords.x in [6, 7], "hold must not cycle through climbing poses")
    Input.action_press("move_up")
    await _tap("jump")
    await _frames(4)
    _check(level._vine == null and player.velocity.y < 0.0, "jump away while still holding W")
    Input.action_release("move_up")
    await _frames(2)
    Input.action_press("move_up")
    await _frames(2)
    _check(level._vine != null, "grab again after releasing W")
    _check(knight.animation == &"climb" and knight.frame_coords.x < 3, "reach before regrip")
    await _frames(3)
    _check(knight.frame_coords.x in [3, 4, 5] and player.position.x == level._vine.position.x,
        "absorb on the vine after reaching it")
    player.take_damage(1, 160.0)
    await _frames(2)
    _check(level._vine == null and player.velocity.x < 0.0, "knockback detaches the player")
    Input.action_release("move_up")
    await _until(func(): return level._standing_on_floor(870.0), "land on bridge")
    _check(knight.animation == &"land", "cushion after knockback off the vine")
    await _walk_to(168.0)
    root.get_node("AbilityManager").unlock_ability("dash")
    Input.action_press("move_left")
    await _tap("dash")
    Input.action_release("move_left")
    _check(player.motion_action == &"dash", "dash toward the vine")
    Input.action_press("move_up")
    await _frames(2)
    var dash = player.components.front()
    _check(player.motion_action == &"climb" and dash.remaining == 0.0, "grip cancels dash")
    await _until(func(): return knight.animation == &"mantle", "pull up over the ledge")
    await _until(func(): return level.checkpoint_id == level.Layout.BELFRY_CP_WEST, "climb to west platform")
    Input.action_release("move_up")
    _check(dash.cooldown == 0.0, "dash cooldown ticks on the vine")
    print("PASS  climb, hold, jump off, regrab, interrupted attack and dash, knockback and west checkpoint")


func _cross_gap() -> void:
    await _walk_to(335.0)
    Input.action_press("move_right")
    Input.action_press("move_up")
    await _tap("jump")
    await _until(func(): return level._on_rope, "grab rope from platform edge", 54)
    _check(player.motion_action == &"swing" and not player.is_grounded(), "swing action")
    _check(knight.animation == &"swing", "rope pose")
    _check(is_equal_approx(player.position.y + player.body_half_height() - level.rope.handle().y, 61.0),
        "knight hand follows rope")
    await _until(func(): return player.position.x > 555.0, "swing across gap")
    await _tap("jump")
    _check(not level._on_rope and player.motion_action == &"" and player.velocity.y < 0.0, "release into jump")
    Input.action_release("move_up")
    await _until(func(): return level.checkpoint_id == level.Layout.BELFRY_CP_EAST, "land on east platform")
    Input.action_release("move_right")
    print("PASS  west edge jump, grab, swing, release and east landing")


func _climb_tower() -> void:
    await _walk_to(695.0)
    Input.action_press("move_up")
    await _until(func(): return level.checkpoint_id == level.Layout.BELFRY_CP_TOWER, "climb to bell tower")
    Input.action_release("move_up")
    Input.action_press("move_down")
    await _frames(12)
    Input.action_release("move_down")
    _check(player.motion_action == &"climb" and player.velocity.y > 0.0, "climb down")
    player.die()
    _check(level._vine == null and player.motion_action == &"", "clear grip on death")
    await _until(func(): return player.health > 0 and level._standing_on_floor(level.TOWER_FLOOR), "respawn on tower")
    print("PASS  upper vine ascent, descent, death and checkpoint respawn")


func _check_bell() -> void:
    player.facing = 1.0
    await _tap("attack")
    _check(player.facing < 0.0 and not level.progress.has(level.BELL_RUNG), "face bell before contact")
    player.cancel_actions()
    await _frames(28)
    _check(not level.progress.has(level.BELL_RUNG), "interrupted swing cannot unlock exit")
    await _tap("attack")
    await _until(func(): return level.progress.has(level.BELL_RUNG), "ring bell at contact", 24)
    _check(knight.animation == &"bell" and knight.frame_coords == Vector2i(2, 15), "upward bell strike")
    _check(hits == 1 and level._route_unlocked(level.data["routes"][0]), "single hit unlocks tower exit")
    print("PASS  bell windup, cancellation, contact and unlock")
