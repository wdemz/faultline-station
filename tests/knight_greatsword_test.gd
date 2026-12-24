extends SceneTree
## godot --path . --headless --fixed-fps 60 --script res://tests/knight_greatsword_test.gd

const Layers := preload("res://scripts/utils/Constants.gd")

class Target extends StaticBody2D:
    var damage: Array[int] = []

    func take_damage(amount: int) -> void:
        damage.append(amount)

var player
var knight
var target := Target.new()
var hits: Array[StringName] = []
var starts: Array[int] = []
var failed := false


func _initialize() -> void:
    _run.call_deferred()


func _check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        push_error(message)


func _frames(count: int) -> void:
    for index in count:
        await physics_frame


func _tap(action: StringName) -> void:
    Input.action_press(action)
    await physics_frame
    Input.action_release(action)
    await physics_frame


func _box(body: StaticBody2D, at: Vector2, size: Vector2) -> void:
    var shape := RectangleShape2D.new()
    shape.size = size
    var collision := CollisionShape2D.new()
    collision.shape = shape
    collision.position = at
    body.add_child(collision)


func _run() -> void:
    var ground := StaticBody2D.new()
    _box(ground, Vector2(0, 8), Vector2(2000, 16))
    root.add_child(ground)
    _box(target, Vector2(55, -16), Vector2(10, 16))
    _box(target, Vector2(55, -36), Vector2(10, 16))
    target.collision_layer = Layers.ENEMY
    root.add_child(target)
    root.get_node("AbilityManager").restore(["dash"])
    player = load("res://scenes/player/Player.tscn").instantiate()
    player.position.y = -16.0
    root.add_child(player)
    var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://config/descent_professions.json"))
    player.tuning = player.tuning.merged(config.professions.knight.tuning, true)
    knight = load("res://scripts/player/Knight.gd").new()
    knight.actor = player
    player.visual.add_child(knight)
    knight.inbetweens = "--inbetweens" in OS.get_cmdline_user_args()
    player.attack_started.connect(func(): starts.append(Engine.get_physics_frames()))
    player.attack_hit_frame.connect(func(_bounds): hits.append(player.attack_clip))
    await _frames(4)
    await _check_chains()
    await _check_charge()
    await _check_guard()
    await _check_patrol()
    await _check_cancellation()
    player.queue_free()
    ground.queue_free()
    target.queue_free()
    await _frames(2)
    await _check_boss()
    if not failed:
        print("PASS  five normals, five-hit link, charge damage, directional guard, riposte, cancels and dancer parry")
    quit(1 if failed else 0)


func _check_chains() -> void:
    for index in 5:
        await _tap(&"attack")
        await _frames(25)
    _check(hits == player.GROUND_COMBO, "all five J contacts in order")
    await _tap(&"chain")
    for frame in 126:
        var before := hits.size()
        await physics_frame
        if hits.size() > before:
            _check(knight.animation == hits.back() and knight.frame_coords.y == knight.CONTACT_FRAME,
                "chain blade and damage disagree for %s" % hits.back())
    _check(starts.size() == 10 and hits.slice(5) == player.CHAIN and target.damage.size() == 10,
        "five U contacts exactly once")
    if starts.size() == 10:
        for index in 4:
            _check(starts[6 + index] - starts[5 + index] == player.CHAIN_BEATS[index], "chain timing")
    hits.clear()
    await _tap(&"attack")
    await _tap(&"chain")
    await _frames(37)
    _check(hits == [&"attack", &"chain_1"], "U buffered during J")
    Input.action_press(&"guard")
    await _frames(2)
    _check(player.guarding and knight.texture == knight.STRIKE_SHEET
        and knight.frame_coords.y > knight.CONTACT_FRAME, "guard must cover the visual follow-through")
    await _frames(18)
    _check(player.guarding and knight.animation == &"guard" and hits.size() == 2,
        "guard cancels the rest of the chain after impact")
    Input.action_release(&"guard")
    await _frames(2)


