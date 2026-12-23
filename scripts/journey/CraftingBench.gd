extends Control
## The journal owns the pause. This overlay consumes input until it returns to the journal.
signal closed
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const Art = preload("res://scripts/journey/CraftArt.gd")
const Chime = preload("res://scripts/journey/CraftChime.gd")
const Fusion = preload("res://scripts/journey/CraftFusion.gd")
const PACK := Rect2(37,242,180,55)
const Config = preload("res://scripts/utils/ConfigLoader.gd")
const GOLD := Color("#f5cf8e")
const WHITE := Color("#efe7d6")
const MUTED := Color("#a4b2c3")
const MINT := Color("#95ded3")
const LINE := Color("#35445b")
const VISIBLE_ROWS := 3
const CONFIRM := Rect2(268,310,104,35)
const BACK := Rect2(508,310,96,35)

var book
var location := "云上钟楼"
var design: Dictionary
var order: Array[int] = []
var row := 0
var first := 0
var feedback := ""
var success := false
var chime := AudioStreamPlayer.new()
var font: Font
# Slots reserve quantities for this view only. Chronicle remains the sole inventory writer.
var tray: Array[String] = []
var slots: Array[String] = []
var amounts: Array[int] = []
var flying: Array[String] = []
var material_cursor := 0
var preview := false
var held_id := ""
var origin_slot := -1
var pointer := Vector2(-100,-100)
var pickup_at: Vector2
var click_carry := false
var output := {}
var elapsed := 0.0
var starts: Array[Vector2] = []
var strike: AudioStreamWAV

func _ready() -> void:
    process_mode = PROCESS_MODE_ALWAYS
    set_anchors_and_offsets_preset(PRESET_CENTER)
    size = Vector2(640,360)
    position = (get_viewport_rect().size - size) / 2
    grow_horizontal = GROW_DIRECTION_BOTH
    grow_vertical = GROW_DIRECTION_BOTH
    font = get_theme_default_font()
    design = Config.read(book.CRAFT_PATH)
    order.append(book.TONIC)
    for i in book.recipes.size():
        if i != book.TONIC:
            order.append(i)
    add_child(chime)
    chime.volume_db = -10
    set_process(false)
    get_window().focus_exited.connect(_release)
    hide()

func open_for_craft(index: int) -> void:
    _store()
    get_tree().paused = true
    row = maxi(0,order.find(index))
    first = maxi(0,row - VISIBLE_ROWS + 1)
    _prepare()
    feedback = ""
    success = false
    show()
    queue_redraw()

func close() -> void:
    _store()
    _release()
    _clear_slots()
    hide()
    closed.emit()

func _select(next: int) -> void:
    next = posmod(next,order.size())
    if next == row: return
    _store()
    row = next
    first = clampi(first, row - VISIBLE_ROWS + 1, row)
    _prepare()
    feedback = ""
    success = false
    Soundscape.cue("tick",-21)
    queue_redraw()

func _confirm() -> void:
    if held_id: return
    if not output.is_empty():
        if elapsed >= Fusion.END: _store(true)
        return
    var inputs := _inputs()
    var index: int = book.match_materials(inputs)
    success = false
    if index < 0:
        feedback = "请先放入材料" if inputs.is_empty() else "组合不符，请调整"
        queue_redraw()
        return
    feedback = book.craft(index,output)
    success = not output.is_empty()
    if success:
        row = order.find(index)
        first = clampi(first,row-VISIBLE_ROWS+1,row)
        elapsed = 0.0
        starts.clear()
        flying.clear()
        for i in slots.size():
            if amounts[i] > 0:
                starts.append(Vector2(_slot_x(i),137))
                flying.append(slots[i])
        # A single stack can still split into two opposing arcs.
        if flying.size() == 1 and inputs[flying[0]] > 1:
            starts.append(starts[0])
            flying.append(flying[0])
        _clear_slots()
        strike = _sound(book.craft_info(index).product)
        set_process(true)
    queue_redraw()

func _process(delta: float) -> void:
    var previous := elapsed
    elapsed = minf(elapsed+delta,Fusion.END)
    if previous < Fusion.IMPACT and elapsed >= Fusion.IMPACT:
        chime.stream = strike
        chime.play()
    if elapsed >= Fusion.END: set_process(false)
    queue_redraw()

