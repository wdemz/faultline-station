extends RefCounted
## One JSON per observation, with a sibling PNG. Publish the JSON last so the
## browser never sees an incomplete pair. The worker owns only detached data.
var directory := ""
var files := PackedStringArray()
var index := 0
var current := {}
var thumbnail: Texture2D
var worker := Thread.new()

func refresh(path: String) -> void:
    directory = path.get_base_dir() + "/issues/" + path.get_file().get_basename()
    files.clear()
    if DirAccess.dir_exists_absolute(directory):
        for name in DirAccess.get_files_at(directory):
            if name.ends_with(".json"): files.append(name)
        files.sort()
        files.reverse()
    select(0)

func select(i: int) -> void:
    current = {}
    thumbnail = null
    if files.is_empty(): return
    index = posmod(i,files.size())
    var path := directory.path_join(files[index])
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not raw is Dictionary or raw.get("version") != 1: return
    current = raw
    var png := path.get_basename()+".png"
    if FileAccess.file_exists(png):
        var image := Image.load_from_file(png)
        if image: thumbnail = ImageTexture.create_from_image(image)

static func write_json(path: String, data: Dictionary) -> Error:
    var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
    if not file: return FileAccess.get_open_error()
    file.store_string(JSON.stringify(data,"  "))
    file.flush()
    var error := file.get_error()
    file.close()
    if error == OK: error = DirAccess.rename_absolute(path+".tmp",path)
    if error != OK: DirAccess.remove_absolute(path+".tmp")
    return error

func resolve() -> Error:
    var next := current.duplicate()
    next.resolved = not current.get("resolved",false)
    var error := write_json(directory.path_join(files[index]),next)
    if error == OK: current = next
    return error

static func _store(base: String, data: Dictionary, image: Image) -> Error:
    var error := DirAccess.make_dir_recursive_absolute(base.get_base_dir())
    if error != OK: return error
    if image:
        error = image.save_png(base+".png")
        if error != OK:
            if FileAccess.file_exists(base+".png"): DirAccess.remove_absolute(base+".png")
            return error
    error = write_json(base+".json",data)
    if error != OK and image: DirAccess.remove_absolute(base+".png")
    return error

func record(panel, at: Vector2, selected: String, category: String, note: String) -> Error:
    var world = panel.world
    var level = world.get_parent()
    var room: String = world.room_at(at)
    var point: Vector2 = world.get_global_transform_with_canvas().affine_inverse()*at
    var stamp := Time.get_datetime_string_from_system(false,true)
    var id := "%s-%d-%012d" % [stamp.replace(":","").replace(" ","-"),OS.get_process_id(),Time.get_ticks_usec()]
    var data := {"version":1,"created":stamp,"scene":level.scene_file_path,"section":world.path.get_file().get_basename(),
        "room":room,"title":panel.Recipe.title(room),"category":category,"note":note,"resolved":false,
        "screen":[at.x,at.y],"viewport":[panel.size.x,panel.size.y],"world":[point.x,point.y],
        "selected":selected,"active":world.active_version,"dirty":world.edits != world.saved,
        "edits":world.edits.duplicate(true),"frame":Engine.get_physics_frames()}
    if world.props.live(selected): data.label = world.props.entries[selected].label
    if level.get("player") is Node2D:
        var player: Node2D = level.player
        data.player = [player.global_position.x,player.global_position.y]
    if panel.avatar.active:
        var preview = panel.avatar
        data.pose = {"clip":preview.clips[preview.index],"frame":preview.frame + (0.5 if preview.half else 0.0)}
    elif panel._has_knight():
        var knight = level._avatar
        data.pose = {"clip":knight.animation,"cell":[knight.frame_coords.x,knight.frame_coords.y],"half":knight.half_pose}
    var image: Image
    if DisplayServer.get_name() != "headless":
        panel.modulate.a = 0.0
        await RenderingServer.frame_post_draw
        image = panel.get_viewport().get_texture().get_image()
        panel.modulate.a = 1.0
        if not image or image.is_empty(): return ERR_CANT_ACQUIRE_RESOURCE
        data.screenshot = id+".png"
    var error := worker.start(_store.bind(directory.path_join(id),data,image))
    if error != OK: return error
    while worker.is_alive():
        await panel.get_tree().process_frame
    return worker.wait_to_finish()
