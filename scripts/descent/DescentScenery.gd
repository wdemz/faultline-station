extends Node2D
## Fixed architecture and walkable surfaces share world coordinates.
const TreasuryPuzzle = preload("res://scripts/descent/TreasuryPuzzle.gd")
const ART := "res://assets/descent/parallax/"
const DETAILS := "res://assets/descent/details/"
const CUTOUTS := "res://assets/descent/cutouts/"
const PASSAGES := "res://assets/descent/passages/"
const SHORT_STAIR := "res://assets/descent/short_stair/"
const SHORT_STAIR_WALL := preload(SHORT_STAIR + "wall.png")
const SHORT_STAIR_PILLAR := preload(SHORT_STAIR + "pillar.png")
const DOOR_LAMP := preload(SHORT_STAIR + "door_lamp.png")
const DOOR_GLOW := preload(SHORT_STAIR + "door_glow.png")
const PILLAR_LAMP := preload(SHORT_STAIR + "pillar_lamp.png")
const PILLAR_GLOW := preload(SHORT_STAIR + "pillar_glow.png")
const BROKEN_ARCADE := preload(PASSAGES + "02_03_broken_arcade_repaint.png")
const ARCADE_END_WALL := preload(PASSAGES + "02_03_end_wall.png")
const ARCADE_WALL_BLEND := preload("res://scripts/descent/ArcadeWallBlend.gdshader")
const THEATRE_EXTERIOR := preload(PASSAGES + "05_06_porch_repaint.png")
const THEATRE_ARCH_X := Layout.THEATRE_EXTERIOR_X + 303.0
const THEATRE_RAIN_MASK := preload(PASSAGES + "05_06_theatre_rain_mask.svg")
const THEATRE_HALL := preload(DETAILS + "theatre_hall.png")
const THEATRE_SPECTATOR_POSES := preload(DETAILS + "theatre_spectator_poses.png")
const TheatreSpectatorPositions = preload("res://scripts/descent/TheatreSpectatorPositions.gd")
const ChurchRelief = preload("res://scripts/descent/ChurchRelief.gd")
const LowerGallery := preload("res://scripts/descent/LowerGallery.gd")
const VISTAS := "res://assets/descent/vistas/"
const THEATRE_STAGE_BACKDROP := preload(VISTAS + "vaults.png")
const SHAFTS := preload(VISTAS + "shafts.png")
const PIERS := preload(VISTAS + "piers.png")
const WORKSHOP_BENCH := preload(CUTOUTS + "07_bench.png")
const WORKSHOP_GEARS := [preload(CUTOUTS + "07_gear_1.png"), preload(CUTOUTS + "07_gear_2.png")]
const THEATRE_CURTAIN := preload("res://scripts/descent/TheatreCurtain.gdshader")
const ANATOMY_THEATRE_PROPS := preload("res://scenes/levels/AnatomyTheatreProps.tscn")
const AnatomyTheatreProps = preload("res://scripts/descent/AnatomyTheatreProps.gd")
const BACKSTAGE_INTERIOR := preload(PASSAGES + "06_07_backstage_interior.png")
const GROUND := "res://assets/descent/ground/"
const CHURCH_OVERVIEW := preload(ART + "02/overview_rose.png")
const BRIDGE := preload("res://scripts/descent/DescentBridge.gdshader")
const LIGHT := preload("res://scripts/descent/DescentLight.gdshader")
const BLEED := Vector2(192, 80)
const BRIDGE_SKY_DRIFT := 0.65
const BRIDGE_PROP_SHIFTS := Vector2(28, -48)
const INFIRMARY_PAINTING := preload(ART + "04/moon_gallery.png")
const GALLERY_WINDOW := preload("res://scripts/descent/WardGalleryWindow.gdshader")
const GALLERY_WINDOW_MASK := preload(ART + "04/gallery_window_mask.png")
const GALLERY_SKY := preload(ART + "04/gallery_sky_v2.png")
const GALLERY_ISLANDS := preload(ART + "04/gallery_islands_v2.png")
const GALLERY_IVY := preload(ART + "04/gallery_ivy.png")
const BALCONY_PIER_WIDTH := 164.0
# The shafts of the columns sit inside their wider capitals at platform height.
const BALCONY_PIER_INSET := 29.0
# Foot positions in the original room art, excluding the cast shadows and hanging curtain.
const FOREGROUND_FEET := {
    "01": 309, "02": 314, "03": 312, "05": 305, "07": 311,
    "08": 302, "09": 313, "10": 307, "11": 312,
    "B2": 318, "E1": 316, "E2": 315, "S3": 313,
}
const SWORD_HORIZON := 268.0
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Config = preload("res://scripts/utils/ConfigLoader.gd")
const Fixtures = preload("res://scripts/descent/DescentFixtures.gd")
const SpiralStaircase = preload("res://scripts/descent/DescentSpiralStaircase.gd")
const Atmosphere = preload("res://scripts/descent/DescentAtmosphere.gd")
const ASH_COUNT := 62

var camera: Camera2D
var bridge_backdrop: Sprite2D
var _street_light: ShaderMaterial
var _street_surface: Sprite2D
var _ward_gallery: Sprite2D
var _distant_openings: Array[Sprite2D] = []
var ash := PackedVector2Array()
var ash_time := 0.0
var ambient_light: ShaderMaterial
var heaven_hall_pier: Sprite2D
var theatre_exterior: Sprite2D
var theatre_curtain: ShaderMaterial
var _broken_arcade: Sprite2D
var _arcade_end_wall: Sprite2D
var _church_overview: Sprite2D
var _church_pier: Array[Sprite2D] = []
var _church_reliefs: Array[ChurchRelief] = []
var _anatomy_props: AnatomyTheatreProps
var _rain_materials: Array[ShaderMaterial] = []
var _rain_time := 0.0
var _curtain_tween: Tween
var _stair_view: ShaderMaterial
var _view_actor: CharacterBody2D


