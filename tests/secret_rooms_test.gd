extends "res://tests/shortcut_test.gd"

func map_shot(label: String) -> void:
    await tap(KEY_M)
    await shot("p2-"+label)
    await tap(KEY_ESCAPE)

func climb_to(x: float, y: int) -> void:
    Input.action_press("move_right")
    Input.action_press("move_up")
    for i in 160:
        if j.actor.position.x>=x: break
        await physics_frame
    Input.action_release("move_right")
    Input.action_release("move_up")
    await frames(9)
    check(current_scene._standing_on_floor(y),"climb to %d, reached %s"%[y,j.actor.position])

func explore(key: String) -> void:
    var organ := key==L.ORGAN
    var origin := L.THEATRE_BACKSTAGE if organ else "abyss"
    var destination := L.ATTIC if organ else "mortal"
    var at: Vector2 = L.SEALS[key]
    var state: Dictionary = {} if organ else current_scene._snapshot()
    state.erase("checkpoint")
    state.entry = ""
    state.position = [at.x-34,at.y-17]
    state.abilities = ["dash"]
    if not organ: state.anatomy_floor_broken = true
    await enter(origin,state)
    await frames(20)
    check(not current_scene.atlas.seen(key),"no map spoiler "+key)
    check(current_scene.nearby_route.is_empty(),"no automatic hint when passing")
    await frames(22)
    check(current_scene.nearby_route.get("seal")==key,"lingering reveals hint")
    await shot("p2-seal-"+key)
    await cross(origin)
    await tap(KEY_J)
    await frames(46)
    check(current_scene.progress.get("seal_"+key)==true,"break seal "+key)
    if not current_scene.progress.get("seal_"+key): return
    await shot("p2-reveal-"+key)
    await reload_latch("seal_"+key)
    await cross(origin)
    await map_shot("pins-"+key)
    var skills = root.get_node("AbilityManager")
    for skill in L.SKILLS[key]:
        skills.unlock_ability(skill)
    await frames(5)
    check(current_scene._route_unlocked(current_scene.nearby_route),"skills match")
    await cross(key)
    if current_scene.section!=key: return
    check(current_scene.atlas.seen(key),"visit "+key)
    if organ:
        await walk_to(201)
        await shot("p2-takeoff")
        await walk_to(358)
        await frames(25)
        check(current_scene._standing_on_floor(560),"organ safety net")
        await shot("p2-retry")
        await cross(key)
        check(current_scene._standing_on_floor(448),"organ rope return")
        await walk_to(207)
        Input.action_press("move_right")
        await tap(KEY_SPACE)
        await frames(15)
        await tap(KEY_SPACE)
        await frames(15)
        await shot("p2-double")
        await tap(KEY_K)
        await frames(7)
        await shot("p2-dash")
        await frames(17)
        Input.action_release("move_right")
        await frames(28)
    else:
        await walk_to(215)
        await shot("p2-hold")
        await climb_to(310,336)
        await walk_to(477)
        await frames(25)
        check(current_scene._standing_on_floor(464),"hold safety net")
        await cross(key)
        check(current_scene._standing_on_floor(336),"hold rope return")
        await walk_to(373)
        await shot("p2-beam")
        await tap(KEY_K)
        await frames(28)
    check(current_scene._standing_on_floor(336) and j.actor.position.x>L.SECRET_GAPS[key].end.x,
        "land after combo "+key+" "+str(j.actor.position))
    if not current_scene._standing_on_floor(336): return
    await walk_to(683)
    await climb_to(768,160)
    await walk_to(861)
    await shot("p2-loot-"+key)
    await tap(KEY_F)
    var loot := "organ_loot" if organ else "cargo_loot"
    check(paused and j.book.armory.claimed(loot),"weapon "+key)
    if paused: await tap(KEY_ESCAPE)
    await walk_to(968)
    await cross(destination)
    if current_scene.section!=destination: return
    await shot("p2-exit-"+key)
    await reload_latch("pass_"+key)
    check(j.book.armory.claimed(loot),"loot retained")
    await cross(destination)
    await cross(key)
    await walk_to(767)
    await cross(key)
    check(current_scene._standing_on_floor(L.SECRET_BASE[key]),"return lift")
    await cross(key)
    check(current_scene._standing_on_floor(160),"forward lift")
    await cross(key)
    await walk_to(62)
    await cross(origin)
    check(absf(j.actor.position.x-at.x)<3,"original side")
    check(j.book.period==0 and j.book.records.is_empty() and j.book.leaves.is_empty(),"optional exploration")
    if not organ:
        check(current_scene.progress.get("pass_"+L.ORGAN)==true,"both passages")
        check(j.book.armory.weapons.size()==3,"two unique rewards")
        await map_shot("routes")
        var atlas = current_scene.find_child("DescentMap",true,false)
        for room in atlas.POSITIONS: current_scene.atlas.visit(room)
        current_scene.atlas.visit(L.ABYSS_LOOP_PASSAGE)
        current_scene.atlas.visit("10_11")
        current_scene.progress[L.CAGE_OPEN] = true
        current_scene.progress[L.LADDER_OPEN] = true
        await map_shot("all")

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await explore(L.ORGAN)
    print("ORGAN failed=",failed)
    await explore(L.HOLD)
    print("DONE  seals, combinations, loot, routes and saves  failed=",failed)
    quit(int(failed))

