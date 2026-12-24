extends "res://tests/pcg_test.gd"

func press(panel,id: String) -> void:
    await process_frame
    await process_frame
    check(panel.buttons.has(id),"missing button: "+id)
    if panel.buttons.has(id): click(panel._corner()+panel.buttons[id].get_center())
    await process_frame

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await enter("workshop",{"position":[430,270]})
    var world = current_scene.get_node("ScenePCG")
    var panel = world.panel
    var temp := "user://pcg-review-%s" % Time.get_ticks_usec()
    DirAccess.make_dir_recursive_absolute(temp)
    world.path = temp+"/workshop.json"
    var legacy := FileAccess.open(world.path,FileAccess.WRITE)
    legacy.store_string(JSON.stringify({"version":1,"edits":{"workshop":{"count":3}}}))
    legacy.close()
    world._read()
    world.rebuild("workshop")
    check(world.version_label()=="初版" and world.values("workshop").count==3,"legacy initial")
    var hammer = world.props.entries["item/hammer"].node.get_parent()
    var before: Vector2 = hammer.position
    await tap(KEY_F3)
    await shot("review-scene")
    await press(panel,"avatar")
    var actor = panel.avatar.actor
    var preview = panel.avatar
    preview.select(preview.clips.find(&"run"))
    await press(panel,"tween")
    await press(panel,"forward")
    check(preview.half and preview.frame==0 and preview.sprite.texture!=actor.IDLE_SHEET,"half step")
    await press(panel,"undo")
    check(not actor.inbetweens and not preview.half,"undo tween")
    await press(panel,"redo")
    check(actor.inbetweens,"redo tween")
    for i in preview.clips.size():
        preview.select(i)
        preview.advance(1)
        preview.sync()
        check(preview.half and preview.sprite.texture.get_size()==preview.original.get_size(),"half atlas")
        preview.advance(2*preview.count()-1)
        check(preview.frame==0 and not preview.half,"loop duration")
    preview.select(preview.clips.find(&"attack"))
    panel._act("contact")
    check(not preview.half and preview.frame==15,"original contact")
    panel._act("forward")
    panel.queue_redraw()
    await process_frame
    await shot("review-tween")
    await press(panel,"room")
    world.set_edit("item/hammer",{"x":23})
    world.set_edit("#workshop/87",{"anchor":[310,154],"kind":5})
    world.set_edit("~1",{"x":470,"y":230})
    world.set_edit("workshop",{"count":6})
    await press(panel,"save")
    var revised: Dictionary = world.edits.duplicate(true)
    check(world.version_label()=="改版" and revised==world.saved,"save revision")
    world.set_edit("workshop",{"count":7})
    await press(panel,"versions")
    await press(panel,"initial")
    check(world.values("workshop").count==7 and panel.review.pending=="initial","protect dirty edits")
    await press(panel,"initial")
    check(world.active_version=="initial" and not actor.inbetweens and hammer.position==before,"restore pose & prop")
    check(not world.props.live("~1") and not world.props.live("#workshop/87") and not world.props.live("#workshop/4"),"remove generated")
    check(world.edits==world.saved and panel.undo_stack.is_empty(),"clean switch")
    var copy := PCG.new()
    copy.path = world.path
    copy.regions = world.regions
    copy._read()
    check(copy.active_version=="initial" and copy.versions.revision==revised,"both slots on disk")
    copy.panel.free()
    copy.free()
    await press(panel,"revision")
    check(world.edits==revised and actor.inbetweens and hammer.position==before+Vector2(23,0),"restore revision")
    check(world.props.live("~1") and world.props.live("#workshop/87") and world.props.live("#workshop/4"),"restore generated")
    await shot("review-versions")
    await press(panel,"back")
    await press(panel,"issue")
    var review = panel.review
    await press(panel,"type1")
    click(Vector2(265,190))
    click(review.note.position+Vector2(20,10))
    await process_frame
    check(review.note.has_focus(),"note focus")
    review.note.text = "物件挡住了背景"
    await shot("review-issue")
    await press(panel,"record")
    for i in 600:
        if not review.busy: break
        await process_frame
    var log = review.log
    check(review.page=="history" and log.files.size()==1,"issue saved: "+panel.message)
    if not log.current.is_empty():
        check(log.current.note=="物件挡住了背景" and log.current.screen==[265.0,190.0] and log.current.category=="遮挡","issue details")
        check(log.current.active=="revision" and log.current.edits.has("~1"),"issue config")
        if capture: check(log.thumbnail!=null,"captured image")
        await shot("review-history")
        await press(panel,"resolve")
        log.refresh(world.path)
        check(log.current.resolved,"persistent status")
        await press(panel,"focus")
    await tap(KEY_F3)
    check(not paused,"return to play")
    var sampled := false
    for i in 20:
        await process_frame
        if actor.half_pose and actor.texture == preload("res://assets/descent/player/knight_held_half.png") and actor.weapon_hand.visible: sampled = true
    check(sampled,"live inbetweens")
    await tap(KEY_F4)
    check(paused and panel.review.page=="issue","direct capture shortcut")
    await tap(KEY_F3)
    for name in DirAccess.get_files_at(log.directory): DirAccess.remove_absolute(log.directory.path_join(name))
    DirAccess.remove_absolute(log.directory)
    DirAccess.remove_absolute(temp+"/issues")
    DirAccess.remove_absolute(world.path)
    DirAccess.remove_absolute(temp)
    print("PCG review checks complete, failed = ",failed)
    quit(int(failed))
