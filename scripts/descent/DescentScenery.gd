extends Node2D
## Keep walkable scenery in world space while recessed walls pan with the camera.
const ART := "res://assets/descent/parallax/"
const DETAILS := "res://assets/descent/details/"
const CUTOUTS := "res://assets/descent/cutouts/"
const PASSAGES := "res://assets/descent/passages/"
const BROKEN_ARCADE := preload(PASSAGES + "02_03_broken_arcade.png")
const THEATRE_EXTERIOR := preload(PASSAGES + "05_06_theatre_exterior.png")
const THEATRE_HALL := preload(DETAILS + "theatre_hall.png")
const WORKSHOP_VESTIBULE := preload(PASSAGES + "06_07_workshop_vestibule.png")
const BACKSTAGE_INTERIOR := preload(PASSAGES + "06_07_backstage_interior.png")
const GROUND := "res://assets/descent/ground/"
const CHASM_FOREGROUND := preload("res://scripts/descent/ChasmForeground.gdshader")
const BRIDGE := preload("res://scripts/descent/DescentBridge.gdshader")
const LIGHT := preload("res://scripts/descent/DescentLight.gdshader")
const BLEED := Vector2(192, 80)
const BRIDGE_SKY_DRIFT := 0.65
const BRIDGE_PROP_SHIFTS := Vector2(28, -48)
const SHAFT_WALL_DRIFT := 0.18
# Each row gives (y, left, right) in the original room painting, before the bleed.
const INFIRMARY_COLUMNS := [
    [Vector3i(0, -7, 66), Vector3i(18, -5, 61), Vector3i(20, -9, 62),
        Vector3i(35, -9, 64), Vector3i(37, -4, 59), Vector3i(51, -3, 58),
        Vector3i(54, 0, 54), Vector3i(226, 0, 54), Vector3i(232, -4, 57),
        Vector3i(239, -4, 57), Vector3i(244, -2, 55), Vector3i(255, -5, 58),
        Vector3i(263, -8, 60)],
    [Vector3i(0, 162, 237), Vector3i(18, 168, 229), Vector3i(35, 171, 224),
        Vector3i(38, 167, 225), Vector3i(48, 167, 226), Vector3i(52, 172, 223),
        Vector3i(64, 171, 221), Vector3i(69, 174, 218), Vector3i(223, 174, 218),
        Vector3i(226, 171, 221), Vector3i(234, 171, 221), Vector3i(240, 172, 219),
        Vector3i(244, 168, 223), Vector3i(257, 168, 223)],
    [Vector3i(0, 287, 369), Vector3i(14, 295, 359), Vector3i(29, 300, 352),
        Vector3i(50, 304, 347), Vector3i(53, 299, 347), Vector3i(63, 299, 346),
        Vector3i(69, 304, 343), Vector3i(76, 304, 342), Vector3i(80, 305, 340),
        Vector3i(219, 305, 340), Vector3i(222, 302, 342), Vector3i(229, 302, 342),
        Vector3i(236, 303, 341), Vector3i(239, 299, 344), Vector3i(245, 299, 344)],
    [Vector3i(0, 436, 460), Vector3i(52, 436, 460), Vector3i(55, 432, 461),
        Vector3i(65, 432, 464), Vector3i(69, 436, 461), Vector3i(76, 434, 460),
        Vector3i(80, 437, 459), Vector3i(218, 437, 459), Vector3i(222, 434, 462),
        Vector3i(229, 434, 462), Vector3i(235, 432, 460), Vector3i(239, 430, 464),
        Vector3i(245, 430, 464)],
]
const INFIRMARY_SOLES := [
    [Vector2(-8, 306), Vector2(16, 309), Vector2(31, 309), Vector2(40, 305),
        Vector2(50, 301), Vector2(60, 295)],
    [Vector2(168, 273), Vector2(190, 276), Vector2(201, 275), Vector2(209, 270),
        Vector2(217, 267), Vector2(223, 264)],
    [Vector2(299, 251), Vector2(314, 255), Vector2(329, 255), Vector2(334, 251),
        Vector2(344, 247)],
    [Vector2(430, 252), Vector2(441, 255), Vector2(456, 255), Vector2(464, 251)],
]
const INFIRMARY_COLUMN_SHADOWS := [
    Rect2(-18, 282, 84, 12), Rect2(160, 268, 69, 12),
    Rect2(292, 249, 59, 11), Rect2(424, 249, 47, 10),
]
const INFIRMARY_NEAR_PLINTH_SCALE := 0.54
const BALCONY_PIER_WIDTH := 164.0
# The shafts of the columns sit inside their wider capitals at platform height.
const BALCONY_PIER_INSET := 29.0
# Foot positions in the original room art, excluding the cast shadows and hanging curtain.
const FOREGROUND_FEET := {
    "01": 309, "02": 314, "03": 312, "04": 304, "05": 305, "07": 311,
    "08": 302, "09": 313, "10": 307, "11": 312,
    "B2": 318, "E1": 316, "E2": 315, "S3": 313,
}
const CHASM_RECESS := 18
const SWORD_HORIZON := 268.0
const SIDE_GALLERY_LEFT_BLEED := 128
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Config = preload("res://scripts/utils/ConfigLoader.gd")
const Fixtures = preload("res://scripts/descent/DescentFixtures.gd")
const SpiralStaircase = preload("res://scripts/descent/DescentSpiralStaircase.gd")
const Atmosphere = preload("res://scripts/descent/DescentAtmosphere.gd")
const ASH_COUNT := 62

