extends SceneTree
## Exercise the real title, journal, bench, and pause/input routing with an in-memory save.
class MemorySave extends Node:
    func write(_state: Dictionary) -> Error:
        return OK
    func exists() -> bool:
        return false

var failed := false
var bench
var menu
var book
var capture := false

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        push_error(message)

func tap(key: Key, repeats := 0) -> void:
    for i in repeats + 2:
        var event := InputEventKey.new()
        event.physical_keycode = key
        event.pressed = i <= repeats
        event.echo = i > 0 and event.pressed
        Input.parse_input_event(event)
        await process_frame

func shot(id: String) -> void:
    if not capture: return
    await RenderingServer.frame_post_draw
    var img := root.get_texture().get_image()
    check(img.get_size() == Vector2i(640,360), "logical viewport")
    check(img.save_png("res://.godot/craft-bench-"+id+".png") == OK, "save "+id)

func check_selection(expected: int) -> void:
    check(paused and menu.visible and bench.visible and menu.page == 0, "modal layers")
    check(bench.order[bench.row] == expected and bench.feedback.is_empty(), "selection %d" % expected)

func blocked(reason: String, message := "") -> void:
    var before: Dictionary = book.bag.duplicate()
    check(book.craft_error(bench.order[bench.row]) == reason, "preview "+reason)
    bench.chime.stop()
    await tap(KEY_E,2)
    check(bench.feedback == (message if message else reason) and not bench.success and not bench.chime.playing, "blocked "+reason)
    check(book.bag == before, "no debit "+reason)

func sound(id: String) -> void:
    var wav: AudioStreamWAV = bench.chime.stream
    check(bench.success and wav != null and wav.get_length() > 0.4, "craft chime "+id)
    if capture and wav:
        check(wav.save_to_wav("res://.godot/craft-bench-"+id+".wav") == OK, "save chime")

func finish_animation() -> void:
    for i in 90:
        if not bench.is_processing(): break
        await process_frame
    check(not bench.is_processing() and not bench.output.is_empty() and bench.elapsed >= bench.Fusion.END, "finished animation with one result")

func button(at: Vector2, pressed: bool, key := MOUSE_BUTTON_LEFT) -> void:
    var event := InputEventMouseButton.new()
    event.position = at
    event.button_index = key
    event.pressed = pressed
    root.push_input(event,true)

func drag(start: Vector2, end: Vector2, screenshot := "") -> void:
    button(start,true)
    var move := InputEventMouseMotion.new()
    move.position = end
    move.button_mask = MOUSE_BUTTON_MASK_LEFT
    root.push_input(move,true)
    if screenshot: await shot(screenshot)
    button(end,false)

