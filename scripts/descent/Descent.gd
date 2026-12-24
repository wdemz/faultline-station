extends "res://scripts/levels/Level.gd"
## Keep locomotion, combat and checkpoints from the existing platformer.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const ShortcutArt = preload("res://scripts/descent/ShortcutArt.gd")
const UpperRooms = preload("res://scripts/descent/UpperRooms.gd")
const SecretRooms = preload("res://scripts/descent/SecretRooms.gd")
const WaterCourt = preload("res://scripts/descent/WaterCourt.gd")
const West = preload("res://scripts/descent/StarTide.gd")
var _west: West
var _court: WaterCourt
var _secret: SecretRooms
var atlas = preload("res://scripts/descent/AtlasDiscovery.gd").new()
var _upper: UpperRooms
const HUD = preload("res://scripts/ui/HUD.gd")
const MapOverlay = preload("res://scripts/descent/DescentMap.gd")
const Journey = preload("res://scripts/journey/Journey.gd")
var journey: Journey
const Pilgrim = preload("res://scripts/descent/Pilgrim.gd")
const Knight = preload("res://scripts/player/Knight.gd")
const KnightPortrait = preload("res://scripts/ui/KnightPortrait.gd")
const Sentinel = preload("res://scripts/descent/Sentinel.gd")
const WorkshopPuzzle = preload("res://scripts/descent/WorkshopPuzzle.gd")
const Infirmary = preload("res://scripts/descent/Infirmary.gd")
const AnatomyFloor = preload("res://scripts/descent/AnatomyFloor.gd")
const HeavenHallStairs = preload("res://scripts/descent/HeavenHallStairs.gd")
const HeavenHallWaterCurtain = preload("res://scripts/descent/HeavenHallWaterCurtain.gd")
const HeavenHallLift = preload("res://scripts/descent/HeavenHallLift.gd")
const ChurchLiftPlatform = preload("res://scripts/descent/ChurchLiftPlatform.gd")
const ChurchRopePuzzle = preload("res://scripts/descent/ChurchRopePuzzle.gd")
const TreasuryPuzzle = preload("res://scripts/descent/TreasuryPuzzle.gd")
const TreasuryCanonHUD = preload("res://scripts/descent/TreasuryCanonHUD.gd")
const DOOR_FADE = preload("res://scripts/descent/DescentDoorFade.gdshader")
const PILGRIM_SHEET = preload("res://assets/descent/modules/pilgrim.png")
const SENTINEL_SHEET = preload("res://assets/descent/modules/sentinel.png")
const SAVE_SHRINE = preload("res://scenes/items/DescentSaveShrine.tscn")
const RELICS := {
    "double_jump": preload("res://assets/descent/modules/relic_double_jump.png"),
    "dash": preload("res://assets/descent/modules/relic_dash.png"),
    "wall_climb": preload("res://assets/descent/modules/relic_wall_climb.png"),
}
const PROFESSIONS_CONFIG := "res://config/descent_professions.json"
const ABYSS_FLOOR_LAYOUT_VERSION := 2
const ANATOMY_FLOOR_BROKEN := "anatomy_floor_broken"
const CELLAR_LIT := "cellar_lamp_lit"
const CHURCH_CRYSTAL_BROKEN := "church_crystal_broken"
const CHURCH_RELIEF_OPEN := "church_relief_open"
# The painted threshold is 53 logical pixels behind the floor's walking line.
const CHURCH_AISLE_DEPTH := 53.0
const CHURCH_AISLE_HALF_WIDTH := 48.0
const CHURCH_AISLE_SPEED := 66.0

@export var initial_section := "S3"
@export var start_at_piano := false
@export var start_at_infirmary := false
var section := "S3"
var entry := ""
var transferring := false
var location_label: Label
var route_label: Label
var _location_tween: Tween
var _pause_abilities: Label
var nearby_route: Dictionary = {}
var _displayed_room := ""
var _avatar: Pilgrim
@export var character_scale_key := ""
var profession_id := ""
var _professions: Dictionary = {}
var _profession_recipes: Dictionary = {}
var _base_player_tuning: Dictionary
var _passage_barriers: Array[int] = []
var _scenery: Node2D
var _shortcut_art: ShortcutArt
var _cage_landing := Vector2.ZERO
var _workshop: WorkshopPuzzle
var _infirmary: Infirmary
var _anatomy_floor: AnatomyFloor
var _anatomy_hint: Label
var _hall_stairs: HeavenHallStairs
var _hall_lift: HeavenHallLift
var _hall_lift_hint: Label
var _church_lift: ChurchLiftPlatform
var _church_puzzle: ChurchRopePuzzle
var _church_floor_hint: Label
var _church_pilgrim: Pilgrim
var _church_relief_revealed := false
var _walking_church_aisle := false
var _church_lift_arriving := false
var _church_lift_boarding := false
var _treasury: TreasuryPuzzle
var _treasury_switch_hint: Label
var _treasury_view := false
var _treasury_window: Window
var _previous_auto_accept_quit := true
var _quitting := false
var _previous_scale_mode: Window.ContentScaleMode
var _previous_scale_aspect: Window.ContentScaleAspect
var _previous_scale_stretch: Window.ContentScaleStretch


func _level_data() -> Dictionary:
    var stored: Variant = progress.get("section", initial_section)
    section = stored if stored in Layout.ROOMS else initial_section
    var arrival: Variant = progress.get("entry", "")
    entry = arrival if arrival is String else ""
    if section == "mortal":
        _migrate_workshop_progress()
    var catalog := Config.read(PROFESSIONS_CONFIG)
    _professions = catalog.get("professions", {})
    _profession_recipes = catalog.get("recipes", {})
    set_profession(catalog.get("default_profession", ""))
    var saved_profession: Variant = progress.get("profession_id")
    if saved_profession is String:
        set_profession(saved_profession)
    var layout := Layout.build(section, entry, profession_id, progress)
    if start_at_piano and progress.is_empty():
        layout["spawn"] = [Layout.TREASURY_START_X + TreasuryPuzzle.CROWN_PEDESTAL.x,
            Layout.FLOOR - Layout.CHECKPOINT_HEIGHT]
    if start_at_infirmary and progress.is_empty():
        layout["spawn"] = [Layout.INFIRMARY_START + 479, Layout.FLOOR - Layout.CHECKPOINT_HEIGHT]
    _passage_barriers = layout["passage_barriers"]
    var saved_layout: int = int(progress.get("chapter_layout", 0))
    if section in Layout.CHAPTER and saved_layout == 0:
        _restore_old_chapter_position()
    if saved_layout < Layout.TREASURY_LAYOUT_VERSION:
        TreasuryPuzzle.migrate_progress(progress, section)
    if section == "abyss" and saved_layout < ABYSS_FLOOR_LAYOUT_VERSION:
        _migrate_abyss_floor()
    # A pre-upgrade save can prove lamp activation only while this checkpoint is active.
    if section == "abyss" and progress.get("checkpoint") == Layout.CELLAR_CHECKPOINT:
        progress[ANATOMY_FLOOR_BROKEN] = true
        progress[CELLAR_LIT] = true
    return layout


func _restore_old_chapter_position() -> void:
    var point: Variant = progress.get("position")
    if point is not Array or point.size() != 2 or (point[0] is not float and point[0] is not int):
        return
    var x := float(point[0])
    if x >= 0.0 and x < 4 * Layout.ROOM_WIDTH:
        point[0] = Layout.chapter_x(x)
    else:
        progress.erase("position")


func _migrate_abyss_floor() -> void:
    var point: Variant = progress.get("position")
    if point is Array and point.size() == 2 and (point[0] is float or point[0] is int) \
            and (point[1] is float or point[1] is int):
        if point[0] >= 0 and point[0] < Layout.ANATOMY_X and point[1] >= 0 and point[1] < 360:
            point[1] += Layout.CELLAR_TOP
            progress[ANATOMY_FLOOR_BROKEN] = true
    if progress.get("checkpoint") in ["黑石祭坛", "地窖灯火"]:
        progress[ANATOMY_FLOOR_BROKEN] = true


