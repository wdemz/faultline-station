extends SceneTree
## Run with --fixed-fps 60. Pass -- --capture for screenshots in .godot.
class MemorySave extends Node:
    var latest := {}
    func write(state: Dictionary) -> Error:
        latest = JSON.parse_string(JSON.stringify(state))
        return OK
    func exists() -> bool:
        return not latest.is_empty()
    func continue_game() -> Error:
        return get_node("/root/LevelManager").load_progress(latest)

var level
var p
var guide
var failed := false

func _initialize() -> void:
    run.call_deferred()

func frames(n: int) -> void:
    for i in n:
        await physics_frame

func check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        push_error("%s in %s at %s" % [message, current_scene.section, current_scene.player.position])

func shot(id: String) -> void:
    if "--capture" in OS.get_cmdline_user_args():
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://.godot/guide-" + id + ".png")

func tap(key: Key) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = key
    event.pressed = true
    Input.parse_input_event(event)
    await process_frame
    event = event.duplicate()
    event.pressed = false
    Input.parse_input_event(event)
    await process_frame

func place(x: float, floor_y: float) -> void:
    p.position = Vector2(x, floor_y - p.body_half_height() - 1)
    p.velocity = Vector2.ZERO
    await frames(36)

func bind_level() -> void:
    level = current_scene
    guide = level.guide
    p = level.player

func run() -> void:
    var saves := root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    change_scene_to_file("res://scenes/levels/SkyBelfry.tscn")
    await scene_changed
    bind_level()
    await tap(KEY_ENTER)
    await frames(60)
    check("A" in guide.hint and "D" in guide.hint, "open paths")
    await shot("start")
    await tap(KEY_M)
    await shot("map")
    await tap(KEY_SPACE)
    check(paused, "switch to world map without leaving the overlay")
    await shot("world")
    await tap(KEY_ESCAPE)
    Input.action_press("move_right")
    await frames(37)
    Input.action_release("move_right")
    await frames(5)
    check(guide.spar.nearby(), "reach echo")
    await tap(KEY_J)
    await frames(55)
    check(guide.spar.windup > 0 and "L" in guide.hint, "answer actual contact")
    await shot("practice")
    await frames(96)
    check(p.health == 5 and level.journey.book.coins == 15, "missed guard safe")
    for i in 2:
        await tap(KEY_J)
        await frames(44)
        Input.action_press("guard")
        await frames(68)
        Input.action_release("guard")
        await frames(54)
        check(guide.spar.blocked and level.journey.book.coins == 20, "one guard reward")
    print("PASS  nonlethal sparring, real guard, single reward")
    await place(331,870)
    Input.action_press("move_left")
    await tap(KEY_SPACE)
    await frames(24)
    Input.action_release("move_left")
    await frames(20)
    check(guide._herb_in_reach() == 0 and "F" in guide.hint, "jump to first shelf")
    await shot("herb")
    await tap(KEY_F)
    await tap(KEY_F)
    check(level.journey.book.bag.herb == 1, "pick once")
    await place(320,680)
    await frames(120)
    await shot("rope")
    check("W" in guide.hint and guide.show_leap, "jump hint and trajectory")
    await place(388,870)
    check(not guide.show_leap, "clear trajectory after a fall")
    check("E" in guide.hint, "offer retry")
    p.set_health(3)
    await tap(KEY_E)
    await frames(15)
    check(level._standing_on_floor(680) and p.health == 3, "return without healing")
    await place(695,680)
    await shot("east")
    Input.action_press("move_right")
    await tap(KEY_SPACE)
    await frames(21)
    Input.action_release("move_right")
    await frames(22)
    check(guide._herb_in_reach() == 1, "jump to east shelf")
    await tap(KEY_F)
    check(level.journey.book.bag.herb == 2, "collect pair")
    check(saves.continue_game() == OK, "reload")
    await scene_changed
    bind_level()
    await frames(10)
    check(guide._herb_in_reach() == -1 and level.journey.book.bag.herb == 2 and
        level.progress.get(guide.spar.REWARD) == true, "rewards survive save")
    await tap(KEY_B)
    for i in 3:
        await tap(KEY_S)
    await shot("craft")
    await tap(KEY_E)
    check(paused and level.journey.bench.visible and level.journey.book.bag.herb == 2, "preview without spending")
    await shot("bench")
    await tap(KEY_SPACE)
    await tap(KEY_SPACE)
    await tap(KEY_E)
    await tap(KEY_B)
    check(paused and level.journey.menu.visible and not level.journey.bench.visible, "return to journal")
    await tap(KEY_B)
    check(not paused, "close journal")
    check(level.journey.book.bag.herb == 0 and level.journey.book.bag.tonic == 2, "craft tonic")
    await tap(KEY_V)
    check(p.health == 5 and level.journey.book.bag.tonic == 1, "drink tonic")
    print("PASS  jump shelves, checkpoint retry, saved herbs, crafting and healing")
    await place(586,465)
    await frames(133)
    check("J" in guide.hint, "bell hint")
    check(level.tide.tide == 0.0, "dusk before the strike")
    await shot("bell")
    await tap(KEY_J)
    await frames(23)
    check(level.tide.tide > 0 and level.tide.tide < 1.0, "wave on contact")
    await shot("wave")
    await frames(16)
    check("W" in guide.hint, "exit hint")
    await shot("gate")
    await frames(65)
    check(level.tide.tide == 1.0, "settle after the first strike")
    await shot("tide")
    var before_repeat: float = level.tide.sea_time
    await tap(KEY_J)
    await frames(35)
    check(level.tide.tide == 1.0, "restrike keeps the night sky")
    check(level.tide.sea_time > before_repeat, "restrike preserves the whale's movement")
    check(saves.continue_game() == OK, "reload after ringing")
    await scene_changed
    bind_level()
    await frames(12)
    check(level.tide.tide == 1.0 and level.backdrop.material == level.tide.sky
        and "W" in guide.hint, "reload an open gate without replaying the wave")
    await shot("restored")
    await tap(KEY_W)
    await frames(65)
    check(current_scene.section == "S3", "travel to stairs")
    await shot("stairs")
    Input.action_press("move_right")
    for i in 200:
        if current_scene.player.position.x >= 560:
            break
        await physics_frame
    Input.action_release("move_right")
    await frames(4)
    await shot("door")
    await tap(KEY_W)
    await frames(66)
    check(current_scene.section == "01", "enter heaven")
    await shot("hall")
    await tap(KEY_F)
    await frames(55)
    check(current_scene.journey.foe != null, "challenge first echo")
    await shot("fight")
    print("PASS  bell and short stair transfer")
    quit(int(failed))
