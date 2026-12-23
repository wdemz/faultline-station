extends "res://tests/pcg_test.gd"

func find_piece(world,label: String) -> String:
    for key in world.props.painted.pieces:
        if world.props.entries[key].label==label: return key
    return ""

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    for spec in [["workshop","窗边座钟",[560,270]],["clinic","灯泡",[360,270]]]:
        await enter(spec[0],{"position":spec[2]})
        await frames(8)
        var world = current_scene.get_node("ScenePCG")
        var panel = world.panel
        var pieces: Dictionary = world.props.painted.pieces
        var key := find_piece(world,spec[1])
        check(not key.is_empty(),"missing "+spec[1])
        if key=="": continue
        var piece: Dictionary = pieces[key]
        var pivot: Sprite2D = piece.node
        var src: Sprite2D = piece.layer.host
        var original := src.texture
        var at := pivot.get_global_transform_with_canvas().origin
        print(key," ",at," total ",pieces.size()," texture ",original.get_size())
        await tap(KEY_F3)
        if at.x>350 and not panel.dock_left: await tap(KEY_TAB)
        await process_frame
        await shot("paint-"+spec[0]+"-before")
        mouse(at,true)
        check(panel.selected==key,"pick "+key+" (got "+panel.selected+")")
        var move := InputEventMouseMotion.new()
        move.position = at+(Vector2(60,0) if spec[0]=="clinic" else Vector2(54,-54))
        root.push_input(move,true)
        mouse(move.position,false)
        check(src.texture!=original and pivot.texture!=null,"detached")
        check(pivot.get_global_transform_with_canvas().origin.distance_to(move.position)<1,"moved")
        await process_frame
        await shot("paint-"+spec[0]+"-after")
        await tap(KEY_V)
        await shot("paint-"+spec[0]+"-outline")
        panel._act("undo")
        check(src.texture==original and pivot.texture==null,"undo exact")
        panel._act("redo")
        check(pivot.texture!=null,"redo")
        panel._act("reset")
        check(src.texture==original and pivot.texture==null,"reset exact")
        if spec[0]=="workshop":
            await _manual(world,key)
        await tap(KEY_F3)
    if not capture: await _coverage()
    print("Paint checks complete, failed = ",failed)
    quit(int(failed))

func _manual(world,key: String) -> void:
    var panel = world.panel
    var press := InputEventMouseButton.new()
    press.button_index = MOUSE_BUTTON_LEFT
    press.alt_pressed = true
    press.position = Vector2(475,136)
    press.pressed = true
    root.push_input(press,true)
    for p in [Vector2(490,136),Vector2(490,148),Vector2(475,148)]:
        var motion := InputEventMouseMotion.new()
        motion.position = p
        root.push_input(motion,true)
    mouse(Vector2(475,148),false)
    var manual: String = panel.selected
    check(manual.begins_with("cut:"),"trace selection "+manual)
    if not manual.begins_with("cut:"): return
    await tap(KEY_RIGHT)
    var edit: Dictionary = world.edits[manual].duplicate(true)
    check(edit.x==1 and edit.outline.size()==8,"move lasso")
    panel._act("reset")
    check(not world.props.live(manual),"merge custom piece")
    panel._act("undo")
    check(world.props.live(manual),"restore custom piece")
    world.set_edit(key,{"x":33,"sy":85,"angle":12,"warm":-10,"alpha":66})
    var part: Dictionary = world.props.painted.pieces[key]
    check(part.layer.active.size()==2,"repairs on same texture coexist")
    var temp := "user://paint-test-%s.json" % OS.get_process_id()
    world.path = temp
    check(world.save_edits()==OK,"save")
    var copy := PCG.new()
    copy.path = temp
    copy.regions = world.regions
    copy.defaults = world.defaults
    world.set_edit(key,{})
    check(part.layer.active.size()==1,"single reset keeps second repair")
    world.set_edit(manual,{})
    world.free()
    copy.props.scan(current_scene)
    current_scene.add_child(copy)
    var restored: Dictionary = copy.props.painted.pieces[key]
    check(copy.props.live(manual) and restored.layer.active.size()==2,"save restores both holes")
    check(is_equal_approx(restored.node.rotation_degrees,12) and is_equal_approx(restored.node.modulate.a,0.66),"restore tuning")
    DirAccess.remove_absolute(temp)
    await tap(KEY_F3)

func _coverage() -> void:
    var total := 0
    for section in Layout.ROOMS:
        await enter(section,{"scene_preview":true})
        var world = current_scene.get_node("ScenePCG")
        var pieces: Dictionary = world.props.painted.pieces
        var rooms := {}
        var sources := {}
        for key in pieces:
            var part: Dictionary = pieces[key]
            sources[part.layer.key] = int(sources.get(part.layer.key,0))+1
            var id: String = world.room_at(part.node.get_global_transform_with_canvas().origin)
            rooms[id] = int(rooms.get(id,0))+1
            if rooms[id]==1:
                world.set_edit(key,{"x":16})
                check(part.node.texture!=null,"detach "+key)
                world.set_edit(key,{})
        print(section,": ",pieces.size()," ",rooms)
        if section in ["S1","S2","abyss"]: print(sources)
        total += pieces.size()
        for id in world.regions:
            check(rooms.has(id),"no painted props "+id)
    print("Indexed ",total," painted objects")