func _migrate_workshop_progress() -> void:
    var old_layout: bool = progress.get("chapter_layout", 0) == 0
    var first_workshop_x := 2 * Layout.ROOM_WIDTH if old_layout else Layout.THEATRE_BACKSTAGE_DIVIDER_X
    var first_clinic_x := 3 * (Layout.ROOM_WIDTH if old_layout else Layout.ROOM_STRIDE)
    var point: Variant = progress.get("position")
    var x := -1.0
    if point is Array and point.size() == 2 and (point[0] is float or point[0] is int):
        x = float(point[0])
    if x >= first_clinic_x:
        section = Layout.CLINIC
        point[0] = x - first_clinic_x
        progress["workshop_hammer"] = true
        progress["workshop_glass_broken"] = true
    elif x >= first_workshop_x or entry == "backstage_right" or (
            x < 0.0 and progress.get("checkpoint") == Layout.WORKSHOP_CHECKPOINT):
        section = Layout.WORKSHOP
        progress.erase("position")
    if section != "mortal":
        entry = ""


func _ready() -> void:
    hud.descent_labels = true
    super._ready()
    get_window().title = "逐神终焉"
    player.camera.position_smoothing_enabled = true
    player.camera.position_smoothing_speed = 10.0
    player.camera.reset_smoothing()
    for barrier in _passage_barriers:
        _add_passage_barrier(barrier)
    if data["spiral"] or section in ["S3", "return"]:
        player.floor_snap_length = 5.0
    if data["spiral"]:
        player.camera.limit_top = -24
        player.camera.reset_smoothing()
    _build_scenery()
    if section == Layout.HEAVEN_HALL:
        _hall_stairs = HeavenHallStairs.new()
        _hall_stairs.name = "HeavenHallStairs"
        $Terrain.add_child(_hall_stairs)
        var saved_tier: Variant = progress.get("heaven_hall_tier", 0)
        _hall_stairs.build(player, int(saved_tier) if saved_tier is float or saved_tier is int else 0)
    if section == "mortal":
        _scenery.set_theatre_curtain_open(progress.get("theatre_curtain_open") == true, false)
    _update_passage_camera()
    for shape in player.visual.get_children():
        shape.hide()
    var sprite: Pilgrim
    if _uses_knight_avatar():
        sprite = Knight.new()
        sprite.name = "Knight"
    else:
        sprite = Pilgrim.new()
        sprite.texture = PILGRIM_SHEET
        sprite.hframes = 4
    sprite.actor = player
    _avatar = sprite
    _set_room_scale(current_room())
    sprite.dust_tint = Color(Layout.PALETTE[data["realm"]], 0.47)
    player.visual.add_child(sprite)
    _base_player_tuning = player.tuning
    _apply_profession_tuning()
    EventBus.item_collected.connect(func(_item: String) -> void: player.cue_action(&"pickup", 0.32))
    if section == Layout.HEAVEN_HALL:
        var water_curtain := HeavenHallWaterCurtain.new()
        water_curtain.name = "HeavenHallWaterCurtain"
        water_curtain.setup(sprite, _scenery.heaven_hall_pier)
        add_child(water_curtain)
        _hall_lift = HeavenHallLift.new()
        _hall_lift.name = "HeavenHallLift"
        add_child(_hall_lift)
        _hall_lift.build(sprite, water_curtain)
        player.attack_hit_frame.connect(_try_heaven_hall_lift)
        player.shot_released.connect(_try_heaven_hall_lift)
    player.slash.color = Color("#f8ddad99")
    _style_interface()
    journey = Journey.new()
    add_child(journey)
    journey.setup(self)
    atlas.attach(progress,journey.book)
    atlas.visit(current_room())
    Soundscape.enter(self)
    if section == "heaven":
        EventBus.item_collected.connect(func(id: String) -> void:
            if id == "double_jump_unlock" and save_progress()!=OK:
                journey.tell("二段跳已学会，保存失败，请按 F5 重试。"))
        _infirmary = Infirmary.new()
        _infirmary.position.x = Layout.INFIRMARY_START
        add_child(_infirmary)
        _infirmary.build(self, hud, _profession_recipes.get("infirmary_butterfly", {}))
    if _hall_lift:
        _hall_lift_hint = _badge($Signs, Color("#b0ebea"))
    if section == Layout.WORKSHOP:
        _workshop = WorkshopPuzzle.new()
        add_child(_workshop)
        _workshop.build(player, progress)
        _workshop.hammer_collected.connect(hud.show_notice.bind("拾取了修理锤", "靠近钟表台后方的大蓝窗，按 J 敲碎玻璃。"))
        _workshop.glass_broken.connect(_on_workshop_glass_broken)
    elif section == "abyss":
        _anatomy_floor = AnatomyFloor.new()
        _anatomy_floor.build(progress.get(ANATOMY_FLOOR_BROKEN) == true)
        $Terrain.add_child(_anatomy_floor)
        if _anatomy_floor.broken:
            _scenery.collapse_anatomy_stage(false)
        _anatomy_hint = _badge($Signs, Layout.PALETTE["abyss"])
        _anatomy_hint.text = "踩过裂石地板，进入地窖"
        _anatomy_hint.reset_size()
        _update_anatomy_camera()
        player.camera.reset_smoothing()
        player.camera.force_update_scroll()
    var room_arrival := progress.erase("room_arrival")
    if room_arrival and progress.erase("rose_arrival"):
        hud.show_notice("吊篮已落下","赐器室与玫瑰高廊可以双向往返。")
    if room_arrival and progress.erase("west_arrival"):
        hud.show_notice("回环贯通  ·  "+Layout.NAMES[entry],"两端可往返，室内捷径已开启。")
    if room_arrival and section==Layout.COURT and progress.erase("court_arrival"):
        var count := _court.lit.size()
        hud.show_notice("水灯  %d / 4  ·  "%count+Layout.PORT_NAMES[entry],
            "中央石台已升起，向上二段跳。" if count==4 else "水门已连通。靠近暗门可查看另一端的线索。")
    if room_arrival and progress.erase("new_secret_passage"):
        hud.show_notice("密道贯通  ·  "+Layout.NAMES[entry],"两端已连通，回访时可用检修道。")
    var room_wipe := Vector2(float(progress.get("room_wipe_x", 0)), float(progress.get("room_wipe_y", 0)))
    progress.erase("room_wipe_x")
    progress.erase("room_wipe_y")
    if section == "heaven":
        _treasury = TreasuryPuzzle.new()
        _treasury.name = "TreasuryPuzzle"
        _treasury.auto_start = start_at_piano
        add_child(_treasury)
        _treasury.build(player, progress)
        if _treasury_view:
            _frame_treasury(player.camera)
        _treasury.gravity_flipped.connect(hud.show_notice.bind("重力反转", "沿天花板走向中央神器。"))
        _treasury.artifact_touched.connect(_depart_through_treasury_circle, CONNECT_DEFERRED)
        _treasury.crown_collected.connect(_treasury_crown_collected)
        _treasury.exit_requested.connect(_leave_treasury)
        $PauseMenu.quit_action = _quit_treasury
        _previous_auto_accept_quit = get_tree().auto_accept_quit
        get_tree().auto_accept_quit = false
        get_tree().root.close_requested.connect(_quit_treasury)
        _treasury_switch_hint = _badge($Signs, Color("#b0ebea"))
        var score_hud := TreasuryCanonHUD.new()
        score_hud.name = "DancerHUD"
        hud.get_node("Layout").add_child(score_hud)
        score_hud.configure(_treasury)
        _church_puzzle = ChurchRopePuzzle.new()
        _church_puzzle.name = "ChurchRopePuzzle"
        add_child(_church_puzzle)
        var relief_open: bool = progress.get(CHURCH_RELIEF_OPEN) == true
        _church_puzzle.build(player, relief_open)
        _church_puzzle.lever_pulled.connect(func() -> void: progress[CHURCH_RELIEF_OPEN] = true)
        _church_puzzle.returned_after_pull.connect(_turn_church_relief)
        _scenery.set_church_relief_turn(1.0 if relief_open else 0.0)
        _church_relief_revealed = relief_open
        _church_pilgrim = sprite
        _church_floor_hint = _badge($Signs, Color("#e1bd83"))
        _church_floor_hint.hide()
        player.ground_motion = _walk_church_aisle
        player.died.connect(func() -> void: _walking_church_aisle = false)
        _walking_church_aisle = (relief_open and progress.get("church_aisle") == true
            and _at_church_aisle() and _church_aisle_depth() > 0.0
            and _church_aisle_depth() <= CHURCH_AISLE_DEPTH + 0.1)
        _update_church_perspective(1.0)
        hud.layer = 2
        # Older saves only recorded the lift arrival entry.
        if progress.get(CHURCH_CRYSTAL_BROKEN) == true or entry == Layout.CHURCH_LIFT_ENTRY:
            progress[CHURCH_CRYSTAL_BROKEN] = true
            _church_lift = ChurchLiftPlatform.new()
            _church_lift.name = "ChurchLiftCarriage"
            $Terrain.add_child(_church_lift)
            _update_church_camera()
        else:
            _scenery.set_church_overview(0.0)
        player.camera.reset_smoothing()
        player.camera.force_update_scroll()
        if room_arrival and entry == Layout.CHURCH_LIFT_ENTRY:
            _arrive_on_church_lift()
        elif room_arrival:
            _reveal_room(_room_cover(1.0, section, player.global_position))
            if entry == Layout.CHURCH_TREASURY_ENTRY:
                hud.show_notice("获得教堂钥匙", "法阵将你送回教堂。")
    elif room_arrival:
        if (section == "abyss" or (section == Layout.HEAVEN_HALL and entry == "cloister")
                or (section == Layout.WORKSHOP and entry == "clinic")
                or (section == Layout.THEATRE_BACKSTAGE and entry == "right")
                or (section == "mortal" and entry == "backstage_left")):
            player.facing = -1.0
        var cover := _room_cover(1.0, section, player.global_position, -room_wipe)
        if room_wipe.y>0. and section in ["mortal","abyss"]:
            $EchoLight.vista.passage()
        if section == Layout.CLINIC and entry not in ["shaft",Layout.COURT] and sprite is Knight:
            sprite.finish_vault()
            _reveal_room(cover, 0.10)
        else:
            _reveal_room(cover)


