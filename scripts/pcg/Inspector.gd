extends Control
## Draw and pick in the same logical viewport as the HUD (including camera zoom).
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const Recipe = preload("res://scripts/pcg/RoomRecipe.gd")
const WIDTH := 226
const COLORS := ["金","青","琥珀","紫","粉"]
var world
var room := ""
var selected := ""
var dock_left := false
var hover := Vector2(-1,-1)
var drag := ""
var origin := Vector2.ZERO
var initial := {}
var previous := {}
var undo_stack := []
var redo_stack := []
var message := ""
var last_hit := Vector2(-99,-99)
var cycle := 0
var buttons := {}
var tracing := PackedVector2Array()
var show_pieces := false
var avatar := preload("res://scripts/pcg/ActorPreview.gd").new()
var review := preload("res://scripts/pcg/Review.gd").new()

func _process(delta: float) -> void:
    if avatar.active: avatar.tick(delta,self)

func _has_knight() -> bool:
    var level = world.get_parent()
    return level.has_method("character_room") and level.player.attack_in_sprite

func _ready() -> void:
    set_process(false)
    process_mode = PROCESS_MODE_ALWAYS
    mouse_filter = MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    review.setup(self)
    hide()

func _exit_tree() -> void:
    if review.log.worker.is_started(): review.log.worker.wait_to_finish()
    if visible: get_tree().paused = false

func _open() -> void:
    room = world.room_at(size*0.5)
    selected = room
    message = world.warning
    show()
    get_tree().paused = true
    queue_redraw()

func _close() -> void:
    if review.page: review.change(self,"")
    tracing.clear()
    show_pieces = false
    avatar.close(self)
    _finish()
    hide()
    get_tree().paused = false

func _corner() -> Vector2:
    return Vector2(7 if dock_left else size.x-WIDTH-7,roundf((size.y-344)*0.5))

func _fields() -> Array:
    return Recipe.fields(selected,selected==room)

func _input(event: InputEvent) -> void:
    var key := KEY_NONE
    if event is InputEventKey and event.pressed:
        key = event.physical_keycode if event.physical_keycode else event.keycode
    if not visible:
        if key in [KEY_F3,KEY_F4] and not event.echo and not get_tree().paused:
            get_viewport().set_input_as_handled()
            _open()
            if key == KEY_F4: review.open(self,"issue")
        return
    if event is InputEventMouse: hover = event.position
    if review.page:
        review.input(self,event,key)
        return
    get_viewport().set_input_as_handled()
    if key == KEY_F4 and not event.echo and tracing.is_empty():
        review.open(self,"issue")
        return
    if selected != room and not world.props.live(selected):
        drag = ""
        selected = room
    if avatar.active:
        if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            for id in buttons:
                if buttons[id].has_point(hover-_corner()):
                    _act(id,10 if event.shift_pressed else 1)
                    break
        elif key != KEY_NONE and not event.echo:
            match key:
                KEY_ESCAPE,KEY_F3: _close()
                KEY_TAB: _act("dock")
                KEY_S: if event.ctrl_pressed: _act("save")
                KEY_Z: if event.ctrl_pressed: _act("undo")
                KEY_Y: if event.ctrl_pressed: _act("redo")
                KEY_SPACE: _act("play")
                KEY_LEFT: _act("back")
                KEY_RIGHT: _act("forward")
                KEY_UP: _act("prev")
                KEY_DOWN: _act("next")
        queue_redraw()
        return
    if not tracing.is_empty():
        if event is InputEventMouseMotion and tracing.size()<512 and tracing[-1].distance_to(hover)>=1.5:
            tracing.append(hover)
        elif event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
            _split()
        elif key==KEY_ESCAPE or key==KEY_F3:
            tracing.clear()
            message = ""
        queue_redraw()
        return
    if event is InputEventMouseMotion and drag != "":
        _move(event.position)
    elif event is InputEventMouseButton:
        if event.pressed and drag == "":
            _click(event)
        elif not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            _finish()
    elif key != KEY_NONE and not event.echo:
        _finish()
        match key:
            KEY_ESCAPE,KEY_F3: _close()
            KEY_F2:
                var workshop := get_tree().get_first_node_in_group("terrain_workshop")
                if workshop:
                    _close()
                    workshop.open_level()
            KEY_TAB: _act("dock")
            KEY_V: _act("outline")
            KEY_S: if event.ctrl_pressed: _act("save")
            KEY_Z: if event.ctrl_pressed: _act("redo" if event.shift_pressed else "undo")
            KEY_Y: if event.ctrl_pressed: _act("redo")
            KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN:
                if selected != room:
                    var field := "x" if key in [KEY_LEFT,KEY_RIGHT] else "y"
                    var direction := -1 if key in [KEY_LEFT,KEY_UP] else 1
                    _begin(field)
                    _change(field,initial[field]+direction*(10 if event.shift_pressed else 1))
                    _finish()
    queue_redraw()