# Switching recipes or leaving the modal delivers any outstanding result exactly once.
func _store(manual := false) -> void:
    if output.is_empty(): return
    var product: String = output.keys()[0]
    book.bag[product] += output[product]
    output.clear()
    set_process(false)
    _release()
    if manual:
        feedback = "已收起" + book.items[product].name
        Soundscape.cue("tick",-18,0.9)

func _sound(product: String) -> AudioStreamWAV:
    var note := int(design.icons.get(product, {}).get("note", 76))
    return Chime.stream(note)

func play_chime(product: String) -> void:
    chime.stream = _sound(product)
    chime.play()

func _prepare() -> void:
    _release()
    preview = false
    tray.clear()
    material_cursor = 0
    var capacity := 2
    for index in order:
        var materials: Dictionary = book.craft_info(index).materials
        capacity = maxi(capacity,materials.size())
        for id in materials:
            if id not in tray: tray.append(id)
    slots.resize(capacity)
    amounts.resize(capacity)
    _clear_slots()

# Only the separate art tool supplies a known formula.
func preview_recipe(index: int) -> void:
    preview = true
    var materials: Dictionary = book.craft_info(index).materials
    var i := 0
    for id in materials:
        slots[i] = id
        amounts[i] = materials[id]
        i += 1
    queue_redraw()

func _clear_slots() -> void:
    slots.fill("")
    amounts.fill(0)

func _inputs() -> Dictionary:
    var inputs := {}
    for i in slots.size():
        if amounts[i] > 0:
            inputs[slots[i]] = inputs.get(slots[i],0) + amounts[i]
    return inputs

func _free(id: String) -> int:
    return book.bag[id] - _inputs().get(id,0)

func _change(i: int, id: String, delta: int) -> void:
    if i < 0 or id.is_empty() or (slots[i] != "" and slots[i] != id): return
    var change := clampi(delta,-amounts[i],_free(id))
    if change == 0:
        if delta > 0: feedback = "可用数量不足"
        return
    amounts[i] += change
    slots[i] = id if amounts[i] > 0 else ""
    feedback = ""
    success = false
    Soundscape.cue("tick",-20,1.15 if change > 0 else 0.9)

func _cycle_material(direction: int) -> void:
    material_cursor = posmod(material_cursor+direction,tray.size())
    feedback = ""
    queue_redraw()

func _keyboard_material(delta: int) -> void:
    var id := tray[material_cursor]
    var i := slots.find(id)
    if i < 0 and delta > 0: i = slots.find("")
    if i >= 0: _change(i,id,delta)
    elif delta > 0: feedback = "请先腾出一格"
    queue_redraw()

func _source(i: int) -> Rect2:
    return Rect2(37+i*62,252,56,45)

func _slot_x(i: int) -> int:
    var gap := mini(int(design.layout.spacing),140 / maxi(1,slots.size()-1))
    return 350 - gap*(slots.size()-1)/2 + i*gap

func _slot_box(x: int, result := false) -> Rect2:
    var side := int(design.layout.slot) + (4 if result else 0)
    return Rect2(Vector2(x,137)-Vector2.ONE*(side/2),Vector2.ONE*side)

func _slot_at(at: Vector2) -> int:
    for i in slots.size():
        if _slot_box(_slot_x(i)).has_point(at): return i
    return -1

func _can_place(i: int) -> bool:
    return i >= 0 and held_id != "" and i != origin_slot and (slots[i] == "" or slots[i] == held_id)

# Vertical drag previews the stack size until release. A sideways drag moves one unit.
func _drag_delta() -> int:
    if origin_slot < 0 or click_carry or absf(pointer.x-pickup_at.x) > 26: return 0
    var steps := int((pickup_at.y-pointer.y)/10.0)
    return clampi(steps,-amounts[origin_slot],_free(held_id))

func _release() -> void:
    held_id = ""
    origin_slot = -1
    click_carry = false
    queue_redraw()

func _pick(id: String, source := -1) -> void:
    feedback = ""
    success = false
    if source < 0: material_cursor = tray.find(id)
    if source == -1 and _free(id) < 1:
        feedback = "没有可用的" + book.items[id].name
    else:
        held_id = id
        origin_slot = source
        pickup_at = pointer
        Soundscape.cue("tick",-22,1.2)
    queue_redraw()