func build(data: Dictionary, active_camera: Camera2D, player: CharacterBody2D = null) -> void:
    camera = active_camera
    _view_actor = player
    var realm: String = data["realm"]
    ambient_light = _make_light(realm, data["section"])
    var has_chapter_rooms: bool = data["section"] in Layout.CHAPTER
    var floor_y := float(Layout.FLOOR)
    if data["section"] == "S4":
        floor_y = data["ground"][0][1] * Layout.TILE
    var cutouts := Config.read(CUTOUTS + "offsets.json")
    var artwork: Array = data["art"]
    var has_church: bool = data["section"] == "heaven"
    var room_width := float(data["width"] if artwork.size() == 1 else Layout.ROOM_WIDTH)
    var room_size := Vector2(room_width, data["height"])
    var bridge_closed: bool = data["section"] == "bridge_gate"
    var floor_light := _make_floor_light(floor_y)
    var stacked_abyss: bool = data["section"] == "abyss"
    if stacked_abyss:
        add_child(LowerGallery.new())
    if data["section"] == Layout.THEATRE_BACKSTAGE:
        var backstage := _sprite(BACKSTAGE_INTERIOR, Vector2.ZERO, -8)
        backstage.material = floor_light
        _fit_recess(backstage, "06_07")
    for index in artwork.size():
        var art: String = artwork[index]
        var room_origin := Vector2(Layout.chapter_room_origin(data["section"], index), 0)
        if art == "03" and has_church:
            var panorama := _sprite(TreasuryPuzzle.PANORAMA, room_origin + TreasuryPuzzle.ART_ORIGIN, -6)
            panorama.name = "TreasuryPanorama"
            panorama.scale = TreasuryPuzzle.ART_SCALE
            var detail := ShaderMaterial.new()
            detail.shader = preload("res://scripts/levels/PaintedDetail.gdshader")
            detail.set_shader_parameter("clockwork", THEATRE_STAGE_BACKDROP)
            detail.set_shader_parameter("treasury", true)
            detail.set_shader_parameter("gear_phase", 0.0)
            panorama.material = detail
            # One common cycle keeps the gears in sync and pauses with the room.
            var drive := panorama.create_tween().set_loops()
            drive.tween_property(detail, "shader_parameter/gear_phase", TAU, 72.0).from(0.0)
            continue
        if stacked_abyss and art != "12":
            room_origin.y = Layout.CELLAR_TOP

        if art == "06":
            theatre_curtain = ShaderMaterial.new()
            theatre_curtain.shader = THEATRE_CURTAIN
            theatre_curtain.set_shader_parameter("stage_backdrop", THEATRE_STAGE_BACKDROP)
            _sprite(THEATRE_HALL, room_origin, -8).material = theatre_curtain
            _add_theatre_spectators(room_origin)
            continue
        var sample_origin := BLEED
        var back_path := ART + art + "/far.png"
        if art == "02":
            # The glass is painted into both views at the same world coordinates.
            back_path = ART + "02/far_rose.png"
        elif art == "S3":
            sample_origin = Vector2.ZERO
        elif art in ["S1", "S2"]:
            _build_shaft(art)
            continue
        elif art == "S4":
            # Keep the painted jambs in the same projection as the balcony and doorway.
            sample_origin.y -= 45.0
        elif art == "05":
            back_path = PASSAGES + "05_street_repaint.png"
        elif art == "08":
            back_path = DETAILS + "clinic_floor.png"
        elif art == "B1":
            # Align the illustrated bridge deck with the walkable surface.
            sample_origin.y -= 30.0
            back_path = ART + "B1/far_unlit.png"
        var left_blend := Layout.PASSAGE_BLEND if has_chapter_rooms and room_origin.x > 0 and art not in ["07", "12"] else 0
        var blend_right := has_chapter_rooms and index < artwork.size() - 1
        var right_blend := Layout.PASSAGE_BLEND if blend_right else 0
        var origin := room_origin - Vector2(left_blend, 0)
        sample_origin.x -= left_blend
        var size := room_size + Vector2(left_blend + right_blend, 0)
        if art == "12":
            size.x = Layout.ANATOMY_WIDTH + left_blend
        var backdrop: Texture2D
        if not stacked_abyss or art == "12":
            backdrop = SHORT_STAIR_WALL if art == "S3" else load(back_path)
        var offsets: Dictionary = cutouts.get(art, {})
        if art == "B1":
            _add_bridge(backdrop, Rect2(sample_origin, size), offsets, bridge_closed)
            continue
        if art == "04":
            _add_infirmary_architecture(room_origin, room_size)
        elif backdrop:
            var back := _sprite(backdrop, origin, -8)
            _set_sprite_region(back, Rect2(sample_origin, size))
            if art == "S3":
                _add_stair_lamp(back, &"DoorLamp", DOOR_LAMP, DOOR_GLOW,
                    Vector2(499, 15), Vector2(-115, -15))
            elif art.is_valid_int() or art in ["B2", "E1", "E2"]:
                back.material = floor_light
                if art != "05":
                    _replace_ground(back, art)
                if art == "02":
                    _add_church_relief(back, "far", Vector2(486, 237) - sample_origin)
                if art == "05":
                    back.material = _make_rain_light(floor_light, true)
            elif art == "E3":
                back.region_rect.size.y = SWORD_HORIZON
                _add_sword_ledge(back.texture, room_size, data)
            elif art == "S4":
                var well: Texture2D = load(GROUND + "S4_well.png")
                _sprite(well, origin + Vector2(0, room_size.y - well.get_height()), -8)
            _fit_recess(back, art)
            if art == "S3":
                _stair_view = back.material
        if offsets.has("middle") and art != "12":
            var prop := Config.point(offsets["middle"])
            if art == "S4":
                prop.y += floor_y - 579.0
            elif art == "E3":
                prop.y += floor_y - 298.0
            elif art == "10":
                # Both iron railing bases end at row 68, above the painted shadows.
                prop.y = floor_y - 68.0
            var texture: Texture2D = (preload(DETAILS + "balcony_open_rail.png") if art == "S4"
                else load(CUTOUTS + art + "_middle.png"))
            if art == "04":
                # The nearest bed foot is at row 74 of the trimmed furniture art.
                prop.y = floor_y - 73.0
                _add_infirmary_furniture(texture, room_origin + prop)
            elif art == "02":
                # The two pews sit on opposite sides of the nave aisle.
                _add_cutout(texture, room_origin + prop, -6, Rect2(0, 0, 171, texture.get_height()))
                # Keep the rear right pew beside the pier and align the front feet across the aisle.
                var right_pew_position := Vector2(404, prop.y + 3.0)
                _add_cutout(texture, room_origin + right_pew_position, 2,
                    Rect2(446, 0, texture.get_width() - 446, texture.get_height()))
            elif art == "07":
                _add_workshop_bench(room_origin + prop)
            else:
                _sprite(texture, room_origin + prop, -6)
        if offsets.has("near") and art not in ["04", "E3", "09", "05", "02"]:
            var texture: Texture2D = (SHORT_STAIR_PILLAR if art == "S3"
                else load(CUTOUTS + art + "_near.png"))
            var prop := Config.point(offsets["near"])
            if art == "S4":
                _add_balcony_piers(data, texture)
            else:
                if FOREGROUND_FEET.has(art):
                    prop.y += floor_y - float(FOREGROUND_FEET[art])
                if art == "10":
                    # Let the pillar extend into the passage with clearance from the left railing.
                    prop.x = Config.point(offsets["middle"]).x - texture.get_width() - 6.0
                elif art.is_valid_int():
                    if art == "12":
                        # This post stands at the front of the left seating bank.
                        prop.y += 28.0
                    prop.x = clampf(prop.x, -18.0, room_width - texture.get_width() + 18.0)
                var foreground := _sprite(texture, room_origin + prop, -4 if art == "S3" else 1)
                if art == "S3":
                    _add_stair_lamp(foreground, &"PillarLamp", PILLAR_LAMP, PILLAR_GLOW,
                        Vector2(54, 68), Vector2(-19, -36))
                elif art == Layout.HEAVEN_HALL:
                    heaven_hall_pier = foreground
        if art == "12":
            _anatomy_props = ANATOMY_THEATRE_PROPS.instantiate() as AnatomyTheatreProps
            _anatomy_props.position = room_origin
            add_child(_anatomy_props)
            if stacked_abyss:
                _add_anatomy_cellar(room_origin)
    for passage: Dictionary in data.get("passages", []):
        var id: String = passage["id"]
        if id == Layout.HEAVEN_CLOISTER:
            # The repaint includes the aisle and matches the lighting baked into both joins.
            var edge := _add_cutout(preload(ART + "01/far.png"), Vector2(passage["x"], 0), -8,
                Rect2(BLEED + Vector2(Layout.ROOM_WIDTH, 0), Vector2(Layout.PASSAGE_BLEND, room_size.y)))
            edge.material = floor_light
            _replace_ground(edge, Layout.HEAVEN_HALL)
            var cloister: Texture2D = load(PASSAGES + "01_02_cloister.png")
            var aisle := _add_cutout(cloister, Vector2(passage["x"], 0), -7,
                Rect2(Vector2.ZERO, cloister.get_size()))
            _replace_ground(aisle, "01_02_cloister")
            _fit_recess(aisle, id)
            continue
        if id == Layout.BROKEN_ARCADE:
            # The arcade painting already carries its floor through the joins.
            var bleed := (BROKEN_ARCADE.get_width() - Layout.PASSAGE_WIDTH) / 2.0
            _broken_arcade = _sprite(BROKEN_ARCADE, Vector2(passage["x"] - bleed, 0), -7)
            _broken_arcade.material = floor_light
            _fit_recess(_broken_arcade, id)
            _church_pier.append(_pier(passage["x"], 277, 0))
            var wall_x := Layout.TREASURY_START_X - Layout.PASSAGE_DOOR_THICKNESS / 2.0
            _arcade_end_wall = _sprite(ARCADE_END_WALL, Vector2(wall_x, 0), 5)
            var wall_blend := ShaderMaterial.new()
            wall_blend.shader = ARCADE_WALL_BLEND
            _arcade_end_wall.material = wall_blend
            continue
        if id == "03_04":
            # The ward painting includes the full approach.
            continue
        if id == "05_06":
            _add_theatre_entrance(floor_light)
            continue
    if stacked_abyss:
        for edge in [0, Layout.ROOM_WIDTH, Layout.ROOM_STRIDE + Layout.ROOM_WIDTH,
                2 * Layout.ROOM_STRIDE, Layout.ANATOMY_X, Layout.ABYSS_ROOM_END]:
            var kind := 2 if edge in [Layout.ROOM_WIDTH, 2 * Layout.ROOM_STRIDE, Layout.ABYSS_ROOM_END] else 3
            _pier(edge, Layout.CELLAR_TOP + 266, kind)
    if has_church:
        var left := Layout.chapter_room_origin("heaven", 0) - BLEED.x
        _church_overview = _sprite(CHURCH_OVERVIEW, Vector2(left, Layout.CHURCH_OVERVIEW_TOP), -7)
        _church_overview.scale = Vector2.ONE * (Layout.ROOM_WIDTH + BLEED.x * 2.0) / CHURCH_OVERVIEW.get_width()
        _church_overview.material = floor_light
        _add_church_relief(_church_overview, "overview", Vector2(762, 527))
    _add_route_scenery(data)
    if data["section"] in ["abyss", "S3", "return", "S4"]:
        var fixtures := Fixtures.new()
        fixtures.z_index = 1
        add_child(fixtures)
        fixtures.build(data)
    if data.get("spiral", false):
        var staircase := SpiralStaircase.new()
        staircase.name = "SpiralStaircase"
        staircase.z_index = -2
        add_child(staircase)
        staircase.build(data, player)
    if bridge_closed:
        var gate: Texture2D = preload(DETAILS + "sealed_gate.png")
        var barrier: Array = data["ground"][1]
        _sprite(gate, Vector2(barrier[0] * Layout.TILE, Layout.FLOOR - gate.get_height()), 7)
        _sprite(preload(DETAILS + "bridge_gate_wall.png"), Vector2(724, 0), -7)
    if data["section"] == "E3":
        var rng := RandomNumberGenerator.new()
        rng.seed = 19
        for index in ASH_COUNT:
            ash.append(Vector2(rng.randf_range(0, data["width"]), rng.randf_range(0, 285)))
    elif realm in ["heaven", "mortal", "abyss", "shaft"]:
        var atmosphere := Atmosphere.new()
        atmosphere.z_index = -7
        add_child(atmosphere)
        atmosphere.build(data, camera)
    camera.force_update_scroll()
    _update_stair_view()
    _update_theatre_view()
    _update_bridge_backdrop()


