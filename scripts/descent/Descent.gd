extends "res://scripts/levels/Level.gd"
## Keep locomotion, combat and checkpoints from the existing platformer.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Scenery = preload("res://scripts/descent/DescentScenery.gd")
const HUD = preload("res://scripts/ui/HUD.gd")
const MapOverlay = preload("res://scripts/descent/DescentMap.gd")
const Pilgrim = preload("res://scripts/descent/Pilgrim.gd")
const Knight = preload("res://scripts/player/Knight.gd")
const Sentinel = preload("res://scripts/descent/Sentinel.gd")
const DOOR_FADE = preload("res://scripts/descent/DescentDoorFade.gdshader")
const PILGRIM_SHEET = preload("res://assets/descent/modules/pilgrim.png")
const KNIGHT_SHEET = preload("res://assets/descent/player/knight_idle2_sheet.png")
const SENTINEL_SHEET = preload("res://assets/descent/modules/sentinel.png")
const SAVE_SHRINE = preload("res://scenes/items/DescentSaveShrine.tscn")
const RELICS := {
    "double_jump": preload("res://assets/descent/modules/relic_double_jump.png"),
    "dash": preload("res://assets/descent/modules/relic_dash.png"),
    "wall_climb": preload("res://assets/descent/modules/relic_wall_climb.png"),
}
const PROFESSIONS_CONFIG := "res://config/descent_professions.json"
const CHAPTER_LAYOUT_VERSION := 1

var section := "B1"
var entry := ""
var transferring := false
var location_label: Label
var route_label: Label
var gap_label: Label
var _gap_takeoff := Vector2.ZERO
var _location_tween: Tween
var _pause_abilities: Label
var nearby_route: Dictionary = {}
var _displayed_room := ""
var profession_id := ""
var _professions: Dictionary = {}
var _passage_barrier_x := 0
var _scenery: Scenery


func _level_data() -> Dictionary:
    var stored: Variant = progress.get("section", "B1")
    section = stored if stored in Layout.ROOMS else "B1"
    var arrival: Variant = progress.get("entry", "")
    entry = arrival if arrival is String else ""
    if stored in ["B2", "E1", "E2", "E3"]:
        section = "bridge_gate"
        entry = ""
        progress.erase("position")
        progress.erase("checkpoint")
    var layout := Layout.build(section, entry)
    _passage_barrier_x = layout["passage_barrier_x"]
    if section in Layout.CHAPTER and progress.get("chapter_layout", 0) == 0:
        _restore_old_chapter_position(layout)
    var catalog := Config.read(PROFESSIONS_CONFIG)
    _professions = catalog.get("professions", {})
    set_profession(catalog.get("default_profession", ""))
    var saved_profession: Variant = progress.get("profession_id")
    if saved_profession is String:
        set_profession(saved_profession)
    return layout


func _restore_old_chapter_position(layout: Dictionary) -> void:
    var point: Variant = progress.get("position")
    if point is not Array or point.size() != 2 or (point[0] is not float and point[0] is not int):
        return
    var x := float(point[0])
    if section == "mortal" and x > 1856.0 and x < 2144.0:
        # Old saves in the workshop ravine resume on the nearest bank of the new crossing.
        var gap: Vector2 = layout["passages"].back()["gap"]
        point[0] = gap.x - Layout.TILE if x < 2000.0 else gap.y + Layout.TILE
        point[1] = Layout.FLOOR - Layout.CHECKPOINT_HEIGHT
    elif x >= 0.0 and x < 4 * Layout.ROOM_WIDTH:
        point[0] = Layout.chapter_x(x)
    else:
        progress.erase("position")