func _drop() -> void:
    if not output.is_empty():
        if PACK.has_point(pointer): _store(true)
        else: _release()
        return
    var target := _slot_at(pointer)
    if origin_slot >= 0 and PACK.has_point(pointer):
        _change(origin_slot,held_id,-1)
    elif _can_place(target):
        if origin_slot >= 0: _change(origin_slot,held_id,-1)
        _change(target,held_id,1)
    elif origin_slot >= 0 and _drag_delta() != 0:
        _change(origin_slot,held_id,_drag_delta())
    elif target >= 0 and target != origin_slot:
        feedback = "每格只放一种材料"
    _release()

func _mouse_button(event: InputEventMouseButton) -> void:
    if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
        if held_id and not click_carry:
            if pickup_at.distance_to(pointer) < 4:
                click_carry = true
            else:
                _drop()
        return
    if not event.pressed: return
    var slot := _slot_at(pointer)
    match event.button_index:
        MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
            if held_id: return
            var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
            if output.is_empty() and slot >= 0:
                _change(slot,slots[slot],step)
            elif output.is_empty() and PACK.has_point(pointer):
                _cycle_material(-step)
            else:
                _select(row-step)
        MOUSE_BUTTON_RIGHT:
            if not held_id and output.is_empty():
                if slot >= 0: _change(slot,slots[slot],-1)
                else:
                    _clear_slots()
                    feedback = ""
            _release()
        MOUSE_BUTTON_LEFT:
            if held_id:
                _drop()
            elif BACK.has_point(pointer) or Rect2(530,17,76,26).has_point(pointer):
                close()
            elif not output.is_empty() and elapsed >= Fusion.END and Fusion.RESULT.has_point(pointer):
                held_id = output.keys()[0]
                pickup_at = pointer
                Soundscape.cue("tick",-22,1.2)
            elif CONFIRM.has_point(pointer) or (output.is_empty() and _slot_box(558,true).has_point(pointer)):
                _confirm()
            elif output.is_empty() and slot >= 0 and amounts[slot] > 0:
                _pick(slots[slot],slot)
            else:
                if output.is_empty():
                    for i in mini(3,tray.size()-_page_start()):
                        if _source(i).has_point(pointer):
                            _pick(tray[_page_start()+i])
                            return
                for i in range(first,mini(first+VISIBLE_ROWS,order.size())):
                    if _box(i).has_point(pointer):
                        _select(i)
                        return

func _input(event: InputEvent) -> void:
    if not visible: return
    get_viewport().set_input_as_handled()
    if event is InputEventKey and event.pressed and not event.echo:
        match event.physical_keycode:
            KEY_B, KEY_ESCAPE:
                if held_id: _release()
                else: close()
            KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT:
                if output.is_empty() and not held_id:
                    _cycle_material(-1 if event.physical_keycode in [KEY_A,KEY_LEFT] else 1)
            KEY_SPACE, KEY_X:
                if output.is_empty() and not held_id:
                    _keyboard_material(1 if event.physical_keycode == KEY_SPACE else -1)
            KEY_UP, KEY_W: _select(row-1)
            KEY_DOWN, KEY_S: _select(row+1)
            KEY_E, KEY_ENTER, KEY_KP_ENTER: _confirm()
    elif event is InputEventMouse:
        pointer = make_input_local(event).position.round()
        if event is InputEventMouseButton: _mouse_button(event)
        queue_redraw()

func _box(i: int) -> Rect2:
    return Rect2(37,81+(i-first)*46,181,42)

func _width(copy: String, px: int) -> int:
    return ceili(font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)

