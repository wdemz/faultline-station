extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/knight_interactions_test.gd
const Layout = preload("res://scripts/descent/DescentLayout.gd")

# Real levels, real transitions, no disk writes from their checkpoint triggers.
class MemorySave extends Node:
    func write(_snapshot: Dictionary) -> Error:
        return OK

    func exists() -> bool:
        return false

    func continue_game() -> Error:
        return ERR_UNAVAILABLE


var player
var knight
var level
var cue: StringName
var failed := false


func _initialize() -> void:
    _run.call_deferred()


func _check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        push_error(message)
        quit(1)


func _frames(count: int) -> void:
    for i in count:
        await physics_frame


func _bind() -> void:
    level = current_scene
    player = level.player
    knight = player.visual.get_node("Knight")
    cue = &""
    player.action_cued.connect(func(action: StringName, _duration: float) -> void: cue = action)


func _enter(section: String) -> void:
    var manager := root.get_node("LevelManager")
    _check(manager.load_progress({"level": Layout.ID, "section": section,
        "journey":{"weapon_seed":"45"}}) == OK, "load " + section)
    await scene_changed
    _bind()
    await _frames(4)


func _stand(x: float, floor_y := float(Layout.FLOOR)) -> void:
    player.respawn(Vector2(x, floor_y - player.body_half_height()))
    await _frames(4)


func _use(action := &"move_up") -> void:
    var event := InputEventAction.new()
    event.action = action
    event.pressed = true
    level._unhandled_input(event)


func _attack() -> void:
    Input.action_press("attack")
    await physics_frame
    Input.action_release("attack")
    await physics_frame


func _run() -> void:
    root.get_node("SaveSystem").set_script(MemorySave)
    await _short_stair()
    await _workshop()
    await _hall()
    await _church()
    await _treasury()
    await _shafts_and_cellar()
    await _theatre()
    quit(1 if failed else 0)


func _short_stair() -> void:
    for section in ["S3", "return"]:
        await _enter(section)
        var view: ShaderMaterial = level._scenery._stair_view
        var lower: Vector2 = view.get_shader_parameter("well_shift")
        var center: Vector2 = player.camera.get_screen_center_position()
        Input.action_press("jump")
        await physics_frame
        Input.action_release("jump")
        var jumped := false
        for frame in 44:
            await physics_frame
            jumped = jumped or not player.is_grounded()
            _check(player.camera.get_screen_center_position() == center, "keep the camera still during a jump")
            _check(view.get_shader_parameter("well_shift") == lower, "keep the bridge still through landing")
        _check(jumped and player.is_grounded(), "complete a jump on the lower landing")
        Input.action_press("move_right")
        await _frames(120)
        Input.action_release("move_right")
        var upper: Vector2 = view.get_shader_parameter("well_shift")
        _check(upper.x > lower.x and upper.y < lower.y, "keep parallax while climbing")
        _check(player.camera.get_screen_center_position() == center, "keep the short stair in frame")
    print("PASS  short stair jump and climb in S3 and return")


