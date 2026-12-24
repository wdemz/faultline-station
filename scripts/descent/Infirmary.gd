extends Node2D
## The shutter, the girl's gift and the first profession recipe share one saved sequence.
const HUD = preload("res://scripts/ui/HUD.gd")
const LIGHT = preload("res://scripts/descent/InfirmaryLight.gdshader")
const SPIDER_LILY := preload("res://assets/descent/details/infirmary_spider_lily.png")
const LILY_TEXTURE_WIDTH := 68.0
const LILY_STEM_ANCHOR := Vector2(0.5, 0.97)
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const WIDTH := float(Layout.ROOM_WIDTH)
const SAVE_KEY := "infirmary_stage"
const RECIPE := "infirmary_butterfly"
const BEDSIDE := Vector2(566, 270)
const WINDOW := Vector2(584, 26)
const GIFT := Vector2(52, 254)
const ASCENT_TIME := 5.8
const GLASS := Color("#070a13")
const LEAD := Color("#323a50")
const STONE := Color("#687286")

enum Stage { DARK, ASKED, OPEN, GIFT_PROMISED, TOUCHED, FUSED, COMPLETE }

const GIRL := preload("res://assets/descent/details/infirmary_girl.png")
const QUILT := preload("res://assets/descent/details/infirmary_quilt.png")
const SKY := preload("res://assets/descent/parallax/04/gallery_sky_blood.png")
const ISLANDS := preload("res://assets/descent/parallax/04/gallery_islands_blood.png")
# Both v2 layers share the original composition, but have different pixel dimensions.
const VISTA_SIZE := Vector2(268, 130)
const WING_PIXELS := [
    "....bbbb..",
    "..bbvvvib.",
    ".bvvvviib.",
    "bvviiggb..",
    "bvgggbb...",
    ".bbvvbb...",
    "..bivgb...",
    "...bvgb...",
    "...bgb....",
    "....b.....",
]
const WING_COLORS := {
    "b": Color("#373468"), "v": Color("#9471df"), "g": Color("#588de4"), "i": Color("#d3d5ff"),
}
const FLOWERS := [
    Vector3(18, 298, 1.22), Vector3(43, 288, 0.74), Vector3(90, 287, 0.61),
    Vector3(164, 287, 0.82), Vector3(186, 302, 1.32), Vector3(211, 295, 0.67),
    Vector3(282, 289, 0.64), Vector3(314, 298, 1.04), Vector3(332, 288, 0.72),
    Vector3(390, 291, 0.78), Vector3(414, 305, 1.27), Vector3(435, 292, 0.57),
    Vector3(504, 289, 0.76), Vector3(594, 296, 0.69), Vector3(623, 302, 1.24),
]

var _level: Node2D
var _player: CharacterBody2D
var _recipe: Dictionary
var _stage := Stage.DARK
var _opening := 0.0
var _split := 0.0
var _time := 0.0
var _flight := 0.0
var _butterfly_seen := false
var _butterfly_age := 0.0
var _light := ShaderMaterial.new()
var _effects := Node2D.new()
var _flowers := Node2D.new()
var _dialogue := PanelContainer.new()
var _speaker := Label.new()
var _body := Label.new()
var _objective := Label.new()
var _girl := Sprite2D.new()
var _portrait := TextureRect.new()
var _wing: ImageTexture


func build(level: Node2D, hud: CanvasLayer, recipe: Dictionary) -> void:
    _level = level
    _player = level.player
    _recipe = recipe
    var saved: Variant = _level.progress.get(SAVE_KEY, Stage.DARK)
    if saved is int or saved is float:
        _stage = clampi(int(saved), Stage.DARK, Stage.COMPLETE) as Stage
    _opening = float(_stage >= Stage.OPEN)
    _split = float(_stage >= Stage.TOUCHED)
    _flight = ASCENT_TIME if _stage == Stage.COMPLETE else 0.0
    _girl.texture = GIRL
    _girl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
    _girl.centered = false
    _girl.position = Vector2(567, 212)
    _girl.scale = Vector2(48, 32) / GIRL.get_size()
    _girl.self_modulate = Color("#cad3e0")
    add_child(_girl)
    # Keep the quilt anchored to the bed while the girl breathes behind it.
    var quilt := Sprite2D.new()
    quilt.texture = QUILT
    quilt.centered = false
    quilt.position = Vector2(529, 235)
    add_child(quilt)
    _wing = _pixel_texture(WING_PIXELS, WING_COLORS)
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    z_index = -4

    var capture := BackBufferCopy.new()
    capture.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
    capture.z_as_relative = false
    capture.z_index = 6
    add_child(capture)
    var grade := ColorRect.new()
    grade.position.x = -Layout.PASSAGE_WIDTH
    grade.size = Vector2(WIDTH + Layout.PASSAGE_WIDTH, 360)
    grade.z_as_relative = false
    grade.z_index = 7
    grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _light.shader = LIGHT
    _light.set_shader_parameter("gallery_width", float(Layout.PASSAGE_WIDTH))
    _light.set_shader_parameter("opening", _opening)
    _light.set_shader_parameter("split", _split)
    grade.material = _light
    add_child(grade)
    _effects.z_as_relative = false
    _effects.z_index = 9
    _effects.draw.connect(_draw_effects)
    add_child(_effects)
    _flowers.show_behind_parent = true
    _flowers.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    _flowers.draw.connect(_draw_flowers)
    _effects.add_child(_flowers)
    _build_caption(hud.get_node("Layout"))


