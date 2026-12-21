extends "res://tests/journey_test.gd"
## Use the story scenes and JSON round trips, never the player's save files.
const Layout = preload("res://scripts/descent/DescentLayout.gd")

func map_check(room: String, waypoint: String, image: String) -> void:
    await tap(KEY_M)
    var atlas = current_scene.find_child("DescentMap", true, false)
    check(paused and atlas.visible, "open atlas")
    check(atlas._respawn_room() == room, "respawn pin: " + room)
    check(atlas._waypoint_room("abyss") == waypoint, "compass pin: " + waypoint)
    await shot(image)
    await tap(KEY_ESCAPE)

func arrive() -> void:
    await scene_changed
    await frames(8)
    j = current_scene.journey

func cellar() -> void:
    await enter("abyss", {"journey":{"visited":["01"]}})
    await map_check("12","12","p0-upper")
    check(not current_scene.cellar_waypoint_active(), "upper floor does not unlock cellar")
    j.actor.position.x = Layout.ANATOMY_X + 330
    await frames(60)
    check(current_scene.progress.get("anatomy_floor_broken") == true, "break slab")
    check(not current_scene.cellar_waypoint_active(), "drop alone is insufficient")
    Input.action_press("move_right")
    await frames(16)
    Input.action_release("move_right")
    await frames(4)
    check(saves.latest.get("cellar_lamp_lit") == true, "lamp unlock in first autosave")
    check(saves.latest.get("checkpoint") == Layout.CELLAR_CHECKPOINT,"saved lamp")
    var original: Dictionary = saves.latest.duplicate(true)
    await map_check(Layout.ANATOMY_CELLAR,Layout.ANATOMY_CELLAR,"p0-cellar")
    j.actor.position.x = 2321
    await frames(5)
    check(saves.latest.checkpoint == "黑石祭坛" and saves.latest.cellar_lamp_lit, "switch checkpoints")
    check(saves.continue_game() == OK, "reload altar")
    await arrive()
    await map_check("11",Layout.ANATOMY_CELLAR,"p0-altar")
    check(j.travel("01") == "", "depart by compass")
    await arrive()
    check(current_scene.section == "01" and current_scene.cellar_waypoint_active(), "unlock follows traveller")
    await tap(KEY_Y)
    for i in j.book.WAYPOINTS.keys().find("abyss"):
        await tap(KEY_S)
    check(j.menu.lines[j.menu.row].contains("地窖"),"compass label")
    await shot("p0-compass")
    await tap(KEY_E)
    await frames(10)
    j = current_scene.journey
    check(current_scene.current_room() == Layout.ANATOMY_CELLAR and j.actor.is_on_floor(), "safe arrival")
    check(current_scene.checkpoint_id == Layout.CELLAR_CHECKPOINT and j.nearby() == "", "lamp active, outside encounter")
    check(j.actor.position.x > Layout.CELLAR_LAMP_X, "landing on casino side")
    await shot("p0-arrival")
    j.actor.die()
    await frames(50)
    check(absf(j.actor.position.x - Layout.CELLAR_LAMP_X) < 1, "cellar death after warp")
    original.erase("cellar_lamp_lit")
    await enter("abyss",original)
    check(current_scene.cellar_waypoint_active(), "old save with lamp")
    await enter("abyss",{"anatomy_floor_broken":true,"checkpoint":"黑石祭坛"})
    check(not current_scene.cellar_waypoint_active(),"old save at altar has no lamp proof")
    check(j.travel("abyss") == "", "ordinary return to upper floor")
    await arrive()
    check(current_scene.current_room() == "12","no skipped lamp")
    print("PASS  drop, lamp, JSON, cross-realm travel, compass UI, legacy saves")

func arena(side: int) -> void:
    var x := 1370 + 100 * side
    var retry := 1140 if side < 0 else 1660
    await enter("abyss", {"position":[x,622], "checkpoint":"黑石祭坛", "anatomy_floor_broken":true,
        "cellar_lamp_lit":true, "journey":{"visited":["01","heaven","mortal","workshop","clinic"],
        "records":["01","02","03","05","08","12"]}})
    # Cross the key before pressing F. The approach side should still win.
    j.actor.position.x = 1370 - side * 25
    await frames(3)
    await tap(KEY_F)
    check(j.foe != null and j.foe.hp == 19,"aided warden")
    await map_check("10",Layout.ANATOMY_CELLAR,"p0-pit-" + str(side))
    j.actor.position.x = 1370 - side * 180
    await frames(2)
    j.actor.die()
    await frames(49)
    check(j.actor.health > 0 and not j.foe and j.actor.is_on_floor(),"safe retry")
    check(absf(j.actor.position.x-retry) < 1 and j.actor.facing == -side,"retry side " + str(side))
    check(current_scene.checkpoint_id == "黑石祭坛" and j.nearby() == "","keep permanent checkpoint")
    await shot("p0-retry-" + str(side))
    var action := "move_right" if side < 0 else "move_left"
    Input.action_press(action)
    for i in 100:
        if j.nearby() == "10": break
        await physics_frame
    Input.action_release(action)
    await tap(KEY_F)
    check(j.foe != null and j.foe.hp == 19, "voluntary fresh retry")
    j.actor.position.x = 1370 + side * 350
    await frames(4)
    check(not j.foe,"can abandon")
    j.actor.die()
    await frames(49)
    check(absf(j.actor.position.x-2321) < 1,"normal death after escape")
    print("PASS  approach, dodge, death, voluntary retry and escape on side ",side)

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await cellar()
    await arena(-1)
    await arena(1)
    await enter("sky_belfry")
    await tap(KEY_M)
    await shot("p0-belfry")
    await tap(KEY_SPACE)
    await shot("p0-first")
    await tap(KEY_ESCAPE)
    print("DONE  route support  failed=",failed)
    quit(1 if failed else 0)