func _ready() -> void:
    hud.descent_labels = true
    super._ready()
    get_window().title = "逐神终焉"
    player.camera.position_smoothing_enabled = true
    player.camera.position_smoothing_speed = 10.0
    player.camera.reset_smoothing()
    if _passage_barrier_x > 0:
        _add_passage_barrier(_passage_barrier_x)
    if section == "mortal":
        _add_theatre_stage()
        _add_passage_barrier(Layout.THEATRE_HALL_RIGHT_X)
        _add_passage_barrier(Layout.THEATRE_BACKSTAGE_DIVIDER_X)
    if data["spiral"]:
        player.floor_snap_length = 5.0
    _scenery = Scenery.new()
    add_child(_scenery)
    _scenery.build(data, player.camera, player)
    if _passage_barrier_x > 0:
        _update_passage_camera()
    for shape in player.visual.get_children():
        shape.hide()
    var sprite := Knight.new()
    sprite.actor = player
    sprite.dust_tint = Color(Layout.PALETTE[data["realm"]], 0.47)
    sprite.texture = KNIGHT_SHEET
    player.visual.add_child(sprite)
    _style_interface()
    if progress.erase("room_arrival"):
        if (section in ["heaven", "abyss"]
                or (section == Layout.THEATRE_BACKSTAGE and entry == "right")
                or (section == "mortal" and entry == "backstage_left")):
            player.facing = -1.0
        _reveal_room(_room_cover(1.0, section, player.global_position))


func _process(_delta: float) -> void:
    if _passage_barrier_x > 0:
        _update_passage_camera()
    var room := current_room()
    if room != _displayed_room:
        _displayed_room = room
        _show_room_name(room)
    var closest: Dictionary = {}
    var distance_squared := Layout.GATE_REACH * Layout.GATE_REACH
    for route: Dictionary in data["routes"]:
        if route["hint"].is_empty():
            continue
        if route.has("arrival") and (route["x"] < _passage_barrier_x) != (player.position.x < _passage_barrier_x):
            continue
        var to_gate: float = player.position.distance_squared_to(Vector2(route["x"], route["floor"] - Layout.CHECKPOINT_HEIGHT))
        var route_reach: float = route.get("reach", Layout.GATE_REACH)
        if to_gate < minf(distance_squared, route_reach * route_reach):
            distance_squared = to_gate
            closest = route
    if closest != nearby_route:
        nearby_route = closest
        route_label.text = nearby_route.get("hint", "")
        route_label.reset_size()
        route_label.visible = not nearby_route.is_empty()
    if route_label.visible:
        _move_prompt(route_label, Vector2(nearby_route["x"],
            nearby_route["floor"] - nearby_route["prompt_height"] - 3.0))
        var direction: int = nearby_route.get("curtain_direction", 0)
        if (player.velocity.x * direction > 0 and player.is_on_floor()
                and absf(player.position.x - nearby_route["x"]) <= Layout.CURTAIN_WALK_REACH):
            _travel(nearby_route)
    if gap_label:
        gap_label.visible = absf(player.position.x - _gap_takeoff.x) <= 155.0
        if gap_label.visible:
            _move_prompt(gap_label, _gap_takeoff + Vector2(65.0, -57.0))


func _add_passage_barrier(x: int) -> void:
    var height: float = data["height"] + Layout.FLOOR
    var barrier := StaticBody2D.new()
    barrier.name = "PassageDoorBarrier"
    barrier.collision_layer = Constants.GROUND
    barrier.collision_mask = 0
    barrier.position = Vector2(x, Layout.FLOOR - height * 0.5)
    var collision := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(Layout.PASSAGE_DOOR_THICKNESS, height)
    collision.shape = shape
    barrier.add_child(collision)
    $Terrain.add_child(barrier)


func _add_theatre_stage() -> void:
    var stage := StaticBody2D.new()
    stage.name = "TheatreStage"
    stage.collision_layer = Constants.GROUND
    stage.collision_mask = 0
    stage.position = Vector2(Layout.THEATRE_STAGE.get_center())
    var collision := CollisionShape2D.new()
    var surface := RectangleShape2D.new()
    surface.size = Vector2(Layout.THEATRE_STAGE.size)
    collision.shape = surface
    # The stage supports actors above it while leaving the audience aisle open.
    collision.one_way_collision = true
    stage.add_child(collision)
    $Terrain.add_child(stage)


