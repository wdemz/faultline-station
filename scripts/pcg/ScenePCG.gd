extends Node2D
## Edits are scoped to the scene, independent of campaign / preview saves.
const Recipe = preload("res://scripts/pcg/RoomRecipe.gd")
const Detail = preload("res://scripts/pcg/Filigree.gd")
const Props = preload("res://scripts/pcg/PropIndex.gd")
const Inspector = preload("res://scripts/pcg/Inspector.gd")
const DIRECTORY := "user://scene-pcg"
var path := ""
var regions := {}
var defaults := {}
var props := Props.new()
var edits := {}
var saved := {}
var versions := {"initial":{}}
var active_version := "initial"
var batching := false
var panel := Inspector.new()
var warning := ""
var capture: BackBufferCopy
var patches := {}

static func install(level: Node, data: Dictionary, preview := false) -> void:
    var pcg := new()
    pcg.name = "ScenePCG"
    var id: String = data.get("section",data.get("id","level"))
    pcg.path = DIRECTORY + "/" + ("art-" if preview else "") + id.validate_filename() + ".json"
    pcg.regions = Recipe.regions(data)
    for room in pcg.regions:
        pcg.defaults[room] = Recipe.defaults(room,pcg.regions[room],data.get("realm",""))
    pcg.props.scan(level)
    level.add_child(pcg)
    # 地形修改与现有美术面板各自保存，实验区使用独立物理世界。
    if not preview:
        var workshop = load("res://scripts/pcg/floor/map_workshop.gd").new()
        var overlay := CanvasLayer.new()
        overlay.name = "TerrainWorkshop"
        overlay.layer = 110
        pcg.add_child(overlay)
        overlay.add_child(workshop)
        workshop.setup(level, data, id)

func _ready() -> void:
    z_index = 20
    _read()
    if get_parent().has_method("character_room"):
        _apply_avatar("@avatar/" + get_parent().character_room())
    for room in regions:
        rebuild(room)
    for key in edits:
        if key.begins_with("cut:"):
            if props.painted.restore(props,key,edits[key]): props.apply(key,edits[key])
        elif key.begins_with("~"):
            _patch(key,edits[key])
        elif props.entries.has(key) and props.entries[key].room == "":
            props.apply(key,edits[key])
    var layer := CanvasLayer.new()
    layer.layer = 100
    add_child(layer)
    panel.world = self
    layer.add_child(panel)

func _read() -> void:
    if not FileAccess.file_exists(path): return
    var file := FileAccess.open(path,FileAccess.READ)
    var raw: Variant = JSON.parse_string(file.get_as_text()) if file else null
    if raw is Dictionary and raw.get("version") == 1 and raw.get("edits") is Dictionary:
        versions = {"initial":_clean(raw.edits)}
        active_version = "initial"
    elif raw is Dictionary and raw.get("version") == 2 and raw.get("initial") is Dictionary \
            and raw.get("revision") is Dictionary and raw.get("active") in ["initial","revision"]:
        versions = {"initial":_clean(raw.initial),"revision":_clean(raw.revision)}
        active_version = raw.active
    else:
        warning = "配置损坏，已保护原文件"
        return
    warning = ""
    edits = versions[active_version].duplicate(true)
    saved = edits.duplicate(true)

func _clean(source: Dictionary) -> Dictionary:
    var result := {}
    for key: String in source:
        var values: Variant = source[key]
        if not values is Dictionary: continue
        var fields := Recipe.fields(key,regions.has(key))
        var clean := Recipe.sanitize(values,fields)
        if key.begins_with("cut:"):
            clean.source = values.get("source")
            clean.outline = values.get("outline")
        if key.begins_with("#") and values.get("anchor") is Array:
            var point: Array = values.anchor
            if point.size()==2 and point.all(func(n): return (n is int or n is float) and is_finite(n) and absf(n)<100000):
                clean.anchor = [roundi(point[0]),roundi(point[1])]
        if key.begins_with("@avatar/") and not clean.has("percent"): continue
        if key.begins_with("@tween/") and clean.get("enabled") != 1: continue
        result[key] = clean
    return result