func _workshop() -> void:
    await _enter(Layout.WORKSHOP)
    await _stand(423)
    _check(cue == &"pickup", "ability pickup")
    cue = &""
    await _stand(Layout.WORKSHOP_HAMMER.x)
    _check(level._workshop.has_hammer and cue == &"pickup" and knight.animation == cue, "hammer pickup")
    await _stand(Layout.WORKSHOP_WINDOW.x - 34)
    player.facing = -1.0
    player.visual.scale.x = -1.0
    Input.action_press("move_right")
    await _attack()
    Input.action_release("move_right")
    _check(level._workshop.is_striking and cue == &"hammer" and player.attack_left == 0.0,
        "hammer replaces the sword swing")
    _check(player.visual.scale.x > 0.0, "turn and strike on the same tick")
    _check(knight.animation == &"hammer", "knight draws hammer while controller is paused")
    var pose: int = knight.frame
    var position: Vector2 = player.position
    level.get_node("PauseMenu")._open()
    await _frames(6)
    _check(paused and knight.frame == pose and player.position == position,
        "game pause freezes the pose and workshop tween together")
    level.get_node("PauseMenu")._close()
    await _frames(16)
    _check(level.progress.get("workshop_glass_broken") == true, "glass impact")
    _check(knight.animation == &"hammer" and knight.frame_coords.x >= 11, "impact on hammer stroke")
    _check(level._snapshot().position[1] == Layout.FLOOR - player.body_half_height(), "save on safe ground")
    await _frames(24)
    _check(player.is_on_floor() and not level._workshop.is_striking, "return to floor")
    _check(cue != &"vault", "hammer return should not start a vault")
    for direction in [-1, 1]:
        for height in [0, 24, 54]:
            player.facing = direction
            var origin: Vector2 = player.position - Vector2(0, height)
            for point in [Vector3(0.3, 21, -49), Vector3(0.4, 14, -30), Vector3(0.5, 4, -13)]:
                level._vault_to_sill(point.x, origin)
                var palm: Vector2 = player.position + Vector2(direction * point.y, player.body_half_height() + point.z)
                _check(palm.distance_to(Layout.WORKSHOP_WINDOW) < 0.1, "vault palm missed sill")
    await _stand(Layout.WORKSHOP_WINDOW.x - 34)
    await _attack()
    _check(player.attack_left > 0.0, "normal attacks resume")
    _use()
    _check(level.transferring and cue == &"vault" and player.attack_left == 0.0, "vault cancels attack")
    await _frames(4)
    _check(knight.animation == &"vault", "vault animation")
    await _frames(16)
    _check(knight.animation == &"vault" and knight.frame_coords.x >= 12, "room cut before clearing sill")
    await scene_changed
    _bind()
    await _frames(4)
    _check(knight.animation == &"vault" and knight.frame_coords.x >= 17, "indoor vault landing")
    await _frames(14)
    _check(current_scene.section == Layout.CLINIC, "vault enters clinic")
    print("PASS  hammer pickup, strike, safe save, vault into clinic")


func _hall() -> void:
    await _enter(Layout.HEAVEN_HALL)
    await _stand(Layout.ROOM_WIDTH * 0.5, Layout.HEAVEN_HALL_FLOOR)
    Input.action_press("move_up")
    await _frames(6)
    _check(knight.animation == &"stairs", "stair animation")
    await _frames(22)
    Input.action_release("move_up")
    _check(level._hall_stairs.tier == 1, "ascend first tread")
    await _frames(10)
    Input.action_press("move_down")
    await _frames(28)
    Input.action_release("move_down")
    await _frames(4)
    _check(level._hall_lift.can_strike(), "reflected knight can reach crystal")
    await _attack()
    await _frames(8)
    _check(not level.transferring and level._hall_lift._crystal.visible, "crystal survives windup")
    await _frames(8)
    _check(level.transferring and not level._hall_lift._crystal.visible, "crystal breaks on contact")
    await _frames(154)
    _bind()
    _check(level.entry == Layout.CHURCH_LIFT_ENTRY and player.is_on_floor(), "church lift arrival")
    print("PASS  mirror strike timing, lift transfer")


func _church() -> void:
    var puzzle = level._church_puzzle
    await _attack()
    _use()
    _check(puzzle.active and player.motion_action == &"swing" and player.visual.visible
        and player.attack_left == 0.0, "rope keeps the knight and cancels attack")
    Input.action_press("move_up")
    Input.action_press("move_right")
    await _frames(6)
    _check(knight.animation == &"swing" and not puzzle._hanging.visible, "knight swings without a second actor")
    await _frames(314)
    Input.action_release("move_up")
    Input.action_release("move_right")
    _check(puzzle._wall.visible and puzzle._wall.can_pull(), "swing reaches wall and lever")
    var sprite = puzzle._wall._climber
    _check(sprite.texture == knight.texture and knight.ROWS[sprite.frame_coords.y] == &"traverse",
        "same knight in wall view")
    for direction in [-1.0, 1.0]:
        puzzle._wall.move_climber(direction, 0.18)
        _check(sprite.scale.x == direction and sprite.frame_coords.x > 0, "lead hand follows wall direction")
        puzzle._wall.move_climber(0.0, 0.02)
        _check(sprite.frame_coords.x == 0, "hang while stopped")
    _use()
    await _frames(5)
    _check(knight.ROWS[sprite.frame_coords.y] == &"lever", "lever pull")
    await _frames(125)
    _check(level._church_relief_revealed and not puzzle.active and player.is_on_floor()
        and player.visual.visible and player.motion_action == &"", "lever returns control")
    await _stand(Layout.CHURCH_LIFT_FEET.x)
    Input.action_press("move_up")
    await _frames(24)
    Input.action_release("move_up")
    _check(player.following_ground_path and level._church_pilgrim.perspective_scale < 1.0, "aisle depth")
    Input.action_press("move_down")
    await _frames(32)
    Input.action_release("move_down")
    _use(&"interact")
    _check(level.transferring and cue == &"interact", "board lift")
    await _frames(140)
    _check(not level.transferring and player.is_on_floor()
        and absf(player.position.y + player.body_half_height() - Layout.CHURCH_LIFT_FEET.y) < 1.0,
        "lift returns to upper deck")
    _use()
    _use(&"jump")
    await _frames(4)
    _check(not puzzle.active and player.is_physics_processing() and player.motion_action == &"",
        "voluntary rope release")
    print("PASS  rope, traverse, lever, return, reboard lift")