func _build_caption(ui: Control) -> void:
    var accent := Color("#c1b9df")
    ui.add_child(_objective)
    _objective.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    _objective.offset_left = -82
    _objective.offset_right = 82
    _objective.offset_top = 39
    _objective.offset_bottom = 62
    _objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _objective.add_theme_font_size_override("font_size", 12)
    _objective.add_theme_stylebox_override("normal", HUD.descent_badge(accent))
    _objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _objective.hide()
    ui.add_child(_dialogue)
    _dialogue.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    _dialogue.offset_left = -219
    _dialogue.offset_right = 219
    _dialogue.offset_top = -94
    _dialogue.offset_bottom = -28
    var frame := HUD.descent_badge(accent)
    frame.content_margin_left = 14
    frame.content_margin_right = 14
    frame.content_margin_top = 6
    frame.content_margin_bottom = 8
    _dialogue.add_theme_stylebox_override("panel", frame)
    var words := VBoxContainer.new()
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    _dialogue.add_child(row)
    _portrait.texture = GIRL
    _portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _portrait.custom_minimum_size = Vector2(78, 52)
    row.add_child(_portrait)
    words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(words)
    _speaker.add_theme_font_size_override("font_size", 11)
    _speaker.modulate = accent
    _body.add_theme_font_size_override("font_size", 14)
    _body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    words.add_child(_speaker)
    words.add_child(_body)
    _dialogue.hide()


func _say(speaker: String, words: String) -> void:
    _portrait.visible = speaker == "病床上的小女孩"
    _speaker.text = speaker
    _body.text = words
    _dialogue.show()


func _set_stage(next: Stage) -> void:
    _stage = next
    _level.progress[SAVE_KEY] = next


func _can_play() -> bool:
    var x := to_local(_player.global_position).x
    return x >= 0.0 and x < WIDTH and _player.health > 0 and not _level.finished and not _level.transferring


func _at_bed() -> bool:
    return to_local(_player.global_position).distance_to(BEDSIDE) < 61.0


func handle_input(event: InputEvent) -> bool:
    if not _can_play() or not event.is_action_pressed("interact") or event.is_echo():
        return false
    if _stage == Stage.TOUCHED:
        if not _level.fuse_profession(RECIPE):
            return false
        _set_stage(Stage.FUSED)
        _dialogue.hide()
        _level.hud.show_notice("职业合成 · " + _level.get_current_profession()["name"],
            _recipe.get("description", ""))
        return true
    if not _at_bed():
        return false
    match _stage:
        Stage.DARK:
            _set_stage(Stage.ASKED)
            _say("病床上的小女孩", "能帮我打开上面的窗吗？我想再感觉一次风。")
        Stage.ASKED:
            _set_stage(Stage.OPEN)
            _player.cue_action(&"interact", 0.52)
            _dialogue.hide()
        Stage.OPEN:
            if _opening < 0.9:
                return true
            _set_stage(Stage.GIFT_PROMISED)
            _say("病床上的小女孩", "谢谢你。我在靠近月光的第一张病床旁，给你留了一份礼物。")
        Stage.GIFT_PROMISED:
            _say("病床上的小女孩", "沿着病床往左走，看到蝴蝶就停下来。")
        Stage.COMPLETE:
            _say("病床上的小女孩", "你看，花开了。")
        _:
            return false
    return true


