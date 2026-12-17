extends "res://tests/journey_test.gd"
## Run with --fixed-fps 60. These views include the seams between the large paintings.
func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    for view in [
        ["heaven",834,270],["heaven",1435,270],["heaven",1900,270],
        ["heaven",4260,270],["mortal",807,270],["06_07",552,270],
        ["workshop",530,270],["abyss",3594,623],["abyss",3061,623],
        ["abyss",1920,623],["abyss",830,623],["abyss",-350,623]
    ]:
        var state := {"position":[view[1],view[2]]}
        if view[0] == "abyss": state.anatomy_floor_broken = true
        await enter(view[0],state)
        await frames(36)
        print(view[1]," ", current_scene.current_room()," ",j.actor.position)
        await shot("detail-"+str(view[1]))
    quit(int(failed))
