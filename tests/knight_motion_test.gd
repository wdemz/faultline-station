extends SceneTree
## godot --path . --headless --fixed-fps 60 --script res://tests/knight_motion_test.gd
## Standalone physics fixture. No level, checkpoints, or save files are involved.
const State = preload("res://scripts/player/PlayerState.gd").Value
const Layers = preload("res://scripts/utils/Constants.gd")

class Target extends StaticBody2D:
    var damage := 0

    func take_damage(amount: int) -> void:
        damage += amount

var player
var knight
var contacts: Array[Rect2] = []
var jumps := 0
var deaths := 0
var zero_health_signals := 0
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


func _tap(action: StringName) -> void:
    Input.action_press(action)
    await physics_frame
    Input.action_release(action)
    await physics_frame


func _box(body: StaticBody2D, at: Vector2, size: Vector2) -> void:
    var shape := RectangleShape2D.new()
    shape.size = size
    var collider := CollisionShape2D.new()
    collider.shape = shape
    collider.position = at
    body.add_child(collider)


func _run() -> void:
    var ground := StaticBody2D.new()
    _box(ground, Vector2(0, 8), Vector2(2000, 16))
    _box(ground, Vector2(0, -208), Vector2(2000, 16))
    root.add_child(ground)
    var wall := StaticBody2D.new()
    wall.collision_layer = Layers.WALL
    _box(wall, Vector2(328, -60), Vector2(16, 120))
    root.add_child(wall)
    var target := Target.new()
    target.collision_layer = Layers.ENEMY
    _box(target, Vector2(40, -15), Vector2(12, 12))
    _box(target, Vector2(40, -29), Vector2(12, 12))
    root.add_child(target)
    root.get_node("AbilityManager").restore(["dash", "wall_climb"])
    player = load("res://scenes/player/Player.tscn").instantiate()
    player.position = Vector2(0, -16)
    root.add_child(player)
    var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://config/descent_professions.json"))
    player.tuning = player.tuning.merged(config.professions.knight.tuning, true)
    knight = load("res://scripts/player/Knight.gd").new()
    knight.actor = player
    player.visual.add_child(knight)
    player.attack_hit_frame.connect(func(bounds: Rect2) -> void: contacts.append(bounds))
    player.action_cued.connect(func(action: StringName, duration: float) -> void:
        if action == &"double_jump" and duration > 0:
            jumps += 1)
    player.died.connect(func() -> void: deaths += 1)
    player.health_changed.connect(func(health: float, _max: int) -> void:
        if health == 0:
            zero_health_signals += 1)
    await _frames(4)
    await _check_attack(target)
    await _check_air_actions()
    await _check_wall()
    await _check_landing()
    await _check_inversion_and_respawn()
    await _check_stride()
    await _check_reactions()
    if not failed:
        print("PASS  knight contact, interruption, double jump, dash, wall, inverted gravity, respawn, stride")
    quit(1 if failed else 0)


func _check_attack(target: Target) -> void:
    await _tap(&"attack")
    Input.action_press(&"move_left")
    await _frames(14)
    _check(player.facing == 1 and player.velocity.x < 0, "backstep changed attack direction")
    _check(contacts.is_empty() and target.damage == 0, "contact before the active frame")
    await physics_frame
    _check(contacts.size() == 1 and contacts[0].is_equal_approx(player.attack_bounds()),
        "contact did not use the current tick's position")
    _check(knight.animation == &"attack" and knight.frame_coords == Vector2i(0, 15) and not player.slash.visible,
        "contact and blade were out of sync")
    Input.action_release(&"move_left")
    await _frames(12)
    _check(contacts.size() == 1 and target.damage == 1, "one swing must hit a multi-shape enemy once")
    _check(player.attack_left == 0.0, "attack still active after its 27th tick")
    # Entering a scripted interaction during an attack must also stop this frame's movement.
    var before: Vector2 = player.position
    player.attack_started.connect(func() -> void:
        player.cancel_actions()
        player.set_physics_process(false), CONNECT_ONE_SHOT)
    Input.action_press(&"attack")
    await physics_frame
    Input.action_release(&"attack")
    Input.action_press(&"move_left")
    await physics_frame
    Input.action_release(&"move_left")
    _check(player.position == before and player.attack_left == 0 and player.visual.scale.x < 0,
        "script takeover drifted or kept the old facing")
    player.set_physics_process(true)
    await _tap(&"move_right")