func set_church_overview(amount: float) -> void:
    _church_overview.visible = amount > 0.0
    _church_overview.modulate.a = amount
    for pier in _church_pier:
        pier.modulate.a = 1.0 - amount


func _add_workshop_bench(at: Vector2) -> void:
    var bench := _sprite(WORKSHOP_BENCH, at, -6)
    bench.name = &"ClockmakerBench"
    var axles := [Vector2(40, 27), Vector2(72, 34)]
    var turns := [TAU, -TAU]
    var periods := [29.0, 18.0]
    for index in WORKSHOP_GEARS.size():
        var gear := Sprite2D.new()
        gear.name = "Gear%d" % (index + 1)
        gear.texture = WORKSHOP_GEARS[index]
        gear.position = axles[index]
        gear.material = ambient_light
        bench.add_child(gear)
        var drive := gear.create_tween().set_loops()
        drive.tween_method(_spin_gear.bind(gear), 0.0, turns[index], periods[index])


func _spin_gear(angle: float, gear: Sprite2D) -> void:
    gear.rotation = angle + deg_to_rad(float(gear.get_meta(&"pcg_angle",0.0)))


func _add_church_relief(backdrop: Sprite2D, projection: String, image_origin: Vector2) -> void:
    var relief := ChurchRelief.new()
    relief.build(backdrop, projection, image_origin)
    _church_reliefs.append(relief)