func version_label() -> String:
    return "初版" if active_version == "initial" else "改版"

func save_edits(slot := "revision") -> Error:
    if slot not in ["initial","revision"]: return ERR_INVALID_PARAMETER
    var next := versions.duplicate()
    if not next.has("revision"): next.revision = next.initial
    next[slot] = edits.duplicate(true)
    return _commit(next,slot)

func switch_version(slot: String, discard := false) -> Error:
    if not versions.has(slot): return ERR_DOES_NOT_EXIST
    if not discard and edits != saved: return ERR_BUSY
    if slot == active_version and edits == saved: return OK
    if slot != active_version:
        var error := _commit(versions,slot)
        if error != OK: return error
    # Remove old cutouts first. Two versions can use the same ID for different outlines.
    var rooms := {}
    batching = true
    for key in edits.keys():
        if edits[key] != saved.get(key):
            if regions.has(key): rooms[key] = true
            if key.begins_with("#"): rooms[key.substr(1).get_slice("/",0)] = true
            set_edit(key,{})
    for key in saved:
        if edits.get(key) != saved[key]:
            if regions.has(key): rooms[key] = true
            if key.begins_with("#"): rooms[key.substr(1).get_slice("/",0)] = true
            set_edit(key,saved[key])
    batching = false
    for room in rooms:
        if regions.has(room): rebuild(room)
    panel.undo_stack.clear()
    panel.redo_stack.clear()
    panel.selected = panel.room
    return OK

func _commit(next: Dictionary, slot: String) -> Error:
    if warning != "": return ERR_FILE_CORRUPT
    var error := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
    if error != OK: return error
    var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
    if not file: return FileAccess.get_open_error()
    file.store_string(JSON.stringify({"version":2,"active":slot,
        "initial":next.initial,"revision":next.revision},"  "))
    file.flush()
    error = file.get_error()
    file.close()
    if error != OK: return error
    error = DirAccess.rename_absolute(path+".tmp",path)
    if error == OK:
        versions = next
        active_version = slot
        saved = versions[slot].duplicate(true)
        warning = ""
    return error

func values(key: String) -> Dictionary:
    var base := Recipe.PATCH if key.begins_with("~") else Recipe.NEUTRAL
    var result: Dictionary = defaults.get(key,base).duplicate()
    if key.begins_with("#"):
        var config := values(key.substr(1).get_slice("/",0))
        result.kind = config.kind
        result.color = config.color
    result.merge(edits.get(key,{}),true)
    return result

func room_at(screen: Vector2) -> String:
    var point := get_global_transform_with_canvas().affine_inverse()*screen
    var best := ""
    var distance := INF
    for id in regions:
        var box: Rect2 = regions[id]
        if box.has_point(point): return id
        var d := point.distance_squared_to(point.clamp(box.position,box.end))
        if d < distance:
            best = id
            distance = d
    return best

func set_edit(key: String, change: Dictionary) -> void:
    if change.is_empty():
        edits.erase(key)
    else:
        edits[key] = change.duplicate(true)
    if key.begins_with("@tween/"):
        _apply_avatar("@avatar/" + key.trim_prefix("@tween/"))
    elif key.begins_with("@avatar/"):
        _apply_avatar(key)
    elif key.begins_with("cut:"):
        if change.is_empty():
            props.painted.remove(props,key)
        elif props.entries.has(key) or props.painted.restore(props,key,change):
            props.apply(key,change)
        else:
            edits.erase(key)
    elif regions.has(key):
        if not batching: rebuild(key)
    elif key.begins_with("~"):
        _patch(key,change)
    elif key.begins_with("#"):
        var room := key.substr(1).get_slice("/",0)
        if not batching and regions.has(room): rebuild(room)
    elif props.entries.has(key):
        props.apply(key,change)

