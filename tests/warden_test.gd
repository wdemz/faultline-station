extends "res://tests/journey_test.gd"
## Run at --fixed-fps 60. -- --demo records just the input-driven no-damage route.
var Warden

func pit(aided := false) -> void:
    await enter("abyss", {"anatomy_floor_broken":true, "position":[1370,622],
        "journey":{"weapon_seed":"45","records":["08"] if aided else []}})
    await frames(8)
    await tap(KEY_F)
    check(is_instance_of(j.foe, Warden), "arena starts at the key")

func wait_move(move: int, remaining: float) -> void:
    for n in 360:
        if j.foe and j.foe.move == move and j.foe.windup > 0 and j.foe.windup <= remaining:
            return
        await physics_frame
    check(false, "move timeout %s" % move)

func hold(action: String, ticks: int) -> void:
    Input.action_press(action)
    await frames(ticks)
    Input.action_release(action)

func run() -> void:
    Warden = load("res://scripts/journey/Warden.gd")
    var args := OS.get_cmdline_user_args()
    capture = "--capture" in args
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await pit()
    var b = j.foe
    var p = j.actor
    check(b.maximum == 22, "unaided strength")
    await frames(54)
    await shot("keeper")
    await wait_move(Warden.Move.FIST,0.43)
    await shot("fist")
    await wait_move(Warden.Move.FIST,0.10)
    Input.action_press("guard")
    await frames(11)
    Input.action_release("guard")
    check(b.stagger > 0 and b.hp == 20 and p.health == 5, "perfect guard")
    await shot("parried")
    await hold("attack",2)
    await frames(23)
    check(b.hp == 19, "riposte reaches the keeper")
    await wait_move(Warden.Move.GATE,1.85)
    Input.action_press("move_right")
    await frames(27)
    Input.action_release("move_right")
    await wait_move(Warden.Move.GATE,1.12)
    await shot("bait")
    await wait_move(Warden.Move.GATE,0.78)
    check(b.locked and absf(b.aim-b.position.x) <= Warden.HALF_GATE, "gate aimed at keeper")
    var mark: float = b.aim
    Input.action_press("move_left")
    await frames(30)
    Input.action_release("move_left")
    check(b.aim == mark, "gate stops following")
    await shot("locked")
    await wait_move(Warden.Move.GATE,0.06)
    await shot("gate")
    await frames(6)
    check(b.trapped and b.hp == 15 and p.health == 5, "safe bait and stagger")
    await shot("trapped")
    await hold("move_right",4)
    await hold("chain",2)
    await wait_move(Warden.Move.RIFT,0.41)
    check(b.hp == 10, "five attacks in the opening")
    await shot("rift")
    await wait_move(Warden.Move.RIFT,0.27)
    Input.action_press("jump")
    await frames(20)
    Input.action_release("jump")
    check(p.health == 5 and b.impact > 0, "single jump clears rift")
    await shot("jump")
    await wait_move(Warden.Move.FIST,0.10)
    await hold("guard",11)
    await hold("attack",2)
    await wait_move(Warden.Move.GATE,1.87)
    await hold("move_right",25)
    await wait_move(Warden.Move.GATE,0.78)
    await hold("move_left",30)
    await hold("move_right",3)
    await frames(21)
    check(b.hp == 3 and p.health == 5, "second trap, no damage")
    await hold("charge",85)
    await frames(19)
    check("10" in j.book.records and not j.foe, "relic immediately collected")
    await frames(49)
    await shot("release")
    check(j.actor.camera.position.x == 0, "camera released")
    await frames(102)
    check(not is_instance_valid(b), "farewell ends")
    print("PASS  arena, parry, locked bait, rift, reward and farewell")
    if "--demo" in args:
        # In movie mode the audio mixer only drains on rendered frames.
        var audio = root.get_node("Soundscape")
        audio.music = 0
        await frames(21)
        audio.score.stop()
        for voice in audio.voices:
            voice.stop()
        await frames(4)
    else:
        await edge_cases()
    quit(1 if failed else 0)

func edge_cases() -> void:
    check(saves.latest.journey.records.has("10"), "autosaved relic")
    saves.continue_game()
    await scene_changed
    await frames(6)
    j = current_scene.journey
    check("10" in j.book.records and not j.foe, "restore without replay")
    await pit(true)
    var b = j.foe
    var p = j.actor
    check(b.hp == 19, "clinic weakens keeper")
    await wait_move(Warden.Move.FIST,0.84)
    await hold("guard",58)
    check(p.health == 5 and b.hp == 19, "held guard is safe but no riposte")
    await wait_move(Warden.Move.GATE,0.57)
    var time: float = b.windup
    b.frozen = 0.5
    await frames(24)
    check(b.windup == time, "freeze stops gate timer")
    await wait_move(Warden.Move.GATE,0.27)
    await hold("jump",23)
    check(p.health == 4 and not b.trapped, "cannot jump through iron")
    b.hit(10)
    await wait_move(Warden.Move.RIFT,0.71)
    await hold("move_right",35)
    await frames(16)
    check(p.health == 4 and absf(b.position.x-p.position.x) <= 64, "safe between fists")
    p.position.x = b.anchor.x - 332
    await frames(2)
    check(not j.foe and p.camera.position.x == 0 and "10" not in j.book.records, "escape")
    p.position.x = j.stones["10"].x
    await frames(3)
    await tap(KEY_F)
    check(j.foe and j.foe.hp == 19, "fresh retry")
    p.set_health(1)
    await wait_move(Warden.Move.FIST,0.05)
    await frames(46)
    check(not j.foe and p.health > 0 and "10" not in j.book.records, "death cancels encounter")
    print("PASS  restore, clinic, freeze, damage, shelter, escape and death")
    var old_save: Dictionary = saves.latest.duplicate(true)
    change_scene_to_file("res://scenes/levels/SkyBelfry.tscn")
    await scene_changed
    await frames(3)
    await shot("warden-title")
    await tap(KEY_F6)
    await frames(12)
    j = current_scene.journey
    check(not paused and j.nearby() == "10" and j.book.visited.is_empty(), "practice from title")
    var offset: Vector2 = (j.actor.camera.get_screen_center_position() - j.actor.position).abs()
    check(offset.x < 290 and offset.y < 155, "practice camera frames knight on lower floor")
    await shot("practice-pit")
    await tap(KEY_F)
    j.foe.hit(99)
    await frames(5)
    await tap(KEY_F5)
    check(saves.latest == old_save, "practice cannot overwrite story save")
    await tap(KEY_F6)
    await frames(10)
    check("10" not in current_scene.journey.book.records, "practice reset")
    print("PASS  practice, replay and isolated save")