func drag_test() -> void:
    var original: Dictionary = book.bag.duplicate()
    var grass := Vector2(65,272)
    var ore := Vector2(127,272)
    var wood := Vector2(189,272)
    var a := Vector2(297,137)
    var b := Vector2(403,137)
    await tap(KEY_E)
    check(book.bag == original and bench.output.is_empty(), "no automatic craft with empty slots")
    await drag(grass,Vector2(15,200))
    check(bench._inputs().is_empty() and not bench.held_id, "outside drop")
    await drag(grass,a,"drag")
    check(bench.amounts == [1,0] and bench._free("herb") == 7, "reserve one herb")
    await drag(ore,a)
    check(bench._inputs() == {"herb":1}, "different materials never overwrite a stack")
    await tap(KEY_E)
    check(book.bag == original, "incomplete tray cannot craft")
    await drag(a,grass)
    check(bench._inputs().is_empty() and book.bag == original, "drag back to bag")
    button(grass,true)
    button(grass,false)
    check(bench.held_id == "herb", "click carry")
    await tap(KEY_ESCAPE)
    check(bench.visible and not bench.held_id, "cancel carry without leaving")
    await drag(grass,a)
    await drag(grass,a)
    check(bench.amounts == [2,0] and bench._free("herb") == 6, "repeated drops stack one at a time")
    await drag(a,b)
    check(bench.amounts == [1,1], "move one and split stack")
    await drag(b,a)
    button(a,true,MOUSE_BUTTON_RIGHT)
    button(a,false,MOUSE_BUTTON_RIGHT)
    check(bench.amounts == [1,0], "right click releases only one")
    await drag(a,a+Vector2(0,-120))
    check(bench.amounts == [8,0] and bench._free("herb") == 0, "drag up caps at inventory")
    await tap(KEY_E)
    check(book.bag == original and bench.feedback == "组合不符，请调整", "excess input rejected without debit")
    await drag(a,a+Vector2(0,60))
    check(bench.amounts == [2,0], "drag down reduces quantity")
    button(a,true,MOUSE_BUTTON_WHEEL_DOWN)
    button(a,false,MOUSE_BUTTON_WHEEL_DOWN)
    check(bench.amounts == [1,0], "wheel quantity")
    await drag(grass,b)
    await tap(KEY_S)
    check(bench._inputs().is_empty() and book.bag == original, "switch recipe releases reservations")
    await drag(ore,a)
    await drag(a,a+Vector2(0,-22),"adjust")
    await drag(grass,b)
    await drag(grass,b)
    check(bench.amounts == [3,2] and bench._free("ore") == 0 and bench._free("herb") == 6, "full stack reservations")
    await shot("loaded")
    await tap(KEY_S)
    await drag(wood,a)
    await drag(grass,b)
    check(bench.amounts == [1,1] and book.bag == original, "no inferred amounts")
    await tap(KEY_S)
    await drag(grass,a)
    await drag(grass,b)
    var product := Vector2(558,137)
    button(product,true)
    button(product,false)
    check(book.bag.herb == 6 and book.bag.tonic == 1 and bench.output == {"tonic":1}
        and bench._inputs().is_empty() and bench.success, "craft reserves output, debits once")
    await tap(KEY_E,4)
    for i in 15: await process_frame
    check(not bench.chime.playing and bench.elapsed < bench.Fusion.IMPACT, "no early strike")
    await shot("approach")
    for i in 11: await process_frame
    await shot("converge")
    for i in 16:
        if bench.elapsed >= bench.Fusion.IMPACT: break
        await process_frame
    check(bench.elapsed >= bench.Fusion.IMPACT and bench.chime.playing, "strike on impact")
    await shot("impact")
    for i in 7: await process_frame
    await shot("reveal")
    await finish_animation()
    await shot("pickup")
    var result := Vector2(427,139)
    var bag := Vector2(130,270)
    await drag(result,Vector2(396,253))
    check(not bench.held_id and bench.output == {"tonic":1} and book.bag.tonic == 1, "missed drop returns to bench")
    button(result,true)
    button(result,false)
    check(bench.held_id == "tonic", "carry finished potion")
    await tap(KEY_ESCAPE)
    check(not bench.held_id and bench.output == {"tonic":1} and bench.visible, "cancel without losing output")
    await drag(result,bag,"collect")
    button(bag,false)
    check(book.bag.herb == 6 and book.bag.tonic == 2 and bench.output.is_empty(), "mouse pickup delivers once")
    await shot("stored")
    await tap(KEY_SPACE)
    await tap(KEY_SPACE)
    await tap(KEY_E)
    await tap(KEY_W)
    check(bench.output.is_empty() and book.bag.tonic == 3 and book.bag.herb == 4, "switch during animation delivers once")
    book.bag.merge(original,true)
    await tap(KEY_S)
    print("PASS  drag, click carry, cancel, reserve, switch, stack sizes and single mouse craft")