func _treasury() -> void:
    await _stand(Layout.ARCADE_ENTRANCE_X)
    await _attack()
    _use()
    _check(level.transferring and cue == &"interact" and player.attack_left == 0.0, "door cancels attack")
    await _frames(52)
    var room = level._treasury
    _check(room.contains(player.position.x) and not level.transferring, "arrive in treasury")
    await _stand(room.position.x + room.CROWN_PEDESTAL.x)
    _use(&"interact")
    _check(room.canon_playing(), "start the optional canon before striking the gear")
    Input.action_press("jump")
    await _attack()
    Input.action_release("jump")
    await _frames(15)
    _check(room._canon._core_damage == 1 and room._canon._core_flash_left > 0.0,
        "a successful jumping attack flashes the gear")
    await _frames(16)
    _check(room._canon._core_flash_left == 0.0, "gear flash fades")
    await _stand(room.position.x + room.SWITCH.x, room.BALCONY.position.y)
    await _attack()
    _use()
    _check(room.inverted and cue == &"interact" and player.attack_left == 0.0, "gravity switch")
    await _frames(40)
    _check(player.gravity_sign() < 0 and player.is_on_floor(), "land on ceiling")
    player.position.x = room.position.x + room.ARTIFACT.x
    await _frames(4)
    _check(level.transferring and cue == &"pickup", "artifact pickup")
    await _frames(60)
    _check(current_scene.entry == Layout.CHURCH_TREASURY_ENTRY, "return from the portal")
    print("PASS  passage, inverted switch, artifact, portal")


func _shafts_and_cellar() -> void:
    for shaft in ["S1", "S2"]:
        await _enter(shaft)
        Input.action_press("move_right")
        await _frames(105)
        _check(player.following_ground_path and knight.animation == &"stairs", "follow " + shaft)
        var lower: float = player.position.y
        Input.action_release("move_right")
        Input.action_press("move_left")
        await _frames(24)
        Input.action_release("move_left")
        _check(player.position.y < lower and knight.animation == &"stairs", "reverse on " + shaft)
    await _enter("abyss")
    await _stand(Layout.ANATOMY_SLAB.get_center().x)
    await _frames(15)
    _check(level._anatomy_floor.broken and knight.animation == &"fall", "drop through cracked slab")
    await _frames(40)
    _check(level._standing_on_floor(Layout.CELLAR_FLOOR) and knight.animation == &"idle", "land in cellar")
    print("PASS  both spiral stairs, floor collapse and cellar landing")


func _theatre() -> void:
    await _enter("mortal")
    await _stand(Layout.THEATRE_MAIN_CURTAIN_X)
    await _attack()
    _use()
    _check(level.progress.get("theatre_curtain_open") == true and cue == &"interact"
        and player.attack_left == 0.0, "open curtain")
    _use()
    _check(not level.progress.theatre_curtain_open and not level.transferring, "close curtain")
    await _enter("bridge_gate")
    await _stand(level.data.routes[0].x)
    _use()
    _check(cue == &"interact" and not level.finished, "open the gate")
    await _frames(30)
    _bind()
    _check(level.section == "B2" and level.data.routes.size() == 3, "three choices on bridge")
    await _stand(level.data.routes[2].x)
    _use()
    await _frames(30)
    _bind()
    _check(level.section == "E3", "sword ending scene")
    await _stand(level.data.routes[0].x)
    _use()
    await _frames(30)
    _check(level.finished and paused, "confirm bridge ending")
    print("PASS  theatre curtain, bridge choices and sword ending")
