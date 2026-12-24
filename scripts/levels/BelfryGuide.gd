extends Node2D
## Resolve from the current foothold each frame. A missed swing, shortcut or
## loaded save can enter any lesson without requiring earlier triggers.
const Sparring := preload("res://scripts/levels/BelfrySparring.gd")
const Lights := preload("res://scripts/levels/BelfryLights.gd")
const Style := preload("res://scripts/ui/BelfryStyle.gd")
var shoal := preload("res://scripts/levels/BelfryShoal.gd").new()
const HERBS := ["belfry_dusk_herb", "belfry_dawn_herb"]
const GOLD := Color("#ffdb94")
const SEA := Color("#99f6f1")
const INK := Color("#111829f2")

var level
var player
var spar: Sparring
var lights := Lights.new()
var shelves: Array[Vector2] = []
var overlay := Control.new()
var saved_left := 0.0
var hint: Array = []
var goal := ""
var target := Vector2.ZERO
var show_leap := false


func setup(scene) -> void:
    level = scene
    player = level.player
    name = "BelfryGuide"
    for shelf in ["DuskShelf", "DawnShelf"]:
        shelves.append(level.get_node("Platforms/" + shelf).position)
    lights.guide = self
    add_child(lights)
    shoal.setup(self)
    add_child(shoal)
    if level._uses_knight_avatar():
        spar = Sparring.new()
        add_child(spar)
        spar.setup(scene)
    level.location_label.get_parent().hide()
    level.hud.get_node("Layout").add_child(overlay)
    overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay.draw.connect(_draw_overlay)
    EventBus.checkpoint_reached.connect(_checkpoint)


func _checkpoint(_id: String) -> void:
    # Keep the takeoff edge and the rope clear during an uninterrupted run.
    level.hud.notice.hide()
    saved_left = 1.8
    lights.burst(player.position, SEA)


func chime() -> void:
    saved_left = 0
    lights.burst(level.bell.position + Vector2(0, 22), GOLD)


func _herb_in_reach() -> int:
    for i in shelves.size():
        if level.progress.get(HERBS[i]) != true and absf(player.position.x - shelves[i].x) <= 43 \
                and level._standing_on_floor(shelves[i].y):
            return i
    return -1


func _can_return() -> bool:
    return not level.checkpoint_id.is_empty() and level._standing_on_floor(870)


func _unhandled_input(event: InputEvent) -> void:
    if level.transferring or player.health <= 0 or event.is_echo() or level.journey.rite >= 0:
        return
    if event is InputEventKey and event.pressed and event.physical_keycode == KEY_C:
        shoal.speak()
    elif event.is_action_pressed("interact") and _can_return():
        # Use the existing safe landing without the healing or reset of a death.
        player.cancel_actions()
        player.velocity = Vector2.ZERO
        player.global_position = level._checkpoint_position()
        player.reset_physics_interpolation()
        lights.burst(player.position, SEA)
    elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_F:
        var index := _herb_in_reach()
        if index < 0:
            return
        var book = level.journey.book
        if book.bag.herb >= 99:
            level.journey.tell("药草已满，可在行记里制药。")
        else:
            level.progress[HERBS[index]] = true
            book.bag.herb += 1
            lights.burst(shelves[index] - Vector2(0, 20), GOLD)
            var message := "药草 +1   ·   另一株在东台" if index == 0 else "药草 +1   ·   另一株在桥台"
            if book.bag.herb >= 2:
                message = "药草 +1   ·   B 打开行记，选「调制露水药剂」按 E"
            level.journey.tell(message if level.save_progress() == OK else "药草 +1，保存失败，请按 F5 重试")
    else:
        return
    get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
    saved_left = maxf(0, saved_left - delta)
    overlay.visible = player.health > 0 and not level.transferring
    if not overlay.visible:
        return
    hint = _directions()
    overlay.queue_redraw()