func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    root.get_node("SaveSystem").set_script(MemorySave)
    change_scene_to_file("res://scenes/levels/SkyBelfry.tscn")
    await scene_changed
    await process_frame
    await tap(KEY_ENTER)
    for i in 12: await physics_frame
    var journey = current_scene.journey
    bench = journey.bench
    menu = journey.menu
    book = journey.book
    book.bag.merge({"herb":8,"ore":3,"wood":3,"tonic":1},true)
    var original: Dictionary = book.bag.duplicate()
    await tap(KEY_TAB)
    for i in 3: await tap(KEY_S)
    await shot("journal")
    await tap(KEY_E,3)
    check_selection(2)
    check(bench.row == 0 and bench.order == [2,0,1], "tonic first")
    await shot("tonic")
    await drag_test()
    await tap(KEY_W)
    check_selection(1)
    await shot("ranger")
    await tap(KEY_S)
    check_selection(2)
    await tap(KEY_DOWN)
    check_selection(0)
    await shot("mage")
    for key in [KEY_A,KEY_D,KEY_X,KEY_Y,KEY_V,KEY_TAB,KEY_F,KEY_M]:
        await tap(key)
    check_selection(0)
    await tap(KEY_ESCAPE)
    check(paused and menu.visible and not bench.visible and menu.row == 3, "Esc returns to original row")
    check(book.bag == original, "preview, wrap, cancel and unrelated keys do not spend")
    await tap(KEY_B)
    check(not paused and not menu.visible, "only closing journal unpauses")
    print("PASS  B/Tab, modal routing, wrap, cancel and journal selection")
    await tap(KEY_B)
    for i in 3: await tap(KEY_S)
    await tap(KEY_ENTER)
    check_selection(2)
    await tap(KEY_SPACE)
    await tap(KEY_SPACE)
    await tap(KEY_E,5)
    await finish_animation()
    check(book.bag.herb == 6 and book.bag.tonic == 1 and bench.feedback == "制成了露水药剂", "one press, one tonic")
    sound("tonic")
    await shot("success")
    await tap(KEY_E,3)
    check(book.bag.tonic == 2 and bench.output.is_empty(), "keyboard pickup")
    await tap(KEY_SPACE)
    await tap(KEY_SPACE)
    await tap(KEY_ENTER)
    await finish_animation()
    await tap(KEY_ENTER)
    check(book.bag.herb == 4 and book.bag.tonic == 3, "repeat tonic")
    await tap(KEY_UP)
    check_selection(1)
    await tap(KEY_B)
    check(paused and menu.row == 3 and not bench.visible, "B returns one layer")
    await tap(KEY_W)
    await tap(KEY_W)
    await tap(KEY_E)
    check_selection(0)
    await tap(KEY_S)
    for i in 2: await tap(KEY_SPACE)
    await tap(KEY_D)
    for i in 3: await tap(KEY_SPACE)
    await tap(KEY_E,2)
    check(bench.order[bench.row] == 0, "actual ingredients determine result regardless of gallery selection")
    for i in 20: await process_frame
    await shot("mage-motion")
    await finish_animation()
    await shot("mage-result")
    await drag(Vector2(427,139),Vector2(69,267))
    check(book.bag.mage_mark == 1 and book.bag.ore == 0 and book.bag.herb == 2 and book.bag.wood == 3, "mage debit")
    sound("mage")
    await shot("owned")
    book.bag.ore = 3
    for i in 3: await tap(KEY_SPACE)
    await tap(KEY_A)
    for i in 2: await tap(KEY_SPACE)
    await blocked("已持有该印记或已完成仪式。")
    book.bag.ore = 0
    await tap(KEY_B)
    await tap(KEY_S)
    await tap(KEY_E)
    check_selection(1)
    await tap(KEY_A)
    for i in 3: await tap(KEY_SPACE)
    await tap(KEY_D)
    for i in 2: await tap(KEY_SPACE)
    await tap(KEY_E)
    await finish_animation()
    await shot("ranger-result")
    await drag(Vector2(427,139),Vector2(68,265))
    check(book.bag.ranger_mark == 1 and book.bag.wood == 0 and book.bag.herb == 0, "ranger debit")
    sound("ranger")
    book.bag.wood = 3
    book.bag.herb = 2
    for i in 2: await tap(KEY_SPACE)
    await tap(KEY_A)
    for i in 3: await tap(KEY_SPACE)
    await blocked("已持有该印记或已完成仪式。")
    book.bag.ranger_mark = 0
    book.roles.append(2)
    await blocked("已持有该印记或已完成仪式。")
    book.bag.wood = 0
    book.bag.herb = 0
    await tap(KEY_S)
    check_selection(2)
    await shot("unavailable")
    await blocked("缺少药草 × 2","请先放入材料")
    await tap(KEY_ESCAPE)
    book.bag.herb = 2
    book.bag.tonic = 99
    await tap(KEY_S)
    await tap(KEY_E)
    check_selection(2)
    await tap(KEY_SPACE)
    await tap(KEY_SPACE)
    await blocked("背包已满。")
    await tap(KEY_B)
    print("PASS  one-shot crafting, success audio, shortages, marks, completed role and full bag")
    var coins: int = book.coins
    await tap(KEY_DOWN)
    await tap(KEY_E)
    check(book.bag.ore == 1 and book.coins == coins-5, "first trade row")
    await tap(KEY_X)
    check(book.bag.ore == 0 and book.coins == coins-3, "sell ore")
    for i in 4: await tap(KEY_W)
    journey.actor.set_health(3)
    await tap(KEY_E)
    check(journey.actor.health == 5 and book.bag.tonic == 98, "row zero drinks")
    await tap(KEY_TAB)
    check(not paused and not menu.visible and not bench.visible, "return to play")
    print("PASS  journal buy, sell, drink and resume")
    await preview_tool()
    quit(int(failed))