func _build_scenery() -> void:
    if section in Layout.WEST or section in Layout.WEST_MOUTHS:
        _west = West.new()
        _west.setup(self)
        add_child(_west)
        if section in Layout.WEST: return
    if section == Layout.COURT or section in Layout.PORTS or (section in Layout.HAUL and Layout.haul_open(progress)):
        _court = WaterCourt.new()
        _court.setup(self)
        add_child(_court)
        if section == Layout.COURT: return
    if section in Layout.SECRET_ROOMS or section in [Layout.THEATRE_BACKSTAGE,"abyss",Layout.ATTIC,"mortal"]:
        _secret = SecretRooms.new()
        _secret.setup(self)
        add_child(_secret)
        if section in Layout.SECRET_ROOMS: return
    if section in ["heaven","S4",Layout.ATTIC,Layout.WARD_LOFT]:
        _upper = UpperRooms.new()
        _upper.setup(self)
        add_child(_upper)
        if section in [Layout.ATTIC,Layout.WARD_LOFT]:
            return
    if section in ["mortal", Layout.WORKSHOP, Layout.CLINIC, "abyss", Layout.FLY_LOFT, Layout.BED_SHAFT]:
        _shortcut_art = ShortcutArt.new()
        _shortcut_art.setup(self)
        add_child(_shortcut_art)
        if section in [Layout.FLY_LOFT, Layout.BED_SHAFT]:
            return
    if section == Layout.GALLERY:
        var gallery := preload("res://scripts/descent/RoseGallery.gd").new()
        gallery.name = "RoseGallery"
        add_child(gallery)
        return
    # Sky Belfry supplies its own scenery and can skip the chapter's artwork.
    _scenery = load("res://scripts/descent/DescentScenery.gd").new()
    add_child(_scenery)
    _scenery.build(data, player.camera, player)


func _exit_tree() -> void:
    _restore_treasury_window()
    if _treasury:
        get_tree().auto_accept_quit = _previous_auto_accept_quit
        get_tree().root.close_requested.disconnect(_quit_treasury)
    super._exit_tree()


func _physics_process(delta: float) -> void:
    super._physics_process(delta)
    if _anatomy_floor and player.health > 0 and _is_on_abyss_lower_floor(player.position):
        _wrap_abyss_position()
    if _anatomy_floor and player.health > 0 and _standing_on_floor(Layout.FLOOR):
        var local_x: float = player.position.x - Layout.ANATOMY_SLAB.position.x
        if _anatomy_floor.break_underfoot(local_x, player.body_half_width()):
            progress[ANATOMY_FLOOR_BROKEN] = true
            _scenery.collapse_anatomy_stage(true)


func _process(delta: float) -> void:
    if _treasury:
        _treasury.enabled = not transferring and not finished
    if _church_puzzle:
        _church_puzzle.enabled = not transferring and not finished
        _update_church_camera()
        _update_church_perspective(delta)
        _update_church_floor_prompt()
    _update_passage_camera()
    if _treasury:
        _update_treasury_prompt()
    if _hall_lift:
        _update_hall_lift_prompt()
    if _anatomy_floor:
        _update_anatomy_camera()
        var slab := Layout.ANATOMY_SLAB.get_center()
        _anatomy_hint.visible = (not _anatomy_floor.broken
            and absf(player.position.x - slab.x) < 164.0 and player.position.y < Layout.FLOOR)
        if _anatomy_hint.visible:
            _move_prompt(_anatomy_hint, Vector2(slab.x, Layout.FLOOR - 72))
    var room := current_room()
    if room != _displayed_room:
        _displayed_room = room
        _set_room_scale(room)
        _show_room_name(room)
    var closest: Dictionary = {}
    var distance_squared := INF
    var player_segment := _passage_segment(player.position.x)
    for route: Dictionary in data["routes"]:
        if section == "B2" and journey.foe:
            break
        if transferring or finished or (_workshop and _workshop.is_striking) or (_treasury and _treasury.inverted):
            break
        if route["hint"].is_empty():
            continue
        if (route.target==Layout.GALLERY or section==Layout.GALLERY or route.get("cache_id")==Layout.ROSE_WINDOW) \
                and not _standing_on_floor(route.floor):
            continue
        if section in Layout.WEST or route.target in Layout.WEST:
            if not _standing_on_floor(route.floor): continue
        if (route.target==Layout.COURT or section==Layout.COURT) and not _standing_on_floor(route.floor):
            continue
        if route.has("seal") and not _secret.show_seal_hint():
            continue
        if route.get("theatre_curtain", false) and not _standing_on_floor(Layout.FLOOR):
            continue
        if route.has("arrival") and _passage_segment(route["x"]) != player_segment:
            continue
        var to_gate: float = player.position.distance_squared_to(Vector2(route["x"], route["floor"] - Layout.CHECKPOINT_HEIGHT))
        var route_reach: float = route.get("reach", Layout.GATE_REACH)
        if to_gate < minf(distance_squared, route_reach * route_reach):
            distance_squared = to_gate
            closest = route
    atlas.observe(self,room,closest)
    if section=="heaven" and closest.get("entry")==Layout.GALLERY_WARD and closest.floor==Layout.FLOOR:
        closest.locked_hint = "二段跳登上窗台  ·  在高处按 W" if AbilityManager.has_ability("double_jump") else "窗台太高  ·  回赐器室左侧找二段跳"
    if closest != nearby_route or (closest.has("lock") and not closest.lock.is_empty()
            and not (section=="bridge_gate" and closest.target==Layout.PORT and progress.get("tide_reveal")!=true)
            and route_label.text != (closest.hint if _route_unlocked(closest) else closest.locked_hint)):
        nearby_route = closest
        _update_route_prompt()
    if route_label.visible:
        var clearance := 108.0 if _treasury_view or section in ["S1","S2","S4","clinic"] or nearby_route["target"]=="S1" else 72.0
        _move_prompt(route_label, Vector2(nearby_route["x"],
            nearby_route["floor"] - maxf(clearance, nearby_route["prompt_height"]) - 3.0))
        var direction: int = nearby_route.get("walk_direction", 0)
        if (_route_unlocked(nearby_route) and player.velocity.x * direction > 0 and player.is_on_floor()
                and absf(player.position.x - nearby_route["x"]) <= Layout.WALK_GATE_REACH):
            _travel(nearby_route)


func _standing_on_floor(floor_y: float) -> bool:
    var feet_y: float = player.position.y + player.body_half_height()
    return player.is_on_floor() and absf(feet_y - floor_y) < 2.0


## The scene takes over motion during travel. No buffered sword hit or dash
## should resume on the other side of a doorway or at the top of a lift.
func _begin_transfer(action: StringName, seconds: float) -> void:
    transferring = true
    player.set_physics_process(false)
    player.velocity = Vector2.ZERO
    player.cancel_actions()
    player.cue_action(action, seconds)