func _directions() -> Array:
    show_leap = false
    var at: Vector2 = player.position
    var feet: float = at.y + player.body_half_height()
    var rung: bool = level.progress.get(level.BELL_RUNG) == true
    goal = "穿过钟门" if rung else "登塔敲钟"
    var chest: String = level.journey.chests.nearby()
    if not chest.is_empty() and not level.journey.book.armory.claimed(chest):
        target = level.journey.chests.boxes[chest].position - Vector2(0, 42)
        if chest == "belfry_bridge":
            return ["F", "开启武器宝箱", "A", "跟随引魂鱼小满", "D", "找旧影陪练"]
        return ["F", "开启武器宝箱", "D", "靠近铜钟"]
    if level._on_rope:
        target = Vector2(629, 622)
        if at.x > 540:
            return ["空格", "松手跃向东台", "D", "向右落地"]
        return ["D", "按住向右荡", "空格", "在右侧松手"]
    if level._vine:
        target = level._vine.position + Vector2(26, -42)
        return ["W", "上攀", "S", "下滑", "空格", "跃离藤蔓"]
    if feet < 515 and (at.x < 306 or at.x > 746):
        target = Vector2(332 if at.x < 306 else 714,408)
        return ["D" if at.x < 306 else "A","向钟楼靠拢","空格","续跳"]
    if feet < 515:
        target = Vector2(529, 351)
        if not player.is_grounded():
            return ["A / D", "落到钟下的长廊"]
        if rung and not level.nearby_route.is_empty():
            return ["W", "穿过钟门，前往短梯"]
        if not rung and level._at_bell():
            return ["J", "挥剑敲响铜钟"]
        return ["A" if at.x > 586 else "D", "靠近钟门" if rung else "靠近铜钟"]
    if _herb_in_reach() >= 0:
        target = Vector2(142, 797) if at.x < 466 else Vector2(695, 598)
        return ["F", "采集药草   ·   两株可调制一瓶露水药剂"]
    if not player.is_grounded():
        if at.x > 340 and at.x < 495 and feet < 733:
            target = level.rope.position + Vector2(0, 172)
            return ["W", "按住抓绳", "空格", "落空时续跳"]
        target = Vector2(695, 594) if at.x > 494 else Vector2(141, 713)
        return ["空格", "在钟楼可反复续跳", "A / D", "调整落点"]
    if level._standing_on_floor(680) and at.x < 466:
        target = Vector2(445, 646)
        show_leap = at.x >= 230
        if at.x < 305:
            return ["D", "走到右侧灯旁，准备荡绳"]
        return ["D + 空格", "向右跳", "W", "跳起后按住抓绳"]
    if feet < 700:
        target = Vector2(695, 572)
        if absf(at.x - 695) <= 17:
            return ["W", "沿藤蔓爬上钟楼"]
        if at.x > 730 and level.progress.get(HERBS[1]) != true:
            return ["空格", "跳上石架采药", "A", "返回藤蔓"]
        return ["A" if at.x > 695 else "D", "靠近藤蔓", "W", "按住上攀"]
    target = Vector2(145, 784)
    if _can_return() and (not spar or not spar.nearby()) and (at.x <= 706 or shoal.found(0)):
        target = level._checkpoint_position() - Vector2(0, 50)
        return ["E", "回到" + level.checkpoint_id, "空格", "也可连续跳回"]
    if spar and spar.nearby():
        goal = "旧影陪练"
        target = Vector2(620, 754)
        if spar.windup > 0:
            return ["L", "面向旧影按住格挡   ·   白线合拢时按可弹反"]
        if spar.recovery > 0 and not spar.blocked:
            return ["J", "再试一次   ·   陪练不会受伤"]
        if _can_return():
            return ["E", "回到" + level.checkpoint_id, "J", "与旧影练剑"]
        if level.progress.get(spar.REWARD) == true:
            return ["U", "五连击", "I", "蓄力后松开", "A", "向左登塔"]
        if absf(at.x - spar.position.x) > 137:
            return ["A" if at.x > spar.position.x else "D", "再靠近旧影一点"]
        return ["J", "面向旧影挥剑   ·   无伤陪练"]
    if absf(at.x - 141) <= 17:
        return ["W", "按住攀上藤蔓"]
    if at.x > 706:
        target = Vector2(838,760)
        return ["A", "向左返回藤蔓"] if shoal.found(0) else ["D" if at.x < 838 else "A", "靠近金鱼，带它归队"]
    if at.x > 290 and at.x < 424 and spar:
        target = Vector2(243, 751)
        return ["A", "跟随引魂鱼小满", "D", "找旧影练剑"]
    if at.x > 167 and at.x <= 290 and level.progress.get(HERBS[0]) != true and feet > 860:
        return ["空格", "跳上石架采药", "A", "向左找藤蔓"]
    return ["A" if at.x > 141 else "D", "靠近藤蔓", "W", "按住上攀"]


