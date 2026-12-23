extends "res://tests/journey_test.gd"
## Run with --headless --fixed-fps 60 --script res://tests/score_test.gd.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
var sound

func expect_track(track: String, after := 48) -> void:
    await frames(after)
    check(sound._next == track, "target "+track+" in "+current_scene.section)
    for key in sound.scores:
        var audible: bool = track == key and sound.music > 0
        check(sound.scores[key].playing == audible, "playback "+key+" during "+track)
        check((sound._gains[key] > .001) == audible, "level "+key+" during "+track)

func run() -> void:
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    sound = root.get_node("Soundscape")
    sound.music = 6
    for score in sound.scores.values():
        check(score.stream.loop and score.stream.get_length() >= 11.9, "loopable Ogg")
    change_scene_to_file("res://scenes/levels/SkyBelfry.tscn")
    await scene_changed
    await expect_track("pilgrim")
    check(paused, "music on cover")
    await tap(KEY_ENTER)
    await frames(12)
    for section in Layout.ROOMS:
        if section in ["E1","E2","E3"]: continue
        await enter(section)
        await expect_track("pilgrim", 2)
        check(sound._gains.pilgrim > .17, "no fade at door "+section)
    print("Checked cover and exploration across all three realms")
    await enter("01")
    j.actor.position.x = 178
    await frames(5)
    await tap(KEY_F)
    await frames(8)
    check(sound._gains.pilgrim > 0 and sound._gains.echoes > 0, "combat crossfade")
    await expect_track("echoes", 23)
    j.foe.hit(99)
    await expect_track("pilgrim")
    j.book.bag.mage_mark = 1
    j.book.period = 35
    check(j.start_rite(0).is_empty(), "begin ritual")
    await expect_track("vigil")
    j.actor.position.x -= 12
    await expect_track("pilgrim")
    await enter("mortal", {"position":[1361,272],"theatre_curtain_open":true})
    await tap(KEY_F)
    await expect_track("curtain")
    j.foe.hit(99)
    await expect_track("pilgrim")
    await enter("abyss", {"anatomy_floor_broken":true,"position":[1370,622]})
    await tap(KEY_F)
    await expect_track("iron_gate")
    j.actor.die()
    await expect_track("pilgrim", 65)
    await enter("B2", {"position":[420,272],"journey":{"records":j.book.RECORDS.keys()}})
    await tap(KEY_F)
    await expect_track("empty_seat")
    j.foe.hit(99)
    await expect_track("pilgrim")
    print("Checked challenges, ritual interruption, victory and respawn")
    var piano = load("res://scripts/descent/TreasuryPuzzle.gd")
    await enter("heaven", {"position":[Layout.TREASURY_START_X+piano.CROWN_PEDESTAL.x,272]})
    check(current_scene._treasury_view, "walk through piano room")
    await expect_track("pilgrim")
    await tap(KEY_E)
    check(current_scene._treasury.canon_playing(), "start dancer")
    await expect_track("")
    await enter("clinic")
    await expect_track("pilgrim")
    sound.music = 0
    await expect_track("pilgrim")
    sound.music = 6
    await expect_track("pilgrim")
    print("Checked piano passage, active canon and music slider")
    var choices := {"E1":"throne","E2":"mirror","E3":"sword"}
    for section in choices:
        await enter(section, {"position":[420,272]})
        await expect_track(choices[section])
        await tap(KEY_W)
        await expect_track(choices[section])
        check(paused and current_scene.finished, "ending stays audible "+section)
        await enter("B2")
        await expect_track("pilgrim")
    print("Checked three endings and return to bridge")
    quit(int(failed))