var camera: Camera2D
var bridge_backdrop: Sprite2D
var shaft_wall: Sprite2D
var ash := PackedVector2Array()
var ash_time := 0.0
var floor_gap := Vector2.ZERO
var chasm_foreground: ShaderMaterial
var ambient_light: ShaderMaterial
var theatre_exterior: Sprite2D


func build(data: Dictionary, active_camera: Camera2D, player: CharacterBody2D = null) -> void:
    camera = active_camera
    var realm: String = data["realm"]
    ambient_light = _make_light(realm, data["section"])
    floor_gap = data.get("floor_gap", Vector2.ZERO)
    var has_chapter_rooms: bool = data["section"] in Layout.CHAPTER
    var floor_y := float(Layout.FLOOR)
    if data["section"] == "S4":
        floor_y = data["ground"][0][1] * Layout.TILE
    if floor_gap != Vector2.ZERO:
        chasm_foreground = ShaderMaterial.new()
        chasm_foreground.shader = CHASM_FOREGROUND
        chasm_foreground.set_shader_parameter("floor_edges", floor_gap)
        chasm_foreground.set_shader_parameter("floor_y", float(Layout.FLOOR))
    var cutouts := Config.read(CUTOUTS + "offsets.json")
    var artwork: Array = data["art"]
    var room_width := float(data["width"] if artwork.size() == 1 else Layout.ROOM_WIDTH)
    var room_size := Vector2(room_width, data["height"])
    var bridge_closed: bool = data["section"] == "bridge_gate"
    var floor_light := _make_floor_light(floor_y)
    if data["section"] == Layout.THEATRE_BACKSTAGE:
        _sprite(BACKSTAGE_INTERIOR, Vector2.ZERO, -8).material = floor_light
    for index in artwork.size():
        var art: String = artwork[index]
        var room_origin := Vector2(index * Layout.ROOM_STRIDE, 0)
        if art == "06":
            # Keep the closed interior intact, including its painted stage, apron and seating.
            _sprite(THEATRE_HALL, room_origin, -8).material = null
            continue
        var sample_origin := BLEED
        var back_path := ART + art + "/far.png"
        if art == "S3":
            back_path = DETAILS + "short_stair.png"
        elif art in ["S1", "S2"]:
            back_path = DETAILS + ("shaft_upper.png" if art == "S1" else "shaft_lower.png")
        elif art == "S4":
            # Keep the painted jambs in the same projection as the balcony and doorway.
            sample_origin.y -= 45.0
        elif art == "08":
            back_path = DETAILS + "clinic_floor.png"
        elif art == "B1":
            # Align the illustrated bridge deck with the walkable surface.
            sample_origin.y -= 30.0
        var left_blend := Layout.PASSAGE_BLEND if has_chapter_rooms and index > 0 and art != "07" else 0
        var blend_right := has_chapter_rooms and index < artwork.size() - 1 and art != "03"
        var right_blend := Layout.PASSAGE_BLEND if blend_right else 0
        var origin := room_origin - Vector2(left_blend, 0)
        sample_origin.x -= left_blend
        var size := room_size + Vector2(left_blend + right_blend, 0)
        var backdrop: Texture2D = load(back_path)
        var offsets: Dictionary = cutouts.get(art, {})
        if art == "B1":
            _add_bridge(backdrop, Rect2(sample_origin, size), offsets, bridge_closed)
            continue
        if art == "04":
            _add_infirmary_architecture(room_origin, room_size, left_blend, backdrop, floor_light)
        else:
            var back := _sprite(backdrop, origin, -8)
            _set_sprite_region(back, Rect2(sample_origin, size))
            if art.is_valid_int() or art in ["B2", "E1", "E2"]:
                back.material = floor_light
                _replace_ground(back, art)
            elif art == "E3":
                back.region_rect.size.y = SWORD_HORIZON
                _add_sword_ledge(back.texture, room_size, data)
            elif art in ["S1", "S2"]:
                shaft_wall = back
            elif art == "S4":
                var well: Texture2D = load(GROUND + "S4_well.png")
                _sprite(well, origin + Vector2(0, room_size.y - well.get_height()), -8)
        if offsets.has("middle"):
            var prop := Config.point(offsets["middle"])
            if art == "S4":
                prop.y += floor_y - 579.0
            elif art == "E3":
                prop.y += floor_y - 298.0
            var texture: Texture2D = (preload(DETAILS + "balcony_open_rail.png") if art == "S4"
                else load(CUTOUTS + art + "_middle.png"))
            if art == "04":
                # The nearest bed foot is at row 74 of the trimmed furniture art.
                prop.y = floor_y - 73.0
                _add_infirmary_furniture(texture, room_origin + prop)
            elif art == "02" and floor_gap != Vector2.ZERO:
                # The two pews sit on opposite banks of the break in the nave.
                _add_cutout(texture, room_origin + prop, -6, Rect2(0, 0, 171, texture.get_height()))
                # Draw the right pew in front of the pier and behind the player.
                _add_cutout(texture, room_origin + prop + Vector2(467, 0), 2,
                    Rect2(446, 0, texture.get_width() - 446, texture.get_height()))
            else:
                _sprite(texture, room_origin + prop, -6)
        if offsets.has("near") and art != "E3":
            var texture: Texture2D = load(CUTOUTS + art + "_near.png")
            var prop := Config.point(offsets["near"])
            if art == "S4":
                _add_balcony_piers(data, texture)
            else:
                if FOREGROUND_FEET.has(art):
                    prop.y += floor_y - float(FOREGROUND_FEET[art])
                if art == "02" and floor_gap != Vector2.ZERO:
                    # Set the pier's foot back from the aisle behind the right pew.
                    prop.y -= 22.0
                elif art == "12":
                    # This post stands at the front of the left seating bank.
                    prop.y += 28.0
                if art.is_valid_int():
                    prop.x = clampf(prop.x, -18.0, room_width - texture.get_width() + 18.0)
                var front := _sprite(texture, room_origin + prop, -4 if art == "S3" else 1)
                if chasm_foreground:
                    front.material = chasm_foreground
    for passage: Dictionary in data.get("passages", []):
        var id: String = passage["id"]
        if id == "01_02":
            # The repaint includes the aisle and matches the lighting baked into both joins.
            var cloister: Texture2D = load(PASSAGES + "01_02_cloister.png")
            _sprite(cloister, Vector2(passage["x"], 0), -7).material = null
            continue
        if id == "03_04":
            # The two recessed doors are painted into the gallery at the route centers.
            var gallery: Texture2D = load(PASSAGES + "03_04_side_gallery_repaint.png")
            var gallery_origin := Vector2(passage["x"] - SIDE_GALLERY_LEFT_BLEED, 0)
            _sprite(gallery, gallery_origin, -7).material = floor_light
            continue
        if id == "05_06":
            _add_theatre_entrance(floor_light)
            continue
        if id == Layout.THEATRE_BACKSTAGE:
            _sprite(WORKSHOP_VESTIBULE, Vector2(Layout.THEATRE_BACKSTAGE_DIVIDER_X, 0), -8).material = floor_light
            continue
        var texture: Texture2D
        match id:
            Layout.BROKEN_ARCADE:
                texture = BROKEN_ARCADE
            _:
                texture = load(PASSAGES + id + ".png")
        var inset := (texture.get_width() - Layout.PASSAGE_WIDTH) / 2.0
        var passage_art := _sprite(texture, Vector2(passage["x"] - inset, 0), -7)
        _set_sprite_region(passage_art, Rect2(Vector2.ZERO, texture.get_size()))
        passage_art.material = floor_light
        # The broken arcade already carries its floor through the room joins.
        if id != Layout.BROKEN_ARCADE:
            _replace_ground(passage_art, id)
        var gap: Vector2 = passage["gap"]
        if gap != Vector2.ZERO and id != Layout.BROKEN_ARCADE:
            _add_chasm(realm, gap)
    _add_route_scenery(data)
    if chasm_foreground:
        _add_chasm(realm, floor_gap)
    if has_chapter_rooms or data["section"] in ["02", "S3", "return", "S4"]:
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
    _update_bridge_backdrop()
    _update_shaft_wall()
    _update_chasm_foreground()