func _process(delta: float) -> void:
    var at := to_local(_player.global_position)
    var active := _can_play()
    var camera: Camera2D = _player.camera
    var view_x := to_local(camera.get_screen_center_position()).x
    var half_width := get_viewport_rect().size.x / camera.zoom.x * 0.5
    visible = view_x + half_width > -Layout.PASSAGE_WIDTH and view_x - half_width < WIDTH
    if not visible and not _objective.visible and not _dialogue.visible:
        return

    _time += delta
    _opening = move_toward(_opening, float(_stage >= Stage.OPEN), delta / 0.95)
    _split = move_toward(_split, float(_stage >= Stage.TOUCHED), delta / 1.18)
    _light.set_shader_parameter("opening", _opening)
    _light.set_shader_parameter("split", _split)
    if _stage == Stage.GIFT_PROMISED and active:
        if at.x < 134.0:
            _butterfly_seen = true
        if _butterfly_seen:
            _butterfly_age += delta
            if _butterfly_age >= 0.20 and at.distance_to(_butterfly_position()) <= 30.0:
                _set_stage(Stage.TOUCHED)
    if _stage == Stage.FUSED and active:
        _flight = minf(_flight + delta, ASCENT_TIME)
        _flowers.queue_redraw()
        if _flight >= ASCENT_TIME:
            _set_stage(Stage.COMPLETE)
    if active and _stage == Stage.TOUCHED:
        if not _dialogue.visible or _speaker.text != "职业合成":
            var base: String = _level.get_current_profession()["name"]
            _say("职业合成  ·  E 确认", "%s ＋ %s → %s\n%s" % [
                base, _recipe.get("essence", "蝶魂"), _level.fusion_preview(RECIPE),
                _recipe.get("description", "")])
    elif not active or not _at_bed():
        _dialogue.hide()
    var hint := _hint()
    _objective.text = hint
    _objective.visible = active and not hint.is_empty() and _level.nearby_route.get("target")!=Layout.GALLERY
    queue_redraw()
    _effects.queue_redraw()


func _hint() -> String:
    match _stage:
        Stage.DARK: return "去右侧病床" if not _at_bed() else "E  与小女孩说话"
        Stage.ASKED: return "E  拉动窗绳" if _at_bed() else "回右侧病床旁开窗"
        Stage.OPEN:
            if _opening >= 0.9:
                return "E  再与小女孩说话" if _at_bed() else "回到右侧病床"
        Stage.GIFT_PROMISED: return "靠近蝴蝶" if _butterfly_seen else "←  第一张病床旁"
        Stage.COMPLETE: return ""
    return ""


func _pixel_texture(rows: Array, palette: Dictionary) -> ImageTexture:
    var image := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
    for y in rows.size():
        for x in rows[y].length():
            var key: String = rows[y][x]
            if palette.has(key):
                image.set_pixel(x, y, palette[key])
    return ImageTexture.create_from_image(image)


func _draw() -> void:
    _draw_window()
    var breath := 1 if sin(_time * 1.85) > 0.73 else 0
    _girl.position.y = 212 + breath
    _girl.scale.y = (32.0 - breath) / GIRL.get_height()