func _begin(field: String) -> void:
    message = ""
    drag = field
    origin = hover
    initial = world.values(selected)
    previous = world.edits.get(selected,{}).duplicate(true)

func _split() -> void:
    var edit: Dictionary = world.props.painted.trace(tracing)
    tracing.clear()
    if not edit.is_empty():
        var index := 1
        while world.edits.has("cut:"+str(index)): index += 1
        selected = "cut:"+str(index)
        _begin("create")
        world.set_edit(selected,edit)
        _finish()
        if world.props.live(selected):
            message = "已拆分 · 拖动移位，重置可合回"
            return
    selected = room
    message = "请在同一层贴图内圈住物品"

func _finish() -> void:
    if drag == "": return
    drag = ""
    var after: Dictionary = world.edits.get(selected,{})
    if after == previous: return
    undo_stack.append([selected,previous,after.duplicate(true)])
    if undo_stack.size()>100: undo_stack.pop_front()
    redo_stack.clear()

func _change(field: String, value: int) -> void:
    var edit: Dictionary = world.edits.get(selected,{}).duplicate(true)
    for row in _fields():
        if row[0] == field:
            edit[field] = clampi(value,row[2],row[3])
            break
    if selected.begins_with("#") and not edit.has("anchor"):
        var p: Vector2 = world.props.entries[selected].node.position
        edit.anchor = [roundi(p.x),roundi(p.y)]
    world.set_edit(selected,edit)

func _move(at: Vector2) -> void:
    var delta := at-origin
    if drag == "move":
        if delta.length()<1 and not world.edits.has(selected): return
        var node: Node2D = world.props.entries[selected].node
        var parent := node.get_parent() as CanvasItem
        if parent:
            var inverse := parent.get_global_transform_with_canvas().affine_inverse()
            delta = (inverse*at)-(inverse*origin)
        _change("x",initial.x+roundi(delta.x))
        _change("y",initial.y+roundi(delta.y))
    else:
        _change(drag,initial[drag]+roundi(delta.x)*(100 if drag=="seed" else 1))