func set_church_relief_turn(amount: float) -> void:
    for relief in _church_reliefs:
        relief.set_turn(amount)


func _add_theatre_spectators(origin: Vector2) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 63
    var positions := TheatreSpectatorPositions.POSITIONS
    for index in positions.size():
        var sprite := _sprite(THEATRE_SPECTATOR_POSES, origin + Vector2(positions[index]), -8)
        sprite.material = null
        sprite.hframes = 4
        sprite.vframes = positions.size()
        var resting_frame := index * sprite.hframes
        sprite.frame = resting_frame

        # Alternate between two small leans and a nod, with longer rests between gestures.
        var first_lean := rng.randi_range(1, 2)
        var idle := sprite.create_tween().set_loops()
        for pose: int in [first_lean, 3, 3 - first_lean]:
            idle.tween_interval(rng.randf_range(2.0, 8.0))
            idle.tween_callback(sprite.set_frame.bind(resting_frame + pose))
            idle.tween_interval(rng.randf_range(0.25, 0.55))
            idle.tween_callback(sprite.set_frame.bind(resting_frame))


func _add_theatre_entrance(floor_light: ShaderMaterial) -> void:
    # The facade covers the interior until the player enters from the street.
    var inset := Layout.ROOM_WIDTH - Layout.THEATRE_EXTERIOR_X
    theatre_exterior = _sprite(THEATRE_EXTERIOR, Vector2(Layout.ROOM_WIDTH, 0), 3)
    _set_sprite_region(theatre_exterior, Rect2(inset, 0,
        THEATRE_EXTERIOR.get_width() - inset, THEATRE_EXTERIOR.get_height()))
    theatre_exterior.material = _make_rain_light(floor_light, false)
    _fit_recess(theatre_exterior, "05_06")


func _make_rain_light(floor_light: ShaderMaterial, street: bool) -> ShaderMaterial:
    var material := floor_light.duplicate() as ShaderMaterial
    material.set_shader_parameter("animated_rain", true)
    material.set_shader_parameter("rain_origin_x", float(Layout.THEATRE_EXTERIOR_X))
    if street:
        material.set_shader_parameter("street_rain", true)
    else:
        material.set_shader_parameter("theatre_rain_mask", THEATRE_RAIN_MASK)
    _rain_materials.append(material)
    return material


func show_theatre_exterior(outside: bool) -> void:
    if theatre_exterior:
        theatre_exterior.visible = outside


func show_treasury_approach(visible_from_arcade: bool) -> void:
    if _arcade_end_wall:
        _broken_arcade.visible = visible_from_arcade
        _arcade_end_wall.visible = visible_from_arcade


func set_theatre_curtain_open(curtain_open: bool, animate := true) -> void:
    if not theatre_curtain:
        return
    if _curtain_tween:
        _curtain_tween.kill()
    var target := 1.0 if curtain_open else 0.0
    if not animate:
        theatre_curtain.set_shader_parameter("open_amount", target)
        return
    var current: float = theatre_curtain.get_shader_parameter("open_amount")
    _curtain_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _curtain_tween.tween_property(theatre_curtain, "shader_parameter/open_amount", target,
        1.20 * absf(target - current))