func _depart_through_treasury_circle(at: Vector2) -> void:
    if transferring or finished or player.health <= 0:
        return
    _begin_transfer(&"pickup", 0.64)
    _refresh_pause_abilities()
    hud.show_notice("获得教堂钥匙", "传送法阵正在开启。")
    var cover := _room_cover(0.0, "heaven", at)
    var fade := create_tween()
    fade.tween_property(_treasury, "portal_amount", 1.0, 0.48)
    fade.tween_property(cover.material, "shader_parameter/progress", 1.0, 0.38).set_trans(Tween.TRANS_SINE)
    await fade.finished
    var state := _snapshot()
    state["entry"] = Layout.CHURCH_TREASURY_ENTRY
    state["room_arrival"] = true
    state.erase(TreasuryPuzzle.GRAVITY_FLAG)
    state.erase("position")
    state.erase("checkpoint")
    var result := LevelManager.load_progress(state)
    if result != OK:
        player.set_physics_process(true)
        transferring = false
        _treasury.retry_portal()
        hud.show_notice("传送暂时中断", "离开神器后再次触碰即可重试。")
        _reveal_room(cover)


func _update_hall_lift_prompt() -> void:
    var center := HeavenHallLift.FLOOR_HOME
    _hall_lift_hint.visible = (not transferring and player.health > 0 and not journey.foe
        and absf(player.position.x - center.x) < 89.0)
    if not _hall_lift_hint.visible:
        return
    var prompt := "站上圆台，让镜像靠近水晶球"
    if _hall_lift.can_strike():
        prompt = "J  让镜像击碎水晶球"
    elif _hall_lift.is_boarded():
        prompt = "让镜像靠近并面向水晶球"
    if _hall_lift_hint.text != prompt:
        _hall_lift_hint.text = prompt
        _hall_lift_hint.reset_size()
    _move_prompt(_hall_lift_hint, center + Vector2(0, 53))


func _try_heaven_hall_lift(_bounds: Rect2) -> void:
    if transferring or finished or not _hall_lift.can_strike():
        return
    transferring = true
    # Stop motion on this physics tick so a simultaneous dash cannot move
    # the knight off the carriage between the hit and the transfer.
    _hall_lift.ride()
    var cover := _room_cover(0.0, "heaven", HeavenHallLift.FLOOR_HOME)
    var fade := create_tween()
    fade.tween_interval(HeavenHallLift.FADE_START)
    fade.tween_property(cover.material, "shader_parameter/progress", 1.0, HeavenHallLift.FADE_TIME)
    await fade.finished

    var state := _snapshot()
    var offset: float = player.position.x - HeavenHallLift.FLOOR_HOME.x
    state[CHURCH_CRYSTAL_BROKEN] = true
    state["section"] = "heaven"
    state["entry"] = Layout.CHURCH_LIFT_ENTRY
    state["position"] = [Layout.CHURCH_LIFT_FEET.x + offset, Layout.CHURCH_LIFT_FEET.y - player.body_half_height()]
    state.erase("checkpoint")
    state["room_arrival"] = true
    var result := LevelManager.load_progress(state)
    if result != OK:
        _hall_lift.reset_ride()
        transferring = false
        hud.show_notice("电梯暂时无法抵达教堂", error_string(result))
        _reveal_room(cover)


func _arrive_on_church_lift() -> void:
    _begin_transfer(&"interact", 0.73)
    _church_lift_arriving = true
    var landing: Vector2 = player.position
    var rest := _church_lift.position.y
    var drop := 29.0
    player.position.y -= drop
    _church_lift.move_to(rest - drop)
    player.camera.force_update_scroll()
    _reveal_room(_room_cover(1.0, section, Layout.CHURCH_LIFT_FEET))
    var lift := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    lift.tween_method(_church_lift.move_to, rest - drop, rest, 0.73)
    lift.tween_property(player, "position", landing, 0.73)
    await lift.finished
    player.set_physics_process(true)
    _church_lift_arriving = false
    transferring = false


func _can_board_church_lift() -> bool:
    return _church_lift != null and not transferring and not finished \
        and not _church_puzzle.active and not _walking_church_aisle and player.health > 0 \
        and _standing_on_floor(Layout.FLOOR) and absf(player.position.x - Layout.CHURCH_LIFT_FEET.x) <= 48.0


func _board_church_lift() -> void:
    _begin_transfer(&"interact", 0.62)
    _church_lift_boarding = true
    var rest := Layout.CHURCH_LIFT_FEET.y
    var bottom := float(Layout.FLOOR)
    var lift := create_tween().set_trans(Tween.TRANS_SINE)
    lift.tween_method(_church_lift.move_to, rest, bottom, 0.84)
    lift.tween_property(player, "position:x", Layout.CHURCH_LIFT_FEET.x, 0.18)
    lift.tween_method(_lift_church_player, bottom, rest, 1.16)
    await lift.finished
    player.set_physics_process(true)
    _church_lift_boarding = false
    transferring = false


func _lift_church_player(sole_y: float) -> void:
    _church_lift.move_to(sole_y)
    player.position.y = sole_y - player.body_half_height()


func _turn_church_relief() -> void:
    var turn := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    turn.tween_method(_scenery.set_church_relief_turn, 0.0, 1.0, 0.84)
    turn.tween_callback(func() -> void:
        _church_relief_revealed = true
        hud.show_notice("墙壁浮雕已转开", "走到中央过道，按住 W 靠近钥匙孔。")
    )


func _at_church_aisle() -> bool:
    return absf(player.position.x - Layout.CHURCH_LIFT_FEET.x) <= CHURCH_AISLE_HALF_WIDTH


func _church_aisle_depth() -> float:
    return Layout.FLOOR - player.position.y - player.body_half_height()


func _walk_church_aisle(direction: float, delta: float, grounded: bool, may_step: bool) -> bool:
    if not may_step or transferring or finished or _church_puzzle.active:
        _walking_church_aisle = false
        return false
    var forward := Input.get_axis("move_down", "move_up")
    if not _walking_church_aisle and not (_church_relief_revealed and forward > 0.0
            and grounded and _at_church_aisle() and absf(_church_aisle_depth()) < 2.0):
        return false

    var depth := clampf(_church_aisle_depth() + forward * CHURCH_AISLE_SPEED * delta, 0.0, CHURCH_AISLE_DEPTH)
    var half_width := lerpf(CHURCH_AISLE_HALF_WIDTH, 10.0, depth / CHURCH_AISLE_DEPTH)
    var center_x := Layout.CHURCH_LIFT_FEET.x
    var at: Vector2 = player.position
    var next_x := clampf(at.x + direction * CHURCH_AISLE_SPEED * delta, center_x - half_width, center_x + half_width)
    var next_y: float = Layout.FLOOR - player.body_half_height() - depth
    player.move_and_collide(Vector2(next_x, next_y) - at)
    player.velocity = (player.position - at) / delta
    if not is_zero_approx(direction):
        player.facing = signf(direction)
    _walking_church_aisle = depth > 0.0
    return true


func _update_church_perspective(delta: float) -> void:
    var size := 1.0
    if _walking_church_aisle:
        size = lerpf(1.0, 0.68, clampf(_church_aisle_depth() / CHURCH_AISLE_DEPTH, 0.0, 1.0))
    _church_pilgrim.perspective_scale = move_toward(_church_pilgrim.perspective_scale, size, 2.4 * delta)


func _update_church_floor_prompt() -> void:
    var board := _can_board_church_lift()
    var enter: bool = (_church_relief_revealed and not transferring and not finished and not _church_puzzle.active
        and player.health > 0 and _standing_on_floor(Layout.FLOOR) and _at_church_aisle())
    var message := ""
    var at := Vector2(Layout.CHURCH_LIFT_FEET.x, Layout.FLOOR - 72.0)
    if _walking_church_aisle:
        message = "W  前进 · S  后退" if _church_aisle_depth() < CHURCH_AISLE_DEPTH - 0.5 else "S  退回过道入口"
        at.y = Layout.FLOOR + 29.0
    elif enter:
        message = "W  走向钥匙孔 · E  乘环形电梯" if board else "W  走向钥匙孔"
    elif board and not _church_relief_revealed:
        message = "W  乘环形电梯"
    _church_floor_hint.visible = not message.is_empty()
    if _church_floor_hint.visible:
        if _church_floor_hint.text != message:
            _church_floor_hint.text = message
            _church_floor_hint.reset_size()
        _move_prompt(_church_floor_hint, at)