func _draw_overlay() -> void:
    var font := overlay.get_theme_default_font()
    var center := floorf(overlay.size.x / 2)
    var end := overlay.size.x-10
    Style.fade(overlay,Rect2(end-180,8,180,37),Color(INK,0),INK)
    var top := Vector2(end-113,22)
    overlay.draw_string_outline(font,top,"云上钟楼   "+goal,0,-1,12,3,INK)
    overlay.draw_string(font,top,"云上钟楼   "+goal,0,-1,12,GOLD)
    overlay.draw_line(Vector2(end-112,26),Vector2(end-8,26),Style.BRASS)
    Style.gem(overlay,Vector2(end-112,26),2,GOLD)
    Style.gem(overlay,Vector2(end-8,26),2,GOLD)
    shoal.fish(overlay,Vector2(end-93,36),sin(shoal.clock*4))
    var n := shoal.count_found()
    Style.caption(overlay,"归潮",end-63,40,11,SEA if n == 3 else Style.PAPER)
    for i in 3:
        var dot := Vector2(end-40+i*13,36)
        Style.gem(overlay,dot,4,GOLD if i<n else Style.STEEL,1.36)
        Style.gem(overlay,dot,2,Color.WHITE if i<n else INK,1.5)
    if saved_left > 0:
        var copy: String = "已存档  ·  " + level.checkpoint_id
        overlay.draw_string_outline(font, Vector2(12,59),copy,HORIZONTAL_ALIGNMENT_LEFT,-1,11,4,INK)
        overlay.draw_string(font, Vector2(12,59),copy,HORIZONTAL_ALIGNMENT_LEFT,-1,11,SEA)
    if level.journey.rite >= 0:
        return
    var widths: Array[float] = []
    var width := 16.0
    for i in hint.size():
        var w := font.get_string_size(hint[i], HORIZONTAL_ALIGNMENT_LEFT, -1,12).x
        w += 12 if i % 2 == 0 else 2
        widths.append(w)
        width += w + 8
    var pen := Vector2(center - floorf(width/2), overlay.size.y - 64)
    overlay.draw_rect(Rect2(pen, Vector2(width,31)), INK)
    for d in [-1,1]:
        var edge := pen+Vector2(width if d==1 else 0,15)
        Style.fade(overlay,Rect2(edge+Vector2(0,-15),Vector2(26*d,31)),INK,Color(INK,0))
        Style.gem(overlay,edge+Vector2(d*5,0),2,GOLD,1.75)
    overlay.draw_line(pen,pen+Vector2(width,0),Color(Style.BRASS,.85))
    overlay.draw_line(pen+Vector2(0,31),pen+Vector2(width,31),Color(Style.BRASS,.85))
    pen += Vector2(12,6)
    for i in hint.size():
        var key := i % 2 == 0
        if key:
            overlay.draw_rect(Rect2(pen+Vector2.DOWN*2, Vector2(widths[i],17)), Color("#49899b"))
            overlay.draw_rect(Rect2(pen, Vector2(widths[i],17)), SEA)
        overlay.draw_string(font, pen + Vector2(0,13),hint[i],HORIZONTAL_ALIGNMENT_CENTER,
            widths[i],12,INK if key else Color("#fff1d6"))
        pen.x += widths[i] + 8