func _make_light(realm: String, section: String) -> ShaderMaterial:
    var light := ShaderMaterial.new()
    light.shader = LIGHT
    match realm:
        "heaven":
            light.set_shader_parameter("shadow_tint", Color("#263849"))
            light.set_shader_parameter("light_tint", Color("#fff0ce"))
            light.set_shader_parameter("strength", 0.24)
            light.set_shader_parameter("patina", 0.68)
        "mortal":
            light.set_shader_parameter("shadow_tint", Color("#123836"))
            light.set_shader_parameter("light_tint", Color("#ffc680"))
            light.set_shader_parameter("strength", 0.20)
        "abyss":
            light.set_shader_parameter("shadow_tint", Color("#2c1435"))
            light.set_shader_parameter("light_tint", Color("#df8580"))
            light.set_shader_parameter("strength", 0.30)
    match section:
        "S1":
            light.set_shader_parameter("connection", 1)
        "S2":
            light.set_shader_parameter("connection", 2)
        "return":
            light.set_shader_parameter("connection", 3)
        "S4":
            light.set_shader_parameter("connection", 4)
    return light


func _make_floor_light(floor_y: float) -> ShaderMaterial:
    var light := ambient_light.duplicate() as ShaderMaterial
    light.set_shader_parameter("painted_floor", true)
    light.set_shader_parameter("floor_y", floor_y)
    return light


func _add_route_scenery(data: Dictionary) -> void:
    var routes: Array = data.get("routes", [])
    if routes.is_empty():
        return
    match data["section"]:
        "B1":
            _add_threshold(routes[0], preload(DETAILS + "bridge_stair.png"), -5)
        "heaven":
            _add_threshold(routes[0], preload(DETAILS + "ward_hatch.png"), -5)
        Layout.CLINIC:
            _add_threshold(routes[0], preload(DETAILS + "clinic_stair.png"), -7)
        "abyss":
            _add_threshold(routes[0], preload(DETAILS + "gambling_recess.png"), -7)
        "S1":
            _add_threshold({"x": Layout.SHAFT_ENTRY_X, "floor": Layout.SHAFT_ENTRY.position.y},
                preload(DETAILS + "upper_shaft_entry.png"), -3)
            _add_threshold(routes[0], preload(DETAILS + "upper_shaft_entry.png"), -3)
            _add_threshold(routes[1], preload(DETAILS + "upper_shaft_entry.png"), -3)
            _add_threshold(routes[0], preload(DETAILS + "shaft_landing_sill.png"), -1)
            _add_threshold(routes[1], preload(DETAILS + "shaft_exit_sill.png"), -1)
        "S2":
            _add_threshold(routes[0], preload(DETAILS + "lower_shaft_exit.png"), -3)
            _add_threshold({"x": Layout.SHAFT_ENTRY_X, "floor": Layout.SHAFT_ENTRY.position.y},
                preload(DETAILS + "lower_shaft_entry.png"), -3)


func _add_threshold(route: Dictionary, texture: Texture2D, depth: int) -> void:
    var foot := Vector2(route["x"], route["floor"])
    _sprite(texture, foot - Vector2(texture.get_width() / 2.0, texture.get_height()), depth)


func _add_anatomy_cellar(room_origin: Vector2) -> void:
    var width := float(Layout.ANATOMY_WIDTH)
    var cellar := room_origin + Vector2(0, Layout.CELLAR_TOP)
    var overlap := float(Layout.PASSAGE_BLEND)
    var stone := preload(DETAILS + "stone_abyss.png")
    var shadow := _make_contact_shadow()
    _add_contact_shadow(shadow, cellar, Rect2(202, 257, 130, 29), 0.7, -7)
    _add_contact_shadow(shadow, cellar, Rect2(478, 255, 187, 33), 0.64, -7)

    var cabinet := preload(CUTOUTS + "08_near.png")
    _sprite(cabinet, cellar + Vector2(230, 271 - cabinet.get_height()), -6).modulate = Color("#a899b1")
    var storage_bench := preload(CUTOUTS + "08_middle.png")
    _add_cutout(storage_bench, cellar + Vector2(482, 272 - storage_bench.get_height()), -6,
        Rect2(0, 0, 204, storage_bench.get_height())).modulate = Color("#9b8393")
    _add_threshold({"x": Layout.CELLAR_STAIRS_X, "floor": Layout.CELLAR_FLOOR - 1},
        preload(DETAILS + "lower_shaft_exit.png"), -6)

    # Align the opening and the light beam with the breakable slab.
    var drop := float(Layout.ANATOMY_SLAB.position.x - Layout.ANATOMY_X)
    var opening_width := float(Layout.ANATOMY_SLAB.size.x)
    var right_lip := drop + opening_width
    for span: Vector2 in [Vector2(-overlap, drop + overlap), Vector2(right_lip, width - right_lip)]:
        var ceiling := _add_cutout(stone, cellar + Vector2(span.x, 0), -7, Rect2(0, 23, span.y, 9))
        ceiling.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
        ceiling.modulate = Color("#685065")
    var haze := Gradient.new()
    haze.offsets = PackedFloat32Array([0.0, 0.16, 0.36, 0.68, 0.87, 1.0])
    haze.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.52),
        Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0)])
    var glow := GradientTexture2D.new()
    glow.gradient = haze
    glow.width = 128
    glow.height = 8
    var beam := Polygon2D.new()
    beam.position = cellar
    beam.z_index = -5
    beam.texture = glow
    beam.polygon = PackedVector2Array([Vector2(drop, 4), Vector2(drop + opening_width, 4),
        Vector2(drop + 200, 279), Vector2(drop - 113, 279)])
    beam.uv = PackedVector2Array([Vector2(0, 0), Vector2(128, 0), Vector2(128, 8), Vector2(0, 8)])
    beam.vertex_colors = PackedColorArray([Color("#ffc18c85"), Color("#ffc18c85"),
        Color("#f69a691a"), Color("#d5867110")])
    beam.name = "AnatomyCellarBeam"
    beam.hide()
    add_child(beam)


func collapse_anatomy_stage(animate: bool) -> void:
    $AnatomyCellarBeam.show()
    _anatomy_props.collapse(animate)