func _click(event: InputEventMouseButton) -> void:
    var pos := hover-_corner()
    var left := event.button_index==MOUSE_BUTTON_LEFT
    if Rect2(0,0,WIDTH,344).has_point(pos):
        for id in buttons:
            if left and buttons[id].has_point(pos):
                _act(id)
                return
        var row := floori((pos.y-60)/22)
        if row<0 or row>=_fields().size(): return
        var field: String = _fields()[row][0]
        var step := 0
        match event.button_index:
            MOUSE_BUTTON_WHEEL_UP: step = 1
            MOUSE_BUTTON_WHEEL_DOWN: step = -1
            MOUSE_BUTTON_LEFT:
                if pos.x>=194: step = 1
                elif pos.x>=82 and pos.x<108: step = -1
            _: return
        _begin(field)
        if step != 0:
            _change(field,initial[field]+step*(10 if event.shift_pressed else 1))
            _finish()
        return
    if not left and event.button_index != MOUSE_BUTTON_RIGHT: return
    room = world.room_at(hover)
    selected = room
    message = ""
    if left and event.alt_pressed:
        tracing.append(hover)
        message = "沿物品边缘圈选 · 松开拆分 · Esc 取消"
        return
    if left and event.ctrl_pressed:
        var at: Vector2 = world.get_global_transform_with_canvas().affine_inverse()*hover
        for slot in range(Recipe.LIMIT,Recipe.LIMIT*2):
            var key := "#%s/%s" % [room,slot]
            if world.edits.has(key): continue
            selected = key
            _begin("create")
            world.set_edit(key,{"anchor":[roundi(at.x),roundi(at.y)],"kind":5,"color":0})
            _finish()
            return
        message = "本区已放置 80 件装饰"
        return
    if left and event.shift_pressed:
        var index := 1
        while world.edits.has("~"+str(index)): index += 1
        var at: Vector2 = world.get_global_transform_with_canvas().affine_inverse()*hover
        selected = "~"+str(index)
        _begin("create")
        world.set_edit(selected,{"x":roundi(at.x),"y":roundi(at.y)})
        _finish()
        return
    var hits: Array = world.props.hits(hover) if left else []
    cycle = cycle+1 if hover.distance_to(last_hit)<3 else 0
    last_hit = hover if left else Vector2(-99,-99)
    if not hits.is_empty():
        selected = hits[cycle%hits.size()]
        _begin("move")

func _act(id: String, step := 1) -> void:
    message = ""
    if id in ["issue","versions"]:
        review.open(self,id)
        return
    if avatar.active and id not in ["undo","redo","close","dock","save"]:
        avatar.act(id,self,step)
        return
    if id == "avatar" and _has_knight():
        _finish()
        avatar.open(self)
        return
    match id:
        "close": _close()
        "dock": dock_left = not dock_left
        "outline": show_pieces = not show_pieces
        "room": selected = room
        "next","prev":
            var ids := [room]
            for key in world.props.entries:
                if not world.props.live(key): continue
                var node: Node2D = world.props.entries[key].node
                var bounds: Rect2 = world.props.entries[key].box
                if (node.get_global_transform_with_canvas()*bounds).intersects(Rect2(Vector2.ZERO,size)):
                    ids.append(key)
            selected = ids[posmod(ids.find(selected)+(1 if id=="next" else -1),ids.size())]
        "seed":
            selected = room
            _begin("seed")
            _change("seed",(int(initial.seed)+7919)%100000)
            _finish()
        "reset":
            _begin("reset")
            world.set_edit(selected,{})
            _finish()
            if not world.regions.has(selected) and not world.props.live(selected): selected = room
        "undo","redo":
            var stack := undo_stack if id=="undo" else redo_stack
            if stack.is_empty(): return
            var record: Array = stack.pop_back()
            world.set_edit(record[0],record[1 if id=="undo" else 2])
            var dest := redo_stack if id=="undo" else undo_stack
            dest.append(record)
            if avatar.active: avatar.sync()
            if world.regions.has(record[0]): room = record[0]
            selected = record[0] if world.props.live(record[0]) else room
        "save":
            if world.active_version=="initial" and world.versions.has("revision") and world.versions.revision!=world.edits:
                review.open(self,"versions")
                review.act(self,"save_revision")
                return
            var error: Error = world.save_edits()
            message = "已保存改版" if error==OK else "保存失败 · "+error_string(error)

