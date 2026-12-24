extends "res://tests/shortcut_test.gd"

func chart(label: String, notes := false) -> void:
    await tap(KEY_M)
    var map = current_scene.find_child("DescentMap",true,false)
    check(paused and map.visible,"map "+label)
    if notes:
        await tap(KEY_TAB)
        check(map.west_notes,"notes "+label)
    await shot("p4-"+label)
    await tap(KEY_M)
    check(not paused,"map close")

func leap(x: float, y: int) -> void:
    var move := "move_right" if x>j.actor.position.x else "move_left"
    var frames_moving := roundi(absf(x-j.actor.position.x)*60/244)
    if frames_moving>0: Input.action_press(move)
    var released := false
    await tap(KEY_SPACE)
    for i in 58:
        if i==15: await tap(KEY_SPACE)
        if i>=frames_moving-2 and not released:
            Input.action_release(move)
            released = true
        await physics_frame
    Input.action_release(move)
    await frames(5)
    check(current_scene._standing_on_floor(y),"jump to %d reached "%y+str(j.actor.position))

func star() -> void:
    await enter("mortal",{"position":[406,271],"abilities":["double_jump","dash","wall_climb"]})
    await frames(12)
    check(not current_scene.atlas.seen(L.STARS),"street fog")
    await chart("trace")
    await leap(406,176)
    await shot("p4-awning")
    await cross(L.STARS)
    if current_scene.section!=L.STARS: return
    await shot("p4-terrace")
    await walk_to(490)
    await cross(L.STARS)
    check(not current_scene.atlas.seen(L.WELL),"well locked")
    await walk_to(226)
    await leap(226,368)
    await tap(KEY_W)
    await frames(10)
    await reload_latch("align_west")
    await walk_to(287)
    await leap(430,256)
    await walk_to(438)
    await tap(KEY_W)
    await frames(10)
    await shot("p4-aligned")
    await walk_to(502)
    await leap(632,144)
    await walk_to(632)
    await shot("p4-star")
    await tap(KEY_W)
    await frames(8)
    await reload_latch("gift_"+L.STARS)
    check(is_equal_approx(j.book.pool.mana_regen,7),"star regeneration")
    await chart("notes",true)
    await walk_to(884)
    await cross("heaven")
    if current_scene.section!="heaven": return
    check(current_scene.current_room()==L.HEAVEN_CLOISTER,"cloister landing")
    await shot("p4-cloister")
    await cross(L.STARS)
    if current_scene.section!=L.STARS: return
    await walk_to(766)
    await cross(L.STARS)
    check(current_scene._standing_on_floor(480),"star lift down")
    await cross(L.STARS)
    check(current_scene._standing_on_floor(144),"star lift up")
    await cross(L.STARS)
    await walk_to(86)
    await cross("mortal")
    check(current_scene._standing_on_floor(176),"back to awning")

func climb(x: float, y: int) -> void:
    Input.action_press("move_right")
    Input.action_press("move_up")
    for i in 180:
        if j.actor.position.x>=x: break
        await physics_frame
    Input.action_release("move_right")
    Input.action_release("move_up")
    await frames(8)
    check(current_scene._standing_on_floor(y),"climb "+str(j.actor.position))