func _add_theatre_entrance(floor_light: ShaderMaterial) -> void:
    # The facade covers the interior until the player enters from the street.
    theatre_exterior = _sprite(THEATRE_EXTERIOR, Vector2(Layout.THEATRE_EXTERIOR_X, 0), 3)
    theatre_exterior.material = floor_light


func show_theatre_exterior(outside: bool) -> void:
    if theatre_exterior:
        theatre_exterior.visible = outside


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
            _add_threshold(routes[0], preload(DETAILS + "cloister_stair.png"), -5)
        "mortal":
            _add_threshold(routes[0], preload(DETAILS + "clinic_stair.png"), -7)
        "abyss":
            _add_threshold(routes[0], preload(DETAILS + "gambling_recess.png"), -7)
        "S1":
            _add_threshold({"x": Layout.SHAFT_ENTRY_X, "floor": Layout.SHAFT_ENTRY.position.y},
                preload(DETAILS + "upper_shaft_entry.png"), -3)
            # Both thresholds sit inside arches already painted into the well wall.
            _add_threshold(routes[0], preload(DETAILS + "shaft_landing_sill.png"), -1)
            _add_threshold(routes[1], preload(DETAILS + "shaft_exit_sill.png"), -1)
        "S2":
            _add_threshold(routes[0], preload(DETAILS + "lower_shaft_exit.png"), -3)
            _add_threshold({"x": Layout.SHAFT_ENTRY_X, "floor": Layout.SHAFT_ENTRY.position.y},
                preload(DETAILS + "lower_shaft_entry.png"), -3)