func _update_church_camera() -> void:
    if _treasury_view or (not _church_lift and not _church_relief_revealed):
        return
    var camera: Camera2D = player.camera
    var church_center := Layout.CHURCH_LIFT_FEET.x
    var distance := absf(player.position.x - church_center)
    var overview := 1.0 - smoothstep(160.0, 260.0, distance)
    var follow := smoothstep(160.0, Layout.ROOM_WIDTH * 0.5, distance)
    var viewport_size := get_viewport_rect().size
    var panorama_size := Vector2(960, camera.limit_bottom - Layout.CHURCH_OVERVIEW_TOP)
    var fit := viewport_size / panorama_size
    var zoom := lerpf(1.0, minf(1.0, maxf(fit.x, fit.y)), overview)
    camera.zoom = Vector2.ONE * zoom
    camera.limit_top = Layout.CHURCH_OVERVIEW_TOP if overview > 0.0 else data["camera_bounds"][1]
    camera.position.x = (church_center - player.position.x) * (1.0 - follow)
    # Keep the floor along the bottom edge as the frame opens upward into the vault.
    var floor_center := camera.limit_bottom - viewport_size.y * 0.5 / zoom
    camera.position.y = floor_center - player.position.y if overview > 0.0 else 0.0
    _scenery.set_church_overview(1.0 - smoothstep(260.0, Layout.ROOM_WIDTH * 0.5, distance))


func _is_on_abyss_lower_floor(at: Vector2) -> bool:
    return at.y > Layout.FLOOR + 22 and progress.get(ANATOMY_FLOOR_BROKEN) == true


func _wrap_abyss_position() -> void:
    var x: float = player.position.x
    if x >= Layout.ABYSS_LOOP_START and x < Layout.ABYSS_LOOP_END:
        return
    var camera: Camera2D = player.camera
    var screen_center := camera.get_screen_center_position()
    player.position.x = Layout.abyss_loop_x(x)
    player.reset_physics_interpolation()

    # Both copies show the same corridor here. Shift the camera's smoothed center
    # by the same distance so its current lead or lag survives the wrap.
    var follow_position := camera.position
    camera.position.x = screen_center.x - x
    camera.reset_smoothing()
    camera.position = follow_position


func _update_anatomy_camera() -> void:
    var camera: Camera2D = player.camera
    var lower_floor := _is_on_abyss_lower_floor(player.position)
    camera.limit_left = -Layout.ABYSS_LOOP_PASSAGE_WIDTH if lower_floor else Layout.ANATOMY_X
    camera.limit_right = Layout.ABYSS_LOOP_LENGTH if lower_floor else Layout.ABYSS_ROOM_END
    camera.limit_bottom = Layout.CELLAR_BOTTOM if lower_floor else int(data["height"])
    # Let the camera finish following the drop before holding the lower floor in frame.
    var screen_top := camera.get_screen_center_position().y - get_viewport_rect().size.y * 0.5
    if not lower_floor:
        camera.limit_top = 0
    elif screen_top >= Layout.CELLAR_TOP - 1 or player.position.x < Layout.ANATOMY_X:
        camera.limit_top = Layout.CELLAR_TOP


func _update_route_prompt() -> void:
    route_label.text = nearby_route.get("hint", "")
    if section=="bridge_gate" and nearby_route.get("target")==Layout.PORT and progress.get("tide_reveal")!=true:
        route_label.text = "潮纹遇风而动  ·  按 K 冲过水雾" if AbilityManager.has_ability("dash") else "潮纹遇风而动  ·  需要冲刺"
    elif nearby_route.has("seal"):
        route_label.text = _secret.prompt(nearby_route)
    elif nearby_route.has("locked_hint") and not _route_unlocked(nearby_route):
        route_label.text = nearby_route.locked_hint
    elif not _route_unlocked(nearby_route):
        route_label.text = "面向蓝窗，按 J 敲碎玻璃" if _workshop.has_hammer else "回钟表台旁拾取修理锤"
    if nearby_route.get("theatre_curtain", false) and progress.get("theatre_curtain_open") == true:
        route_label.text = "W  合上戏幕"
    route_label.reset_size()
    route_label.visible = not nearby_route.is_empty()


func _route_unlocked(route: Dictionary) -> bool:
    if route.get("target")==Layout.WELL and section!=Layout.WELL:
        return Layout.well_open(progress)
    if route.get("target")==Layout.PORT and section=="bridge_gate" and progress.get("tide_reveal")!=true:
        return false
    if section==Layout.COURT and route.get("target","") in Layout.PORTS:
        return route.target in _court.lit
    if route.has("seal"):
        return _secret.can_enter()
    match route.get("lock",""):
        "rose_latch":
            return journey.book.gallery_open()
        Layout.CAGE_OPEN, Layout.LADDER_OPEN, Layout.HOIST_OPEN:
            return progress.get(route.lock) == true
        "dash", "wall_climb", "double_jump":
            return AbilityManager.has_ability(route.lock)
    return not route.get("requires_glass_broken", false) or progress.get("workshop_glass_broken") == true


func _on_workshop_glass_broken() -> void:
    _update_route_prompt()
    hud.show_notice("玻璃已碎", "按 W 翻过窗框，进入诊所。")


func _add_passage_barrier(x: int) -> void:
    var height: float = data["height"] + Layout.FLOOR
    var barrier := StaticBody2D.new()
    barrier.name = "PassageDoorBarrier%d" % x
    barrier.collision_layer = Constants.GROUND
    barrier.collision_mask = 0
    barrier.position = Vector2(x, Layout.FLOOR - height * 0.5)
    var collision := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(Layout.PASSAGE_DOOR_THICKNESS, height)
    collision.shape = shape
    barrier.add_child(collision)
    $Terrain.add_child(barrier)


func _saved_position(raw: Variant) -> Vector2:
    var at := super._saved_position(raw)
    if section == "abyss":
        if _is_on_abyss_lower_floor(at):
            at.x = Layout.abyss_loop_x(at.x)
            at.y = minf(at.y, Layout.CELLAR_FLOOR - player.body_half_height())
        elif at.x < Layout.ANATOMY_X or at.x >= Layout.ABYSS_ROOM_END or at.y >= float(data["height"]):
            return _checkpoint_position()
    var clearance: float = Layout.PASSAGE_DOOR_THICKNESS * 0.5 + player.body_half_width() + 1.0
    for barrier in _passage_barriers:
        var distance := at.x - barrier
        if absf(distance) < clearance:
            at.x = barrier + (1.0 if distance >= 0.0 else -1.0) * clearance
    return at


func _passage_segment(x: float) -> int:
    for index in _passage_barriers.size():
        if x < _passage_barriers[index]:
            return index
    return _passage_barriers.size()


func _update_passage_camera() -> void:
    if _passage_barriers.is_empty():
        return
    var camera: Camera2D = player.camera
    var bounds: Array = data["camera_bounds"]
    var segment := _passage_segment(player.position.x)
    var left: int = bounds[0] if segment == 0 else _passage_barriers[segment - 1]
    var right: int = bounds[2] if segment == _passage_barriers.size() else _passage_barriers[segment]
    var treasury := section == "heaven" and segment == 1
    if treasury:
        if not _treasury_view:
            _treasury_window = get_window()
            _previous_scale_mode = _treasury_window.content_scale_mode
            _previous_scale_aspect = _treasury_window.content_scale_aspect
            _previous_scale_stretch = _treasury_window.content_scale_stretch
            # Keep the 640 x 360 layout, but draw the articulated brass at window resolution.
            _treasury_window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
            _treasury_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
            _treasury_window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
            _scenery.show_treasury_approach(false)
        _treasury_view = true
        _frame_treasury(camera)
        return
    if _treasury_view:
        _treasury_view = false
        _restore_treasury_window()
        camera.position = Vector2.ZERO
        camera.zoom = Vector2.ONE
        camera.limit_top = bounds[1]
        camera.limit_bottom = bounds[3]
        camera.position_smoothing_enabled = true
    if segment == 0:
        match section:
            "heaven":
                right = Layout.ARCADE_CAMERA_RIGHT
            "mortal":
                right = Layout.THEATRE_EXTERIOR_CAMERA_RIGHT
    if camera.limit_left == left and camera.limit_right == right:
        return
    camera.limit_left = left
    camera.limit_right = right
    _scenery.show_theatre_exterior(segment == 0)
    _scenery.show_treasury_approach(segment == 0)
    camera.reset_smoothing()
    camera.force_update_scroll()