func _update_stair_view() -> void:
    if not _stair_view:
        return
    var eye := camera.get_screen_center_position()
    if is_instance_valid(_view_actor):
        # Project onto the continuous stair slope so jumps never move the distant bridge.
        var start := Layout.SHORT_STAIR_START
        var end := Layout.SHORT_STAIR_END
        var x := _view_actor.global_position.x
        var climb := clampf(inverse_lerp(start.x, end.x, x), 0.0, 1.0)
        var floor_y := lerpf(start.y, end.y, climb)
        eye = eye.lerp(Vector2(x, floor_y - Layout.CHECKPOINT_HEIGHT), 0.78)
    var travel := (eye - Vector2(320, 208)).clamp(Vector2(-250, -100), Vector2(250, 100))
    _stair_view.set_shader_parameter("well_shift", travel * Vector2(0.068, 0.064))


func _update_theatre_view() -> void:
    if not theatre_exterior or not theatre_exterior.is_visible_in_tree():
        return
    var eye_x := camera.get_screen_center_position().x
    # The camera reaches its right limit before the player reaches the theatre.
    if is_instance_valid(_view_actor):
        eye_x = lerpf(eye_x, _view_actor.global_position.x, 0.5)
    # Ease out before the painted side walls of the atlas enter the opening.
    var scroll := 28.0 * tanh((eye_x - THEATRE_ARCH_X) / 175.0)
    (theatre_exterior.material as ShaderMaterial).set_shader_parameter("skyline_scroll", scroll)


func _process(delta: float) -> void:
    _update_stair_view()
    _update_theatre_view()
    if not _rain_materials.is_empty() and (not theatre_exterior or theatre_exterior.is_visible_in_tree()):
        _rain_time += delta
        for material in _rain_materials:
            material.set_shader_parameter("rain_time", _rain_time)
    if _street_light:
        var travel := clampf(camera.get_screen_center_position().x - 320.0, 0.0, 632.0)
        _street_light.set_shader_parameter("skyline_scroll", roundf(travel * 0.26))
        if _street_surface.has_meta(&"pcg_parallax"):
            var pivot: Node2D = _street_surface.get_meta(&"pcg_parallax")
            pivot.position.x = 215 - _street_surface.region_rect.position.x + roundf(travel * 0.26)
    if is_instance_valid(_ward_gallery):
        # The ward camera holds at the left edge of the gallery. Keep some depth
        # response as the player crosses that fixed view.
        var view_x := lerpf(camera.get_screen_center_position().x, camera.get_parent().global_position.x, 0.48)
        var travel := view_x - _ward_gallery.global_position.x
        (_ward_gallery.material as ShaderMaterial).set_shader_parameter("camera_travel", travel - 224.0)
    for opening in _distant_openings:
        var travel := camera.get_screen_center_position().x - opening.position.x - 320.0
        var offset := roundf(clampf(travel * 0.055, -12.0, 12.0))
        (opening.material as ShaderMaterial).set_shader_parameter("skyline_scroll", offset)
    if bridge_backdrop:
        _update_bridge_backdrop()
    if not ash.is_empty():
        ash_time += delta
        queue_redraw()


func _add_bridge(painting: Texture2D, region: Rect2, offsets: Dictionary, closed: bool) -> void:
    var deck: Texture2D = preload(GROUND + "B1.png")
    var material := ShaderMaterial.new()
    material.shader = BRIDGE
    material.set_shader_parameter("deck", deck)
    material.set_shader_parameter("sunbeams", preload(ART + "B1/sunbeams.png"))
    material.set_shader_parameter("deck_top", float(Layout.FLOOR))
    material.set_shader_parameter("ground_strip_top", region.size.y - deck.get_height())
    bridge_backdrop = _add_cutout(painting, Vector2.ZERO, -8, region)
    bridge_backdrop.material = material

    var rails: Texture2D = preload(CUTOUTS + "B1_middle.png")
    var guardians: Texture2D = preload(CUTOUTS + "B1_near.png")
    var rail_origin := Config.point(offsets["middle"])
    var guardian_origin := Config.point(offsets["near"]) + Vector2(0, Layout.FLOOR - 290)
    # Use tight crops so each guardian turns around the center of its own pedestal.
    _add_bridge_props(rails, rail_origin, Vector2(214, 214), -6, false, closed)
    _add_bridge_props(guardians, guardian_origin, Vector2(88, 94), 1, true, closed)


func _add_bridge_props(texture: Texture2D, origin: Vector2, widths: Vector2,
        depth: int, face_inward: bool, closed: bool) -> void:
    var height := float(texture.get_height())
    var left := _add_cutout(texture, origin + Vector2(BRIDGE_PROP_SHIFTS.x, 0), depth,
        Rect2(0, 0, widths.x, height))
    left.flip_h = face_inward
    if not closed:
        var right_edge := texture.get_width() - widths.y
        var right := _add_cutout(texture, origin + Vector2(right_edge + BRIDGE_PROP_SHIFTS.y, 0), depth,
            Rect2(right_edge, 0, widths.y, height))
        right.flip_h = face_inward


func _update_bridge_backdrop() -> void:
    if not bridge_backdrop:
        return
    var travel := camera.get_screen_center_position().x - bridge_backdrop.region_rect.size.x * 0.5
    var material := bridge_backdrop.material as ShaderMaterial
    material.set_shader_parameter("sky_offset", -roundf(travel * BRIDGE_SKY_DRIFT))
    if bridge_backdrop.has_meta(&"pcg_parallax"):
        var pivot: Node2D = bridge_backdrop.get_meta(&"pcg_parallax")
        pivot.position.x = roundf(travel * BRIDGE_SKY_DRIFT)-bridge_backdrop.region_rect.position.x


