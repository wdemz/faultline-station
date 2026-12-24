extends RefCounted
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const TYPES := ["穿插","遮挡","光色","动作","碰撞","其他"]
var page := ""
var pending := ""
var busy := false
var pin := Vector2.ZERO
var target := ""
var category := 0
var detail := false
var note: LineEdit
var log := preload("res://scripts/pcg/IssueLog.gd").new()

func setup(panel) -> void:
    note = LineEdit.new()
    note.placeholder_text = "补充说明（选填）"
    note.max_length = 180
    note.add_theme_font_size_override("font_size",12)
    note.add_theme_color_override("font_color",Style.PAPER)
    note.size = Vector2(206,27)
    note.hide()
    panel.add_child(note)
    note.text_submitted.connect(func(_text): act(panel,"record"))

func open(panel, tab: String) -> void:
    panel._finish()
    panel.avatar.playing = false
    pin = panel.size * 0.5
    target = panel.selected
    category = 0
    if panel.avatar.active:
        target = panel.avatar.room_key
        pin = panel.avatar.sprite.get_global_transform_with_canvas().origin
        category = 3
    elif panel.world.props.live(target):
        pin = panel.world.props.entries[target].node.get_global_transform_with_canvas().origin
    log.refresh(panel.world.path)
    change(panel,tab)

func change(panel, tab: String) -> void:
    page = tab
    detail = false
    pending = ""
    panel.message = ""
    note.visible = page == "issue"
    note.position = panel._corner()+Vector2(10,169)
    panel.buttons.clear()
    panel.queue_redraw()

func input(panel, event: InputEvent, key: Key) -> void:
    if busy:
        panel.get_viewport().set_input_as_handled()
        return
    if note.visible:
        if event is InputEventMouse and note.get_rect().has_point(event.position): return
        if event is InputEventKey and note.has_focus() and key not in [KEY_ESCAPE,KEY_F3,KEY_TAB]: return
    panel.get_viewport().set_input_as_handled()
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        note.release_focus()
        var offset: Vector2 = event.position-panel._corner()
        if Rect2(0,0,panel.WIDTH,344).has_point(offset):
            for id in panel.buttons:
                if panel.buttons[id].has_point(offset):
                    act(panel,id)
                    break
        elif page == "issue":
            pin = event.position
            var hits: Array = panel.world.props.hits(pin)
            target = hits[0] if not hits.is_empty() else panel.world.room_at(pin)
    elif key != KEY_NONE and not event.echo:
        match key:
            KEY_ESCAPE: change(panel,"")
            KEY_F3: panel._close()
            KEY_TAB: act(panel,"dock")
            KEY_LEFT: if page == "history": act(panel,"older")
            KEY_RIGHT: if page == "history": act(panel,"newer")
            KEY_ENTER,KEY_KP_ENTER: if page == "issue": act(panel,"record")
    panel.queue_redraw()

func act(panel, id: String) -> void:
    if busy: return
    var world = panel.world
    var error := OK
    panel.message = ""
    var confirmed := pending == id
    pending = ""
    match id:
        "back": change(panel,"")
        "dock":
            panel.dock_left = not panel.dock_left
            note.position = panel._corner()+Vector2(10,169)
        "issue","history","versions":
            change(panel,id)
        "initial","revision":
            if not world.versions.has(id):
                panel.message = "尚无改版，请先保存"
            elif world.edits != world.saved and not confirmed:
                pending = id
                panel.message = "再点一次将放弃未保存的修改"
            else:
                error = world.switch_version(id,confirmed)
                if error == OK:
                    if panel.avatar.active: panel.avatar.sync()
                    panel.message = "已切至" + world.version_label()
        "save_initial","save_revision":
            var slot := id.trim_prefix("save_")
            if world.versions.has(slot) and world.versions[slot] != world.edits and not confirmed:
                pending = id
                panel.message = "再点一次确认覆盖" + ("初版" if slot == "initial" else "改版")
            else:
                error = world.save_edits(slot)
                if error == OK: panel.message = "已保存" + world.version_label()
        "record":
            busy = true
            note.release_focus()
            panel.message = "正在保存…"
            panel.queue_redraw()
            error = await log.record(panel,pin,target,TYPES[category],note.text.strip_edges())
            busy = false
            if error == OK:
                note.clear()
                log.refresh(world.path)
                change(panel,"history")
                panel.message = "已保存现场记录"
        "older","newer":
            detail = false
            log.select(log.index + (1 if id == "older" else -1))
        "detail": detail = not detail
        "resolve": error = log.resolve()
        "folder":
            error = DirAccess.make_dir_recursive_absolute(log.directory)
            if error == OK: error = OS.shell_open(ProjectSettings.globalize_path(log.directory))
        "focus":
            var entry := log.current
            var room := str(entry.get("room",""))
            if world.regions.has(room):
                if panel.avatar.active: panel.avatar.close(panel)
                panel.room = room
                var key := str(entry.get("selected",""))
                panel.selected = key if world.props.live(key) else room
                change(panel,"")
                panel.message = "已选中 · " + panel.Recipe.title(room)
        _:
            if id.begins_with("type"): category = int(id.trim_prefix("type"))
    if error != OK: panel.message = "操作失败 · " + error_string(error)
    panel.queue_redraw()