func _frame_treasury(camera: Camera2D) -> void:
    var frame := Rect2(Vector2(Layout.TREASURY_START_X, 0) + TreasuryPuzzle.ART_ORIGIN, TreasuryPuzzle.FRAME_SIZE)
    var view_size := get_viewport_rect().size
    var fit := view_size / frame.size
    var zoom := maxf(fit.x, fit.y)
    var focus := _treasury.dance_focus() if _treasury else 0.0
    zoom *= 1.0 + focus
    var half_view := view_size * 0.5 / zoom
    var center := frame.get_center()
    var horizontal_slack := maxf(0.0, frame.size.x * 0.5 - half_view.x)
    center.x += clampf(player.position.x - center.x, -horizontal_slack, horizontal_slack)
    if focus > 0.0:
        var stage := _treasury.to_global(TreasuryPuzzle.CROWN_PEDESTAL)
        stage.x += clampf(player.position.x - stage.x, -180.0, 180.0) * 0.4
        center = center.lerp(stage, focus)
        center.x = clampf(center.x, frame.position.x + half_view.x, frame.end.x - half_view.x)
    camera.zoom = Vector2.ONE * zoom
    camera.limit_left = floori(frame.position.x)
    camera.limit_right = ceili(frame.end.x)
    camera.limit_top = floori(frame.position.y)
    camera.limit_bottom = ceili(frame.end.y)
    camera.position_smoothing_enabled = false
    camera.global_position = center
    camera.force_update_scroll()


func _restore_treasury_window() -> void:
    if not is_instance_valid(_treasury_window):
        return
    _treasury_window.content_scale_mode = _previous_scale_mode
    _treasury_window.content_scale_aspect = _previous_scale_aspect
    _treasury_window.content_scale_stretch = _previous_scale_stretch
    _treasury_window = null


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
    var half_view := get_viewport_rect().size * 0.5 / camera.zoom
    var margin := Vector2(8.0, 8.0)
    var size := label.size * label.scale
    var target := bottom_center - Vector2(size.x * 0.5, size.y)
    label.position = target.clamp(center - half_view + margin, center + half_view - margin - size).round()


func _update_treasury_prompt() -> void:
    if not _treasury.gravity_switch_available():
        _treasury_switch_hint.hide()
        return
    _treasury_switch_hint.text = "W  反转重力"
    _treasury_switch_hint.show()
    _treasury_switch_hint.reset_size()
    _treasury_switch_hint.scale = Vector2.ONE / player.camera.zoom
    _move_prompt(_treasury_switch_hint, _treasury.to_global(TreasuryPuzzle.SWITCH - Vector2(0, 62)))


func _treasury_crown_collected() -> void:
    player.cue_action(&"pickup", 0.52)
    journey.collect("03")
    hud.show_notice("获得宝石皇冠", "")
    _refresh_pause_abilities()


func _leave_treasury() -> void:
    for route: Dictionary in data["routes"]:
        if route["x"] == Layout.TREASURY_ARCH_X and route.has("arrival"):
            _travel(route)
            return


func _quit_treasury() -> void:
    if _quitting:
        return
    _quitting = true
    var tree := get_tree()
    if _treasury.contains(player.global_position.x):
        tree.paused = true
        $PauseMenu.set_process_unhandled_input(false)
        _treasury.stop_audio_for_quit()
        # Allow the audio thread to process the stop requests before the tree is destroyed.
        var deadline := Time.get_ticks_msec() + 150
        while Time.get_ticks_msec() < deadline:
            await tree.process_frame
    tree.quit()


func _unhandled_input(event: InputEvent) -> void:
    if _infirmary and _infirmary.handle_input(event):
        get_viewport().set_input_as_handled()
        return
    if _treasury and not transferring and not finished and not event.is_echo():
        if (event.is_action_pressed("move_up") and _treasury.press_gravity_switch()) \
                or _treasury.handle_canon_choice(event):
            get_viewport().set_input_as_handled()
            return
    if _church_puzzle and not transferring and not finished:
        if _church_puzzle.handle_input(event):
            get_viewport().set_input_as_handled()
            return
        var lift_action := "interact" if _church_relief_revealed else "move_up"
        if event.is_action_pressed(lift_action) and _can_board_church_lift():
            get_viewport().set_input_as_handled()
            _board_church_lift()
            return
    if event.is_action_pressed("move_up") and not nearby_route.is_empty():
        get_viewport().set_input_as_handled()
        _travel(nearby_route)


func _ride_cage(up: bool) -> void:
    var start := Layout.CELLAR_FLOOR if up else Layout.CAGE_TOP
    var end := Layout.CAGE_TOP if up else Layout.CELLAR_FLOOR
    var feet: float = player.body_half_height()
    _cage_landing = Vector2(450 if up else Layout.CAGE_X, end - feet)
    _begin_transfer(&"interact", 0.3)
    var ride := create_tween().set_trans(Tween.TRANS_SINE)
    if _shortcut_art.cage_y != start:
        ride.tween_property(_shortcut_art, "cage_y", float(start), 0.65)
    ride.tween_property(player, "position", Vector2(Layout.CAGE_X, start-feet), 0.26)
    ride.tween_property(_shortcut_art, "cage_y", float(end), 1.55)
    ride.parallel().tween_property(player, "position:y", end-feet, 1.55)
    ride.tween_property(player, "position", _cage_landing, 0.18)
    await ride.finished
    _cage_landing = Vector2.ZERO
    player.set_physics_process(true)
    transferring = false


func _travel(route: Dictionary) -> void:
    if finished or transferring or player.health <= 0 or not _route_unlocked(route):
        return
    if _workshop and _workshop.is_striking:
        return
    if _church_puzzle and _church_puzzle.active:
        return
    if route.get("shortcut",false):
        if journey.foe or journey.rite >= 0 or not _standing_on_floor(route.floor):
            return
        if route.has("cache_id"):
            _upper.read_inscription(route)
            _update_route_prompt()
            return
        if route.has("lens"):
            _court.take_lens(route)
            return
        if route.has("west_action"):
            _west.activate(route)
            return
        if route.has("ride"):
            _ride_cage(route.floor == Layout.CELLAR_FLOOR)
            return
        if route.has("release"):
            progress[route.release] = true
            if save_progress() != OK:
                progress.erase(route.release)
                hud.show_notice("捷径未保存", "请确认存档目录可写，再按 W 重试。")
                return
    if section == "B2" and journey.foe:
        journey.tell("离开桥心可中止挑战，再选择去路。")
        return
    var reach_direction := signf(route["x"] - player.position.x)
    if reach_direction != 0.0:
        player.facing = reach_direction
    if route.get("theatre_curtain", false):
        if _standing_on_floor(Layout.FLOOR):
            player.cancel_actions()
            player.cue_action(&"interact", 0.4)
            var curtain_open: bool = progress.get("theatre_curtain_open") != true
            progress["theatre_curtain_open"] = curtain_open
            _scenery.set_theatre_curtain_open(curtain_open)
            _update_route_prompt()
        return
    if route["target"].is_empty():
        _begin_transfer(&"interact", 0.4)
        await get_tree().create_timer(0.4, false).timeout
        $PauseMenu.ending_heading = data["ending"]
        $PauseMenu.ending_message = data["ending_message"]
        var book := journey.book
        if section == "E3" and book.unbound:
            $PauseMenu.ending_message = "剑落下时，十二双眼睛合上了。你走向无人注视的黎明。"
        elif section == "E3" and book.ARTIFACTS.keys().all(func(key): return key in book.records):
            $PauseMenu.ending_message = "四件神器奏响终音，桥下的人第一次抬起了头。"
        $PauseMenu.ending_message += "\n圣器 %d / 12   ·   %s" % [book.records.size(), book.time_text()]
        _complete(player)
        return
    var passage_door := route.has("arrival")
    var state: Dictionary
    if not passage_door:
        state = _snapshot()
        state["section"] = route["target"]
        state["entry"] = route["entry"]
        state.erase("position")
        state.erase("checkpoint")
        state["room_arrival"] = true
        if route.has("release") and route.target==Layout.COURT:
            state.court_arrival = true
        if route.get("release")==Layout.HOIST_OPEN:
            state.rose_arrival = true
        if route.has("release") and section in Layout.SECRET_ROOMS:
            state["new_secret_passage"] = true
        if route.has("release") and section in Layout.WEST:
            state.west_arrival = true
    var threshold := Vector2(route["x"], route["floor"] - minf(34.0, route["prompt_height"] * 0.5))
    var through_window: bool = route.get("requires_glass_broken", false)
    if through_window:
        threshold = Layout.WORKSHOP_WINDOW - Vector2(0, 22)
    var wipe := Vector2(float(route.get("walk_direction", 0)), 0.0)
    if (route["target"] in ["S1", "S2"] and section != "S4") or (data.spiral and route.target in ["mortal","abyss"]):
        wipe = Vector2.DOWN
    if not passage_door and wipe != Vector2.ZERO:
        state["room_wipe_x"] = wipe.x
        state["room_wipe_y"] = wipe.y
    var cover := _room_cover(0.0, route["target"], threshold, wipe)
    _begin_transfer(&"vault" if through_window else &"interact", Knight.VAULT_TIME if through_window else 0.32)
    var fade := create_tween()
    if through_window and player.attack_in_sprite:
        var origin: Vector2 = player.position
        player.motion_action = &"vault"
        player.motion_progress = 0.0
        fade.tween_method(_vault_to_sill.bind(origin), 0.0, 0.70, Knight.VAULT_TIME * 0.70)
        fade.parallel().tween_property(cover.material, "shader_parameter/progress", 1.0, 0.10).set_delay(0.30)
    else:
        if through_window:
            var sill := Layout.WORKSHOP_WINDOW - Vector2(0, player.body_half_height())
            fade.tween_property(player, "position", sill, 0.32).set_trans(Tween.TRANS_SINE)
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
        player.visual.scale.x = player.facing
        player.reset_physics_interpolation()
        if _anatomy_floor or section in Layout.SECRET_ROOMS or section in Layout.WEST:
            if _anatomy_floor: _update_anatomy_camera()
            player.camera.reset_smoothing()
            player.camera.force_update_scroll()
        else:
            _update_passage_camera()
        cover.material.set_shader_parameter("threshold", _room_cover_focus(player.global_position))
        await _reveal_room(cover).finished
        transferring = false
        return
    var result := LevelManager.load_progress(state)
    if result != OK:
        transferring = false
        hud.show_notice("无法切换场景", error_string(result))
        _reveal_room(cover)