func _check_air_actions() -> void:
    await _tap(&"jump")
    await _frames(4)
    _check(player.velocity.y < 0 and jumps == 0 and knight.animation == &"jump",
        "ground jump consumed an aerial charge or skipped its pose")
    root.get_node("AbilityManager").unlock_ability("double_jump")
    await _tap(&"jump")
    await _frames(2)
    var before: float = player.velocity.y
    await _tap(&"jump")
    _check(jumps == 1 and player.velocity.y > before and knight.animation == &"double_jump",
        "double jump did not consume exactly one charge or show its pose")
    Input.action_press(&"attack")
    await _tap(&"dash")
    Input.action_release(&"attack")
    await _tap(&"move_left")
    _check(player.motion_action == &"dash" and player.facing == 1 and player.velocity.x > 0
        and knight.animation == &"air_attack", "aerial attack or dash direction diverged")
    player.take_damage(1, player.position.x + 8)
    player.take_damage(1, player.position.x + 8)
    _check(player.state == State.HURT and player.motion_action == &"" and player.health == 4,
        "hurt state or immunity missing")
    await _frames(2)
    _check(knight.animation == &"hurt", "missing hurt pose")
    await _frames(12)
    _check(player.motion_action == &"" and player.velocity.x == 0, "interrupted dash resumed")
    _check(contacts.size() == 1 and player.attack_left == 0, "interrupted attack still hit")


func _check_wall() -> void:
    player.respawn(Vector2(295, -68))
    await _frames(2)
    Input.action_press(&"move_right")
    Input.action_press(&"move_up")
    await _frames(2)
    _check(player.motion_action == &"" and knight.animation == &"wall" and knight.frame_coords.x < 3,
        "anticipated wall without attaching outside the probe")
    await _frames(4)
    _check(player.motion_action == &"wall" and knight.frame_coords.x >= 3, "wall hand contact")
    Input.action_release(&"move_right")
    Input.action_release(&"move_up")
    player.respawn(Vector2(309, -16))
    await _frames(3)
    Input.action_press(&"move_right")
    Input.action_press(&"move_up")
    await _frames(8)
    _check(player.motion_action == &"wall" and player.velocity.y < 0 and knight.animation == &"wall",
        "wall ascent missing")
    Input.action_release(&"move_up")
    Input.action_press(&"move_down")
    await _frames(2)
    _check(player.motion_action == &"wall" and player.velocity.y > 0, "wall descent missing")
    var cushion := false
    for i in 12:
        await physics_frame
        cushion = cushion or knight.animation == &"land"
    _check(cushion, "missing landing on wall descent with horizontal input held")
    _check(player.is_grounded() and player.motion_action == &"", "climbing into the floor")
    Input.action_release(&"move_down")
    Input.action_release(&"move_right")


func _check_landing() -> void:
    player.respawn(Vector2(0, -110))
    await _frames(12)
    _check(knight.animation == &"fall", "free fall pose missing")
    await _frames(12)
    _check(player.is_grounded() and knight.animation == &"land", "landing pose missing")
    await _frames(8)
    _check(knight.animation == &"idle", "landing pose did not clear")
    await _tap(&"dash")
    _check(knight.animation == &"dash", "dash pose missing")
    player.cancel_actions()
    await _frames(2)