func _draw_window() -> void:
    var frame := PackedVector2Array([
        WINDOW + Vector2(0, -12), WINDOW + Vector2(15, -1), WINDOW + Vector2(24, 12),
        WINDOW + Vector2(28, 30), WINDOW + Vector2(28, 76), WINDOW + Vector2(-28, 76),
        WINDOW + Vector2(-28, 30), WINDOW + Vector2(-24, 12), WINDOW + Vector2(-15, -1)])
    draw_colored_polygon(frame, Color("#0e1423"))
    draw_set_transform(WINDOW)
    var pane := PackedVector2Array([
        Vector2(0, -6), Vector2(17, 9), Vector2(23, 32), Vector2(23, 70),
        Vector2(-23, 70), Vector2(-23, 32), Vector2(-17, 9)])
    draw_colored_polygon(pane, GLASS)
    if _opening > 0.0:
        # The camera stops at the bed, so track the player's approach to the shutters.
        var travel := clampf(to_local(_player.global_position).x - BEDSIDE.x, -150.0, 75.0)
        var sky_origin := Vector2(87 - roundf(travel * 0.04), 8)
        var land_origin := Vector2(119 - roundf(travel * 0.14), 8)
        var sky_uv := PackedVector2Array()
        var land_uv := PackedVector2Array()
        for point in pane:
            sky_uv.append((point + sky_origin) / VISTA_SIZE)
            land_uv.append((point + land_origin) / VISTA_SIZE)
        var tint := Color(1, 1, 1, _opening)
        draw_colored_polygon(pane, tint, sky_uv, SKY)
        draw_colored_polygon(pane, tint, land_uv, ISLANDS)
    # A quatrefoil over twin lancets stays fixed behind the moving shutters.
    var mullion := Color("#4a5366")
    draw_line(Vector2(0, 31), Vector2(0, 70), mullion, 2.0)
    for side in [-1, 1]:
        draw_arc(Vector2(side * 11, 41), 10.5, PI, TAU, 16, mullion, 2.0)
        draw_circle(Vector2(side * 5, 20), 5, mullion, false, 1.5)
        draw_circle(Vector2(0, 20 + side * 5), 5, mullion, false, 1.5)
    draw_line(Vector2(-23, 52), Vector2(23, 52), mullion)
    var width := roundf(23.0 - 17.0 * _opening)
    for side: float in [-1.0, 1.0]:
        var hinge := side * 23.0
        var inner := side * (23.0 - width)
        var sash := PackedVector2Array([
            Vector2(hinge, 32), Vector2(side * 17.0, 10), Vector2(inner, -5 + 16 * _opening),
            Vector2(inner, 70 - 5 * _opening), Vector2(hinge, 70)])
        draw_colored_polygon(sash, GLASS.lerp(Color("#1a263a"), _opening))
        draw_polyline(_closed(sash), LEAD, 1.0)
        draw_line(Vector2(hinge, 38), Vector2(inner, 38), LEAD, 2.0)
        draw_line(Vector2(hinge, 52), Vector2(inner, 52), LEAD)
        draw_line(Vector2(hinge - side * 2, 23), Vector2(inner + side, 7), Color("#192235"))
    draw_set_transform(Vector2.ZERO)
    draw_polyline(_closed(frame), Color("#111725"), 6.0)
    draw_polyline(_closed(frame), STONE, 2.0)
    for side in [-1, 1]:
        var pillar := WINDOW + Vector2(side * 30, 30)
        draw_rect(Rect2(pillar - Vector2(2, 0), Vector2(5, 46)), Color("#343e55"))
        draw_line(pillar, pillar + Vector2(0, 46), STONE)
        for height in [0, 40]:
            draw_rect(Rect2(pillar + Vector2(-4, height), Vector2(9, 4)), LEAD)
            draw_rect(Rect2(pillar + Vector2(-4, height), Vector2(9, 1)), STONE)
    draw_rect(Rect2(WINDOW + Vector2(-34, 75), Vector2(68, 5)), Color("#424b60"))
    draw_rect(Rect2(WINDOW + Vector2(-32, 75), Vector2(64, 1)), STONE)
    var cord_end := Vector2(553, 218 + roundf(_opening * 5.0))
    draw_line(WINDOW + Vector2(-29, 77), cord_end, Color("#756565"))
    draw_rect(Rect2(cord_end - Vector2(2, 1), Vector2(5, 7)), Color("#a38771"), false)
    for i in 24:
        var t := fposmod(i * 0.618 + _time * 0.045, 1.0)
        var x := 584.0 - t * 96.0 + sin(i * 17.0 + _time * 0.5) * (13.0 + t * 28.0)
        var mote := Vector2(x, 104.0 + t * 178.0).round()
        draw_rect(Rect2(mote, Vector2.ONE), Color("#fff4d1", sin(PI * t) * _opening * 0.78))


func _closed(points: PackedVector2Array) -> PackedVector2Array:
    var loop := points.duplicate()
    loop.append(loop[0])
    return loop


func _butterfly_position() -> Vector2:
    var travel := ease(clampf(_flight / 4.8, 0.0, 1.0), -1.65)
    var arc := Vector2(450.0 * travel, -212.0 * travel - sin(travel * PI) * 52.0)
    var hover := Vector2(sin(_time * 3.7) * 6.0, cos(_time * 5.5) * 4.0)
    return (GIFT + arc + hover).round()