func _saved_position(raw: Variant) -> Vector2:
    var at := super._saved_position(raw)
    var clearance: float = Layout.PASSAGE_DOOR_THICKNESS * 0.5 + player.body_half_width() + 1.0
    var barriers: Array[int] = []
    if _passage_barrier_x > 0:
        barriers.append(_passage_barrier_x)
    if section == "mortal":
        # A save from the former hall-side corridor resumes inside the completed room.
        if at.x >= Layout.THEATRE_HALL_RIGHT_X and at.x < Layout.THEATRE_BACKSTAGE_DIVIDER_X:
            at.x = Layout.THEATRE_HALL_RIGHT_X - clearance
        barriers.append(Layout.THEATRE_HALL_RIGHT_X)
        barriers.append(Layout.THEATRE_BACKSTAGE_DIVIDER_X)
    for barrier_x in barriers:
        var distance := at.x - barrier_x
        if absf(distance) < clearance:
            at.x = barrier_x + (1.0 if distance >= 0.0 else -1.0) * clearance
    return at


func _update_passage_camera() -> void:
    var camera: Camera2D = player.camera
    var bounds: Array = data["camera_bounds"]
    var before_door: bool = player.position.x < _passage_barrier_x
    var left: int = bounds[0] if before_door else _passage_barrier_x
    var right: int = bounds[2]
    if before_door:
        right = Layout.THEATRE_EXTERIOR_CAMERA_RIGHT if section == "mortal" else _passage_barrier_x
    elif section == "mortal":
        if player.position.x < Layout.THEATRE_BACKSTAGE_DIVIDER_X:
            right = Layout.THEATRE_HALL_RIGHT_X
        else:
            left = Layout.THEATRE_BACKSTAGE_DIVIDER_X
    if camera.limit_left == left and camera.limit_right == right:
        return
    camera.limit_left = left
    camera.limit_right = right
    _scenery.show_theatre_exterior(before_door)
    camera.reset_smoothing()
    camera.force_update_scroll()


func _show_room_name(room: String) -> void:
    var realm: String = data["realm"]
    var place: String = Layout.NAMES.get(room, "回桥")
    location_label.text = "%s  /  %s" % [Layout.REALMS[realm], place] if realm in Layout.CHAPTER else place
    if _location_tween:
        _location_tween.kill()
    location_label.modulate.a = 1.0
    location_label.show()
    _location_tween = create_tween()
    _location_tween.tween_interval(1.65)
    _location_tween.tween_property(location_label, "modulate:a", 0.0, 0.35)
    _location_tween.tween_callback(location_label.hide)


func _move_prompt(label: Label, bottom_center: Vector2) -> void:
    var camera: Camera2D = player.camera
    var center := camera.get_screen_center_position()
    var half_view := get_viewport_rect().size * 0.5
    var margin := Vector2(8.0, 8.0)
    var target := bottom_center - Vector2(label.size.x * 0.5, label.size.y)
    label.position = target.clamp(center - half_view + margin, center + half_view - margin - label.size).round()


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("move_up") and not nearby_route.is_empty():
        get_viewport().set_input_as_handled()
        _travel(nearby_route)


func _travel(route: Dictionary) -> void:
    if finished or transferring or player.health <= 0:
        return
    if route["target"].is_empty():
        $PauseMenu.ending_heading = data["ending"]
        $PauseMenu.ending_message = data["ending_message"]
        _complete(player)
        return
    transferring = true
    var passage_door := route.has("arrival")
    var state: Dictionary
    if not passage_door:
        state = _snapshot()
        state["section"] = route["target"]
        state["entry"] = route["entry"]
        state.erase("position")
        state.erase("checkpoint")
        state["room_arrival"] = true
    var threshold := Vector2(route["x"], route["floor"] - minf(34.0, route["prompt_height"] * 0.5))
    var cover := _room_cover(0.0, route["target"], threshold)
    player.set_physics_process(false)
    var fade := create_tween()
    fade.tween_property(cover.material, "shader_parameter/progress", 1.0, 0.32).set_trans(Tween.TRANS_SINE)
    await fade.finished
    player.set_physics_process(true)
    if player.health <= 0:
        transferring = false
        _reveal_room(cover)
        return
    if passage_door:
        var arrival := Vector2(route["arrival"])
        player.global_position = arrival - Vector2(0.0, player.body_half_height())
        player.velocity = Vector2.ZERO
        player.facing = signf(arrival.x - route["x"])
        _update_passage_camera()
        if section == "mortal":
            cover.material.set_shader_parameter("threshold", _room_cover_focus(player.global_position))
        await _reveal_room(cover).finished
        transferring = false
        return
    var result := LevelManager.load_progress(state)
    if result != OK:
        transferring = false
        hud.show_notice("无法切换场景", error_string(result))
        _reveal_room(cover)