func _check_charge() -> void:
    for tier in 4:
        target.damage.clear()
        hits.clear()
        Input.action_press(&"charge")
        await _frames(27 * tier + 4)
        _check(player.charging and player.charge_level == tier and hits.is_empty()
            and knight.animation == &"charge", "charge tier %d" % tier)
        Input.action_release(&"charge")
        await _frames(17)
        _check(knight.animation == &"charged" and knight.frame_coords.y == knight.CONTACT_FRAME
            and hits.size() == 1, "charge impact pose %d" % tier)
        await _frames(21)
        _check(hits == [&"charged"] and target.damage == [tier + 1], "charge damage %d" % tier)
        _check(not player.charging and player.charge_level == 0, "release clears held charge")
    await _tap(&"attack")
    Input.action_press(&"charge")
    await _frames(18)
    _check(player.charging and hits.back() == &"attack", "charge cancels recovery after a normal hit")
    player.cancel_actions()
    Input.action_release(&"charge")
    await _frames(40)
    _check(hits.back() == &"attack", "scene takeover leaked a charge")


func _check_guard() -> void:
    var hp: float = player.health
    Input.action_press(&"guard")
    await _frames(3)
    player.take_damage(1, player.position.x + 12.0)
    _check(player.perfect_guard and player.riposte_left > 0.0 and player.health == hp, "timed parry")
    await _frames(2)
    _check(knight.animation == &"parry", "perfect guard visual")
    await _tap(&"attack")
    Input.action_release(&"guard")
    await _frames(28)
    _check(hits.back() == &"finisher" and player.riposte_left == 0.0, "J riposte while holding guard")
    Input.action_press(&"guard")
    await _frames(16)
    player.take_damage(1, player.position.x + 12.0)
    _check(not player.perfect_guard and player.guard_flash > 0.0 and player.health == hp, "held guard")
    await _frames(2)
    _check(knight.animation == &"block", "ordinary block visual")
    player.take_damage(1, player.position.x - 12.0)
    Input.action_release(&"guard")
    _check(not player.guarding and player.health == hp - 1.0, "back hit bypasses guard")
    player.respawn(Vector2(0, -16))
    await _frames(4)


func _check_patrol() -> void:
    var enemy = load("res://scenes/enemies/BasicEnemy.tscn").instantiate()
    enemy.position = Vector2(60, -13)
    enemy.patrol = Vector2(-100, 200)
    enemy.direction = -1.0
    player.immunity_left = 0.0
    root.add_child(enemy)
    Input.action_press(&"guard")
    await _frames(68)
    _check(enemy.direction > 0.0 and enemy.position.x > 35.0 and player.health == 5.0,
        "patrol must rebound instead of walking straight through the guard")
    Input.action_release(&"guard")
    enemy.queue_free()
    await _frames(2)


func _check_cancellation() -> void:
    hits.clear()
    await _tap(&"chain")
    await _tap(&"dash")
    await _frames(30)
    _check(hits.is_empty() and player.attack_left == 0.0, "dash cancels chain and buffered hits")
    Input.action_press(&"charge")
    await _frames(40)
    await _tap(&"jump")
    Input.action_release(&"charge")
    await _frames(56)
    _check(hits.is_empty() and not player.charging and player.charge_level == 0, "jump cancels charge")


func _check_boss() -> void:
    var level = load("res://scenes/levels/Treasury.tscn").instantiate()
    root.add_child(level)
    player = level.player
    player.equip_weapon(preload("res://scripts/weapon/WeaponGenerator.gd").generate(45))
    level.journey.book.combat_rng.seed = 45 ^ 0x41B723F5
    var boss = level._treasury._canon
    await _frames(8)
    var hp: float = player.health
    for frame in 300:
        if boss._pose == boss.Pose.SWEEP:
            var distance: float = boss._sweep_edge().x - boss._room_player().x
            if absf(distance) < 34.0:
                player.facing = signf(distance)
                Input.action_press(&"guard")
        if boss._parried:
            break
        await physics_frame
    Input.action_release(&"guard")
    _check(player.health == hp and boss._parried and boss._core_open(), "a perfect block exposes the gear")
    await _tap(&"attack")
    await _frames(22)
    _check(boss._core_damage == 1, "ground riposte reaches the exposed gear")
    Input.action_press(&"charge")
    await _frames(82)
    Input.action_release(&"charge")
    await _frames(20)
    _check(boss._core_damage == boss.INTRO_CORE, "full charge breaks the exposed gear at its phase cap")
    level._treasury.stop_audio_for_quit()
    level.queue_free()
    await _frames(2)
    # Let the dummy audio backend release the final piano voices.
    var deadline := Time.get_ticks_msec() + 240
    while Time.get_ticks_msec() < deadline:
        await process_frame
