extends "res://tests/journey_test.gd"
## Run with --fixed-fps 60. Append -- --capture for the three reported locations.
const L = preload("res://scripts/descent/DescentLayout.gd")
const Generator = preload("res://scripts/weapon/WeaponGenerator.gd")

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await enter("heaven", {"position":[887,271], "journey":{"weapon_seed":"14"}})
    var player = j.actor
    var knight = current_scene._avatar
    var axe := Generator.generate(14)
    axe.sprite_parts = {"blade":0,"guard":0,"grip":0}
    player.equip_weapon(axe)
    var glass: Sprite2D
    for node in current_scene._scenery.get_children():
        if node is Sprite2D and node.texture and node.texture.resource_path.ends_with("/passages/01_02_cloister.png"):
            glass = node
    check(glass != null, "cloister glass present")
    if glass:
        check(not current_scene._scenery._distant_openings.has(glass), "glass excluded from camera scroll")
        check(glass.material.get_shader_parameter("recess") == 2, "cloister inlay still present")
    var start_x: float = player.camera.get_screen_center_position().x
    for x in [887,1090,1684]:
        player.position.x = x
        player.facing = 1 if x == 887 else -1
        await frames(38)
        check(knight.weapon_hand.visible, "idle axe visible")
        for part in knight.weapon_hand._parts.get_children():
            check(part.flip_h, "axe flipped around handle")
        if glass:
            var scroll = glass.material.get_shader_parameter("skyline_scroll")
            check(scroll == null or is_zero_approx(scroll), "fixed cloister inlay")
        await shot("feedback-"+str(x))
    check(player.camera.get_screen_center_position().x > start_x+300, "camera travelled")
    for facing in [-1,1]:
        player.facing = facing
        player._start_attack(&"attack", 0.6)
        for i in 60:
            await physics_frame
            if knight.frame_coords.y == 15:
                break
        var parts: Node2D = knight.weapon_hand._parts
        check(knight.frame_coords.y == 15, "axe contact frame")
        var edge := parts.global_transform.basis_xform(Vector2.RIGHT)
        var head := parts.global_transform.basis_xform(Vector2.UP)
        check(edge.y > 0 and head.x*facing > 0, "edge leads downswing on both sides")
        await shot("feedback-hit-left" if facing < 0 else "feedback-hit-right")
        await frames(55)
    player.equip_weapon(Generator.generate(45))
    await frames(3)
    check(not knight.weapon_hand._parts.get_node("Blade").flip_h, "sword unchanged")
    await enter(L.FLY_LOFT,{"position":[850,191],"abilities":["dash"],"journey":{"weapon_seed":"14"}})
    await frames(22)
    check(current_scene._standing_on_floor(L.TRACK_Y), "standing on loft rail")
    await shot("feedback-track")
    j.actor.position.x = 362
    await frames(40)
    await shot("feedback-west")
    print("Scene feedback checks complete, failed = ",failed)
    quit(int(failed))
