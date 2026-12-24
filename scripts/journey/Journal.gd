extends Control
const RelicArt = preload("res://scripts/journey/RelicArt.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
## Modal field journal. Simulation, cooldowns and ritual clocks pause together.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const GOLD := Color("#f5cf8e")
const WHITE := Color("#efe7d6")
const MUTED := Color("#a4b2c3")
const MINT := Color("#95ded3")
const TABS := ["背包与合成", "职业与仪式", "圣器回响", "黎明罗盘", "六陆遗闻", "武器背包"]
const WEAPONS := 5
const Work = preload("res://scripts/weapon/WeaponInventory.gd").Work
var weapon_panel := preload("res://scripts/ui/WeaponPanel.gd").new()
const Atlas = preload("res://scripts/journey/Continents.gd")
const TAB_WIDTH := 94
var show_notes := false
const GOODS := ["ore","wood","herb","tonic"]
var journey
var book
var page := 0
var row := 0
var feedback := ""
var font: Font
var lines: Array = []
var boxes: Array[Rect2] = []

func _ready() -> void:
    process_mode = PROCESS_MODE_ALWAYS
    set_anchors_and_offsets_preset(PRESET_CENTER)
    size = Vector2(640,360)
    position = (get_viewport_rect().size - size) / 2
    grow_horizontal = GROW_DIRECTION_BOTH
    grow_vertical = GROW_DIRECTION_BOTH
    font = get_theme_default_font()
    book = journey.book
    weapon_panel.bag = book.armory
    weapon_panel.actor = journey.actor
    add_child(weapon_panel)
    hide()

func open(index: int, selection := -1, message := "") -> void:
    if get_tree().paused or journey.level.transferring or journey.level.finished or journey.actor.health <= 0:
        return
    get_tree().paused = true
    show()
    _page(index, selection, message)

func close() -> void:
    hide()
    get_tree().paused = false

func _page(index: int, selection := -1, message := "") -> void:
    Soundscape.cue("accept",-18)
    page = posmod(index,TABS.size())
    weapon_panel.work = Work.NONE
    weapon_panel.slot = 0
    row = 0
    if page == WEAPONS:
        row = selection if selection >= 0 else book.armory.equipped
    show_notes = false
    feedback = message
    _rebuild()

func _rebuild() -> void:
    lines.clear()
    boxes.clear()
    weapon_panel.visible = page == WEAPONS
    if page == WEAPONS:
        lines.assign(book.armory.sources)
        weapon_panel.refresh(row, feedback)
        queue_redraw()
        return
    match page:
        0:
            lines = ["饮用" + book.items.tonic.name]
            for index in 3:
                var product: String = book.craft_info(index).product
                lines.append(("调制" if index == book.TONIC else "合成") + book.items[product].name)
            for key in GOODS:
                lines.append("交易   " + book.items[key].name)
        1:
            lines = ["休息至夜晚", "法师仪式   ·   8 秒", "游侠仪式   ·   8 秒", "太阳神仪式   ·   12 秒"]
            for id in book.roles:
                lines.append(("已装备    " if id == book.role else "切换至    ") + book.CLASSES[id])
        2:
            for key in book.RECORDS:
                lines.append(key+"   "+Layout.NAMES[key]+("   ◆" if key in book.records else "   ◇"))
        3:
            for key in book.WAYPOINTS:
                var label: String = book.WAYPOINTS[key]
                if key == "abyss" and journey.level.cellar_waypoint_active():
                    label += " · 地窖"
                lines.append(label + ("   ◆" if key in book.visited else "   · 未到达"))
            if book.gallery_open(): lines.append("白石医室  ·  高廊   ◆")
        4:
            for i in 6:
                lines.append(Atlas.NAMES[i] + ("    ◆" if i in book.leaves else "    ◇"))
            if book.concord: lines.append("桥上的回信    ◆")
    for i in lines.size():
        var step := 18 if lines.size() > 8 else 27
        boxes.append(Rect2(37,84 + i*step,180,step-1))
    queue_redraw()

func _input(event: InputEvent) -> void:
    if journey.bench.visible:
        return
    if visible and event is InputEventMouse and (event is InputEventMouseButton or event is InputEventMouseMotion):
        get_viewport().set_input_as_handled()
        var at: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
        var click: bool = event is InputEventMouseButton and event.pressed
        if click and event.button_index == MOUSE_BUTTON_LEFT and at.y > 45 and at.y < 78 and at.x >= 36 and at.x < 36+TAB_WIDTH*TABS.size():
            _page(int((at.x-36)/TAB_WIDTH))
            return
        if page == WEAPONS:
            weapon_panel.pointer = at
            weapon_panel.queue_redraw()
            if click:
                _weapon_click(at, event.button_index)
            return
        if click and page==4 and Rect2(235,80,365,224).has_point(at):
            _act(false)
        for i in boxes.size():
            if boxes[i].has_point(at):
                _select(i)
                if click and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
                    _act(event.button_index == MOUSE_BUTTON_RIGHT)
                break
        return
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    var key: Key = event.physical_keycode
    if not visible:
        if get_tree().paused or key not in [KEY_TAB, KEY_B, KEY_Y, KEY_O]:
            return
        get_viewport().set_input_as_handled()
        open(WEAPONS if key == KEY_O else (3 if key == KEY_Y else page))
    else:
        get_viewport().set_input_as_handled()
        if page == WEAPONS and _forge_key(key):
            return
        match key:
            KEY_TAB, KEY_ESCAPE, KEY_B: close()
            KEY_O:
                if page == WEAPONS: close()
                else: _page(WEAPONS)
            KEY_Y:
                if page == 3: close()
                else: _page(3)
            KEY_LEFT, KEY_A: _page(page - 1)
            KEY_RIGHT, KEY_D: _page(page + 1)
            KEY_UP, KEY_W: _select(posmod(row - 1,lines.size()))
            KEY_DOWN, KEY_S: _select(posmod(row + 1,lines.size()))
            KEY_ENTER, KEY_KP_ENTER, KEY_E: _act(false)
            KEY_X: _act(true)

func _work(mode: Work) -> void:
    weapon_panel.work = mode
    weapon_panel.slot = 0
    if mode == Work.REROLL and book.armory.weapons[row].affixes.is_empty():
        weapon_panel.slot = weapon_panel.Inventory.ELEMENT_SLOT
    feedback = ""
    _rebuild()


func _confirm_work() -> void:
    var panel := weapon_panel
    if not book.armory.blocked(row, panel.work, panel.slot).is_empty():
        return
    var size_before: int = book.armory.weapons.size()
    feedback = journey.forge_weapon(row, panel.work, panel.slot)
    if book.armory.weapons.size() < size_before:
        row = book.armory.equipped
    panel.work = Work.NONE
    panel.slot = 0
    _rebuild()


func _forge_key(key: Key) -> bool:
    match key:
        KEY_U: _work(Work.UPGRADE)
        KEY_R: _work(Work.REROLL)
        KEY_X: _work(Work.SALVAGE)
        _:
            if weapon_panel.work == Work.NONE:
                return false
            match key:
                KEY_ESCAPE: _work(Work.NONE)
                KEY_ENTER, KEY_KP_ENTER, KEY_E: _confirm_work()
                KEY_UP, KEY_W, KEY_DOWN, KEY_S:
                    if weapon_panel.work != Work.REROLL:
                        return false
                    weapon_panel.change_slot(-1 if key in [KEY_UP, KEY_W] else 1)
                _: return false
    return true


func _weapon_click(at: Vector2, button: MouseButton) -> void:
    var panel := weapon_panel
    if button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
        var direction := -1 if button == MOUSE_BUTTON_WHEEL_UP else 1
        if panel.work == Work.REROLL and at.x > 200:
            panel.change_slot(direction)
        else:
            _select(clampi(row + direction, 0, lines.size()-1))
        return
    if button != MOUSE_BUTTON_LEFT:
        return
    for action in [Work.UPGRADE, Work.REROLL, Work.SALVAGE]:
        if panel.tool_box(action).has_point(at):
            _work(action)
            return
    if panel.BUTTON.has_point(at):
        if panel.work == Work.NONE: _act(false)
        else: _work(Work.NONE)
    elif panel.work != Work.NONE and panel.CONFIRM.has_point(at):
        _confirm_work()
    elif panel.row_at(at) >= 0:
        _select(panel.row_at(at))
    elif panel.work == Work.REROLL:
        for i in range(panel.Inventory.ELEMENT_SLOT, book.armory.weapons[row].affixes.size()):
            if panel.affix_box(i).has_point(at):
                panel.slot = i
                panel.queue_redraw()
                return


func _select(i: int) -> void:
    if i != row:
        Soundscape.cue("tick",-21)
        row = i
        show_notes = false
        if page != WEAPONS or not feedback.contains("失败"):
            feedback = ""
        if page == WEAPONS:
            weapon_panel.work = Work.NONE
            weapon_panel.slot = 0
            weapon_panel.refresh(row, feedback)
        queue_redraw()

func _act(sell: bool) -> void:
    if sell and (page != 0 or row < 4):
        return
    match page:
        WEAPONS:
            if row == book.armory.equipped:
                return
            feedback = journey.equip_from_bag(row)
        0:
            if row == 0: feedback = journey.use_tonic()
            elif row <= 3:
                feedback = ""
                journey.bench.open_for_craft(row-1)
                return
            else: feedback = book.trade(GOODS[row-4], not sell)
        1:
            if row == 0:
                if journey.resting() and journey.rite < 0:
                    book.period = mini(41,book.period + (3 if book.period % 3 == 2 else 2 - book.period % 3))
                    feedback = book.time_text() + "  ·  最后之夜可重复举行仪式。"
                else:
                    feedback = "请在存档点或已唤醒的圣器旁休息。"
            elif row < 4:
                feedback = journey.start_rite(row-1)
            else:
                book.role = book.roles[row-4]
                journey.level._refresh_pause_abilities()
                feedback = "当前职业  ·  " + book.CLASSES[book.role]
        3:
            feedback = journey.travel(book.destinations()[row])
            if feedback.is_empty():
                return
        4:
            if row in book.leaves: show_notes = not show_notes
    _rebuild()

func _text(x: int, y: int, copy: String, color := WHITE, px := 13) -> void:
    draw_string(font,Vector2(x,y),copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw() -> void:
    draw_rect(Rect2(-500,-500,1640,1360),Color("#060915c5"))
    Style.panel(self,Rect2(20,9,600,342))
    Style.dial(self,Vector2(487,189),109,Color("#c99c631e"))
    _text(37,35,"旅 人 行 记",GOLD,17)
    if page == WEAPONS:
        var hint := "W / S  选择武器     A / D  翻页"
        if weapon_panel.work == Work.REROLL:
            hint = "W / S  或点击选择元素、数值词条"
        elif weapon_panel.work != Work.NONE:
            hint = "确认前可取消，锻造后自动保存"
        _text(155,34,feedback if feedback else hint,(Color("#ff947e") if feedback.contains("失败") else MINT) if feedback else MUTED,12)
        _text(530,34,"O  关闭背包",MUTED,12)
    else:
        for k in 12:
            var at := Vector2(151+k*13,29)
            Style.gem(self,at,4,Style.GOLD if k < book.records.size() else Style.BRASS,1.55)
            if k >= book.records.size(): Style.gem(self,at,2.8,Style.INK,1.5)
        _text(342,34,book.time_text()+"     银币 %d     Esc  关闭" % book.coins,MUTED,12)
    for i in TABS.size():
        var x := 36+i*TAB_WIDTH
        draw_rect(Rect2(x,46,TAB_WIDTH-1,28),Color("#0e1725"))
        if i == page:
            Style.select(self,Rect2(x,46,TAB_WIDTH-1,28))
        Style.caption(self,TABS[i],x+TAB_WIDTH/2,65,14,GOLD if page == i else MUTED)
    if page == WEAPONS:
        return
    for i in lines.size():
        if i == row:
            Style.fade(self,boxes[i],Color("#73503d"),Color("#75513700"))
            draw_rect(Rect2(boxes[i].position,Vector2(3,boxes[i].size.y)),GOLD)
        _text(49,int(boxes[i].position.y + boxes[i].size.y/2 + 5),lines[i],GOLD if i == row else MUTED,12)
        if page == 2:
            var key: String = book.RECORDS.keys()[i]
            RelicArt.icon(self,key,Vector2(204,boxes[i].get_center().y),MINT if key in book.records else Style.BRASS)
        if page == 4:
            Atlas.emblem(self,i,Vector2(194,boxes[i].get_center().y),Atlas.COLORS[i] if i<6 else GOLD)
    draw_line(Vector2(230,86), Vector2(230,299),Color("#35445b"))
    match page:
        0: _inventory()
        1: _profession()
        2: _record()
        3: _compass()
        4: _continent()
    draw_line(Vector2(36,308), Vector2(604,308),Color("#655742"))
    var action: String = [("E  饮用" if row == 0 else "E  打开合成台") if row<4 else "E  买入     X  卖出","E  确认","查阅圣器记录","E  传送",
        ("E  读原文" if show_notes else "E  读考据") if row in book.leaves else "N  在遗物旁查验"][page]
    _text(39,331,feedback if feedback else "A / D  翻页     W / S  选择     "+action+"     B  返回",MINT if feedback else MUTED,12)

func _inventory() -> void:
    var weight := 0.0
    for id in book.items:
        weight += book.bag[id] * book.items[id].weight
    _text(250,105,"随身行囊",GOLD,18)
    _text(490,105,"重量   %.1f" % weight,MUTED)
    var i := 0
    var columns := 2 if book.items.size() <= 8 else 3
    var compact: bool = book.items.size() > 12
    for id in book.items:
        var y := 128 + i/columns*20 if compact else 136 + i/columns*24
        _text(250 + i%columns*(360/columns),y,book.items[id].name + "  ×  " + str(book.bag[id]),WHITE,13)
        i += 1
    draw_line(Vector2(250,222),Vector2(580,222),Color("#35445b"))
    if row <= 3:
        var summary := "恢复两格生命，探索中可按 V 快速使用。"
        if row > 0:
            summary = book.craft_info(row-1).description
        _text(250,248,summary,MINT)
        var tip := "在金色回响旁按 F，可获得材料和银币。"
        if row > 0:
            tip = "按 E 进入合成台，自由搭配材料与数量。"
        elif journey.level.section == Layout.BELFRY:
            tip = "选「调制露水药剂」按 E 进入合成台。"
        _text(250,278,tip,MUTED,12)
    else:
        var price := int(book.items[GOODS[row-4]].base_value)
        _text(250,248,"行商   /   E  买入 %d 银币      X  售出 %d 银币" % [price,price/2],MINT)
        _text(250,278,"点击左侧交易行买入，右键出售一件。",MUTED,12)

func _profession() -> void:
    var rank: String = "太阳神" if book.divine else ("半神" if book.roles.size() == 3 else journey.level.get_current_profession().name)
    if rank == "骑士":
        rank = book.CLASSES[0]
    var title: String = rank if rank == book.CLASSES[book.role] else rank+"   /   "+book.CLASSES[book.role]
    _text(250,105,title,GOLD,18)
    var id: int = book.roles[row-4] if row >= 4 else book.role
    _text(250,131,"生命 %.1f / %d     耐力 %d     法力 %d" % [journey.actor.health,journey.actor.tuning.max_health,book.pool.stamina,book.pool.mana],MUTED,12)
    for i in 4:
        var cost: Vector2 = journey.COSTS[id][i]
        _text(250+i%2*176,160+i/2*25,"%s  %s  %d蓝 %d耐" % [["Q","R","T","G"][i],journey.SKILLS[id][i],cost.x,cost.y],WHITE,12)
    _text(250,216,"太阳神印记藏在冥域祭坛" if not book.divine else "H  太阳爆发  ·  冷却 5 秒",GOLD)
    _text(250,243,"在存档点或已唤醒的圣器旁休息，夜晚可举行仪式。",MUTED,12)
    _text(250,264,"三职业与太阳神印记齐备后，第 12 至 14 夜可成神。",MUTED,12)
    _text(250,287,"每次唤醒圣器推进一天。仪式中移动或受伤会打断。",MINT,12)

func _record() -> void:
    var id: String = book.RECORDS.keys()[row]
    var entry: Array = book.RECORDS[id]
    var owned: bool = id in book.records
    Style.dial(self,Vector2(549,119),32,Color(Style.BRASS,.63))
    RelicArt.icon(self,id,Vector2(549,119),MINT if owned else GOLD,3)
    _text(250,108,entry[0] if owned else "未唤醒的圣器",GOLD,18)
    _text(250,138,"观看者   /   " + entry[1],MINT)
    var copy: String = entry[2] if owned else "在"+Layout.NAMES[id]+"寻找金色光点，靠近后按 F。"
    if id == "12" and not owned:
        copy = "踩碎解剖剧场的地板，落入地窖后按 F。"
    draw_multiline_string(font,Vector2(250,172),copy,HORIZONTAL_ALIGNMENT_LEFT,334,14)
    _text(250,244,"圣器    %d / 12" % book.records.size(),GOLD)
    if id in book.ARTIFACTS:
        _text(250,271,book.ARTIFACTS[id]+"   ·   "+book.BOONS[id],MINT)
    elif id == "12":
        _text(250,271,"线索   /   裂石地板下方的地窖",MUTED)

func _compass() -> void:
    _text(250,108,"黎明罗盘",GOLD,18)
    var hint_travel := "E  返回已抵达的区域，可补寻遗落的圣器。"
    if book.destinations()[row] == "ward":
        hint_travel = "E  回到医室。向左几步可登上玫瑰高廊。"
    if book.destinations()[row] == "abyss" and "abyss" in book.visited:
        hint_travel = "E  直达地窖灯火旁，楼梯可返回剧场上层。" if journey.level.cellar_waypoint_active() else "E  返回剧场上层。点亮地窖灯火后可直达下层。"
    _text(250,136,hint_travel,MUTED,12)
    _text(250,164,"◆    黎明罗盘    /    开启化神桥",MINT)
    var i := 0
    for id in book.ARTIFACTS:
        var owned: bool = id in book.records
        _text(250,190+i*24,("◆    " if owned else "◇    ") + book.ARTIFACTS[id] + "    /    " + Layout.NAMES[id] + "    ·    " + book.BOONS[id],MINT if owned else MUTED,12)
        i += 1
    var hint := "集齐四件神器可听见终音，十二件圣器会唤醒桥心。"
    if book.unbound:
        hint = "第十三席已空。走向剑，听听桥下的声音。"
    elif book.records.size() == 12:
        hint = "十二圣器齐聚，在桥心按 F 挑战第十三席。"
    _text(250,279,hint,GOLD,12)

func _continent() -> void:
    var final := row == 6
    var found: bool = final or row in book.leaves
    var tint: Color = GOLD if final else Atlas.COLORS[row]
    _text(49,292,"遗物    %d / 6" % book.leaves.size(),GOLD,13)
    _text(250,107,"桥上的回信" if final else Atlas.NAMES[row],tint,19)
    _text(250,132,"小满的夜话" if final else (Atlas.ITEMS[row] + ("    /    行记批注" if show_notes else "")),MUTED,12)
    var p := Vector2(563,112)
    Style.dial(self,p,27,Color(tint,.55))
    draw_circle(p,18,Style.INK)
    Atlas.emblem(self,row,p,tint)
    var body: Array
    if final:
        body = ["小满  「一封给下一家人，一封给回不了家的兵。","你有没有发现？神龛里只留半截灯芯，龙也只守","一片土地。天神、魔神和龙，多半都留了一手。","可那封种子信，连最后一粒也写清了给谁。」","桥下漂来六盏灯。你在第七盏上写下自己的名字。"]
    elif found:
        body = Atlas.NOTES[row] if show_notes else Atlas.LETTERS[row]
    else:
        body = ["小满在地图边写下了一行字。", "「"+Atlas.HINTS[row]+"。」", "", "找到悬着这枚纹章的遗物，站稳后按 N。"]
    for i in body.size():
        var line: String = body[i]
        var px := 13 if font.get_string_size(line,0,-1,13).x < 349 else 12
        _text(249,158+i*21,line,WHITE,px)
    draw_line(Vector2(249,257),Vector2(594,257),Color("#455164"))
    var tail := "六件遗物集齐后，去化神桥外的灯台。"
    if row == 0 and found:
        tail = "P  留灯  ·  30 法力回复一格生命  ·  " + ("可用" if book.prayer_wait<=0 else "%d 秒" % ceili(book.prayer_wait))
        _text(250,296,"教堂侧门已开，罗盘可直达白石医室。",GOLD,11)
    elif row == 1 and found: tail = "断缰已离开沃恩科，无法借用九级龙的力量。"
    elif book.concord: tail = "六陆遗闻已汇齐。三扇门仍由你选择。"
    _text(250,279,tail,MINT,12)