func _draw_grass() -> void:
    # Replay the same tufts as the bloom travels, including on a restored save.
    var rng := RandomNumberGenerator.new()
    rng.seed = 8407
    for flower: Vector3 in FLOWERS:
        var growth := smoothstep(0.0, 0.62, _flight - flower.x / WIDTH * 4.6)
        if growth <= 0.0:
            break
        var radius := 12.0 + 26.0 * flower.z
        var base := Vector2(flower.x, flower.y)
        _flowers.draw_set_transform(base, 0.0, Vector2(1.0, 0.17))
        _flowers.draw_circle(Vector2.ZERO, radius, Color(0.02, 0.03, 0.04, 0.42 * growth))
        _flowers.draw_circle(Vector2(0, -10), radius * 0.86, Color(0.09, 0.14, 0.12, 0.93 * growth))
        _flowers.draw_set_transform(Vector2.ZERO)
        var light := smoothstep(200.0, 530.0, flower.x)
        var tip := Color("#778679").lerp(Color("#c5c7a0"), light)
        for i in int(radius * 2.2):
            var offset := rng.randf_range(-1.0, 1.0)
            var depth := sqrt(1.0 - offset * offset)
            var root := (base + Vector2(offset * radius, rng.randf_range(-4, 4) * depth)).round()
            var height := rng.randf_range(6, 17) * depth * growth
            var shade := Color("#202d2b").lerp(Color("#506054"), rng.randf())
            _flowers.draw_rect(Rect2(root - Vector2(3, 1), Vector2(6, 2)), Color(shade, growth))
            for side in [-1, 1]:
                var blade := Vector2(side * rng.randf_range(0.12, 0.82), -rng.randf_range(0.5, 1.0)) * height
                var bend := root + (blade * Vector2(0.33, 0.65)).round()
                var end := root + blade.round()
                var glint := shade.lerp(tip, pow(rng.randf(), 2.0) * 0.82)
                _flowers.draw_line(root, bend, Color(shade, growth))
                _flowers.draw_line(bend, end, Color(glint, growth))


func _draw_flowers() -> void:
    if _stage < Stage.FUSED:
        return
    _draw_grass()
    var art_size := SPIDER_LILY.get_size()
    var size := art_size * (LILY_TEXTURE_WIDTH / art_size.x)
    var rect := Rect2(-size * LILY_STEM_ANCHOR, size)
    for index in FLOWERS.size():
        var flower: Vector3 = FLOWERS[index]
        var bloom := clampf((_flight - flower.x / WIDTH * 4.6) / 0.75, 0.0, 1.0)
        if bloom <= 0.0:
            continue
        var spread := lerpf(0.3, 1.0, smoothstep(0.18, 1.0, bloom))
        var flip := 1.0 if index % 2 == 0 else -1.0
        var bloom_scale := Vector2(spread * flip, ease(bloom, 0.55)) * flower.z
        var opacity := smoothstep(0.0, 0.25, bloom)
        _flowers.draw_set_transform(Vector2(flower.x, flower.y), 0.0, bloom_scale)
        var tint := Color("#953e64").lerp(Color("#ffe3d8"), smoothstep(0.55, 1.25, flower.z))
        _flowers.draw_texture_rect(SPIDER_LILY, rect, false, Color(tint, opacity))
    _flowers.draw_set_transform(Vector2.ZERO)


func _draw_effects() -> void:
    var showing := _butterfly_seen and _stage == Stage.GIFT_PROMISED
    if showing or (_stage >= Stage.TOUCHED and _stage != Stage.COMPLETE):
        var at := _butterfly_position()
        var opacity := clampf(_butterfly_age * 5.0, 0.0, 1.0) if showing else 1.0
        if _stage == Stage.FUSED:
            opacity = 1.0 - smoothstep(4.8, ASCENT_TIME, _flight)
        for index in 9:
            var drift := fposmod(_time * 1.25 + index / 9.0, 1.0)
            var offset := Vector2(sin(index * 6.1) * drift * 20.0, drift * 23.0)
            if _stage == Stage.FUSED:
                offset.x -= drift * 22.0
            _effects.draw_rect(Rect2((at + offset).round(), Vector2.ONE * (1 + index % 3 / 2)),
                Color("#a8afff", opacity * (1.0 - drift)))
        var flap := roundf(3.0 + absf(sin(_time * 13.0)) * 9.0)
        for side: float in [-1.0, 1.0]:
            _effects.draw_set_transform(at, 0.0, Vector2(-side, 1.0))
            var rect := Rect2(Vector2(-flap, -8), Vector2(flap, 12))
            _effects.draw_texture_rect(_wing, rect, false, Color(1, 1, 1, opacity))
        _effects.draw_set_transform(Vector2.ZERO)
        _effects.draw_line(at - Vector2(0, 4), at + Vector2(0, 5), Color("#c8c5ff", opacity))
