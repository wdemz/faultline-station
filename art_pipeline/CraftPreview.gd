extends Control
## F6 workbench. Edits a private copy until Ctrl+S. No game scene or save slot.
const Chronicle = preload("res://scripts/journey/Chronicle.gd")
const Bench = preload("res://scripts/journey/CraftingBench.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const SHAPES := ["herb","ore","wood","tonic","mage_mark","ranger_mark","seal"]
const LABELS := ["叶簇","矿石","木段","药瓶","四芒星","弓叶","生成纹章"]
const FIELDS := ["槽位尺寸","原料间距","表盘半径","图标轮廓","材质色相","纹章种子","成品音高"]
const LAYOUT := ["slot","spacing","radius"]
const LIMITS := [Vector2i(44,52),Vector2i(82,118),Vector2i(55,91)]
var book := Chronicle.new()
var bench := Bench.new()
var overlay := Control.new()
var field := 0
var target := 0
var notice := ""
var source_hash := ""
var saved := {}

func _ready() -> void:
    process_mode = PROCESS_MODE_ALWAYS
    book.restore({},"sky_belfry")
    add_child(book.pool)
    bench.book = book
    add_child(bench)
    bench.set_process_input(false)
    saved = bench.design
    bench.design = saved.duplicate(true)
    source_hash = FileAccess.get_sha256(Chronicle.CRAFT_PATH)
    add_child(overlay)
    overlay.draw.connect(_draw_tools)
    _preview(0)

func _preview(row: int) -> void:
    target = 0
    var index := bench.order[posmod(row,bench.order.size())]
    var recipe := book.craft_info(index)
    for id in book.bag:
        book.bag[id] = recipe.materials.get(id,0)
    bench.open_for_craft(index)
    bench.preview_recipe(index)
    overlay.queue_redraw()

func _targets() -> Array:
    var recipe := book.craft_info(bench.order[bench.row])
    return [recipe.product] + recipe.materials.keys()

func _spec(id: String) -> Dictionary:
    return bench.design.icons.get(id,{})

func _shape(id: String) -> int:
    var i := SHAPES.find(_spec(id).get("shape",id))
    return i if i >= 0 else SHAPES.size()-1

func _color(id: String) -> Color:
    return Color(_spec(id).get("tint","#7aa6ae"))

func _adjust(delta: int) -> void:
    var id: String = _targets()[target]
    var product: String = _targets()[0]
    var layout: Dictionary = bench.design.layout
    if field < LAYOUT.size():
        var key: String = LAYOUT[field]
        var step := 2 if field == 0 else 1
        layout[key] = clampi(int(layout[key])+step*delta,LIMITS[field].x,LIMITS[field].y)
    elif field == 6:
        var output := _spec(product)
        output.note = clampi(int(output.get("note",76))+delta,60,81)
        bench.design.icons[product] = output
        bench.play_chime(product)
    else:
        var icon := _spec(id)
        match field:
            3: icon.shape = SHAPES[posmod(_shape(id)+delta,SHAPES.size())]
            4:
                var color := _color(id)
                color.h = fposmod(color.h+delta/60.0,1.0)
                icon.tint = "#"+color.to_html(false)
            5:
                icon.shape = "seal"
                icon.seed = posmod(int(icon.get("seed",0))+delta,10000)
        bench.design.icons[id] = icon
    bench.queue_redraw()

func _save(path := Chronicle.CRAFT_PATH) -> String:
    if FileAccess.get_sha256(path) != source_hash:
        return "文件已改动，重开工具"
    var temp := path+".tmp"
    var file := FileAccess.open(temp,FileAccess.WRITE)
    if not file: return "无法写入配置"
    file.store_string(JSON.stringify(bench.design,"  ",false)+"\n")
    file.close()
    if JSON.parse_string(FileAccess.get_file_as_string(temp)) == null or DirAccess.rename_absolute(temp,path) != OK:
        return "保存失败"
    source_hash = FileAccess.get_sha256(path)
    saved = bench.design.duplicate(true)
    return "已保存"

func _input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed: return
    var key: Key = event.physical_keycode
    if event.echo and key not in [KEY_LEFT,KEY_RIGHT]: return
    get_viewport().set_input_as_handled()
    notice = ""
    match key:
        KEY_S:
            if event.ctrl_pressed: notice = _save()
            else: _preview(bench.row+1)
        KEY_W: _preview(bench.row-1)
        KEY_Q: target = (target+1)%_targets().size()
        KEY_UP: field = posmod(field-1,FIELDS.size())
        KEY_DOWN: field = (field+1)%FIELDS.size()
        KEY_LEFT, KEY_RIGHT: _adjust(1 if key == KEY_RIGHT else -1)
        KEY_SPACE: bench.play_chime(_targets()[0])
        KEY_TAB: overlay.visible = not overlay.visible
        KEY_R:
            bench.design = saved.duplicate(true)
            bench.queue_redraw()
            notice = "已还原"
    overlay.queue_redraw()

func _label(x: int, y: int, copy: String, tint := Bench.MUTED, px := 12) -> void:
    overlay.draw_string(get_theme_default_font(),Vector2(x,y),copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func _draw_tools() -> void:
    var layout: Dictionary = bench.design.layout
    var id: String = _targets()[target]
    var values := [int(layout.slot),int(layout.spacing),int(layout.radius),LABELS[_shape(id)],
        roundi(_color(id).h*360),int(_spec(id).get("seed",0)),int(_spec(_targets()[0]).get("note",76))]
    overlay.draw_rect(Rect2(31,14,577,31),Style.INK)
    overlay.draw_rect(Rect2(32,53,193,248),Style.INK)
    overlay.draw_rect(Rect2(31,313,577,30),Style.INK)
    _label(38,35,"合成台   /   工坊预览",Bench.GOLD,15)
    _label(213,34,notice,Bench.MINT)
    _label(383,34,"W / S  配方      空格  试听      Tab  预览")
    _label(44,75,"Q  切换物品",Bench.MUTED)
    _label(125,75,book.items[id].name,Bench.MINT)
    for i in FIELDS.size():
        var y := 109+i*27
        var ink := Bench.GOLD if i == field else Bench.WHITE
        if field == i:
            Style.fade(overlay,Rect2(38,y-17,179,24),Color("#73503d"),Color("#75513700"))
        _label(46,y,FIELDS[i],ink)
        Style.caption(overlay,str(values[i]),168,y,12,ink)
        if field == i:
            _label(125,y,"‹",ink)
            _label(205,y,"›",ink)
    _label(39,332,"↑ / ↓  选参数       ← / →  调节       R  还原        Ctrl + S  保存至配置",Bench.MINT)