func _text(s: String, p: Vector2, width: int, tint: Color, px := 12, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
    draw_string(get_theme_default_font(),p,s,align,width,px,tint)

func _button(id: String, label: String, rect: Rect2, accent := false) -> void:
    buttons[id] = rect
    var active := rect.has_point(hover-_corner())
    draw_rect(rect,Color("#425960") if active else (Color("#215252") if accent else Color("#253445")))
    _text(label,rect.position+Vector2(0,rect.size.y/2+4),int(rect.size.x),Style.SEA if accent else Style.PAPER)

func _draw() -> void:
    if not visible: return
    if review.page:
        review.draw(self)
        return
    if show_pieces and not avatar.active:
        for key in world.props.painted.pieces:
            if not world.props.live(key): continue
            var part: Dictionary = world.props.painted.pieces[key]
            var line: PackedVector2Array = part.node.get_global_transform_with_canvas()*part.local
            line.append(line[0])
            draw_polyline(line,Color(Style.GOLD,0.8),1)
    if tracing.size()>1:
        draw_polyline(tracing,Style.SEA,1.5)
        draw_dashed_line(tracing[-1],tracing[0],Style.GOLD,1,3)
    if selected != room and not world.props.live(selected): selected = room
    if selected == room:
        var rect: Rect2 = world.get_global_transform_with_canvas()*world.regions[room]
        draw_rect(rect.grow(-1),Color(Style.SEA,0.6),false,1)
    else:
        var poly: PackedVector2Array = world.props.polygon(selected)
        draw_polyline(poly,Style.SEA,1)
        for i in 4: draw_rect(Rect2(poly[i]-Vector2.ONE*2,Vector2.ONE*4),Style.GOLD)
    draw_set_transform(_corner())
    Style.panel(self,Rect2(0,0,WIDTH,344))
    buttons.clear()
    if _has_knight():
        if avatar.active:
            _button("issue","记录",Rect2(10,6,39,20))
        else:
            _button("outline","轮廓",Rect2(10,6,39,20),show_pieces)
        _button("avatar","角色",Rect2(52,6,53,20),avatar.active)
    else:
        _text("PCG",Vector2(11,20),38,Style.GOLD,13,HORIZONTAL_ALIGNMENT_LEFT)
        _button("outline","轮廓",Rect2(52,6,53,20),show_pieces)
    _button("dock","换边",Rect2(108,6,38,20))
    _button("room","场景",Rect2(149,6,38,20),selected==room and not avatar.active)
    _button("close","×",Rect2(190,6,26,20))
    if avatar.active:
        avatar.draw(self)
        return
    _button("prev","‹",Rect2(10,32,20,21))
    _button("next","›",Rect2(196,32,20,21))
    var label := Recipe.title(room) if selected==room else str(world.props.entries[selected].label)
    if selected.begins_with("#") and world.edits.has(selected): label += " · 固定"
    _text(label,Vector2(32,47),162,Style.PAPER,13)
    var values: Dictionary = world.values(selected)
    for i in _fields().size():
        var row: Array = _fields()[i]
        var y := 60+i*22
        var active: bool = Rect2(8,y,210,22).has_point(hover-_corner()) or drag==row[0]
        if active: draw_rect(Rect2(8,y,210,21),Color("#284150"))
        var value := int(values[row[0]])
        var text := str(value)
        if row[0]=="color": text = COLORS[value]
        if row[0]=="kind": text = Recipe.MOTIFS[value]
        _text(row[1],Vector2(12,y+15),75,Style.STEEL,12,HORIZONTAL_ALIGNMENT_LEFT)
        _text("−",Vector2(82,y+15),26,Style.GOLD,14)
        _text(text,Vector2(108,y+15),86,Style.SEA if active else Style.PAPER)
        _text("+",Vector2(194,y+15),22,Style.GOLD,14)
        var fraction := inverse_lerp(row[2],row[3],value)
        draw_rect(Rect2(110,y+19,82,1),Color("#344556"))
        draw_rect(Rect2(110,y+19,82*fraction,1),Style.SEA if active else Style.BRASS)
    _button("seed","换种子",Rect2(10,263,57,23))
    var remove := selected.begins_with("~") or (selected.begins_with("#") and int(selected.get_slice("/",1))>=Recipe.LIMIT)
    _button("reset","删除当前" if remove else "重置当前",Rect2(70,263,65,23))
    _button("undo","撤销",Rect2(138,263,38,23))
    _button("redo","重做",Rect2(179,263,37,23))
    var dirty: bool = world.saved != world.edits
    _button("save","保存改版" + (" *" if dirty else ""),Rect2(10,292,73,23),true)
    _button("versions","版本·"+world.version_label(),Rect2(86,292,67,23))
    _button("issue","记问题",Rect2(156,292,60,23))
    _text(message if message else "F2 地形 · Alt 拆分 · Ctrl 放置 · Shift 调色",Vector2(6,333),214,Style.SEA,11)
