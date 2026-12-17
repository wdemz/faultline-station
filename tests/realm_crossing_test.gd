extends "res://tests/journey_test.gd"
## Cross both realm boundaries using the actual gates, including the walk back to the left in S2.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
var audio

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    audio = root.get_node("Soundscape")
    audio.music = 6
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await crossing("heaven",Layout.INFIRMARY_START+265,"S1","mortal")
    await crossing("clinic",154,"S2","abyss")
    await landing()
    # Let the offline movie mixer drain the last loop before engine teardown.
    audio.music = 0
    await frames(65)
    quit(int(failed))

func film(n: int) -> void:
    for i in n:
        await process_frame

func through(target: String) -> void:
    check(current_scene.nearby_route.get("target")==target,"gate to "+target)
    var event := InputEventAction.new()
    event.action = &"move_up"
    event.pressed = true
    current_scene._unhandled_input(event)
    await film(12)
    await shot("veil-"+target)
    await film(49)
    check(current_scene.section==target,"arrival "+target)
    check(current_scene.save_slot()=="descent-preview","isolated slot")
    j = current_scene.journey

func crossing(room: String, x: int, shaft: String, destination: String) -> void:
    await enter(room,{"position":[x,270],"scene_preview":true})
    await frames(24)
    print("Start ",shaft," ",Engine.get_process_frames())
    await shot("gate-"+room)
    await film(32)
    await through(shaft)
    if failed: return
    var light = current_scene.get_node("EchoLight")
    var chimes = light.details.bells
    var last_theme := "lanterns" if shaft=="S1" else "depths"
    check(chimes.size()==5,"five turns")
    await shot("gate-"+shaft)
    Input.action_press("move_right")
    var rang := 0
    var blended := false
    for i in 760:
        await film(1)
        if rang<5 and chimes[rang].rang>0:
            print(shaft," bell ",rang," ",i," ",j.actor.position)
            rang += 1
            check(light.vista.flare>0,"bird response")
            await shot(shaft+"-ring-"+str(rang))
            if rang==1 and shaft=="S1":
                Input.action_release("move_right")
                await film(34)
                var first: float = chimes[0].rang
                Input.action_press("attack")
                await film(2)
                Input.action_release("attack")
                await film(32)
                check(chimes[0].rang>first,"sword rings chime a second time")
                Input.action_press("move_right")
        if audio._gains[last_theme]>.04 and audio._gains[audio._next]>.04: blended = true
        if j.actor.position.y>670 and not j.actor.following_ground_path: break
    Input.action_release("move_right")
    check(rang==5 and blended,shaft+" bell and music progression")
    check(light.vista.release_time>0,"guide flight")
    await shot("guide-"+shaft)
    var direction := "move_right" if shaft=="S1" else "move_left"
    Input.action_press(direction)
    for i in 160:
        await film(1)
        if (j.actor.position.x>=604 if shaft=="S1" else j.actor.position.x<=74): break
    Input.action_release(direction)
    await film(20)
    print(shaft," end ",j.actor.position," ",audio._gains)
    await shot("exit-"+shaft)
    await through(destination)
    check(current_scene.get_node("EchoLight").vista.release_time>=0,"arrival flight")
    await film(31)
    await shot("gate-"+destination)
    await film(46)
    print("Finish ",shaft," ",Engine.get_process_frames())
    print("Crossed ",shaft)

func landing() -> void:
    await enter("S1",{"position":[490,376],"scene_preview":true})
    await frames(18)
    await through("S4")
    await shot("gate-S4")
    Input.action_press("move_right")
    for i in 100:
        await process_frame
        if j.actor.position.x>374: break
    Input.action_release("move_right")
    await frames(10)
    await through("S1")
    check(absf(j.actor.position.y-376)<6,"return to same turn")
    var theme = audio._gains.lanterns
    Input.action_press("move_left")
    await frames(105)
    Input.action_release("move_left")
    check(audio._gains.lanterns<theme and audio._gains.dawn>theme,"climb reverses the music blend")
    print("Climbed from landing to ",j.actor.position)
