extends "res://tests/journey_test.gd"
## Temporary view scan across the rain porch to inspect the inlay motion.

func run() -> void:
    capture = true
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await enter("mortal", {"position": [640, 271.925], "theatre_curtain_open": true})
    for x in [640, 680, 720, 760, 800, 840, 880, 920, 960, 1000, 1040, 1080, 1100]:
        current_scene.player.position.x = x
        current_scene.player.position.y = 271.925
        for i in 45: await physics_frame
        await shot("scan-porch-%04d" % x)
        print("scan ", x, " cam ", current_scene.player.camera.get_screen_center_position())
    quit(int(failed))
