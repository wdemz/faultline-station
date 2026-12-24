extends "res://tests/journey_test.gd"
const L = preload("res://scripts/descent/DescentLayout.gd")

func walk_to(x: float) -> void:
    var direction := signf(x-j.actor.position.x)
    var key := "move_right" if direction>0 else "move_left"
    Input.action_press(key)
    for i in 290:
        if (x-j.actor.position.x)*direction <= 2.0: break
        await physics_frame
    Input.action_release(key)
    await frames(4)
    check(absf(j.actor.position.x-x)<9, "walking to %d, reached %s" % [x,j.actor.position])

func cross(target: String) -> void:
    var origin: String = current_scene.section
    await tap(KEY_W)
    await frames(64)
    j = current_scene.journey
    check(current_scene.section == target, origin+" -> "+target+" at "+str(j.actor.position))

func reload_latch(flag: String) -> void:
    check(saves.latest.get(flag)==true, "autosave "+flag)
    saves.continue_game()
    await scene_changed
    await frames(8)
    j = current_scene.journey
    check(current_scene.progress.get(flag)==true,"reloaded "+flag)

func locked(section: String,x: int,y: int) -> void:
    await enter(section,{"position":[x,y-17],"anatomy_floor_broken":true})
    await frames(10)
    check(current_scene.nearby_route.get("shortcut")==true, "locked door "+section)
    check(not current_scene._route_unlocked(current_scene.nearby_route),"locked "+section)
    await tap(KEY_W)
    await frames(40)
    check(current_scene.section==section and not current_scene.transferring,"cannot bypass "+section)
    await shot("loop-"+section)

func loft() -> void:
    await enter("workshop",{"position":[L.WORKSHOP_LADDER,270],"abilities":["double_jump"]})
    await walk_to(430)
    check(root.get_node("AbilityManager").has_ability("dash"),"real dash pickup")
    await walk_to(L.WORKSHOP_LADDER)
    await cross(L.FLY_LOFT)
    if current_scene.section != L.FLY_LOFT: return
    await walk_to(795)
    await shot("loop-track")
    await walk_to(656)
    await frames(26)
    check(current_scene._standing_on_floor(320),"safe catch floor")
    await shot("loop-pit")
    await cross(L.FLY_LOFT)
    check(current_scene._standing_on_floor(L.TRACK_Y) and j.actor.position.x>736,"return rope")
    await walk_to(762)
    await tap(KEY_K)
    await frames(27)
    check(j.actor.position.x < L.GAP_LEFT and current_scene._standing_on_floor(L.TRACK_Y),"dash clears gap "+str(j.actor.position))
    if j.actor.position.x >= L.GAP_LEFT: return
    await walk_to(361)
    await shot("loop-box")
    await walk_to(105)
    await cross("mortal")
    check(current_scene.current_room()=="05" and current_scene.progress.get(L.LADDER_OPEN)==true,"street open")
    await shot("loop-street")
    await reload_latch(L.LADDER_OPEN)
    await cross("mortal")
    await cross(L.FLY_LOFT)
    await walk_to(1044)
    await cross("workshop")
    check(not current_scene.progress.has("workshop_glass_broken"),"blue window unchanged")
    await cross(L.FLY_LOFT)
    await walk_to(361)
    await cross("mortal")
    check(current_scene.current_room()=="06" and j.actor.is_on_floor(),"stage landing")
    check(not current_scene.progress.has("theatre_curtain_open"),"curtain unchanged")
    await shot("loop-stage")

func shaft() -> void:
    var state: Dictionary = current_scene._snapshot()
    state.erase("position")
    state.entry = ""
    state.erase("anatomy_floor_broken")
    state.erase("checkpoint")
    await enter("abyss",state)
    await walk_to(L.ANATOMY_X+393)
    await tap(KEY_SPACE)
    await frames(9)
    await tap(KEY_K)
    await frames(54)
    check(current_scene._standing_on_floor(L.FLOOR) and j.actor.position.x < L.ANATOMY_SLAB.position.x, "clear slab "+str(j.actor.position))
    await walk_to(L.ANATOMY_X+55)
    check(root.get_node("AbilityManager").has_ability("wall_climb"),"real climb pickup")
    await walk_to(L.ANATOMY_X+312)
    await frames(50)
    check(current_scene._standing_on_floor(L.CELLAR_FLOOR),"drop through slab")
    await walk_to(2650)
    await walk_to(L.CHASM_DOOR)
    await shot("loop-rift")
    await cross(L.BED_SHAFT)
    if current_scene.section != L.BED_SHAFT: return
    await walk_to(312)
    await shot("loop-base")
    Input.action_press("move_right")
    Input.action_press("move_up")
    await frames(102)
    await shot("loop-climb")
    for i in 145:
        if j.actor.position.x > 465: break
        await physics_frame
    Input.action_release("move_right")
    Input.action_release("move_up")
    await frames(10)
    check(current_scene._standing_on_floor(L.CAGE_TOP),"wall climb to lip "+str(j.actor.position))
    if not current_scene._standing_on_floor(L.CAGE_TOP): return
    await walk_to(554)
    await shot("loop-top")
    await cross("clinic")
    check(current_scene.progress.get(L.CAGE_OPEN)==true,"clinic open")
    await shot("loop-clinic-open")
    await reload_latch(L.CAGE_OPEN)
    await cross("clinic")
    await cross(L.BED_SHAFT)
    await walk_to(442)
    await tap(KEY_W)
    await frames(50)
    check(current_scene.transferring and current_scene._snapshot().position[1]>600,"safe save during ride")
    await shot("loop-cage")
    await frames(105)
    check(current_scene._standing_on_floor(L.CELLAR_FLOOR),"cage down")
    await cross(L.BED_SHAFT)
    await frames(86)
    check(current_scene._standing_on_floor(L.CAGE_TOP),"cage up")
    await cross(L.BED_SHAFT)
    await frames(86)
    await walk_to(94)
    await cross("abyss")
    check(current_scene.current_room()=="10_11","returns to chasm")
    check(current_scene.progress.get(L.LADDER_OPEN)==true and current_scene.progress.get(L.CAGE_OPEN)==true,"both shortcuts retained")
    check(j.book.period==0 and j.book.records.is_empty(),"calendar and relics unchanged")
    await tap(KEY_M)
    await shot("loop-map")
    await tap(KEY_ESCAPE)

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await locked("mortal",L.STREET_LADDER,L.FLOOR)
    await locked("workshop",L.WORKSHOP_LADDER,L.FLOOR)
    await locked("clinic",L.CLINIC_CAGE,L.FLOOR)
    await locked("abyss",L.CHASM_DOOR,L.CELLAR_FLOOR)
    await tap(KEY_M)
    await shot("loop-locked-map")
    await tap(KEY_ESCAPE)
    await loft()
    print("LOFT failed=",failed)
    await shaft()
    print("DONE  shortcut routes  failed=",failed)
    quit(int(failed))

