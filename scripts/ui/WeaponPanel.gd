extends Control
## 行记的武器页，复用游戏预制部件和实际战斗参数。所有位置使用 640×360 视口坐标。
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const Generator = preload("res://scripts/weapon/WeaponGenerator.gd")
const Weapon = preload("res://scripts/weapon/WeaponData.gd")
const Inventory = preload("res://scripts/weapon/WeaponInventory.gd")
const EFFECTS = preload("res://scripts/weapon/ElementFX.gd")
const Chests = preload("res://scripts/weapon/WeaponChests.gd")
const Moves = preload("res://scripts/weapon/WeaponMoves.gd")
const Player = preload("res://scripts/player/PlayerController.gd")
const INK := Color("#0c1525")
const RULE := Color("#394756")
const MUTED := Color("#a9bacb")
const GOLD := Color("#ffda94")
const PAPER := Color("#fff3db")
const UP := Color("#7bf1c4")
const DOWN := Color("#ff947e")
const COLORS := [Color("#dce3ea"), Color("#8ee5ad"), Color("#81caff"), Color("#d2a1ff"), Color("#ffb659")]
const LABELS := ["攻击力", "攻速", "暴击率", "射程"]
const STATS := ["attack", "attack_speed", "crit_rate"]
const DESCRIPTIONS := ["横斩、上挑与突刺", "高举下劈与横扫", "拉弦射箭，箭矢会下坠", "聚能发射直线魔法弹", "低身突刺与反手切"]
const BUTTON := Rect2(467, 314, 137, 26)
const Work = Inventory.Work
const TOOLS := preload("res://assets/weapons/forge.svg")
const ACTIONS := ["", "U  强化", "R  重铸", "X  分解"]
const TITLES := ["", "武器强化", "词条重铸", "武器分解"]
const TINTS := [UP, GOLD, Color("#d5b0ff"), DOWN]
const CONFIRM := Rect2(421, 266, 170, 27)
var work: Work = Work.NONE
var slot := 0
var pointer := Vector2(-1, -1)
var preview: Weapon
const ROWS := 5
var bag: Inventory
var actor: Player
var selected := 0
var first := 0
var feedback := ""
var icons := Node2D.new()


func _ready() -> void:
    mouse_filter = MOUSE_FILTER_IGNORE
    texture_filter = TEXTURE_FILTER_NEAREST
    size = Vector2(640,360)
    add_child(icons)
    hide()


func _icon(weapon: Weapon, at: Vector2, zoom: float) -> void:
    var sprite := Generator.build_sprite(weapon)
    if sprite:
        icons.add_child(sprite)
        sprite.position = at
        sprite.scale = Vector2.ONE * zoom


func refresh(index: int, message: String) -> void:
    selected = index
    feedback = message
    first = clampi(first, maxi(0, selected - ROWS + 1), mini(selected, maxi(0, bag.weapons.size() - ROWS)))
    for child in icons.get_children():
        child.free()
    for i in range(first, mini(first + ROWS, bag.weapons.size())):
        _icon(bag.weapons[i], Vector2(54, _box(i).position.y + 20), 1.0)
    var target := bag.weapons[selected]
    preview = Inventory.upgrade_preview(target) if work == Work.UPGRADE else null
    _icon(bag.current() if work == Work.NONE else target, Vector2(244,119), 1.5)
    if work == Work.NONE and selected != bag.equipped:
        _icon(bag.weapons[selected], Vector2(446,119), 1.5)
    queue_redraw()


func _box(i: int) -> Rect2:
    return Rect2(36, 101 + 41 * (i - first), 157, 39)


func row_at(at: Vector2) -> int:
    for i in range(first, mini(first + ROWS, bag.weapons.size())):
        if _box(i).has_point(at):
            return i
    return -1


func tool_box(i: int) -> Rect2:
    return Rect2(139 + (i-1)*109, 314, 103, 26)


func affix_box(i: int) -> Rect2:
    return Rect2(211, 238 + 16*i, 186, 16)