func _check_inversion_and_respawn() -> void:
    player.set_gravity_inverted(true)
    _check(not player.is_grounded(), "inversion reused the old floor contact")
    player.respawn(Vector2(0, -184))
    await _frames(3)
    _check(player.is_grounded() and player.attack_bounds().get_center().y > player.position.y,
        "inverted hitbox faces the wrong surface")
    await _tap(&"jump")
    await _frames(2)
    await _tap(&"jump")
    _check(player.velocity.y > 0 and jumps == 2, "inverted jump direction or charge")
    await _tap(&"attack")
    player.immunity_left = 0.0
    player.take_damage(5, 20.0)
    player.die()
    await _frames(20)
    _check(deaths == 1 and zero_health_signals == 1 and player.state == State.DEATH
        and knight.animation == &"death",
        "death should be final until respawn and signalled once")
    _check(contacts.size() == 1 and player.velocity == Vector2.ZERO, "action continued after death")
    player.respawn(Vector2(0, -184))
    _check(player.state == State.IDLE and player.visual.modulate == Color.WHITE
        and player.visual.scale.y < 0 and not player.slash.visible and player.health == 5,
        "respawn retained stale combat or visual state")


func _check_stride() -> void:
    player.set_gravity_inverted(false)
    player.respawn(Vector2(-480, -16))
    await _frames(6)
    Input.action_press(&"move_right")
    await _frames(2)
    var start_row: int = knight.ROWS.find(&"start_run")
    _check(knight.frame_coords.y == start_row, "standing start must use the entry poses")
    Input.action_release(&"move_right")
    await _frames(2)
    _check(knight.animation == &"brake" and knight.frame_coords.y == start_row,
        "a short tap must settle without jumping into a full stride")
    await _frames(6)
    _check(knight.animation == &"idle", "short stop failed to settle")
    Input.action_press(&"move_right")
    await _frames(9)
    var x: float = player.position.x
    var start_pose: int = knight.frame_coords.x
    for i in range(1, knight.FRAMES + 1):
        await physics_frame
        var expected := Vector2i((start_pose + i) % knight.FRAMES, knight.ROWS.find(&"run"))
        _check(knight.frame_coords == expected, "skipped or repeated run pose %s" % expected)
    _check(absf(player.position.x - x - knight.RUN_STRIDE) < 0.05, "run stride and distance disagree")
    Input.action_release(&"move_right")
    await _frames(2)
    _check(knight.animation == &"brake" and knight.frame_coords.y == knight.ROWS.find(&"brake"),
        "missing planted stop after a full stride")
    await _frames(6)
    _check(knight.animation == &"idle", "planted stop failed to settle")


func _check_reactions() -> void:
    for facing in [-1.0, 1.0]:
        for side in [-1.0, 1.0]:
            player.facing = facing
            player.set_gravity_inverted(facing < 0.0)
            player.respawn(Vector2(-360, -184 if facing < 0.0 else -16))
            await _frames(4)
            player.immunity_left = 0.0
            player.take_damage(1, player.position.x + 20.0 * side)
            await _frames(2)
            _check(knight.animation == &"hurt" and knight.frame_coords.x < 6, "immediate recoil")
            _check(signf(knight.global_transform.x.x) == side and player.facing == facing
                and signf(player.velocity.x) == -side, "front/back recoil changed facing or opposed impulse")
            await _frames(10)
            _check(knight.frame_coords.x >= 13 and knight.animation == &"hurt", "missing balance recovery")
            await _frames(5)
            _check(knight.scale.x > 0 and knight.animation != &"hurt", "stale hurt mirror")
    player.set_gravity_inverted(false)
    player.respawn(Vector2(-360, -16))
    await _frames(4)
    player.cue_action(&"hurt", 0.14, player.position.x - 8.0)
    await _frames(2)
    _check(knight.animation == &"hurt" and knight.frame_coords.x < 6 and player.hurt_left == 0,
        "short reminder needs impact without stun")
    await _frames(6)
    _check(knight.animation == &"hurt" and knight.frame_coords.x > 14, "short reminder recovery")
    await _frames(3)
    _check(knight.animation == &"idle", "reminder did not clear")
