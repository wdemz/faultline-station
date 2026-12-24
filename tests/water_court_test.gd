extends "res://tests/shortcut_test.gd"

func chart(label: String) -> void:
    await tap(KEY_M)
    await shot("p3-"+label)
    await tap(KEY_ESCAPE)

func port_from_world(key: String) -> void:
    var state: Dictionary = {} if not j else current_scene._snapshot()
    var outside: Vector2 = L.PORT_OUTSIDE[key]
    state.erase("checkpoint")
    state.entry = ""
    state.abilities = ["double_jump","dash","wall_climb"]
    state.position = [outside.x,outside.y-17]
    if key=="abyss": state.anatomy_floor_broken = true
    await enter(key,state)
    await frames(12)
    check(current_scene.current_room()==L.PORT_ROOMS[key],"port location "+key)
    check(current_scene.nearby_route.get("release")=="lamp_"+key,"first visit "+key)
    await shot("p3-"+key)
    await cross(L.COURT)
    if current_scene.section!=L.COURT: return
    check(current_scene._court.lit.has(key),"lit "+key)
    check(current_scene.nearby_route.get("target")==key,"arrival "+key)
    await shot("p3-lit-"+key)
    await reload_latch("lamp_"+key)
    check(current_scene.section==key,"save at outer lamp "+key)
    check(current_scene.atlas.seen(L.COURT),"lit link survives reload")
    await cross(L.COURT)
    await cross(key)
    check(current_scene.current_room()==L.PORT_ROOMS[key],"return to "+key)
    check(not current_scene.nearby_route.has("release"),"already lit "+key)
    await cross(L.COURT)

func court() -> void:
    await port_from_world(L.WARD_LOFT)
    if current_scene.section!=L.COURT: return
    check(current_scene._court.lit.size()==1,"only one lit")
    check(not current_scene.data.routes.any(func(r): return r.has("lens")),"lens stays hidden")
    await chart("first")
    await walk_to(315)
    await frames(38)
    await walk_to(552)
    await frames(13)
    check(current_scene.nearby_route.get("target")=="abyss","lower east door")
    check(not current_scene._route_unlocked(current_scene.nearby_route),"unlit cellar locked")
    await shot("p3-clue")
    await cross(L.COURT)
    check(not current_scene.atlas.seen(L.ANATOMY_CELLAR),"no undiscovered stops")
    await port_from_world(L.CLINIC)
    if current_scene.section!=L.COURT: return
    current_scene.atlas.visit(L.HIDDEN_LEDGE)
    await chart("unlit")
    await walk_to(166)
    for y in [376,316,256]:
        await tap(KEY_SPACE)
        await frames(39)
        check(current_scene._standing_on_floor(y),"single jump to %d at "%y+str(j.actor.position))
    await walk_to(88)
    await cross(L.WARD_LOFT)
    if current_scene.section!=L.WARD_LOFT: return
    await port_from_world("abyss")
    if current_scene.section!=L.COURT: return
    await walk_to(88)
    await cross(L.CLINIC)
    if current_scene.section!=L.CLINIC: return
    await port_from_world("S4")
    if current_scene.section!=L.COURT: return
    check(current_scene._court.lit.size()==4,"four independent lights")
    await frames(114)
    await walk_to(458)
    await shot("p3-crown")
    Input.action_press("move_left")
    await tap(KEY_SPACE)
    await frames(15)
    await tap(KEY_SPACE)
    await frames(15)
    Input.action_release("move_left")
    await shot("p3-leap")
    await frames(31)
    check(current_scene._standing_on_floor(144),"reach lens "+str(j.actor.position))
    if not current_scene._standing_on_floor(144): return
    await walk_to(320)
    await shot("p3-lens")
    var map = current_scene.find_child("DescentMap",true,false)
    check(map._unclaimed_rooms().is_empty(),"no chest radar before pickup")
    await tap(KEY_W)
    await frames(12)
    await shot("p3-reward")
    await reload_latch(L.LENS)
    map = current_scene.find_child("DescentMap",true,false)
    check(map._unclaimed_rooms()=={"08":1},"only chest in seen rooms "+str(map._unclaimed_rooms()))
    check(not current_scene.data.routes.any(func(r): return r.has("lens")),"lens collected once")
    check(j.book.period==0 and j.book.records.is_empty() and j.book.leaves.is_empty(),"story unchanged")
    await chart("network")
    await walk_to(218)
    await frames(53)
    await walk_to(88)
    await cross(L.CLINIC)
    if current_scene.section!=L.CLINIC: return
    await walk_to(472)
    await tap(KEY_F)
    if paused: await tap(KEY_ESCAPE)
    map = current_scene.find_child("DescentMap",true,false)
    check(map._unclaimed_rooms().is_empty() and j.book.armory.claimed("clinic"),"opened chest removed")

func haul() -> void:
    for key: String in L.HAUL:
        var layout := L.build(key,"","knight",{L.CAGE_OPEN:true})
        check(not layout.routes.any(func(r): return r.target in L.HAUL and r.target!=key),"no early rail")
    var selector = load("res://scripts/journey/SceneSelect.gd")
    var state: Dictionary = selector.state(selector.PLACES.size()-5)
    await enter(L.COURT,state)
    check(current_scene.save_slot()=="descent-preview","isolated P3 preview")
    await walk_to(310)
    await frames(45)
    await walk_to(88)
    await cross(L.CLINIC)
    if current_scene.section!=L.CLINIC: return
    await walk_to(L.CLINIC_CAGE)
    await cross(L.BED_SHAFT)
    if current_scene.section!=L.BED_SHAFT: return
    await walk_to(442)
    await tap(KEY_W)
    await frames(148)
    await walk_to(L.HAUL[L.BED_SHAFT].x)
    await shot("p3-cage")
    await cross(L.FLY_LOFT)
    if current_scene.section!=L.FLY_LOFT: return
    check(current_scene._standing_on_floor(L.TRACK_Y),"loft landing")
    await shot("p3-rail")
    await walk_to(949)
    await shot("p3-rig")
    await walk_to(L.HAUL[L.FLY_LOFT].x)
    await cross(L.BED_SHAFT)
    if current_scene.section!=L.BED_SHAFT: return
    check(current_scene._standing_on_floor(L.CELLAR_FLOOR),"shaft landing")
    await cross(L.FLY_LOFT)
    check(not current_scene.progress.has("workshop_glass_broken"),"glass untouched")
    var map = current_scene.find_child("DescentMap",true,false)
    for room: String in map.POSITIONS: current_scene.atlas.visit(room)
    for room: String in [L.ABYSS_LOOP_PASSAGE,"10_11","09_10"]: current_scene.atlas.visit(room)
    for port: String in L.PORTS: current_scene.progress["lamp_"+port] = true
    for id: String in L.SECRET_ROOMS: current_scene.progress["pass_"+id] = true
    current_scene.progress[L.LENS] = true
    check(map._unclaimed_rooms().get(L.BELFRY)==2,"two tower chests")
    await chart("all")

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await court()
    print("COURT failed=",failed)
    await haul()
    print("DONE  four lamps, lens, chest markers and haul line  failed=",failed)
    quit(int(failed))

