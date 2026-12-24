extends Control
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const SKY := preload("res://assets/descent/vistas/dusk.png")
const ART := preload("res://assets/descent/player/knight_portrait.png")
const Fish = preload("res://scripts/levels/BelfryLights.gd")
const STONE := preload("res://assets/sky_belfry/platform_bridge.png")
const OPTIONS := ["继续旅程","新的旅程","操作指南","游戏设置","退出游戏"]
const GUIDE := [
    ["行走","A / D  移动      空格  跳跃      W / S  攀爬"],
    ["战斗","J  斩击      U  五连      I  蓄力      L  格挡      K  冲刺"],
    ["交互","W  过门      E  交谈      F  唤醒圣器      V  用药"],
    ["职业","Q  攻击      R  护体      T  加速      G  绝技      H  神力"],
    ["探索","B  行记      M  地图      Y  罗盘      F5  保存      Esc  暂停"],
]
var selected := 1
var has_save := false
var guide := false
var warning := ""
var clock := 0.0
var confirm := false
var accept := false
var brush := SystemFont.new()
var face := Control.new()
var overlay := Control.new()
var frame := Control.new()
var horizon := Control.new()
var sky_light := ShaderMaterial.new()
var whale := preload("res://scripts/levels/SkyWhale.gd").new()

func _ready() -> void:
    process_mode = PROCESS_MODE_ALWAYS
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    texture_filter = TEXTURE_FILTER_LINEAR
    brush.font_names = PackedStringArray(["STXingkai","华文行楷","KaiTi","楷体","STKaiti","serif"])
    has_save = SaveSystem.exists()
    selected = 0 if has_save else 1
    get_tree().paused = true
    sky_light.shader = preload("res://scripts/levels/TideSky.gdshader")
    sky_light.set_shader_parameter("source",Vector2(105,158))
    horizon.material = sky_light
    horizon.mouse_filter = MOUSE_FILTER_IGNORE
    horizon.draw.connect(func():
        horizon.draw_texture_rect(SKY,Rect2(-289+sin(clock*.09)*10,-64,950,534),false))
    add_child(horizon)
    add_child(whale)
    frame.draw.connect(_frame)
    add_child(frame)
    var cloth := ShaderMaterial.new()
    cloth.shader = preload("res://scripts/ui/PortraitCloth.gdshader")
    face.material = cloth
    face.texture_filter = TEXTURE_FILTER_NEAREST
    face.draw.connect(func(): face.draw_texture_rect(ART,Rect2(48,13,211,316),false))
    add_child(face)
    add_child(overlay)
    overlay.draw.connect(_front)

func _process(delta: float) -> void:
    clock += delta
    var cycle := fposmod(clock,26.0)
    var tide := smoothstep(8,11,cycle)*(1.0-smoothstep(20,23,cycle))
    sky_light.set_shader_parameter("phase",clock)
    sky_light.set_shader_parameter("tide",tide)
    whale.position = Vector2(380-fposmod(clock*16+150,580),201+sin(clock*.7)*13).round()
    whale.scale = Vector2(.8,.8)
    whale.modulate = Color("#9c6c93a1").lerp(Color("#9ce8ffe3"),tide)
    whale.swim(clock)
    horizon.queue_redraw()
    frame.queue_redraw()
    overlay.queue_redraw()

func _box(i: int) -> Rect2:
    return Rect2(350,132+i*32,214,30)

func _choose(i: int) -> void:
    if selected != i:
        Soundscape.cue("tick",-20)
        selected = i
        warning = ""

func _input(event: InputEvent) -> void:
    var workshop := get_tree().get_first_node_in_group("terrain_workshop")
    if workshop and workshop.visible:
        return
    var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
    var key: Key = event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else KEY_NONE
    var ok := key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E]
    var p := get_local_mouse_position()
    if guide:
        if click or key != KEY_NONE: guide = false
    elif confirm:
        if key in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
            accept = not accept
            Soundscape.cue("tick",-20)
        if event is InputEventMouseMotion or click:
            if Rect2(183,199,274,35).has_point(p):
                accept = p.x > 320
                ok = click
        if key == KEY_ESCAPE or ok:
            confirm = false
            if ok and accept: _begin()
    elif key == KEY_F2 or (click and Rect2(309,316,105,24).has_point(p)):
        if workshop:
            workshop.open_lab()
        else:
            warning = "地图实验暂不可用"
    elif key == KEY_F7 or (click and Rect2(502,316,98,24).has_point(p)):
        add_child(preload("res://scripts/journey/SceneSelect.gd").new())
        Soundscape.cue("accept")
    elif key == KEY_F6 or (click and Rect2(414,316,88,24).has_point(p)):
        get_viewport().set_input_as_handled()
        var tree := get_tree()
        if tree.change_scene_to_file("res://scenes/levels/WardenPractice.tscn") == OK:
            tree.paused = false
        else:
            warning = "斗兽场暂时无法进入。"
        return
    elif key in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
        var step := -1 if key in [KEY_UP, KEY_W] else 1
        var next := posmod(selected+step,OPTIONS.size())
        if next == 0 and not has_save: next = posmod(next+step,OPTIONS.size())
        _choose(next)
    elif ok:
        _activate()
    elif event is InputEventMouseMotion or click:
        for i in OPTIONS.size():
            if (has_save or i != 0) and _box(i).has_point(p):
                _choose(i)
                if click: _activate()
                break
    if is_inside_tree(): get_viewport().set_input_as_handled()