func _add_infirmary_architecture(origin: Vector2, size: Vector2) -> void:
    var start := origin - Vector2(Layout.PASSAGE_WIDTH, 0)
    var width := size.x + Layout.PASSAGE_WIDTH
    var art := INFIRMARY_PAINTING.get_size()
    # Keep the column bases behind the beds and the walkable plane at y=288.
    var horizon := roundf(art.y * 0.77)
    const FLOOR_BACK := 258.0
    _ward_gallery = _add_cutout(INFIRMARY_PAINTING, start, -8, Rect2(0, 0, art.x, horizon))
    _ward_gallery.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    _ward_gallery.scale = Vector2(width, FLOOR_BACK) / Vector2(art.x, horizon)
    var glass := ShaderMaterial.new()
    glass.shader = GALLERY_WINDOW
    glass.set_shader_parameter("window_mask", GALLERY_WINDOW_MASK)
    glass.set_shader_parameter("sky", GALLERY_SKY)
    glass.set_shader_parameter("islands", GALLERY_ISLANDS)
    glass.set_shader_parameter("wall_uv_height", horizon / art.y)
    _ward_gallery.material = glass

    var paving := preload(GROUND + "04_moon_gallery.png")
    var floor_layer := _sprite(paving, start + Vector2(0, FLOOR_BACK), -8)
    floor_layer.material = null
    floor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    floor_layer.scale = Vector2(width, size.y - FLOOR_BACK) / paving.get_size()
    var _gallery_ivy := _sprite(GALLERY_IVY, start + Vector2(318, -8), 3)
    _gallery_ivy.material = null
    _gallery_ivy.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    _gallery_ivy.scale = Vector2(203, 135) / GALLERY_IVY.get_size()


func _replace_ground(back: Sprite2D, id: String) -> void:
    var texture: Texture2D = load(GROUND + id + ".png")
    var strip_y := back.region_rect.size.y - texture.get_height()
    var floor_art := _sprite(texture, back.position + Vector2(0, strip_y), back.z_index)
    floor_art.material = back.material
    if id == "01":
        _fit_recess(floor_art, id)
    _set_sprite_region(floor_art, Rect2(back.region_rect.position.x, 0,
        back.region_rect.size.x, texture.get_height()))
    back.region_rect.size.y = strip_y


func _add_cutout(texture: Texture2D, position_in_level: Vector2, depth: int, region: Rect2) -> Sprite2D:
    var sprite := _sprite(texture, position_in_level, depth)
    _set_sprite_region(sprite, region)
    return sprite


func _add_infirmary_furniture(furniture: Texture2D, origin: Vector2) -> void:
    # Remove the semi-transparent shadows baked into this particular cutout.
    var furniture_light := ambient_light.duplicate() as ShaderMaterial
    furniture_light.set_shader_parameter("alpha_cutoff", 0.5)
    var bed_row := _sprite(furniture, origin, -6)
    bed_row.material = furniture_light
    bed_row.modulate = Color("#959fb0")

    var texture := _make_contact_shadow()
    # Shadow bounds are in 04_middle.png coordinates, from the bed frames to their feet.
    var footprints := {
        0.48: [Rect2(-8, 59, 142, 23), Rect2(249, 56, 153, 23), Rect2(472, 53, 112, 20)],
        1.0: [
            Rect2(-5, 67, 18, 8), Rect2(87, 71, 20, 8), Rect2(116, 61, 16, 8),
            Rect2(133, 62, 50, 12),
            Rect2(251, 63, 18, 8), Rect2(351, 68, 20, 8), Rect2(382, 57, 16, 8),
            Rect2(399, 58, 46, 12), Rect2(435, 55, 40, 12),
            Rect2(472, 54, 16, 8), Rect2(493, 62, 18, 8), Rect2(566, 59, 18, 8),
        ],
    }
    for opacity: float in footprints:
        for footprint: Rect2 in footprints[opacity]:
            _add_contact_shadow(texture, origin, footprint, opacity, -7)


func _make_contact_shadow() -> GradientTexture2D:
    var falloff := Gradient.new()
    var shade := Color(0.08, 0.10, 0.15, 0.62)
    falloff.colors = PackedColorArray([shade, Color(shade, 0.0)])
    var texture := GradientTexture2D.new()
    texture.width = 32
    texture.height = 32
    texture.gradient = falloff
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = Vector2(0.5, 0.5)
    texture.fill_to = Vector2(1.0, 0.5)
    return texture


func _add_contact_shadow(texture: Texture2D, origin: Vector2, footprint: Rect2,
        opacity: float, depth: int) -> Sprite2D:
    var shadow := _sprite(texture, origin + footprint.position, depth)
    shadow.material = null
    shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    shadow.scale = footprint.size / texture.get_size()
    shadow.self_modulate.a = opacity
    return shadow


func _add_balcony_piers(data: Dictionary, texture: Texture2D) -> void:
    var left_wall: Array = data["walls"][0]
    var right_wall: Array = data["walls"][1]
    var left_edge := float(left_wall[0] + left_wall[2]) * Layout.TILE
    var right_edge := float(right_wall[0]) * Layout.TILE
    var left := Vector2(left_edge - BALCONY_PIER_WIDTH + BALCONY_PIER_INSET, left_wall[1] * Layout.TILE)
    var right := Vector2(right_edge - BALCONY_PIER_INSET, right_wall[1] * Layout.TILE)
    var size := Vector2(BALCONY_PIER_WIDTH, texture.get_height())
    _set_sprite_region(_sprite(texture, left, -4), Rect2(Vector2.ZERO, size))
    _set_sprite_region(_sprite(texture, right, -4), Rect2(Vector2(texture.get_width() - size.x, 0), size))


func _set_sprite_region(sprite: Sprite2D, region: Rect2) -> void:
    if region.has_area():
        sprite.region_enabled = true
        sprite.region_filter_clip_enabled = true
        sprite.region_rect = region


func _add_sword_ledge(texture: Texture2D, size: Vector2, data: Dictionary) -> void:
    var width := size.x
    var height := size.y
    # Continue the cavern below the horizon using the colors immediately above it.
    var backdrop := _painted_polygon(texture, PackedVector2Array([
        Vector2(0, SWORD_HORIZON), Vector2(width, SWORD_HORIZON),
        Vector2(width, height), Vector2(0, height),
    ]), PackedVector2Array([
        Vector2(0, SWORD_HORIZON), Vector2(width, SWORD_HORIZON),
        Vector2(width, 216), Vector2(0, 216),
    ]), -8)
    var shadow := Color("#392232")
    backdrop.vertex_colors = PackedColorArray([Color.WHITE, Color.WHITE, shadow, shadow])

    # Fit the painted rock to the collision, with the front edge at player foot height.
    var tiles: Array = data["ground"][0]
    var left: float = tiles[0] * Layout.TILE
    var span: float = tiles[2] * Layout.TILE
    var top: float = tiles[1] * Layout.TILE
    var ledge := _sprite(preload(GROUND + "E3.png"), Vector2(left, top - 18.0), -7)
    ledge.scale.x = span / ledge.texture.get_width()


