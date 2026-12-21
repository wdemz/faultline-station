extends SceneTree
## --fixed-fps 60 --script res://tests/journey_test.gd [-- --capture]
class MemorySave extends Node:
    var latest := {}
    func write(state: Dictionary) -> Error:
        latest = JSON.parse_string(JSON.stringify(state))
        return OK
    func exists() -> bool:
        return not latest.is_empty()
    func continue_game() -> Error:
        return get_node("/root/LevelManager").load_progress(latest)

var manager
var saves
var j
var failed := false
var capture := false

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        push_error(message)

func frames(n: int) -> void:
    for i in n:
        await physics_frame

func shot(id: String) -> void:
    if not capture:
        return
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://.godot/journey-" + id + ".png")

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

func enter(section: String, state := {}) -> void:
    state.level = "descent"
    state.section = section
    state.chapter_layout = 4
    check(manager.load_progress(state) == OK, "load "+section)
    await scene_changed
    j = current_scene.journey
    await frames(5)
    check(current_scene.section == section, "section "+section)

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    change_scene_to_file("res://scenes/levels/SkyBelfry.tscn")
    await scene_changed
    await process_frame
    check(paused and current_scene.has_node("Title"), "title on fresh launch")
    await shot("title")
    await tap(KEY_ENTER)
    await frames(6)
    check(not paused, "begin game")
    await shot("start")
    await tap(KEY_B)
    check(paused and current_scene.journey.menu.visible, "journal opens")
    for i in 4:
        await shot("page"+str(i))
        await tap(KEY_D)
    await tap(KEY_ESCAPE)
    check(not paused and not current_scene.get_node("PauseMenu").panel.visible, "modal escape")
    await tap(KEY_M)
    check(paused, "map opens")
    await shot("map")
    await tap(KEY_ESCAPE)
    check(not paused, "map closes")
    print("PASS  start, journal paging, modal controls")
    await enter("01")
    var p = j.actor
    p.position.x = 178
    await frames(3)
    await tap(KEY_F)
    check(j.foe != null, "first challenge")
    await frames(41)
    await shot("fight")
    await tap(KEY_Q)
    check(j.foe.hp == 2 and j.book.pool.stamina < 80, "skill and stamina")
    var previous: float = j.book.pool.stamina
    j.cast(0)
    check(j.book.pool.stamina == previous, "cooldown doesn't spend twice")
    Input.action_press("chain")
    await physics_frame
    Input.action_release("chain")
    await frames(125)
    check(not j.foe and j.book.bag.ore == 6 and saves.exists(), "sword victory autosaved")
    check(not j.book.claim("01") and j.book.bag.ore == 6, "no duplicate rewards")
    await shot("reward")
    print("PASS  melee and skills, rewards, cooldown and autosave")
    await enter("mortal",{"position":[1361,272],"theatre_curtain_open":true})
    await tap(KEY_F)
    check(j.foe != null, "director")
    j.foe.hit(2)
    await frames(64)
    check(j.foe.wave, "open curtain, audience affects combat")
    await shot("theatre")
    j.foe.hit(100)
    await frames(2)
    var book = j.book
    for id in book.RECORDS:
        book.claim(id)
    book.bag.ore = 2
    var herbs: int = book.bag.herb
    book.craft(0)
    check(book.bag.herb == herbs and book.bag.mage_mark == 0, "no partial debit")
    var coins: int = book.coins
    book.trade("ore",true)
    check(book.bag.ore == 3 and book.coins == coins - 5, "purchase")
    book.trade("wood", false)
    check(book.coins == coins - 3, "sale")
    book.craft(0)
    book.craft(1)
    check(book.bag.mage_mark == 1 and book.bag.ranger_mark == 1, "craft marks")
    check(not j.start_rite(0).is_empty(), "daylight blocks rite")
    book.period = 35
    check(j.start_rite(0) == "", "night ritual")
    j.actor.position.x -= 10
    await frames(2)
    check(j.rite == -1 and book.bag.mage_mark == 1, "movement interrupts, no lost mark")
    for index in 3:
        check(j.start_rite(index) == "", "begin rite "+str(index))
        await frames(730 if index == 2 else 490)
        check(j.rite == -1,"ritual ended")
    check(book.divine and book.roles.size() == 3 and j.actor.tuning.max_health == 10, "ascension")
    j.actor.set_health(9)
    current_scene.save_progress()
    saves.continue_game()
    await scene_changed
    await frames(8)
    j = current_scene.journey
    check(j.book.divine and j.actor.health == 9 and j.book.records.size() == 12,"JSON roundtrip")
    j.actor.die()
    await frames(40)
    check(not j.book.divine and j.book.bag.sun_mark == 1 and j.actor.health == 8, "death and respawn")
    await tap(KEY_Y)
    check(paused and j.menu.page == 3, "compass")
    await tap(KEY_E)
    await frames(10)
    check(current_scene.section == "sky_belfry" and not paused,"return to belfry")
    print("PASS  theatre, trade, recipes, timed rites, deity, respawn, compass and JSON")
    for section in ["01","heaven","mortal","workshop","clinic","abyss"]:
        await enter(section, {"anatomy_floor_broken":true})
        for key in j.stones:
            j.actor.respawn(j.stones[key] - Vector2(0,16))
            await frames(7)
            check(j.actor.is_on_floor() and j.nearby() == key, "stone accessible "+key)
            j.interact()
            if j.foe:
                j.foe.hit(99)
            check(key in j.book.records,"collect "+key)
    print("PASS  twelve world interactions")
    await enter("B2", {"position":[420,272], "journey":{"records":book.RECORDS.keys()}})
    check(j.nearby() == "13", "all twelve summon optional encounter")
    await tap(KEY_F)
    j.foe.hit(1)
    check(j.foe.hp == 24, "sun armor")
    j.foe.hit(8)
    check(j.foe.hp == 16 and not j.foe.armor, "first phase")
    await shot("thirteenth")
    j.foe.hit(8)
    check(j.foe.hp == 8 and j.foe.phase_hint().begins_with("冥域"), "final phase")
    j.foe.hit(8)
    check(j.book.unbound and j.stones.is_empty(), "bridge freed")
    var final_state = saves.latest.journey
    print("PASS  hidden bridge duel, three phases and saved outcome")
    for ending in ["E1","E2","E3"]:
        await enter(ending, {"journey":final_state})
        check(current_scene.data.ending != "", "ending scene")
        await shot(ending)
        j.actor.position.x = 420
        await frames(4)
        await tap(KEY_W)
        await frames(32)
        check(current_scene.finished and paused, "confirm "+ending)
        if ending == "E3":
            check("无人注视" in current_scene.get_node("PauseMenu").message.text,"secret epilogue")
        await shot(ending+"-end")
    print("PASS  three playable endings")
    quit(1 if failed else 0)