func preview_tool() -> void:
    # Only the cached copy is changed. Add two recipes to exercise scrolling and
    # the generated fallback icon without registering new goods in the game.
    var config: Dictionary = book.Config.read(book.CRAFT_PATH)
    var path: String = book.CRAFT_PATH
    var original := FileAccess.get_sha256(path)
    var items: Array = book.Config.read("res://config/progression_items.json").items
    items.append({"id":"test_seal","name":"云纹章","weight":0.1})
    for materials in [{"ore":2},{"ore":1,"herb":2,"wood":3}]:
        config.recipes.append({"product":"test_seal","materials":materials,"tag":"预览","description":"测试配方"})
    change_scene_to_file("res://art_pipeline/CraftPreview.tscn")
    await scene_changed
    var tool = current_scene
    var view = tool.bench
    await process_frame
    await shot("tool")
    await tap(KEY_W)
    check(view.row == 4 and view.first == 5-view.VISIBLE_ROWS and view.order[4] == 4, "scroll to new recipe")
    await tap(KEY_TAB)
    await shot("generated")
    await tap(KEY_TAB)
    check(tool.book.craft(view.order[view.row]) == "制成了云纹章" and tool.book.bag.test_seal == 1
        and tool.book.bag.ore == 0 and tool.book.bag.herb == 0 and tool.book.bag.wood == 0, "new data-driven recipe")
    await tap(KEY_W)
    await tap(KEY_S)
    await tap(KEY_RIGHT)
    check(view.design.layout.slot == 50 and config.layout.slot == 48, "isolated layout preview")
    await tap(KEY_Q)
    for i in 4: await tap(KEY_DOWN)
    await tap(KEY_RIGHT)
    check(view.design.icons.ore.tint != config.icons.ore.tint, "edit ingredient tint")
    await tap(KEY_DOWN)
    await tap(KEY_RIGHT)
    check(view.design.icons.ore.shape == "seal" and view.design.icons.ore.seed == 1, "seeded icon")
    await tap(KEY_DOWN)
    await tap(KEY_RIGHT)
    check(view.design.icons.test_seal.note == 77, "per-product chime")
    await tap(KEY_R)
    check(view.design == config, "reset preview")
    var scratch := "res://.godot/craft-bench-test.json"
    var file := FileAccess.open(scratch,FileAccess.WRITE)
    file.store_string(FileAccess.get_file_as_string(path))
    file.close()
    await tap(KEY_RIGHT)
    check(tool._save(scratch) == "已保存", "save to scratch")
    var result = JSON.parse_string(FileAccess.get_file_as_string(scratch))
    check(result.icons.test_seal.note == 77 and FileAccess.get_sha256(path) == original, "production config unchanged")
    DirAccess.remove_absolute(scratch)
    view.chime.stop()
    # Give the mixer time to release the preview playback before the fixed-FPS run exits.
    for i in 12: await process_frame
    print("PASS  PCG tool, extra recipes, layout, icons, chime, reset and isolated save")
