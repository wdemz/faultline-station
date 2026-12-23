extends "res://tests/journey_test.gd"
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Recipe = preload("res://scripts/pcg/RoomRecipe.gd")
const PCG = preload("res://scripts/pcg/ScenePCG.gd")

func mouse(at: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
    var event := InputEventMouseButton.new()
    event.position = at
    event.button_index = button
    event.pressed = pressed
    root.push_input(event,true)

func click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
    mouse(at,true,button)
    mouse(at,false,button)

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    var total := 0
    for id in Layout.ROOMS:
        var data := Layout.build(id,"")
        var regions := Recipe.regions(data)
        for room in regions:
            var box: Rect2 = regions[room]
            var config := Recipe.defaults(room,box,data.realm)
            var points := Recipe.scatter(box,config)
            check(points.size()==config.count and points==Recipe.scatter(box,config),"repeatable "+room)
            for point in points: check(box.has_point(point),"inside "+room)
            config.count += 1
            check(Recipe.scatter(box,config).slice(0,points.size())==points,"prefix "+room)
            total += 1
    print("PCG deterministic regions: ",total)
    change_scene_to_file("res://scenes/levels/SkyBelfry.tscn")
    await scene_changed
    await tap(KEY_F3)
    check(paused and not current_scene.get_node("ScenePCG").panel.visible,"title owns pause")
    await tap(KEY_ENTER)
    await frames(6)
    await tap(KEY_F3)
    await process_frame
    var world = current_scene.get_node("ScenePCG")
    check(paused and world.panel.visible,"developer mode")
    await shot("pcg-belfry")
    await tap(KEY_ESCAPE)
    check(not paused and not current_scene.get_node("PauseMenu").panel.visible,"return to play")
    await enter("workshop",{"position":[430,270]})
    await frames(12)
    world = current_scene.get_node("ScenePCG")
    var panel = world.panel
    await tap(KEY_F3)
    await process_frame
    check(paused and panel.visible and panel.room=="workshop","open editor")
    var hammer = world.props.entries["item/hammer"].node
    var point: Vector2 = hammer.get_global_transform_with_canvas().origin
    if point.x > 400: await tap(KEY_TAB)
    var home: Vector2 = hammer.get_parent().position
    mouse(point,true)
    check(panel.selected=="item/hammer","select hammer: "+panel.selected)
    var move := InputEventMouseMotion.new()
    move.position = point+Vector2(-24,-9)
    root.push_input(move,true)
    mouse(move.position,false)
    check(hammer.get_parent().position==home+Vector2(-24,-9),"drag pickup including its trigger")
    var dock: Vector2 = panel._corner()
    click(dock+Vector2(200,113))
    check(is_equal_approx(hammer.scale.x,1.01),"scale via plus")
    check(hammer.get_parent().scale==Vector2.ONE,"pickup shape scale preserved")
    await shot("pcg-object")
    click(dock+Vector2(158,274))
    check(is_equal_approx(hammer.scale.x,1),"undo")
    click(dock+Vector2(190,274))
    check(is_equal_approx(hammer.scale.x,1.01),"redo")
    click(point,MOUSE_BUTTON_RIGHT)
    check(panel.selected=="workshop","right click room")
    var first = world.props.entries["#workshop/0"].node
    var second = world.props.entries["#workshop/1"].node
    var start: Vector2 = first.position
    var other: Vector2 = second.position
    panel.selected = "#workshop/0"
    await tap(KEY_RIGHT)
    click(dock+Vector2(39,273))
    check(first.position==start+Vector2.RIGHT and second.position!=other,"pinned item survives reroll")
    check(hammer.get_parent().position==home+Vector2(-24,-9),"authored prop survives reroll")
    await shot("pcg-scene")
    var brush := InputEventMouseButton.new()
    brush.position = Vector2(516,164)
    brush.shift_pressed = true
    brush.button_index = MOUSE_BUTTON_LEFT
    brush.pressed = true
    root.push_input(brush,true)
    mouse(brush.position,false)
    check(panel.selected.begins_with("~"),"create local grade")
    var patch_key: String = panel.selected
    click(dock+Vector2(202,225))
    check(world.values(patch_key).warm==1,"local warmth")
    await shot("pcg-local")
    click(dock+Vector2(94,273))
    check(not world.props.live(patch_key),"delete local grade")
    click(dock+Vector2(158,274))
    check(world.props.live(patch_key),"restore local grade")
    brush.position = Vector2(550,166)
    brush.shift_pressed = false
    brush.ctrl_pressed = true
    root.push_input(brush,true)
    mouse(brush.position,false)
    var placed: String = panel.selected
    check(placed.begins_with("#") and world.values(placed).kind==5,"place lamp")
    await shot("pcg-place")
    click(dock+Vector2(202,225))
    check(world.values(placed).kind==6,"swap individual motif")
    click(dock+Vector2(202,225))
    check(world.values(placed).kind==7,"place clock")
    var temp := "user://pcg-test-%s.json" % OS.get_process_id()
    world.path = temp
    click(dock+Vector2(41,301))
    check(FileAccess.file_exists(temp) and world.saved==world.edits,"write edits")
    check(world.save_edits()==OK,"overwrite safely")
    var snapshot: Dictionary = world.edits.duplicate(true)
    await tap(KEY_F3)
    check(not paused and not panel.visible,"resume")
    await enter("workshop",{"position":[430,270]})
    var original = current_scene.get_node("ScenePCG")
    var copy := PCG.new()
    copy.path = temp
    copy.regions = original.regions
    copy.defaults = original.defaults
    original.free()
    copy.props.scan(current_scene)
    current_scene.add_child(copy)
    check(copy.edits==snapshot,"disk round trip")
    check(copy.props.entries["item/hammer"].node.get_parent().position==home+Vector2(-24,-9),"restore hammer")
    check(copy.props.entries["#workshop/0"].node.position==start+Vector2.RIGHT,"restore pinned decoration")
    check(copy.props.live(placed) and copy.props.entries[placed].node.kind==7,"restore placed clock")
    check(copy.props.live(patch_key) and copy.values(patch_key).warm==1,"restore local grade")
    var bench := ""
    for key in copy.props.entries:
        if key.ends_with("/ClockmakerBench"): bench = key
    check(not bench.is_empty(),"workshop bench indexed")
    if bench:
        var art = copy.props.entries[bench].node
        var box: Rect2 = art.get_rect()
        var found := false
        for x in range(0,int(box.size.x),3):
            var pixel := box.position + Vector2(x,box.size.y*0.5)
            if art.is_pixel_opaque(pixel):
                found = bench in copy.props.hits(art.get_global_transform_with_canvas()*pixel)
                break
        check(found,"opaque pixel selection")
    DirAccess.remove_absolute(temp)
    if capture:
        print("PCG capture complete")
        quit(int(failed))
        return
    for id in Layout.ROOMS:
        await enter(id,{"scene_preview":true})
        await tap(KEY_F3)
        world = current_scene.get_node("ScenePCG")
        check(paused and world.panel.visible,"inspector "+id)
        for room in world.regions:
            check(world.props.live("#%s/0"%room),"generated "+room)
        if id=="heaven":
            check(world.regions.has("03") and world.regions.has("01_02"),"subrooms")
            check(world.props.entries.has("sign/02") and world.props.entries.has("item/double_jump_unlock"),"relic and pickup")
        if id=="abyss":
            check(world.regions["12"].end.y==world.regions[Layout.ANATOMY_CELLAR].position.y,"stacked rooms")
        await tap(KEY_ESCAPE)
    check(manager.load_progress({"level":"level1"})==OK,"legacy level")
    await scene_changed
    await tap(KEY_F3)
    check(current_scene.get_node("ScenePCG").panel.room=="level1","legacy editor")
    await tap(KEY_ESCAPE)
    change_scene_to_file("res://scenes/levels/DescentParallaxPreview.tscn")
    await scene_changed
    var previous = current_scene.get_node("ScenePCG").path
    current_scene.index = 1
    current_scene._show_room()
    check(current_scene.get_node("ScenePCG").path!=previous,"preview rebuild")
    print("PCG checks complete, failed = ",failed)
    quit(int(failed))
