extends "res://tests/journey_test.gd"
## Use the actual room loader, camera, HUD and in-memory save system.

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    for view in [
        ["S3", 72, 270], ["S3", 351, 165], ["01", 128, 286],
        ["heaven", 1240, 270], ["heaven", 3988, 270],
        ["mortal", 242, 270], ["mortal", 1320, 270],
        ["workshop", 370, 270], ["clinic", 350, 270], ["S2", 72, 77],
        ["abyss", 3480, 270], ["abyss", 2450, 623], ["abyss", 1270, 623],
        ["abyss", 198, 623], ["return", 220, 228], ["bridge_gate", 394, 270],
        ["B2", 401, 270], ["E1", 312, 270], ["E2", 319, 270], ["E3", 310, 270]
    ]:
        var state := {"position":[view[1],view[2]], "theatre_curtain_open":true}
        if view[0] == "abyss" and view[2] > 400:
            state.anatomy_floor_broken = true
        if view[0] in ["return","bridge_gate","B2","E1","E2","E3"]:
            state.journey = {"records":preload("res://scripts/journey/Chronicle.gd").RECORDS.keys()}
        await enter(view[0], state)
        await frames(28)
        var key := "%s-%s" % [view[0],view[1]]
        check(current_scene.has_node("EchoLight") and is_instance_valid(current_scene.location_label),key+" light and HUD")
        check(current_scene.get_node("EchoLight").echo_count==j.book.records.size(),key+" echo lights")
        print(key, " ", current_scene.current_room(), " ", j.actor.position)
        await shot("light-"+key)
    quit(int(failed))
