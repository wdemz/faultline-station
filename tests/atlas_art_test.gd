extends "res://tests/shortcut_test.gd"
## Snapshot the most crowded combinations without touching the player's save.
func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await enter("mortal",{"position":[406,271],"abilities":["double_jump","dash"]})
    var map = current_scene.find_child("DescentMap",true,false)
    var atlas = current_scene.atlas
    var flags: Dictionary = current_scene.progress
    await tap(KEY_M)
    check(paused and map.visible and not atlas.seen(L.WELL),"street map starts in fog")
    await shot("atlas-street")
    for key in L.GATE_ABILITIES: atlas.marks[key] = true
    for key in L.SECRET_ROOMS: flags["seal_"+key] = true
    for key in map.POSITIONS:
        if key not in L.SECRET_ROOMS and key not in L.WEST and key not in L.GATE_ABILITIES:
            atlas.visit(key)
    for key in ["10_11","09_10",L.ABYSS_LOOP_PASSAGE]: atlas.visit(key)
    flags[L.LENS] = true
    map.queue_redraw()
    await shot("atlas-gates")
    for room in map.POSITIONS: atlas.visit(room)
    for key in L.WEST:
        flags["gift_"+key] = true
        flags["link_"+key] = true
    for key in L.PORTS: flags["lamp_"+key] = true
    for key in L.SECRET_ROOMS: flags["pass_"+key] = true
    for key in [L.HOIST_OPEN,L.LADDER_OPEN,L.CAGE_OPEN]: flags[key] = true
    map.queue_redraw()
    await shot("atlas-filled")
    check(map.POSITIONS[L.STARS].y < map.POSITIONS[L.WELL].y and map.POSITIONS[L.WELL].y < map.POSITIONS[L.PORT].y,"vertical well")
    await tap(KEY_M)
    check(not paused,"resume")
    var state: Dictionary = current_scene._snapshot()
    for room in [L.STARS,L.PORT]:
        await enter(room)
        await tap(KEY_M)
        await tap(KEY_SPACE)
        await shot("atlas-locked-"+room)
        check(not current_scene.atlas.seen(L.WELL),"well hidden")
        await tap(KEY_M)
    for key in [L.STAR_KEYS[0],L.STAR_KEYS[1],"sluice_open"]: state[key] = true
    state.erase("position")
    state.erase("checkpoint")
    for room in L.WEST:
        await enter(room,state.duplicate(true))
        await tap(KEY_M)
        map = current_scene.find_child("DescentMap",true,false)
        check(not map.local_view,"world view by default")
        await tap(KEY_SPACE)
        check(map.local_view and paused,"open section")
        await shot("atlas-"+room)
        await tap(KEY_SPACE)
        check(not map.local_view,"back to world")
        await tap(KEY_M)
    print("Atlas redraw failed=",failed)
    quit(int(failed))
