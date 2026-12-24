extends "res://tests/journey_test.gd"
## Replays the viewpoints of the open F4 scene issues with an in-memory save.
## Run with --fixed-fps 60 and -- --capture to write .godot/journey-issue-*.png

const VIEWS := [
    ["heaven-03_04", "heaven", 3680.77, 287.925, {"theatre_curtain_open": true}],
    ["heaven-04", "heaven", 4233.87, 287.925, {"theatre_curtain_open": true}],
    ["S4", "S4", 327.376, 559.925, {}],
    ["mortal-05", "mortal", 564.98, 287.925, {"theatre_curtain_open": true}],
    ["mortal-05_06", "mortal", 776.45, 287.924, {"theatre_curtain_open": true}],
    ["mortal-06", "mortal", 1502.2, 287.925, {"theatre_curtain_open": true}],
    ["mortal-06_07", "06_07", 782.66, 287.925, {"seal_organ_vault": true}],
    ["fly_loft", "fly_loft", 785.67, 207.925, {}],
    ["lantern_court", "lantern_court", 332.1, 415.925, {}],
    ["clinic", "clinic", 452.07, 287.925, {}],
    ["abyss-10_11", "abyss", 1842.34, 639.925, {}],
    ["abyss-11_12", "abyss", 3017.67, 639.925, {}],
]

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    for view in VIEWS:
        var state: Dictionary = view[4].duplicate()
        state["position"] = [view[2], view[3]]
        if view[1] == "abyss":
            state["anatomy_floor_broken"] = true
        await enter(view[1], state)
        await frames(30)
        print(view[0], " ", current_scene.current_room(), " ", j.actor.position)
        await shot("issue-" + str(view[0]))
    quit(int(failed))