func port() -> void:
    var state: Dictionary = current_scene._snapshot()
    state.entry = ""
    state.position = [458,271]
    state.erase("checkpoint")
    state.anatomy_floor_broken = true
    await enter("bridge_gate",state)
    await frames(12)
    await shot("p4-mist")
    await cross("bridge_gate")
    await walk_to(369)
    await walk_to(384)
    await tap(KEY_K)
    await frames(40)
    check(current_scene.progress.get("tide_reveal")==true,"dash through mist")
    if current_scene.progress.get("tide_reveal")!=true: return
    await reload_latch("tide_reveal")
    await walk_to(458)
    await cross(L.PORT)
    if current_scene.section!=L.PORT: return
    await walk_to(336)
    await frames(44)
    await shot("p4-high")
    Input.action_press("move_right")
    await frames(41)
    Input.action_release("move_right")
    check(j.actor.position.x<448,"solid sluice")
    await walk_to(336)
    await tap(KEY_W)
    await frames(70)
    await shot("p4-low")
    await reload_latch("sluice_open")
    await walk_to(674)
    await climb(773,208)
    await walk_to(800)
    await shot("p4-buckle")
    await tap(KEY_W)
    await frames(10)
    await reload_latch("gift_"+L.PORT)
    check(is_equal_approx(j.book.pool.movement_stamina_drain,6),"tide stamina")
    await walk_to(884)
    await cross("abyss")
    if current_scene.section!="abyss": return
    check(current_scene.current_room()==L.ABYSS_LOOP_PASSAGE,"harbor exit")
    await shot("p4-gallery")
    await cross(L.PORT)
    if current_scene.section!=L.PORT: return
    await walk_to(752)
    await cross(L.PORT)
    check(j.actor.position.x<224,"ferry west")
    await cross(L.PORT)
    check(j.actor.position.x>704,"ferry east")
    await walk_to(578)
    await frames(40)
    await shot("p4-twin")
    await cross(L.WELL)

func well() -> void:
    await shot("p4-well")
    await leap(502,512)
    await walk_to(418)
    await leap(285,400)
    await walk_to(356)
    await leap(494,288)
    await walk_to(430)
    await leap(337,176)
    await walk_to(337)
    await cross(L.STARS)
    check(current_scene.progress.get("gift_"+L.WELL)!=true,"well passable without heart")
    if current_scene.section!=L.STARS: return
    await cross(L.WELL)
    if current_scene.section!=L.WELL: return
    await walk_to(233)
    await frames(45)
    check(current_scene._standing_on_floor(400),"drop to center landing "+str(j.actor.position))
    await walk_to(248)
    await leap(99,288)
    await walk_to(72)
    await shot("p4-heart")
    var hp: int = j.actor.tuning.max_health
    await tap(KEY_W)
    await frames(6)
    await reload_latch("gift_"+L.WELL)
    j.update_stats()
    check(j.actor.tuning.max_health==hp+1,"one extra heart")
    check(not current_scene.data.routes.any(func(r):return r.has("west_action")),"heart only once")
    await walk_to(188)
    await frames(54)
    await walk_to(416)
    await cross(L.WELL)
    check(current_scene._standing_on_floor(176),"star rope")
    await walk_to(337)
    await cross(L.STARS)
    check(is_equal_approx(j.book.pool.mana_regen,7) and is_equal_approx(j.book.pool.movement_stamina_drain,6),"both gifts")
    check(j.book.period==0 and j.book.leaves.is_empty() and j.book.records.is_empty(),"no story change")
    await chart("loop")
    await chart("prizes",true)
    await cross(L.WELL)
    if current_scene.section!=L.WELL: return
    await walk_to(273)
    await cross(L.WELL)
    await walk_to(546)
    await cross(L.PORT)
    check(current_scene._standing_on_floor(448),"return to drained harbor")
    var map = current_scene.find_child("DescentMap",true,false)
    for room: String in map.POSITIONS: current_scene.atlas.visit(room)
    for room: String in ["10_11","09_10"]: current_scene.atlas.visit(room)
    for flag in [L.LENS,L.CAGE_OPEN,L.LADDER_OPEN]: current_scene.progress[flag] = true
    for key: String in L.PORTS: current_scene.progress["lamp_"+key] = true
    for key: String in L.SECRET_ROOMS: current_scene.progress["pass_"+key] = true
    await chart("all")

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    for key: String in ["heaven","abyss"]:
        var layout := L.build(key,"")
        check(not layout.routes.any(func(r):return r.target in L.WEST),"no early reverse "+key)
    await star()
    print("STAR failed=",failed)
    await port()
    print("PORT failed=",failed)
    check(current_scene.section==L.WELL,"opened well")
    if current_scene.section==L.WELL: await well()
    print("DONE  star, tide, well, gifts, map and travel failed=",failed)
    quit(int(failed))