func _vault_to_sill(t: float, origin: Vector2) -> void:
    # The middle three offsets are the inverse of the supporting gauntlet
    # in knight_motion.mjs. Use the actual approach height for the jump.
    var sill := Layout.WORKSHOP_WINDOW - Vector2(0, player.body_half_height())
    var mirror := Vector2(player.facing, 1)
    var path := [origin, origin, origin.lerp(sill - Vector2(26, 0) * mirror, 0.38),
        sill + Vector2(-21, 49) * mirror, sill + Vector2(-14, 30) * mirror,
        sill + Vector2(-4, 13) * mirror, sill + Vector2(6, -4) * mirror, sill + Vector2(14, 0) * mirror]
    var key := mini(6, floori(t * 10.0))
    player.position = path[key].lerp(path[key + 1], t * 10.0 - key)
    player.motion_progress = t


func _room_cover(progress_amount: float, destination: String, threshold: Vector2,
        wipe := Vector2.ZERO) -> ColorRect:
    var layer := CanvasLayer.new()
    layer.layer = 4
    add_child(layer)
    var cover := ColorRect.new()
    var viewport_size := get_viewport_rect().size
    var shade := Color("#121824")
    match destination:
        "S1", "S4", "mortal", Layout.THEATRE_BACKSTAGE, Layout.WORKSHOP, Layout.CLINIC, Layout.FLY_LOFT, Layout.STARS, Layout.WELL:
            shade = Color("#142023")
        "S2":
            shade = Color("#111d23")
        "abyss", "return", Layout.BED_SHAFT, Layout.PORT:
            shade = Color("#21131f")
    var material := ShaderMaterial.new()
    material.shader = DOOR_FADE
    material.set_shader_parameter("threshold", _room_cover_focus(threshold))
    material.set_shader_parameter("aspect", viewport_size.aspect())
    material.set_shader_parameter("wipe", wipe)
    if wipe.y != 0.:
        material.set_shader_parameter("fog_tint",{
            "S1":Color("#83d8e2"),"mortal":Color("#279eb1"),
            "S2":Color("#366f8a"),"abyss":Color("#b65065")}.get(destination,shade))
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


func _reveal_room(cover: ColorRect, duration := 0.38) -> Tween:
    var fade := create_tween()
    fade.tween_property(cover.material, "shader_parameter/progress", 0.0, duration).set_trans(Tween.TRANS_SINE)
    fade.tween_callback(cover.get_parent().queue_free)
    return fade


func _snapshot() -> Dictionary:
    if journey:
        atlas.visit(current_room())
    var state := super._snapshot()
    state.atlas_rooms = atlas.rooms.duplicate()
    state.atlas_marks = atlas.marks.duplicate()
    state["section"] = section
    state["entry"] = entry
    state["chapter_layout"] = Layout.CHAPTER_LAYOUT_VERSION
    state["profession_id"] = profession_id
    if journey:
        state["journey"] = journey.book.snapshot()
    if _hall_stairs and _hall_stairs.tier > 0:
        state["heaven_hall_tier"] = _hall_stairs.tier
    else:
        state.erase("heaven_hall_tier")
    if _cage_landing != Vector2.ZERO:
        state.position = [_cage_landing.x, _cage_landing.y]
    elif _workshop and (_workshop.is_striking or transferring):
        state["position"][1] = Layout.FLOOR - player.body_half_height()
    elif _hall_lift and _hall_lift.riding:
        state["position"] = [player.position.x, HeavenHallLift.FLOOR_HOME.y - player.body_half_height()]
    elif _church_lift_arriving:
        state["position"] = [player.position.x, Layout.CHURCH_LIFT_FEET.y - player.body_half_height()]
    elif _church_puzzle and (_church_puzzle.active or _church_lift_boarding):
        var safe := _church_puzzle.safe_save_position()
        state["position"] = [safe.x, safe.y]
    if _walking_church_aisle:
        state["church_aisle"] = true
    else:
        state.erase("church_aisle")
    return state


## Change to a registered profession. Failed lookups preserve the current choice.
func set_profession(id: String) -> bool:
    if not _professions.get(id) is Dictionary:
        return false
    profession_id = id
    return true


func fuse_profession(recipe_id: String) -> bool:
    var result := _fusion_result(recipe_id)
    if not set_profession(result):
        return false
    _apply_profession_tuning()
    _refresh_pause_abilities()
    return true


func fusion_preview(recipe_id: String) -> String:
    var definition: Dictionary = _professions.get(_fusion_result(recipe_id), {})
    return definition.get("name", "")


func _fusion_result(recipe_id: String) -> String:
    var recipe: Dictionary = _profession_recipes.get(recipe_id, {})
    var results: Dictionary = recipe.get("result", {})
    return results.get(profession_id, "")


func _uses_knight_avatar() -> bool:
    return get_current_profession().get("avatar", profession_id) == "knight"


func _apply_profession_tuning() -> void:
    # The unmodified settings are cached and shared with other levels.
    player.tuning = _base_player_tuning.merged(get_current_profession().get("tuning", {}), true)
    if journey:
        journey.update_stats()


## Give the character panel its own copy of the current profession data.
func get_current_profession() -> Dictionary:
    var definition: Dictionary = _professions.get(profession_id, {})
    return definition.duplicate(true)


func save_slot() -> String:
    return "descent-preview" if progress.get("scene_preview") == true else "descent"


func character_room() -> String:
    return current_room() if character_scale_key.is_empty() else character_scale_key


func _set_room_scale(room: String) -> void:
    var rooms := Config.read("res://config/character_scales.json")
    var key := room if character_scale_key.is_empty() else character_scale_key
    var entry_scale: Variant = rooms.get(key, {}).get("scale", 1.0)
    var pcg := get_node_or_null("ScenePCG") as ScenePCG
    if pcg and pcg.edits.has("@avatar/" + key):
        entry_scale = float(pcg.edits["@avatar/" + key].get("percent", 100)) / 100.0
    if _avatar is Knight:
        _avatar.inbetweens = pcg != null and pcg.edits.has("@tween/" + key)
    _avatar.room_scale = clampf(float(entry_scale), 0.5, 2.0) if entry_scale is float or entry_scale is int else 1.0