func _apply_avatar(key: String) -> void:
    var level = get_parent()
    if not level.has_method("character_room") or key != "@avatar/" + level.character_room(): return
    var avatar = level._avatar
    var before: float = avatar.room_scale
    level._set_room_scale(level.current_room())
    # The inspector runs while physics and the animation clock are paused.
    avatar.scale *= avatar.room_scale / before
    if level.player.attack_in_sprite:
        if avatar.animation == &"swing":
            avatar.position.y += (avatar.room_scale - before) * avatar.GRIP_HEIGHT
    else:
        avatar.position.y = avatar._feet_y - (avatar._feet_y + 1.0) * avatar.scale.y


## Sample the finished world once, after the room's own screen-reading shaders.
## The HUD lives on a separate canvas and is never included in this pass.
func _patch(key: String, change: Dictionary) -> void:
    if change.is_empty():
        if patches.has(key):
            patches[key].free()
            patches.erase(key)
            props.entries.erase(key)
            if patches.is_empty(): capture.hide()
        return
    if not capture:
        capture = BackBufferCopy.new()
        capture.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
        add_child(capture)
    capture.show()
    var spot: Sprite2D = patches.get(key)
    if not spot:
        spot = Sprite2D.new()
        var tex := GradientTexture2D.new()
        tex.gradient = Gradient.new()
        tex.width = 64
        tex.height = 64
        spot.texture = tex
        var shader := ShaderMaterial.new()
        shader.shader = preload("res://scripts/pcg/LocalGrade.gdshader")
        spot.material = shader
        add_child(spot)
        patches[key] = spot
        props.add(key,spot,"局部调色 · "+key.substr(1),spot.get_rect())
    var params := values(key)
    spot.position = Vector2(params.x,params.y)
    spot.scale = Vector2(params.sx,params.sy)/64.0
    spot.rotation_degrees = params.angle
    for field in ["light","warm","sat","edge"]:
        spot.material.set_shader_parameter(field,params[field]*0.01)

func rebuild(room: String) -> void:
    var config := values(room)
    var points := Recipe.scatter(regions[room],config)
    # The second range is reserved for manually placed decorations.
    for slot in Recipe.LIMIT*2:
        var key := "#%s/%s" % [room,slot]
        var change: Dictionary = edits.get(key,{})
        var anchor: Array = change.get("anchor",[])
        if slot >= points.size() and anchor.is_empty():
            if props.entries.has(key):
                props.entries[key].node.free()
                props.entries.erase(key)
            continue
        var node: Detail
        if props.entries.has(key):
            node = props.entries[key].node
        else:
            node = Detail.new()
            node.z_as_relative = false
            add_child(node)
        node.position = points[slot] if anchor.is_empty() else Vector2(anchor[0],anchor[1])
        node.z_index = 2
        var style := config.duplicate()
        style.kind = change.get("kind",config.kind)
        style.color = change.get("color",config.color)
        if slot >= Recipe.LIMIT: style.alpha = 100
        node.configure(slot,style)
        var label := "%s %02d" % [Recipe.MOTIFS[style.kind],slot+1]
        var box := Rect2(-12,-15,24,30) if style.kind>=5 else Rect2(-10,-10,20,20)
        props.add(key,node,label,box,room)
        props.apply(key,change)
    queue_redraw()

func _draw() -> void:
    for room in regions:
        var config := values(room)
        if config.light:
            var tint := Color("#fff4d9") if config.light > 0 else Color("#050a17")
            draw_rect(regions[room],Color(tint,absf(config.light)*0.01))
        if config.warm:
            var tint := Color("#ff9038") if config.warm > 0 else Color("#357dff")
            draw_rect(regions[room],Color(tint,absf(config.warm)*0.006))
