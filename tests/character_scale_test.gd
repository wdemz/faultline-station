extends SceneTree
## Exercise room switches without editing the project JSON or touching player saves.
const Config = preload("res://scripts/utils/ConfigLoader.gd")
const Layout = preload("res://scripts/descent/DescentLayout.gd")
class MemorySave extends Node:
    func write(_snapshot: Dictionary) -> Error:
        return OK
    func exists() -> bool:
        return false
    func continue_game() -> Error:
        return ERR_UNAVAILABLE
var failed := false

func _initialize() -> void:
    _run.call_deferred()

func _check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)

func _run() -> void:
    root.get_node("SaveSystem").set_script(MemorySave)
    var Knight = load("res://scripts/player/Knight.gd")
    var Wall = load("res://scripts/descent/ChurchClimbView.gd")
    var rooms := Config.read("res://config/character_scales.json")
    rooms["02"].scale = 0.75
    rooms["03"].scale = 1.5
    rooms["04"].scale = 2.0
    var level = load("res://scenes/levels/Treasury.tscn").instantiate()
    root.add_child(level)
    var player = level.player
    var knight = player.visual.get_node("Knight")
    var world = level.get_node("ScenePCG")
    var panel = world.panel
    world.edits.erase("@avatar/03")
    world.edits.erase("@avatar/02")
    world.edits.erase("@avatar/04")
    level._set_room_scale("03")
    panel._open()
    panel._act("avatar")
    var preview = panel.avatar
    _check(paused and preview.active and not knight.visible, "paused preview")
    var total := 0
    for i in preview.clips.size():
        preview.select(i)
        for frame in preview.count():
            preview.frame = frame
            preview.sync()
            _check(preview.sprite.frame == preview.sprite.frame_coords.y * preview.sprite.hframes + preview.sprite.frame_coords.x,
                "frame coordinates for " + str(preview.clips[i]))
            total += 1
    _check(total == 1290, "all 51 clips")
    preview.select(preview.clips.find(&"attack"))
    panel._act("contact")
    _check(preview.sprite.frame_coords == Vector2i(0,15), "attack frame 15")
    if "--capture" in OS.get_cmdline_user_args():
        panel.dock_left = true
        panel.queue_redraw()
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://art_pipeline/previews/knight-pcg-room.png")
    panel._act("play")
    preview.tick(0.1,panel)
    _check(preview.frame == 16, "paused game, independent animation clock")
    panel._act("smaller",10)
    _check(is_equal_approx(knight.room_scale,1.4) and is_equal_approx(preview.sprite.scale.y,1.4), "preview scale")
    panel._act("undo")
    _check(is_equal_approx(knight.room_scale,1.5), "undo scene override")
    panel._act("redo")
    _check(is_equal_approx(knight.room_scale,1.4), "redo scene override")
    var temp := "user://scene-pcg/test-avatar-%s.json" % Time.get_ticks_usec()
    world.path = temp
    _check(world.save_edits() == OK, "save local room override")
    world.edits.clear()
    world._read()
    level._set_room_scale("03")
    _check(is_equal_approx(knight.room_scale,1.4), "restore local override from disk")
    panel._act("reset")
    _check(world.save_edits() == OK, "save restored scale")
    world.edits.clear()
    world._read()
    _check(not world.edits.has("@avatar/03"), "local override cleared")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
    await process_frame
    panel._close()
    _check(not paused and knight.visible and not preview.active, "restore live actor")
    var body = player.get_node("CollisionShape2D").shape.size
    var reach = player.attack_bounds().size
    _check(is_equal_approx(knight.room_scale, 1.5), "initial piano room scale")
    player.set_physics_process(false)
    for index in 3:
        player.position.x = Layout.chapter_room_origin("heaven", index) + 120
        await process_frame
        await process_frame
        var room: String = level.current_room()
        _check(room == ["02","03","04"][index], "separate rooms in the same level")
        _check(is_equal_approx(knight.room_scale, rooms[room].scale), "apply room size")
        _check(is_equal_approx(knight.position.y, player.body_half_height()), "sole pivot")
        _check(is_equal_approx(absf(knight.scale.y), knight.perspective_scale * knight.room_scale), "composed size")
        _check(body == player.get_node("CollisionShape2D").shape.size and reach == player.attack_bounds().size, "unchanged physics")
    player.motion_action = &"swing"
    knight._process(0.0)
    _check(is_equal_approx(knight.position.y - knight.scale.y * Knight.GRIP_HEIGHT,
        player.body_half_height() - Knight.GRIP_HEIGHT), "swing grip")
    var wall = Wall.new()
    root.add_child(wall)
    wall.start(false, true, 1.4)
    _check(wall._climber.to_global(Vector2.UP * Knight.GRIP_HEIGHT).is_equal_approx(Wall.GRIPS[0]), "wall grip")
    wall.pull(0.5)
    _check(wall._climber.to_global(Vector2.UP * Knight.GRIP_HEIGHT).is_equal_approx(Wall.GRIPS[-1]), "lever grip")
    wall.queue_free()
    level._treasury.stop_audio_for_quit()
    if not failed:
        print("PASS  room scale, sole pivot, physical bounds, rope and lever")
    quit(1 if failed else 0)