func change_slot(direction: int) -> void:
    var count := bag.weapons[selected].affixes.size()
    slot = posmod(slot + 1 + direction, count + 1) - 1
    queue_redraw()


func _element_icon(w: Weapon, x: int, y: int) -> void:
    draw_texture_rect_region(EFFECTS.ICONS,Rect2(x,y,16,16),Rect2(16*w.element,0,16,16))


func _text(x: int, y: int, copy: String, color := PAPER, px := 12, width := -1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
    draw_string(get_theme_default_font(), Vector2(x,y), copy, align, width, px, color)


func _line(x: int, y: int, width: int, color := RULE) -> void:
    draw_rect(Rect2(x, y, width, 1), color)


func _draw() -> void:
    if not visible or bag == null:
        return
    _text(37,94,"武器背包",GOLD,13)
    _text(99,94,"%02d / %02d" % [selected+1, bag.weapons.size()], MUTED,12,90,HORIZONTAL_ALIGNMENT_RIGHT)
    for i in range(first, mini(first + ROWS, bag.weapons.size())):
        var w := bag.weapons[i]
        var rect := _box(i)
        var y := int(rect.position.y)
        var accent: Color = COLORS[w.rarity-1]
        draw_rect(rect, Color("#334653") if i == selected else Color("#111c2b"))
        draw_rect(Rect2(38,y+2,33,35), Color(accent, 0.10))
        draw_rect(Rect2(36,y,2,39),accent)
        if i == selected:
            draw_rect(rect,GOLD,false,1)
            draw_rect(Rect2(189,y+16,4,7),GOLD)
        _text(76,y+16,w.display_name(),accent,13)
        _text(76,y+32,Chests.location(bag.sources[i]),MUTED,11)
        _element_icon(w,168,y+19)
        if i == bag.equipped:
            _text(140,y+16,"装备中",UP,11)
    if bag.weapons.size() > ROWS:
        draw_rect(Rect2(197,101,2,203),RULE)
        var step := 203.0 / bag.weapons.size()
        draw_rect(Rect2(197,101+floorf(first * step),2,floorf(ROWS*step)),GOLD)
    _card(206, bag.equipped if work == Work.NONE else selected, false)
    if work != Work.NONE:
        _forge()
    elif selected == bag.equipped:
        _details()
    else:
        _card(408, selected, true)
    _line(36,308,568,Style.BRASS)
    _tool_icon(0, Vector2(36,319))
    _text(56,332,"锻晶  %d" % bag.crystals,UP,13)
    for i in range(1, 4):
        var box := tool_box(i)
        var tint: Color = TINTS[i]
        var focused := box.has_point(pointer) or work == i
        draw_rect(box,Color(tint,0.20 if focused else 0.06))
        draw_rect(box,tint if focused else RULE,false,1)
        _tool_icon(i, box.position + Vector2(10,5))
        _text(int(box.position.x)+36,332,ACTIONS[i],tint,13)
    var back := work != Work.NONE
    var active := selected != bag.equipped and not back
    var color := PAPER if BUTTON.has_point(pointer) else GOLD
    draw_rect(BUTTON, color if active else Color("#203540"))
    draw_rect(BUTTON,GOLD if active else RULE,false,1)
    var caption := "Esc   返回背包" if back else ("E   装备这把武器" if active else "已装备")
    Style.caption(self,caption,535,332,13,INK if active else UP)


func _tool_icon(i: int, at: Vector2, size := 16) -> void:
    draw_texture_rect_region(TOOLS,Rect2(at,Vector2.ONE*size),Rect2(i*16,0,16,16))


func _reach(w: Weapon) -> int:
    return roundi(actor.weapon_reach(w.base_type))


func _format(value: float, i: int) -> String:
    if i == 2: return "%.2f%%" % (100.0 * value)
    if i == 3: return str(int(value))
    if absf(value) < 0.005 and not is_zero_approx(value): return "%.4f" % value
    return "%.2f" % value


func _card(x: int, index: int, compare: bool) -> void:
    var weapon := bag.weapons[index]
    var accent: Color = COLORS[weapon.rarity - 1]
    var stats := weapon.get_final_stats()
    var current := bag.current().get_final_stats()
    draw_rect(Rect2(x,81,196,222),INK)
    draw_rect(Rect2(x,81,196,65),Color(accent,0.09))
    _line(x,81,196,accent)
    draw_rect(Rect2(x+9,88,57,54),Color("#101a29"))
    draw_rect(Rect2(x+9,88,57,54),Color(accent,0.45),false,1)
    var candidate := index != bag.equipped
    _text(x+74,99,"选中武器" if candidate else "当前装备",GOLD if candidate else UP,11)
    _text(x+74,122,weapon.display_name(),PAPER,17)
    _text(x+74,139,weapon.get_rarity_name(),accent,12)
    for n in 5:
        var at := Vector2(x+112+12*n,134)
        Style.gem(self,at,4,accent if n<weapon.rarity else RULE,1.35)
    for i in 4:
        var y := 162+i*17
        var value: float = stats[STATS[i]] if i<3 else _reach(weapon)
        var reference: float = current[STATS[i]] if i<3 else _reach(bag.current())
        var label: String = LABELS[i] if i != 3 else ("射程" if Moves.ranged(weapon.base_type) else "触及")
        _text(x+10,y,label,MUTED)
        _text(x+52,y,_format(value,i),PAPER,12,61,HORIZONTAL_ALIGNMENT_RIGHT)
        if compare:
            var change := snappedf(value - reference, 0.0001)
            var delta := ("+" if change > 0 else "") + _format(change,i)
            if is_zero_approx(change): delta = "—"
            _text(x+114,y,delta,UP if change > 0 else (DOWN if change < 0 else MUTED),11,72,HORIZONTAL_ALIGNMENT_RIGHT)
    _line(x+9,220,178)
    var tint: Color = Weapon.COLORS[weapon.element]
    if work == Work.REROLL:
        draw_rect(affix_box(slot),Color("#433256"))
        draw_rect(Rect2(211,affix_box(slot).position.y,2,16),TINTS[Work.REROLL])
    _element_icon(weapon,x+9,222)
    _text(x+29,235,Weapon.ELEMENT_NAMES[weapon.element],tint)
    _text(x+69,235,weapon.effect_text(),tint,11,117,HORIZONTAL_ALIGNMENT_RIGHT)
    if weapon.affixes.is_empty():
        _text(x+10,258,"无数值词条",MUTED)
    for i in weapon.affixes.size():
        var affix := weapon.affixes[i]
        var stat := STATS.find(affix.stat_key)
        var y := 250+16*i
        Style.gem(self,Vector2(x+13,y-4),3,accent)
        _text(x+22,y,affix.name_cn,accent)
        _text(x+60,y,LABELS[stat]+"  +"+_format(affix.value,stat),PAPER,11,126,HORIZONTAL_ALIGNMENT_RIGHT)


func _forge() -> void:
    var w := bag.weapons[selected]
    var tint: Color = TINTS[work]
    var reason := bag.blocked(selected, work, slot)
    draw_rect(Rect2(408,81,196,222),INK)
    _line(408,81,196,tint)
    Style.fade(self, Rect2(408,82,196,48), Color(tint,0.18), Color(tint,0.0))
    _tool_icon(work, Vector2(421,90), 32)
    _text(465,111,TITLES[work],tint,16)
    _line(421,130,170)
    var change := 0
    match work:
        Work.UPGRADE:
            var cap := Weapon.UPGRADE_COSTS.size()
            _text(421,151,"强化等级",MUTED)
            for i in cap:
                var rect := Rect2(485+21*i,142,17,8)
                draw_rect(rect,GOLD if i < w.enhancement else RULE)
                if i == w.enhancement:
                    draw_rect(rect,GOLD,false,1)
            if preview:
                change = -Weapon.UPGRADE_COSTS[w.enhancement]
                var current := w.get_final_stats()
                var future := preview.get_final_stats()
                _text(421,169,"攻击力",MUTED)
                _text(468,169,"%.2f → %.2f" % [current.attack, future.attack],UP,12,123,HORIZONTAL_ALIGNMENT_RIGHT)
                _text(421,187,"普攻伤害",MUTED)
                _text(482,187,"%d → %d" % [actor.normal_attack(w).damage,actor.normal_attack(preview).damage],
                    UP,13,109,HORIZONTAL_ALIGNMENT_RIGHT)
                _text(421,205,"强化后",MUTED)
                _text(467,205,preview.effect_text(),Weapon.COLORS[w.element],12,124,HORIZONTAL_ALIGNMENT_RIGHT)
            else:
                _text(421,185,"已达到强化上限  +%d" % cap,GOLD,13)
        Work.REROLL:
            change = -Inventory.REROLL_COST
            if slot == Inventory.ELEMENT_SLOT:
                _element_icon(w,421,139)
                _text(443,152,"替换元素   ·   "+Weapon.ELEMENT_NAMES[w.element],Weapon.COLORS[w.element],13)
                _text(421,177,"随机获得另一种元素效果",PAPER)
                _text(421,199,"保留强化等级和全部数值词条",MUTED,11)
            else:
                var a := w.affixes[slot]
                var stat := STATS.find(a.stat_key)
                _text(421,151,"替换第 %d 条   ·   %s" % [slot+1, a.name_cn],tint,13)
                _text(421,176,LABELS[stat]+"  +"+_format(a.value,stat),PAPER,13)
                _text(421,199,"只替换此条，属性可能降低",MUTED,12)
        Work.SALVAGE:
            change = Inventory.salvage_yield(w)
            _text(421,152,Chests.location(bag.sources[selected])+"   ·   "+w.get_rarity_name(),PAPER,13)
            _text(421,177,"分解将永久移除该武器。",DOWN)
            _text(421,199,"返还一半强化投入，向下取整" if w.enhancement else "稀有度越高，获得的锻晶越多",MUTED,11)
    _line(421,212,170)
    if change != 0:
        _tool_icon(0,Vector2(420,224))
        _text(441,237,("获得" if change > 0 else "消耗")+"锻晶",MUTED)
        _text(496,237,"%+d" % change,UP if change > 0 else GOLD,13)
        _text(421,255,"持有 %d    →    %d" % [bag.crystals,bag.crystals+change] if bag.crystals+change >= 0
            else "还差 %d 枚锻晶" % -(bag.crystals+change), MUTED,11)
    var enabled := reason.is_empty()
    draw_rect(CONFIRM,(PAPER if CONFIRM.has_point(pointer) else tint) if enabled else Color("#233144"))
    var caption: String = "E   确认" + TITLES[work].right(2) if enabled else reason
    Style.caption(self,caption,506,284,13,INK if enabled else MUTED)


func _details() -> void:
    var w := bag.current()
    var attack := actor.normal_attack(w)
    draw_rect(Rect2(408,81,196,222),INK)
    _line(408,81,196,Style.BRASS)
    _text(421,106,"实战表现",GOLD,15)
    _text(421,130,DESCRIPTIONS[w.base_type],PAPER)
    _line(421,142,170)
    for i in 3:
        var y := 164+23*i
        _text(421,y,["普攻伤害","暴击伤害","单次用时"][i],MUTED)
        _text(499,y,[str(attack.damage),str(attack.critical),"%.2f 秒" % attack.duration][i],PAPER,13,90,HORIZONTAL_ALIGNMENT_RIGHT)
    _line(421,221,170)
    _element_icon(w,421,230)
    _text(443,244,w.effect_text(),Weapon.COLORS[w.element],13)
    _text(421,265,w.effect_detail(),PAPER,11)
    _text(421,288,"R  重铸时可选择元素栏",MUTED,11)