func _text(x: int, y: int, copy: String, color := WHITE, px := 13) -> void:
    draw_string(font,Vector2(x,y),copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _right(x: int, y: int, copy: String, color := MUTED, px := 12) -> void:
    _text(x-_width(copy,px),y,copy,color,px)

func _draw() -> void:
    draw_rect(Rect2(-500,-500,1640,1360),Color("#060915c5"))
    Style.panel(self,Rect2(20,9,600,342))
    Style.dial(self,Vector2(427,147),design.layout.radius,Color("#c99c631e"))
    _text(37,35,"合 成 台",GOLD,17)
    for i in 3:
        var at := Vector2(124+i*13,29)
        Style.gem(self,at,4,Style.BRASS,1.5)
        Style.gem(self,at,2.7,Style.INK,1.5)
    _right(601,34,location+"      Esc  关闭")
    draw_line(Vector2(36,47),Vector2(604,47),LINE)
    draw_line(Vector2(230,61),Vector2(230,295),LINE)
    _draw_list()
    draw_line(Vector2(36,308),Vector2(604,308),Color("#655742"))
    if not output.is_empty():
        _draw_fusion(output.keys()[0])
        return
    _draw_tray()
    _detail(order[row])
    if held_id:
        var hint := "拖入空槽或叠放到同类材料上"
        if origin_slot >= 0:
            hint = "上下拖动调整数量   ·   横拖移动一件"
        _text(39,331,book.items[held_id].name+"   ·   "+hint,MINT,12)
        _right(601,331,"右键 / Esc  取消")
        if _drag_delta() != 0: return
        var ghost := pointer + Vector2(14,-14)
        ghost = ghost.clamp(Vector2(13,13),size-Vector2(13,13))
        var tile := Rect2(ghost-Vector2(12,12),Vector2(24,24))
        draw_rect(tile,Style.INK)
        draw_rect(tile,MINT if _can_place(_slot_at(pointer)) else GOLD,false)
        Art.icon(self,ghost,held_id,design.icons)
    else:
        _text(39,331,"A / D  选材     空格  添加     X  取回",MUTED,12)
        Style.caption(self,"E  合成",320,331,12,MUTED if _inputs().is_empty() else MINT)
        _text(399,331,"W / S  图鉴",MUTED,12)
        _right(601,331,"Esc  关闭")

func _draw_fusion(product: String) -> void:
    var ready := elapsed >= Fusion.END
    var carrying := not held_id.is_empty()
    var over := PACK.has_point(pointer) and carrying
    var recipe: Dictionary = book.craft_info(order[row])
    _heading(product,recipe.tag)
    if elapsed < Fusion.IMPACT:
        Fusion.converge(self,starts,flying,design.icons,elapsed)
    else:
        Fusion.reveal(self,product,design.icons,elapsed,carrying,Fusion.RESULT.has_point(pointer))
    var label := feedback if elapsed >= Fusion.IMPACT else "合 成 中"
    Style.caption(self,label,427,215,14,MINT if ready else GOLD)
    Style.caption(self,recipe.description,427,242,13,WHITE)
    draw_line(Vector2(250,262),Vector2(600,262),LINE)
    if ready:
        Style.caption(self,"拖动成品至左下角背包，或按 E 收起",427,287,12,MINT)
    draw_line(Vector2(37,222),Vector2(217,222),LINE)
    draw_rect(PACK,Style.INK)
    if over: draw_rect(PACK,Color(MINT,0.14))
    draw_rect(PACK,MINT if ready else Style.BRASS,false)
    if over: draw_rect(PACK.grow(-3),MINT,false)
    Art.icon(self,Vector2(65,269),"satchel",{"satchel":{"tint":"#af774e"}},2)
    _text(94,266,"随身背包",GOLD,13)
    _text(94,284,"松开收起" if over else ("拖到这里" if ready else "等待成品"),MINT if ready else MUTED,12)
    if carrying:
        _text(39,331,"正在移动   ·   "+book.items[product].name,MINT,12)
        _right(601,331,"右键 / Esc  取消")
        var at := (pointer+Vector2(18,-18)).clamp(Vector2(20,20),size-Vector2(20,20))
        Art.icon(self,at,product,design.icons,2)
    else:
        _text(39,331,"W / S  选择",MUTED,12)
        if ready: Style.caption(self,"E  收起",320,331,12,MINT)
        _right(601,331,"Esc  收起并关闭")

func _page_start() -> int:
    return material_cursor/3*3

func _draw_tray() -> void:
    draw_line(Vector2(37,222),Vector2(217,222),LINE)
    _text(39,241,"材料",GOLD,13)
    _right(216,241,"滚轮翻页" if tray.size() > 3 else "拖入原料格",MUTED,11)
    for i in mini(3,tray.size()-_page_start()):
        var id := tray[_page_start()+i]
        var box := _source(i)
        var at := box.position
        var available := _free(id)
        var active := box.has_point(pointer) or held_id == id or _page_start()+i == material_cursor
        draw_rect(box,Color("#060915c5"))
        draw_rect(box,GOLD if active else (Style.BRASS if available else LINE),false)
        Art.icon(self,at+Vector2(16,14),id,design.icons)
        _right(int(box.end.x)-7, int(at.y)+19,str(available),WHITE if available else MUTED)
        var label: String = book.items[id].name
        Style.caption(self,label,box.get_center().x,at.y+37,11,GOLD if active else MUTED)
        if not available: draw_rect(box.grow(-1),Color(Style.INK,0.38))

func _draw_list() -> void:
    _text(39,72,"成品图鉴",GOLD,14)
    _right(213,72,"%02d  /  %02d" % [row+1,order.size()])
    for i in range(first,mini(first+VISIBLE_ROWS,order.size())):
        var index := order[i]
        var product: String = book.craft_info(index).product
        var box := _box(i)
        if row == i:
            Style.fade(self,box,Color("#73503d"),Color("#75513700"))
            draw_rect(Rect2(box.position,Vector2(3,box.size.y)),GOLD)
        var y := int(box.get_center().y)
        Art.icon(self,Vector2(58,y),product,design.icons)
        _text(78,y-2,book.items[product].name,GOLD if row == i else WHITE)
        _text(78,y+14,book.craft_info(index).tag,MUTED,11)
        _right(209,y+5,"× %d" % book.bag[product],MUTED,12)

func _heading(product: String, tag: String) -> void:
    var title: String = book.items[product].name
    _text(250,74,title,GOLD,18)
    _text(264+_width(title,18),73,tag,MUTED,12)
    _right(600,73,"持有  × %d" % book.bag[product])

func _detail(index: int) -> void:
    var recipe: Dictionary = book.craft_info(index)
    var count := 0
    for n in amounts: count += n
    count += _drag_delta()
    _text(250,74,"自由合成",GOLD,18)
    _right(600,73,"已放入  %d 件" % count)
    _formula(recipe.product if preview else "")
    _text(250,218,"拖入一件，同类材料可以叠放。",WHITE)
    _text(250,243,"按住格内材料上下拖动，或滚动滚轮调整数量。",MUTED,12)
    draw_line(Vector2(250,262),Vector2(600,262),LINE)
    if feedback:
        _text(250,287,feedback,MINT if success else WHITE,13)
    elif count > 0:
        _text(250,287,"右键取回一件，右键空白处清空。",MUTED,12)
    else:
        _text(250,287,book.items[recipe.product].name+"  ·  "+recipe.description,MUTED,12)

func _formula(product: String) -> void:
    for i in slots.size():
        var x := _slot_x(i)
        _slot(x,slots[i],amounts[i],i)
        if i > 0:
            var mid := Vector2((x+_slot_x(i-1))/2,137)
            draw_line(mid-Vector2(5,0),mid+Vector2(6,0),GOLD)
            draw_line(mid-Vector2(0,5),mid+Vector2(0,6),GOLD)
    var left := _slot_x(slots.size()-1) + 41
    draw_line(Vector2(left,137),Vector2(510,137),Style.BRASS)
    Style.gem(self,Vector2(left,137),3,GOLD)
    for d in [-1,1]:
        draw_line(Vector2(503,137+5*d),Vector2(511,137),GOLD)
    _slot(558,product,1,-1)

func _slot(x: int, key: String, count: int, i: int) -> void:
    var result := i < 0
    var box := _slot_box(x,result)
    var center := box.get_center()
    var accepts := _can_place(i)
    var over := box.has_point(pointer)
    var adjusting := not result and i == origin_slot
    if adjusting: count += _drag_delta()
    draw_rect(box,Color("#060915c5"))
    var rim := GOLD if result else Style.BRASS
    if accepts or adjusting or (not result and count > 0):
        draw_rect(box,Color(MINT,0.17 if over else 0.07))
        rim = MINT
    draw_rect(box,rim,false)
    if over: draw_rect(box.grow(-3),rim,false)
    if result:
        for d in [-1,1]:
            Style.gem(self,center+Vector2(0,d*box.size.y/2),3,GOLD)
        if key.is_empty():
            Style.caption(self,"?",x,144,21,GOLD)
            Style.caption(self,"尝试合成",x,187,12,GOLD)
            return
    if key.is_empty():
        Style.gem(self,center,3,Color("#655742"),1.5)
        Style.gem(self,center,2,Style.INK,1.5)
        Style.caption(self,"空槽",x,187,12,MUTED)
        return
    Art.icon(self,center,key,design.icons)
    if not result:
        _right(int(box.end.x)-4,int(box.end.y)-4,"×%d" % count,MINT,11)
        if adjusting or over:
            for d in [-1,1]:
                var tip := center+Vector2(0,d*(box.size.y/2+6))
                for dx in [-1,1]:
                    draw_line(tip,tip+Vector2(dx*4,-d*3),MINT)
    Style.caption(self,book.items[key].name,x,187,12,WHITE)