func _room_cover(progress_amount: float, destination: String, threshold: Vector2) -> ColorRect:
    var layer := CanvasLayer.new()
    layer.layer = 4
    add_child(layer)
    var cover := ColorRect.new()
    var viewport_size := get_viewport_rect().size
    var shade := Color("#121824")
    match destination:
        "S1", "S4", "mortal", Layout.THEATRE_BACKSTAGE:
            shade = Color("#142023")
        "S2":
            shade = Color("#111d23")
        "abyss", "return":
            shade = Color("#21131f")
    var material := ShaderMaterial.new()
    material.shader = DOOR_FADE
    material.set_shader_parameter("threshold", _room_cover_focus(threshold))
    material.set_shader_parameter("aspect", viewport_size.aspect())
    material.set_shader_parameter("shade", shade)
    material.set_shader_parameter("progress", progress_amount)
    cover.material = material
    layer.add_child(cover)
    cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
    cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    return cover


func _room_cover_focus(at: Vector2) -> Vector2:
    var in_view := get_viewport().get_canvas_transform() * at / get_viewport_rect().size
    return in_view.clamp(Vector2(0.06, 0.06), Vector2(0.94, 0.94))


func _reveal_room(cover: ColorRect) -> Tween:
    var fade := create_tween()
    fade.tween_property(cover.material, "shader_parameter/progress", 0.0, 0.38).set_trans(Tween.TRANS_SINE)
    fade.tween_callback(cover.get_parent().queue_free)
    return fade


func _snapshot() -> Dictionary:
    var state := super._snapshot()
    state["section"] = section
    state["entry"] = entry
    state["chapter_layout"] = CHAPTER_LAYOUT_VERSION
    state["profession_id"] = profession_id
    return state


## Change to a registered profession. Failed lookups preserve the current choice.
func set_profession(id: String) -> bool:
    if not _professions.get(id) is Dictionary:
        return false
    profession_id = id
    return true


## Give the character panel its own copy of the current profession data.
func get_current_profession() -> Dictionary:
    var definition: Dictionary = _professions.get(profession_id, {})
    return definition.duplicate(true)


func save_slot() -> String:
    return "descent"


func current_room() -> String:
    if section in Layout.CHAPTER:
        var index := clampi(floori(player.position.x / Layout.ROOM_STRIDE), 0, 3)
        var local_x: float = player.position.x - index * Layout.ROOM_STRIDE
        if local_x >= Layout.ROOM_WIDTH and index < data["passages"].size():
            var passage: String = data["passages"][index]["id"]
            if passage == Layout.THEATRE_BACKSTAGE:
                return "06" if player.position.x < Layout.THEATRE_BACKSTAGE_DIVIDER_X else "07"
            return passage
        return data["art"][index]
    return section


func _style_enemy(enemy: Node2D) -> void:
    var visual := enemy.get_node("Visual")
    for shape in visual.get_children():
        shape.hide()
    var sprite := Sentinel.new()
    sprite.actor = enemy as CharacterBody2D
    sprite.texture = SENTINEL_SHEET
    sprite.hframes = 4
    # 像素画放大必须用最近邻，否则边缘会糊。
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    # 脚底锚点：sentinel 每帧 38×32，不透明像素到第 29 行（贴图中线以上 14 像素）。
    # 让这一行正好落在碰撞体底边（body 半高 12.5），倍率再大脚也不会浮空或陷地——
    # BasicEnemy._apply_scale 会把 position 一起乘以倍率，公式对得上。
    sprite.position.y = -1.5
    visual.add_child(sprite)