func _begin() -> void:
    if has_save:
        var path := "user://descent.before-new-%d.json" % int(Time.get_unix_time_from_system())
        var result := DirAccess.copy_absolute("user://descent.json",path)
        if result != OK:
            warning = "旧存档备份失败，请检查磁盘空间。"
            return
    Soundscape.cue("relic")
    get_tree().paused = false
    get_parent().queue_free()

func _activate() -> void:
    match selected:
        0:
            Soundscape.cue("accept")
            if SaveSystem.continue_game() != OK: warning = "无法恢复进度，请检查存档。"
        1:
            if has_save:
                confirm = true
                accept = false
            else: _begin()
        2:
            Soundscape.cue("accept")
            guide = true
        3: add_child(preload("res://scripts/ui/Preferences.gd").new())
        4: get_tree().quit()

func _draw() -> void:
    draw_rect(Rect2(0,0,640,360),Style.INK)

func _frame() -> void:
    Style.fade(frame,Rect2(195,0,207,360),Color("#0b122100"),Color("#0b1221f5"))
    frame.draw_rect(Rect2(402,0,238,360),Color("#0b1221f5"))
    Style.dial(frame,Vector2(157,163),130,Color("#ffe3a2ad"),clock*0.022)
    Style.dial(frame,Vector2(457,167),207,Color("#b78b5536"),-clock*0.009)
    frame.draw_texture_rect(STONE,Rect2(-30,319,350,56),false,Color("#92737b"))
    Style.fade(frame,Rect2(180,319,140,56),Color("#0b122100"),Color("#0b1221"))
    frame.draw_rect(Rect2(11,11,618,338),Color("#ffdc914d"),false)

func _front() -> void:
    var fish := Vector2(244+sin(clock*1.3)*9,104+sin(clock*2)*6).round()
    for i in 15:
        var wave := sin(clock*5.0-i*0.35)*i*0.52
        overlay.draw_circle(fish+Vector2(19+i*3,wave),1.6,Color(Style.SEA,1-i/15.0))
    for y in Fish.CARP.size():
        for x in Fish.CARP[y].length():
            var code: String = Fish.CARP[y][x]
            if code != " ":
                overlay.draw_rect(Rect2(fish+Vector2(x-10,y-5)*2,Vector2(2,2)),Fish.PALETTE[code])
    for i in 51:
        var pos := Vector2(fposmod(i*139.0+sin(i+clock)*5,640),360-fposmod(i*71+clock*(5+i%9),360))
        Style.gem(overlay,pos,1.6 if i%4==0 else 1,Color(Style.GOLD,0.45+0.3*sin(clock*2+i)),1.55)
    overlay.draw_string(brush,Vector2(304,82),"逐神终焉",HORIZONTAL_ALIGNMENT_CENTER,306,59,Style.GOLD)
    Style.caption(overlay,"序  章     ·     十  二  回  响",457,110,13,Style.PAPER)
    for d in [-1,1]:
        overlay.draw_line(Vector2(457+d*87,105),Vector2(457+d*124,105),Style.BRASS)
        Style.gem(overlay,Vector2(457+d*87,105),2,Style.GOLD)
    for i in OPTIONS.size():
        var active := i == selected
        if active: Style.select(overlay,_box(i))
        var tint := Color("#6b7382") if i == 0 and not has_save else (Style.GOLD if active else Style.STEEL)
        Style.caption(overlay,OPTIONS[i],457,_box(i).position.y+20,15 if active else 14,tint)
    Style.caption(overlay,warning if warning else "W / S  选择      Enter  确认",457,308,12,Style.SEA if warning else Style.STEEL)
    Style.caption(overlay,"F2  新地图实验",365,331,11,Style.GOLD)
    Style.caption(overlay,"F6  斗兽场练习",458,331,11,Style.SEA)
    Style.caption(overlay,"F7  场景试玩",550,331,11,Style.SEA)
    if not guide and not confirm: return
    overlay.draw_rect(Rect2(0,0,640,360),Color("#060914ce"))
    if confirm:
        Style.panel(overlay,Rect2(136,108,368,146))
        Style.caption(overlay,"重新踏上旅程？",320,145,19,Style.GOLD)
        Style.caption(overlay,"将先备份当前存档。下次保存会写入新进度。",320,177)
        Style.select(overlay,Rect2(183+int(accept)*137,200,137,30))
        Style.caption(overlay,"取消",251,221,14)
        Style.caption(overlay,"开始",388,221,14)
        return
    Style.panel(overlay,Rect2(64,32,512,296))
    Style.caption(overlay,"钟 楼 来 信",320,70,21,Style.GOLD)
    Style.caption(overlay,"往左，随鱼登塔敲钟。往右，找旧影练剑。钟楼里可以连续跳跃。",320,100,12,Style.SEA)
    for i in GUIDE.size():
        Style.caption(overlay,GUIDE[i][0],119,137+i*30,14,Style.GOLD)
        overlay.draw_string(get_theme_default_font(),Vector2(163,137+i*30),GUIDE[i][1],0,-1,13,Style.PAPER)
    Style.caption(overlay,"C  听小满说话   ·   靠近三尾金鱼送它们归潮   ·   按任意键返回",320,302,12,Style.STEEL)
