extends "res://tests/belfry_guide_test.gd"
## Walk the full optional route, including the swing, with normal inputs.
func walk(x: float) -> void:
    var side := signf(x-p.position.x)
    var key := "move_left" if side < 0 else "move_right"
    Input.action_press(key)
    for i in 230:
        if (x-p.position.x)*side < 2.1: break
        await physics_frame
    Input.action_release(key)
    await frames(2)
    check(absf(p.position.x-x) < 8,"walk to %d" % x)

func climb(x: float, y: float) -> void:
    await walk(x)
    Input.action_press("move_up")
    for i in 115:
        if level._standing_on_floor(y): break
        await physics_frame
    Input.action_release("move_up")
    await frames(4)
    check(level._standing_on_floor(y),"climb to %d" % y)

func run() -> void:
    var saves := root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    change_scene_to_file("res://scenes/levels/SkyBelfry.tscn")
    await scene_changed
    bind_level()
    await frames(8)
    await shot("shoal-title")
    if "--capture" in OS.get_cmdline_user_args():
        level.get_node("Title").get_child(0).clock = 12.0
        await frames(3)
        await shot("shoal-title-night")
    await tap(KEY_ENTER)
    await frames(53)
    await shot("shoal-bridge")
    await tap(KEY_C)
    check("小满" in level.journey.message,"first conversation")
    await shot("shoal-story")
    await tap(KEY_M)
    await shot("shoal-map")
    await tap(KEY_ESCAPE)
    await walk(838)
    check(guide.shoal.found(0),"rescue on bridge")
    await shot("shoal-first")
    await walk(331)
    await climb(141,680)
    await walk(277)
    await tap(KEY_SPACE)
    await frames(17)
    await tap(KEY_SPACE)
    await frames(7)
    check(not level.tide.steps.is_empty(),"air step ripple")
    await shot("shoal-air")
    await frames(43)
    check(guide.shoal.count_found()==2 and guide.shoal.found(1),"rescue above west ledge")
    check(saves.continue_game()==OK,"load midair rescue")
    await scene_changed
    bind_level()
    await frames(26)
    check(guide.shoal.count_found()==2 and level._standing_on_floor(680),"safe landing and two fish")
    await walk(329)
    await shot("shoal-launch")
    Input.action_press("move_right")
    Input.action_press("move_up")
    await tap(KEY_SPACE)
    for i in 60:
        if level._on_rope: break
        await physics_frame
    check(level._on_rope,"catch rope")
    await frames(8)
    await shot("shoal-swing")
    for i in 60:
        if p.position.x>555: break
        await physics_frame
    await tap(KEY_SPACE)
    Input.action_release("move_up")
    for i in 55:
        if level._standing_on_floor(680): break
        await physics_frame
    Input.action_release("move_right")
    check(level._standing_on_floor(680),"reach east")
    await climb(695,465)
    await walk(365)
    check(guide.shoal.count_found()==3 and level.journey.book.coins==27,"all three and reward")
    await frames(18)
    await shot("shoal-three")
    await walk(628)
    await frames(131)
    await shot("shoal-bell")
    await tap(KEY_J)
    await frames(43)
    await shot("shoal-wave")
    await frames(68)
    check(level.tide.tide==1 and level.tide.whale.pod==3,"whale reunited with all three")
    await shot("shoal-night")
    check(saves.continue_game()==OK,"reload after bell")
    await scene_changed
    bind_level()
    await frames(20)
    await walk(365)
    check(level.tide.whale.pod==3 and level.journey.book.coins==27,"no duplicate reward")
    await walk(586)
    await tap(KEY_W)
    await frames(70)
    check(current_scene.section=="S3","exit")
    await tap(KEY_C)
    check("云鲸" in current_scene.journey.message,"new story on the stairs")
    await shot("shoal-stair")
    print("Returning shoal checks complete")
    quit(int(failed))