func _style_pickup(pickup: Area2D) -> void:
    var texture: Texture2D = RELICS.get(pickup.ability_id)
    if not texture:
        return
    pickup.get_node("Visual").hide()
    pickup.get_node("Core").hide()
    var relic := Sprite2D.new()
    relic.texture = texture
    pickup.add_child(relic)
    var hover := pickup.create_tween().set_loops()
    hover.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    hover.tween_property(relic, "position:y", -3.0, 0.75)
    hover.tween_property(relic, "position:y", 3.0, 1.50)
    hover.tween_property(relic, "position:y", 0.0, 0.75)


func _checkpoint_title(id: String) -> String:
    return "存档  ·  " + id


func _checkpoint_beacon(area: Area2D) -> CanvasItem:
    var shrine := SAVE_SHRINE.instantiate() as Node2D
    shrine.position.y = Layout.CHECKPOINT_HEIGHT
    area.add_child(shrine)
    return shrine.get_node("Flame")


func _sign(title: String, at: Vector2, tint: Color) -> Label:
    var label := super._sign(title, at, tint)
    label.add_theme_color_override("font_outline_color", Color("#18202b"))
    label.add_theme_constant_override("outline_size", 5)
    return label


func _style_interface() -> void:
    var color: Color = Layout.PALETTE[data["realm"]]
    hud.get_node("Layout/Header").hide()
    hud.get_node("Layout/Top/Station").hide()
    var top: HBoxContainer = hud.get_node("Layout/Top")
    top.offset_left = 10
    top.offset_right = -10
    top.offset_top = 8
    top.offset_bottom = 31
    hud.health_label.add_theme_font_size_override("font_size", 12)
    hud.health_label.add_theme_stylebox_override("normal", HUD.descent_badge(Color("#eea49b")))
    hud.slots.add_theme_constant_override("separation", 5)
    hud.notice.offset_left = 10
    hud.notice.offset_top = 39
    var controls: Label = hud.get_node("Layout/Controls")
    controls.text = "M 地图   ·   Esc 暂停"
    controls.offset_right = -10
    controls.offset_top = -21
    controls.offset_bottom = -5
    controls.add_theme_font_size_override("font_size", 11)
    var room_caption := CenterContainer.new()
    hud.get_node("Layout").add_child(room_caption)
    room_caption.anchor_right = 1.0
    room_caption.offset_top = 8
    room_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    location_label = _badge(room_caption, color)
    $Signs.z_index = 8
    route_label = _badge($Signs, color)
    var gap: Vector2 = data["floor_gap"]
    if gap != Vector2.ZERO:
        _gap_takeoff = Vector2(gap.y, Layout.FLOOR)
        gap_label = _badge($Signs, color)
        gap_label.text = "←  空格 ×2"
        gap_label.reset_size()
    var map_layer := CanvasLayer.new()
    map_layer.layer = 6
    add_child(map_layer)
    var map := MapOverlay.new()
    map.level = self
    map_layer.add_child(map)
    map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var pause_menu := $PauseMenu
    pause_menu.heading.text = "暂停"
    pause_menu.resume_button.text = "继续探索"
    pause_menu.save_button.text = "保存进度"
    pause_menu.load_button.text = "读取存档"
    pause_menu.get_node("Overlay/Center/Card/Menu/Quit").text = "退出游戏"
    var menu: VBoxContainer = pause_menu.heading.get_parent()
    _pause_abilities = Label.new()
    _pause_abilities.add_theme_font_size_override("font_size", 12)
    _pause_abilities.add_theme_color_override("font_color", Color("#c8baaa"))
    menu.add_child(_pause_abilities)
    menu.move_child(_pause_abilities, 1)
    _refresh_pause_abilities()
    EventBus.ability_unlocked.connect(_refresh_pause_abilities)
    EventBus.level_completed.connect(_pause_abilities.hide)


func _refresh_pause_abilities(_id := "") -> void:
    _pause_abilities.text = hud.ability_summary()


func _badge(parent: Node, color: Color) -> Label:
    var label := Label.new()
    label.hide()
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_size_override("font_size", 12)
    label.add_theme_color_override("font_color", color)
    label.add_theme_stylebox_override("normal", HUD.descent_badge(color))
    parent.add_child(label)
    return label