func current_room() -> String:
    if section == "S4" and absf(player.position.y + player.body_half_height() - Layout.SHAFT_CACHE.position.y) < 2.0 \
            and player.position.x >= Layout.SHAFT_CACHE.position.x-8 and player.position.x <= Layout.SHAFT_CACHE.end.x+8:
        return Layout.HIDDEN_LEDGE
    if section == "abyss":
        var x: float = player.position.x
        if x < 0.0 or x >= Layout.ABYSS_ROOM_END:
            return Layout.ABYSS_LOOP_PASSAGE
        if x >= Layout.ANATOMY_X:
            return Layout.ANATOMY_CELLAR if _is_on_abyss_lower_floor(player.position) else "12"
    if section == Layout.WORKSHOP:
        return "07"
    if section == Layout.CLINIC:
        return "08"
    if section in Layout.CHAPTER:
        var x: float = player.position.x
        if section == "heaven" and x < Layout.chapter_room_origin(section, 0):
            return Layout.HEAVEN_CLOISTER
        var artwork: Array = data["art"]
        for index in artwork.size() - 1:
            var next_origin := Layout.chapter_room_origin(section, index + 1)
            if x < next_origin:
                var end := Layout.chapter_room_origin(section, index) + Layout.chapter_room_width(section, index)
                return str(artwork[index]) if x < end else "%s_%s" % [artwork[index], artwork[index + 1]]
        return artwork.back()
    return section


func _style_enemy(enemy: Node2D) -> void:
    var visual := enemy.get_node("Visual")
    for shape in visual.get_children():
        shape.hide()
    var sprite := Sentinel.new()
    sprite.actor = enemy as CharacterBody2D
    sprite.texture = SENTINEL_SHEET
    sprite.hframes = 4
    sprite.position.y = -2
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


func cellar_waypoint_active() -> bool:
    return progress.get(CELLAR_LIT) == true and progress.get(ANATOMY_FLOOR_BROKEN) == true


func _checkpoint_entered(body: Node2D, id: String) -> void:
    # Persist the unlock in the same snapshot as the lamp, even if the player leaves immediately.
    var unlock: bool = (section == "abyss" and id == Layout.CELLAR_CHECKPOINT and player.health > 0
        and progress.get(ANATOMY_FLOOR_BROKEN) == true and not cellar_waypoint_active())
    if unlock:
        progress[CELLAR_LIT] = true
    super._checkpoint_entered(body, id)
    if unlock:
        journey.tell("黎明罗盘已更新  ·  解剖剧场将直达地窖")


func _death_destination() -> Vector2:
    if journey and journey.fighting_warden():
        var at := journey.warden_retry_position()
        player.facing = 1 if at.x < Journey.STONES.abyss["10"].x else -1
        hud.show_notice("裂隙看守", "回到同侧入口，靠近闸门钥按 F 重试。")
        return at
    return super._death_destination()


func _checkpoint_title(id: String) -> String:
    return "存档  ·  " + id


func _checkpoint_beacon(area: Area2D) -> CanvasItem:
    var shrine := SAVE_SHRINE.instantiate() as Node2D
    shrine.position.y = Layout.CHECKPOINT_HEIGHT
    area.add_child(shrine)
    PropIndex.mark(shrine,"shrine/"+str(area.position),"存档灯",Rect2(-15,-48,30,50))
    return shrine.get_node("Flame")


func _sign(title: String, at: Vector2, tint: Color) -> Label:
    if title.begins_with("存档") and section != "bridge_gate":
        at.y -= 54
    elif section in ["S1","S2"]:
        at += Vector2(142,38)
    elif section == "abyss" and title.contains("回桥"):
        at.y -= 55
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
    # Copy after all room-specific water and glass passes, before any HUD.
    hud.layer = 2
    var grade := CanvasLayer.new()
    grade.layer = 1
    add_child(grade)
    var copy := BackBufferCopy.new()
    copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
    grade.add_child(copy)
    var lens := ColorRect.new()
    lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
    grade.add_child(lens)
    lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var light := ShaderMaterial.new()
    light.shader = preload("res://scripts/descent/RealmLight.gdshader")
    light.set_shader_parameter("sunlight",color)
    lens.material = light
    if section != Layout.BELFRY:
        var lighting := preload("res://scripts/descent/EchoLight.gd").new()
        add_child(lighting)
        lighting.setup(self,light)
    hud.health_label.hide()
    hud.get_node("Layout/Controls").hide()
    hud.slots.add_theme_constant_override("separation", 5)
    hud.notice.offset_left = 10
    hud.notice.offset_top = 52
    hud.title_label.add_theme_font_size_override("font_size",14)
    hud.detail_label.add_theme_font_size_override("font_size",12)
    hud.notice.add_theme_stylebox_override("panel",HUD.descent_badge(Color("#fbd99d")))
    var room_caption := CenterContainer.new()
    hud.get_node("Layout").add_child(room_caption)
    room_caption.anchor_right = 1.0
    room_caption.offset_top = 8
    room_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    location_label = _badge(room_caption, color)
    $Signs.z_index = 8
    route_label = _badge($Signs, color)
    var map_layer := CanvasLayer.new()
    map_layer.layer = 6
    add_child(map_layer)
    var map := MapOverlay.new()
    map.name = "DescentMap"
    map.level = self
    map_layer.add_child(map)
    map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var pause_menu := $PauseMenu
    pause_menu.heading.text = "暂停"
    pause_menu.resume_button.text = "继续探索"
    pause_menu.save_button.text = "保存进度"
    pause_menu.load_button.text = "读取存档"
    if progress.get("scene_preview") == true:
        pause_menu.heading.text = "场景试玩"
        pause_menu.save_button.text = "保存试玩进度"
        pause_menu.load_button.text = "读取试玩存档"
    pause_menu.get_node("Overlay/Center/Card/Menu/Quit").text = "退出游戏"
    var menu: VBoxContainer = pause_menu.heading.get_parent()
    var options := Button.new()
    options.name = "Settings"
    options.text = "游戏设置"
    options.pressed.connect(func():
        pause_menu.panel.add_child(preload("res://scripts/ui/Preferences.gd").new()))
    menu.add_child(options)
    menu.move_child(options, menu.get_child_count()-2)
    var home := Button.new()
    home.name = "Return"
    home.text = "返回封面"
    home.pressed.connect(pause_menu.return_to_title)
    menu.add_child(home)
    menu.move_child(home,menu.get_child_count()-2)
    menu.add_theme_constant_override("separation", 5)
    for child in menu.get_children():
        if child is Button:
            child.custom_minimum_size.y = 25
            child.focus_entered.connect(pause_menu._reset_action)
            child.add_theme_font_size_override("font_size", 14)
            child.focus_entered.connect(Soundscape.cue.bind("tick",-20))
            child.pressed.connect(Soundscape.cue.bind("accept"))
    _pause_abilities = Label.new()
    _pause_abilities.add_theme_font_size_override("font_size", 12)
    _pause_abilities.add_theme_color_override("font_color", Color("#c8baaa"))
    menu.add_child(_pause_abilities)
    menu.move_child(_pause_abilities, 1)
    if _uses_knight_avatar():
        _pause_abilities.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        KnightPortrait.new().install(pause_menu)
    _refresh_pause_abilities()
    EventBus.ability_unlocked.connect(_refresh_pause_abilities)
    EventBus.level_completed.connect(_pause_abilities.hide)


func _refresh_pause_abilities(_id := "") -> void:
    _pause_abilities.text = "职业 · " + str(get_current_profession().get("name", profession_id))
    if journey:
        var book := journey.book
        if profession_id == "knight":
            _pause_abilities.text = "职业 · " + book.CLASSES[book.role]
        else:
            _pause_abilities.text += "   /   " + book.CLASSES[book.role]
        _pause_abilities.text += "    圣器 %d / 12" % book.records.size()
    _pause_abilities.text += "\n" + hud.ability_summary()
    var trophies := PackedStringArray()
    if progress.get(TreasuryPuzzle.KEY_FLAG) == true: trophies.append("教堂钥匙")
    if progress.get(TreasuryPuzzle.Canon.CROWN_FLAG) == true: trophies.append("宝石皇冠")
    if not trophies.is_empty(): _pause_abilities.text += "\n已持有    " + "   ·   ".join(trophies)


func _badge(parent: Node, color: Color) -> Label:
    var label := Label.new()
    label.hide()
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_size_override("font_size", 12)
    label.add_theme_color_override("font_color", color)
    label.add_theme_stylebox_override("normal", HUD.descent_badge(color))
    parent.add_child(label)
    return label