func _add_threshold(route: Dictionary, texture: Texture2D, depth: int) -> void:
    var foot := Vector2(route["x"], route["floor"])
    _sprite(texture, foot - Vector2(texture.get_width() / 2.0, texture.get_height()), depth)


func _process(delta: float) -> void:
    if bridge_backdrop:
        _update_bridge_backdrop()
    if shaft_wall:
        _update_shaft_wall()
    if chasm_foreground:
        _update_chasm_foreground()
    if not ash.is_empty():
        ash_time += delta
        queue_redraw()


func _add_bridge(painting: Texture2D, region: Rect2, offsets: Dictionary, closed: bool) -> void:
    var deck: Texture2D = preload(GROUND + "B1.png")
    var material := ShaderMaterial.new()
    material.shader = BRIDGE
    material.set_shader_parameter("deck", deck)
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


func _update_shaft_wall() -> void:
    if not shaft_wall:
        return
    var travel := camera.get_screen_center_position().y - shaft_wall.region_rect.size.y * 0.5
    var last_sample := shaft_wall.texture.get_height() - shaft_wall.region_rect.size.y
    shaft_wall.region_rect.position.y = clampf(roundf(BLEED.y - travel * SHAFT_WALL_DRIFT), 0, last_sample)


func _make_infirmary_passage_shadow() -> GradientTexture2D:
    var gradient := Gradient.new()
    gradient.colors = PackedColorArray([Color("#111a28"), Color("#1c2939")])
    var backdrop := GradientTexture2D.new()
    backdrop.width = 1
    backdrop.height = Layout.FLOOR
    backdrop.gradient = gradient
    backdrop.fill_to = Vector2(0.0, 1.0)
    return backdrop


