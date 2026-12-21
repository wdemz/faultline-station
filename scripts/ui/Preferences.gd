extends Control
## The opening screen and pause menu keep their own pause ownership.
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const NAMES := ["总音量", "探索音乐", "显示模式", "引魂鱼随行", "完成"]
var row := 0
var failed := false

func _ready() -> void:
    name = "Preferences"
    process_mode = PROCESS_MODE_ALWAYS
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _input(event: InputEvent) -> void:
    if not visible: return
    get_viewport().set_input_as_handled()
    if event is InputEventKey and event.pressed and not event.echo:
        match event.physical_keycode:
            KEY_W,KEY_UP: _select(row-1)
            KEY_S,KEY_DOWN: _select(row+1)
            KEY_A,KEY_LEFT: _adjust(-1)
            KEY_D,KEY_RIGHT: _adjust(1)
            KEY_ESCAPE: _done()
            KEY_ENTER,KEY_E,KEY_KP_ENTER,KEY_SPACE:
                if row == 4: _done()
                else: _adjust(1)
    elif event is InputEventMouseMotion or event is InputEventMouseButton:
        var p := get_local_mouse_position()-((size-Vector2(640,360))*0.5).floor()
        for i in NAMES.size():
            if Rect2(163,89+i*35,314,32).has_point(p):
                _select(i)
                if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
                    if i == 4: _done()
                    else: _adjust(-1 if p.x < 377 else 1)
                break

func _select(index: int) -> void:
    if row == index: return
    row = posmod(index,NAMES.size())
    Soundscape.cue("tick",-20)
    queue_redraw()

func _adjust(step: int) -> void:
    match row:
        0: Soundscape.volume = clampi(Soundscape.volume+step,0,10)
        1: Soundscape.music = clampi(Soundscape.music+step,0,10)
        2: Soundscape.fullscreen = not Soundscape.fullscreen
        3: Soundscape.companion = not Soundscape.companion
        _: return
    Soundscape.apply()
    Soundscape.cue("tick")
    queue_redraw()

func _done() -> void:
    if not failed and Soundscape.save_preferences() != OK:
        failed = true
        queue_redraw()
        return
    Soundscape.cue("accept")
    hide()
    queue_free()

func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO,size),Color("#060a13dd"))
    draw_set_transform(((size-Vector2(640,360))*0.5).floor())
    Style.panel(self,Rect2(136,39,368,282))
    Style.caption(self,"游 戏 设 置",320,73,19,Style.GOLD)
    var values := [str(Soundscape.volume*10)+"%",str(Soundscape.music*10)+"%",
        "全屏" if Soundscape.fullscreen else "窗口", "开启" if Soundscape.companion else "仅钟楼"]
    for i in NAMES.size():
        var y := 89+i*35
        if i == row: Style.select(self,Rect2(116,y,408,32))
        var color := Style.GOLD if i == row else Style.PAPER
        if i == 4:
            Style.caption(self,NAMES[i],320,y+21,14,color)
        else:
            draw_string(get_theme_default_font(),Vector2(198,y+21),NAMES[i],0,-1,14,color)
            Style.caption(self,"<",325,y+21,14,color)
            Style.caption(self,values[i],377,y+21,14,color)
            Style.caption(self,">",429,y+21,14,color)
    Style.caption(self,"偏好写入失败，仅本次生效。按 Esc 返回" if failed else "W / S  选择     A / D  调整     Esc  保存并返回",320,297,12,Style.SEA)
