extends "res://tests/journey_test.gd"
## --fixed-fps 60. Optional -- --capture writes six 2.5 second clips at 30 fps.
func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    var directory := "res://.godot/trireel"
    if capture:
        check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))==OK,"capture directory")
    var index := 0
    for view in [
        ["01",94,286,true], ["heaven",1130,270,false],
        ["mortal",122,270,true], ["workshop",128,270,false],
        ["abyss",1740,622,false], ["abyss",2260,622,false]
    ]:
        var state := {"position":[view[1],view[2]]}
        if view[0]=="abyss": state.anatomy_floor_broken = true
        await enter(view[0],state)
        await frames(15)
        var detail = current_scene.get_node("EchoLight").details
        var stepped := false
        var landed := false
        var lit := false
        var start: Vector2 = j.actor.position
        var key := "%s-%s" % [view[0],view[1]]
        for n in 150:
            if n==10: Input.action_press("move_right")
            if n==36: Input.action_press("jump")
            if n==38: Input.action_release("jump")
            if n==100: Input.action_release("move_right")
            await process_frame
            if not detail.wakes.is_empty():
                var w: Dictionary = detail.wakes.back()
                check(w.wet==view[3],key+" surface")
                if w.weight>=.64: landed = true
                else: stepped = true
            for lamp in detail.lamps:
                if lamp.flash>0: lit = true
            if capture and n%2==0:
                await RenderingServer.frame_post_draw
                check(root.get_texture().get_image().save_png(directory+"/%04d.png"%index)==OK,"capture")
                index += 1
        print(key," ",start," -> ",j.actor.position," step/impact/light ",[stepped,landed,lit])
        check(j.actor.position.x>start.x+152 and stepped and landed,key+" footfall")
        check(lit,key+" lamp reaction")
        await frames(16)
        check(detail.wakes.is_empty(),key+" decay")
    quit(int(failed))