func _painted_polygon(texture: Texture2D, points: PackedVector2Array, samples: PackedVector2Array,
        depth: int) -> Polygon2D:
    var surface := Polygon2D.new()
    surface.texture = texture
    surface.material = ambient_light
    surface.polygon = points
    for index in samples.size():
        samples[index] += BLEED
    surface.uv = samples
    surface.z_index = depth
    add_child(surface)
    return surface


func _draw() -> void:
    for index in ash.size():
        var start := ash[index]
        var at := Vector2(floorf(start.x + sin(ash_time + index) * 13.0),
            floorf(fposmod(start.y + ash_time * (13.0 + index % 16), 285.0)))
        draw_rect(Rect2(at, Vector2(1 + index % 2, 1)), Color("#bb7469") if index % 5 == 0 else Color("#665065"))


func _sprite(texture: Texture2D, at: Vector2, depth: int) -> Sprite2D:
    var sprite := Sprite2D.new()
    sprite.texture = texture
    sprite.position = at
    sprite.z_index = depth
    sprite.centered = false
    sprite.material = ambient_light
    add_child(sprite)
    return sprite


func _add_stair_lamp(surface: Sprite2D, node_name: StringName, texture: Texture2D,
        reflection: Texture2D, at: Vector2, reflection_offset: Vector2) -> void:
    var lamp := Sprite2D.new()
    lamp.name = node_name
    lamp.texture = texture
    lamp.centered = false
    lamp.position = at
    lamp.material = surface.material
    surface.add_child(lamp)

    var additive := CanvasItemMaterial.new()
    additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
    var glow := Sprite2D.new()
    glow.name = &"WallGlow"
    glow.texture = reflection
    glow.centered = false
    glow.position = reflection_offset
    glow.show_behind_parent = true
    glow.material = additive
    lamp.add_child(glow)


func _build_shaft(art: String) -> void:
    # Use one stationary wall from entrance to landing. Only the stair turns.
    var half := SHAFTS.get_width() * 0.5
    var region := Rect2(half if art == "S2" else 0.0, 0, half, SHAFTS.get_height()).grow(-4)
    var wall := _add_cutout(SHAFTS, Vector2.ZERO, -8, region)
    wall.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    wall.scale = Vector2(Layout.ROOM_WIDTH, Layout.SHAFT_FLOOR.position.y) / region.size
    wall.self_modulate = Color("#afa998") if art == "S1" else Color("#bfa3ac")
    # Extend the cornice above the entry so the knight's crest stays in frame.
    var cornice := _add_cutout(SHAFTS,Vector2.ZERO,-8,Rect2(region.position,Vector2(region.size.x,34)))
    cornice.scale = Vector2(wall.scale.x,-25./34.)
    cornice.self_modulate = wall.self_modulate.darkened(.26)
    var paving := preload(GROUND + "11.png") if art == "S2" else preload(GROUND + "02.png")
    _add_cutout(paving, Layout.SHAFT_FLOOR.position, -8,
        Rect2(192, paving.get_height() - 32, Layout.ROOM_WIDTH, 32))


func _pier(x: float, foot: float, kind: int) -> Sprite2D:
    # Centres of the four isolated supports in piers.png, measured in atlas UVs.
    var u: float = [0.132, 0.375, 0.622, 0.872][kind]
    var size := PIERS.get_size()
    var box := Rect2(Vector2(u - 0.107, 0.008) * size, size * Vector2(0.214, 0.982))
    var width := 74 if kind == 1 else 78
    var at := Vector2(x, foot)
    var depth := 3 if kind == 1 else -6
    var pier := _add_cutout(PIERS, at - Vector2(width * 0.5, 298), depth, box)
    pier.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    pier.scale = Vector2(width, 298) / box.size
    pier.self_modulate = [Color("#c5cbd3"), Color("#c49677"), Color("#d0aab6"), Color("#cfadb4")][kind]
    var shade := _add_contact_shadow(_make_contact_shadow(), at, Rect2(-62, -8, 124, 21), 1.0, depth)
    shade.reparent(pier)
    shade.z_as_relative = false
    shade.show_behind_parent = true
    return pier


func _fit_recess(surface: Sprite2D, art: String) -> void:
    # Recesses use the original wall's pixel grid and the same light as the stone.
    var sheet: Texture2D
    match art:
        "01", "01_02", "02_03": sheet = preload(VISTAS + "heaven.png")
        "12": sheet = THEATRE_STAGE_BACKDROP
        "05": sheet = preload(VISTAS + "rain_quay.png")
        "06_07", "07", "08": sheet = preload(VISTAS + "mortal.png")
        "05_06": sheet = preload(VISTAS + "passages.png")
        "S3", "S4": sheet = preload(VISTAS + "wells.png")
        _: return
    var light := surface.material as ShaderMaterial
    if art == "05":
        _street_light = light
        _street_surface = surface
        surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        light.set_shader_parameter("street_vista", sheet)
    elif art != "05_06":
        light = light.duplicate() as ShaderMaterial
        surface.material = light
    # Slot 3 is retired. Keep later IDs aligned with Masonry.gdshaderinc.
    var profiles := ["01", "01_02", "", "02_03", "05", "05_06", "06_07", "07", "08", "12", "S3", "S4"]
    light.set_shader_parameter("recess", profiles.find(art) + 1)
    light.set_shader_parameter("inlay", sheet)
    if art in ["01", "01_02"]:
        _distant_openings.append(surface)
