extends RefCounted
## Alternate F3 page. The rig is baked offline. Only a sibling sprite is
## animated here, so stepping through an attack cannot damage anyone.
const Style = preload("res://scripts/ui/BelfryStyle.gd")
var active := false
var playing := false
var sprite: Sprite2D
var actor
var was_visible := false
var clips := []
var index := 0
var frame := 0
var half := false
var original: Texture2D
var elapsed := 0.0
var room_key := ""
var room_label := ""

func open(panel) -> void:
    var level = panel.world.get_parent()
    actor = level._avatar
    room_key = "@avatar/" + level.character_room()
    room_label = panel.Recipe.title(level.character_room())
    was_visible = actor.visible
    sprite = Sprite2D.new()
    actor.get_parent().add_child(sprite)
    sprite.material = actor.material
    sprite.position.y = actor._feet_y
    sprite.z_index = actor.z_index
    actor.hide()
    active = true
    clips = actor.ROWS + actor.STRIKES + actor.STANCES
    index = maxi(0, clips.find(actor.animation))
    select(index)
    panel.set_process(true)

func close(panel) -> void:
    if not active: return
    active = false
    playing = false
    actor.visible = was_visible
    sprite.free()
    sprite = null
    actor = null
    panel.set_process(false)

func select(i: int) -> void:
    index = posmod(i, clips.size())
    var clip: StringName = clips[index]
    var sheet = actor.IDLE_SHEET
    if clip in actor.STRIKES: sheet = actor.STRIKE_SHEET
    elif clip in actor.STANCES: sheet = actor.STANCE_SHEET
    actor.configure_sprite(sprite, sheet)
    original = sheet
    frame = 0
    half = false
    elapsed = 0.0
    sync()

func count() -> int:
    return actor.FRAMES if clips[index] in actor.ROWS else actor.STRIKE_FRAMES

func sync() -> void:
    if not actor.inbetweens: half = false
    sprite.texture = actor.half_sheet(original) if half else original
    sprite.scale = Vector2.ONE * actor.room_scale
    var clip: StringName = clips[index]
    if clip in actor.ROWS:
        sprite.frame_coords = Vector2i(frame,actor.ROWS.find(clip))
    else:
        var rows: Array = actor.STRIKES if clip in actor.STRIKES else actor.STANCES
        sprite.frame_coords = Vector2i(rows.find(clip),frame)

func advance(steps: int) -> void:
    var stride := 2 if actor.inbetweens else 1
    var cell := posmod(frame * stride + int(half) + steps,count() * stride)
    frame = floori(float(cell) / stride)
    half = cell % stride != 0

func tick(delta: float, panel) -> void:
    if not playing: return
    elapsed += delta * (24.0 if actor.inbetweens else 12.0)
    if elapsed >= 1.0:
        advance(floori(elapsed))
        elapsed = fmod(elapsed,1.0)
        sync()
        panel.queue_redraw()

func act(id: String, panel, step := 1) -> void:
    var world = panel.world
    match id:
        "room", "avatar": close(panel)
        "prev": select(index - 1)
        "next": select(index + 1)
        "play": playing = not playing
        "back","forward","contact":
            playing = false
            elapsed = 0.0
            if id == "contact":
                frame = actor.CONTACT_FRAME
                half = false
            else:
                advance(1 if id == "forward" else -1)
        "smaller","larger","reset","tween":
            var key := room_key.replace("@avatar/","@tween/") if id == "tween" else room_key
            var before: Dictionary = world.edits.get(key,{}).duplicate()
            var percent := roundi(actor.room_scale * 100) + (step if id == "larger" else -step)
            var after := {} if id == "reset" else {"percent":clampi(percent,50,200)}
            if id == "tween":
                after = {} if actor.inbetweens else {"enabled":1}
                elapsed = 0.0
                panel.message = "本房间已关闭补帧" if after.is_empty() else "已开启骨骼补帧 · 动作时长不变"
            if before != after:
                panel.undo_stack.append([key,before,after])
                if panel.undo_stack.size() > 100: panel.undo_stack.pop_front()
                panel.redo_stack.clear()
                world.set_edit(key,after)
        "studio":
            var error := OS.shell_open(ProjectSettings.globalize_path("res://角色PCG.cmd"))
            panel.message = "已启动本地动作工坊" if error == OK else error_string(error)
    if active: sync()

func draw(panel) -> void:
    panel._text(room_label + "  ·  主角",Vector2(10,54),206,Style.PAPER,14)
    panel._button("smaller","−",Rect2(10,66,36,24))
    panel._button("larger","+",Rect2(180,66,36,24))
    panel._text("大小  %d%%" % roundi(actor.room_scale * 100),Vector2(48,83),130,Style.GOLD,15)
    panel._button("reset","恢复工程倍率",Rect2(10,97,206,22))
    panel._button("prev","‹",Rect2(10,132,26,23))
    panel._button("next","›",Rect2(190,132,26,23))
    panel._text(str(clips[index]),Vector2(37,148),152,Style.PAPER,13)
    panel._text("第 %02d%s / %02d 帧   ·   %d FPS" % [frame,".5" if half else "",count()-1,24 if actor.inbetweens else 12],Vector2(10,176),206,Style.STEEL)
    panel._button("back","上一帧",Rect2(10,187,64,23))
    panel._button("play","暂停" if playing else "播放",Rect2(78,187,70,23),true)
    panel._button("forward","下一帧",Rect2(152,187,64,23))
    panel._button("tween","补帧 · 开" if actor.inbetweens else "补帧 · 关",Rect2(10,217,97,22),actor.inbetweens)
    if clips[index] in actor.STRIKES:
        panel._button("contact","命中帧 15",Rect2(111,217,105,22))
    else:
        panel._text("← → 逐帧",Vector2(111,233),105,Style.STEEL)
    if OS.get_name() == "Windows" and OS.has_feature("editor") and FileAccess.file_exists("res://角色PCG.cmd"):
        panel._button("studio","打开骨骼与逐帧工坊",Rect2(10,248,206,28),true)
    else:
        panel._text("动作调整请使用工程内的角色 PCG",Vector2(10,267),206,Style.STEEL,11)
    panel._button("save","保存改版" + (" *" if panel.world.saved != panel.world.edits else ""),Rect2(10,292,85,23),true)
    panel._button("undo","撤销",Rect2(100,292,56,23))
    panel._button("redo","重做",Rect2(160,292,56,23))
    panel._text(panel.message if panel.message else "Shift 加减 10%   ·   F3 继续游戏",Vector2(6,333),214,Style.SEA,11)