func draw(panel) -> void:
    if page == "issue":
        panel.draw_circle(pin,8,Color(Style.INK,0.75))
        panel.draw_arc(pin,7,0,TAU,32,Style.GOLD,1.5)
        Style.gem(panel,pin,3,Style.SEA)
    panel.draw_set_transform(panel._corner())
    Style.panel(panel,Rect2(0,0,panel.WIDTH,344))
    panel.buttons.clear()
    panel._button("back","返回",Rect2(10,7,40,21))
    panel._button("issue","记问题",Rect2(54,7,56,21),page=="issue")
    panel._button("history","记录",Rect2(114,7,49,21),page=="history")
    panel._button("dock","换边",Rect2(167,7,49,21))
    match page:
        "versions": _versions(panel)
        "issue": _issue(panel)
        "history": _history(panel)
    panel._text(panel.message if panel.message else "Esc 返回   ·   Tab 换边   ·   F3 继续",Vector2(6,333),214,Style.SEA,11)

func _versions(panel) -> void:
    var world = panel.world
    var dirty: bool = world.edits != world.saved
    panel._text("场景版本  ·  "+world.version_label()+(" *" if dirty else ""),Vector2(10,57),206,Style.GOLD,15)
    panel._text("切换会立即应用到本关所有房间",Vector2(10,79),206,Style.STEEL,11)
    for i in 2:
        var slot := "initial" if i == 0 else "revision"
        var label := "初版" if i == 0 else "改版"
        var y := 94+i*85
        var summary := "%d 项调整" % world.versions[slot].size() if world.versions.has(slot) else "尚未保存"
        panel._text(label+"    ·    "+summary,Vector2(11,y+14),204,Style.PAPER,13,HORIZONTAL_ALIGNMENT_LEFT)
        panel._button(slot,"放弃并切换" if pending==slot else "切至"+label,Rect2(10,y+25,101,28),world.active_version==slot)
        panel._button("save_"+slot,"确认覆盖" if pending=="save_"+slot else "存为"+label,Rect2(115,y+25,101,28))
    panel._text("Ctrl + S 始终保存为改版",Vector2(10,271),206,Style.STEEL,12)
    panel._text("两版共用问题记录，切换后清空撤销",Vector2(10,293),206,Style.STEEL,11)

func _issue(panel) -> void:
    var world = panel.world
    var at: Vector2 = world.get_global_transform_with_canvas().affine_inverse()*pin
    var label: String = panel.Recipe.title(world.room_at(pin))
    panel._text(label+"   ·   "+world.version_label(),Vector2(10,53),206,Style.GOLD,14)
    panel._text("点击现场标记位置   (%d, %d)" % [at.x,at.y],Vector2(10,75),206,Style.STEEL,11)
    for i in TYPES.size():
        panel._button("type"+str(i),TYPES[i],Rect2(10+i%3*70,87+floori(i/3.0)*28,66,24),category==i)
    var subject := "场景"
    if world.props.live(target): subject = world.props.entries[target].label
    if panel.avatar.active: subject = str(panel.avatar.clips[panel.avatar.index])+" · F"+str(panel.avatar.frame)+(".5" if panel.avatar.half else "")
    panel._text(subject,Vector2(10,160),206,Style.PAPER)
    panel._text("自动附上截图、坐标和当前配置",Vector2(10,223),206,Style.STEEL,12)
    panel._button("record","保存现场  ·  Enter",Rect2(10,238,206,30),true)
    panel._button("history","查看本关记录  ·  %d" % log.files.size(),Rect2(10,276,206,25))

func _history(panel) -> void:
    var item := log.current
    panel._button("folder","打开记录文件夹",Rect2(10,290,206,24))
    if log.files.is_empty():
        panel._text("本关还没有记录",Vector2(10,145),206,Style.STEEL,13)
        panel._button("issue","记录当前画面",Rect2(38,164,150,28),true)
        return
    panel._button("older","‹",Rect2(10,37,26,22))
    panel._button("newer","›",Rect2(190,37,26,22))
    panel._text("%d / %d   ·   %s" % [log.index+1,log.files.size(),str(item.get("created","")).substr(5,11)],Vector2(36,52),154,Style.GOLD)
    if item.is_empty():
        panel._text("无法读取这条记录",Vector2(10,136),206,Style.STEEL)
        return
    var box := Rect2(10,65,206,116)
    panel.buttons.detail = Rect2(10,65,206,190)
    if log.thumbnail and not detail:
        panel.draw_texture_rect(log.thumbnail,box,false)
        var p: Variant = item.get("screen")
        var size: Variant = item.get("viewport")
        if p is Array and p.size()==2 and size is Array and size.size()==2 and size[0] and size[1]:
            var mark := box.position+box.size*Vector2(float(p[0])/size[0],float(p[1])/size[1])
            panel.draw_circle(mark,5,Style.INK)
            Style.gem(panel,mark,4,Style.GOLD)
    var version := "初版" if item.get("active") == "initial" else "改版"
    panel._text("%s · %s · %s%s" % [item.get("title",""),item.get("category",""),version," *" if item.get("dirty") else ""],Vector2(10,77 if detail else 198),206,Style.GOLD)
    var text := str(item.get("note",""))
    panel.draw_multiline_string(panel.get_theme_default_font(),Vector2(10,97 if detail else 218),text if text else "未填写说明",HORIZONTAL_ALIGNMENT_LEFT,206,11,10 if detail else 2,Style.PAPER)
    panel._text("点击返回截图" if detail else "点击查看完整备注",Vector2(10,251),206,Style.STEEL,10)
    panel._button("focus","选中对象",Rect2(10,259,101,24))
    panel._button("resolve","已处理 · 重开" if item.get("resolved") else "标为已处理",Rect2(115,259,101,24),not item.get("resolved"))