func _add_infirmary_architecture(origin: Vector2, size: Vector2, left_blend: float,
        painting: Texture2D, floor_light: ShaderMaterial) -> void:
    var overlap := Vector2(left_blend, 0)
    if left_blend > 0.0:
        var passage_shadow := _sprite(_make_infirmary_passage_shadow(), origin - overlap, -8)
        passage_shadow.material = null
        passage_shadow.scale = Vector2(left_blend, size.y) / passage_shadow.texture.get_size()

    # Keep the painted wall and skirting behind the separately grounded columns.
    var wall := _sprite(painting, origin, -8)
    _set_sprite_region(wall, Rect2(BLEED, size))
    wall.modulate = Color(0.66, 0.74, 0.82)

    # Continue the tiles under the passage's fade across the left margin.
    var tiles: Texture2D = load(GROUND + "04.png")
    var floor_art := _sprite(tiles, origin - overlap + Vector2(0, size.y - tiles.get_height()), -8)
    floor_art.material = floor_light
    _set_sprite_region(floor_art, Rect2(BLEED.x - left_blend, 0, size.x + left_blend, tiles.get_height()))

    var shade := _make_contact_shadow()
    for i in INFIRMARY_COLUMNS.size():
        _add_contact_shadow(shade, origin, INFIRMARY_COLUMN_SHADOWS[i], 0.95, -8)
        var rows: Array = INFIRMARY_COLUMNS[i]
        var sole := PackedVector2Array(INFIRMARY_SOLES[i])
        var join: Vector3i = rows.back()
        var plinth_transform := Transform2D.IDENTITY
        if i == 0:
            # Scale the bottom block on its own to keep the shaft and mouldings straight.
            plinth_transform.y.y = INFIRMARY_NEAR_PLINTH_SCALE
            plinth_transform.origin.y = join.x * (1.0 - INFIRMARY_NEAR_PLINTH_SCALE)
        _add_infirmary_contact_edge(origin, plinth_transform * sole)

        var samples := PackedVector2Array()
        for row: Vector3i in rows:
            samples.append(Vector2(row.y, row.x))
        if i > 0:
            samples.append_array(sole)
        for row_index in range(rows.size() - 1, -1, -1):
            var row: Vector3i = rows[row_index]
            samples.append(Vector2(row.z, row.x))
        _painted_polygon(painting, samples.duplicate(), samples, -8).position = origin
        if i == 0:
            var plinth := PackedVector2Array([Vector2(join.y, join.x)])
            plinth.append_array(sole)
            plinth.append(Vector2(join.z, join.x))
            _painted_polygon(painting, plinth_transform * plinth, plinth, -8).position = origin


func _add_infirmary_contact_edge(origin: Vector2, sole: PackedVector2Array) -> void:
    var shade := Color(0.08, 0.10, 0.15, 0.44)
    var points := PackedVector2Array()
    var colors := PackedColorArray()
    for point: Vector2 in sole:
        points.append(point - Vector2(0, 0.5))
        colors.append(shade)
    for i in range(sole.size() - 1, -1, -1):
        points.append(sole[i] + Vector2(0, 3))
        colors.append(Color(shade, 0.0))
    var contact := Polygon2D.new()
    contact.position = origin
    contact.z_index = -8
    contact.polygon = points
    contact.vertex_colors = colors
    add_child(contact)


func _replace_ground(back: Sprite2D, id: String) -> void:
    var texture: Texture2D = load(GROUND + id + ".png")
    var strip_y := back.region_rect.size.y - texture.get_height()
    var floor_art := _sprite(texture, back.position + Vector2(0, strip_y), back.z_index)
    floor_art.material = back.material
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
    _sprite(furniture, origin, -6).material = furniture_light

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
        opacity: float, depth: int) -> void:
    var shadow := _sprite(texture, origin + footprint.position, depth)
    shadow.material = null
    shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    shadow.scale = footprint.size / texture.get_size()
    shadow.self_modulate.a = opacity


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


func _update_chasm_foreground() -> void:
    if not chasm_foreground:
        return
    var position_x := camera.global_position.x
    var distance := minf(absf(position_x - floor_gap.x), absf(position_x - floor_gap.y))
    var fade := lerpf(0.92, 0.36, smoothstep(60.0, 170.0, distance))
    chasm_foreground.set_shader_parameter("fade_amount", fade)


func _add_chasm(realm: String, gap: Vector2) -> void:
    var chasm: Texture2D = load(DETAILS + ("chasm_heaven.png" if realm == "heaven" else "chasm_mortal.png"))
    var width := gap.y - gap.x
    var height := float(chasm.get_height())
    var opening := Polygon2D.new()
    opening.texture = chasm
    opening.material = ambient_light
    opening.position = Vector2(gap.x, Layout.FLOOR - CHASM_RECESS)
    opening.z_index = -4
    if realm == "abyss":
        opening.self_modulate = Color("#a8759a")
    opening.polygon = PackedVector2Array([
        Vector2(CHASM_RECESS, 0), Vector2(width - CHASM_RECESS, 0), Vector2(width, CHASM_RECESS),
        Vector2(width, height), Vector2(0, height), Vector2(0, CHASM_RECESS),
    ])
    var uv := PackedVector2Array()
    for point in opening.polygon:
        uv.append(Vector2(point.x / width * chasm.get_width(), point.y))
    opening.uv = uv
    add_child(opening)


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
