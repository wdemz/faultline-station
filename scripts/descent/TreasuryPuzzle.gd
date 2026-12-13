extends Node2D
## The treasury's physical floor, rising notes and inverted ceiling share room coordinates.
const Player = preload("res://scripts/player/PlayerController.gd")
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Constants = preload("res://scripts/utils/Constants.gd")
const ARCHITECTURE := preload("res://assets/descent/treasury/architecture.png")
const PANORAMA := preload("res://assets/descent/treasury/panorama.png")
const STONE_FLOOR := preload("res://assets/descent/treasury/dormant_floor.png")
const KEY_FLAG := "treasury_church_key"
const NOTES_FLAG := "treasury_piano_notes"
const PIANO_FLAG := "treasury_piano_awake"
const GRAVITY_FLAG := "treasury_gravity_inverted"
const WIDTH := float(Layout.TREASURY_WIDTH)
const FLOOR := float(Layout.FLOOR)
const ART_SCALE := Vector2.ONE * (WIDTH / 1672.0)
const ART_ORIGIN := Vector2(0, FLOOR - 583.0 * ART_SCALE.y)
const FRAME_SIZE := Vector2(1672, 941) * ART_SCALE
const CEILING := 14.0
const ARTIFACT := ART_ORIGIN + Vector2(747, 266) * ART_SCALE
const PIANO_SWITCH := ART_ORIGIN + Vector2(168, 543) * ART_SCALE
const FLOOR_ART := Rect2(0, 580, 1672, 130)
const FLOOR_CHANGE_TIME := 0.55
const SWITCH := Vector2(105, 152)
const BALCONY := Rect2(78, 167, 63, 10)
const FIRST_KEY_X := 292.0 * ART_SCALE.x
const LAST_KEY_X := 1563.0 * ART_SCALE.x
const KEYBED_BACK := Rect2(266, 585, 1333, 0)
const KEYBED_FRONT := Rect2(171, 682, 1488, 0)
const WHITE_KEY_FRONT_X := [201, 258, 324, 390, 456, 525, 592, 661, 730, 799, 864,
    931, 997, 1065, 1134, 1202, 1268, 1338, 1410, 1482, 1553, 1620]
const BLACK_KEY_BACK_X := [326, 391, 512, 579, 701, 768, 888, 956, 1075, 1142,
    1272, 1340, 1472, 1542]
const KEY_COUNT := 26
const OCTAVE_KEYS := 12
const RISE_TIME := 0.5
const GOLD := Color("#f4ce80")
const MINT := Color("#aef1d8")
const DARK := Color("#10252e")
const BLACK_KEYS := [1, 3, 6, 8, 10]
const NOTE_PIXELS := [
    "....##..",
    "....####",
    "....##.#",
    "....##..",
    ".#####..",
    "######..",
    ".####...",
]

signal awakened
signal gravity_flipped
signal artifact_touched(world_position: Vector2)

var inverted := false
var portal_amount := 0.0
var enabled := true
var _player: Player
var _progress: Dictionary
var _switch: Sprite2D
var _stone_floor: Sprite2D
var _painted_keys: Array[Vector2] = []
var _platforms: Array[StaticBody2D] = []
var _voices: Array[AudioStreamPlayer] = []
var _rise := PackedFloat32Array()
var _rings := PackedFloat32Array()
var _played := 0
var _pressed := -1
var _lit_key := -1
var _key_glow := 0.0
var _awake := false
var _view_y := 1.0
var _portal_started := false
var _clock := 0.0


func build(player: Player, progress: Dictionary) -> void:
    _player = player
    _progress = progress
    position.x = Layout.TREASURY_START_X
    z_index = 2
    process_priority = 100

    _add_surface(Rect2(0, CEILING - 11, WIDTH, 11), false)
    _add_surface(BALCONY, true)
    _add_surface(Rect2(14, 282, 143, 6), true)
    _switch = _add_prop(ARCHITECTURE, Rect2(417, 875, 359, 376),
        Rect2(SWITCH - Vector2(13, 14), Vector2(26, 29)))
    _build_keys()

    var saved_keys: Variant = progress.get(NOTES_FLAG, 0)
    if saved_keys is int or saved_keys is float:
        _played = int(saved_keys) & ((1 << KEY_COUNT) - 1)
    inverted = progress.get(GRAVITY_FLAG) == true
    _awake = progress.get(PIANO_FLAG) == true or inverted
    _stone_floor = _add_prop(STONE_FLOOR, FLOOR_ART,
        Rect2(_art_point(FLOOR_ART.position), FLOOR_ART.size * ART_SCALE))
    _stone_floor.name = "DormantStoneFloor"
    _stone_floor.z_index = -7
    _stone_floor.visible = not _awake
    for key in KEY_COUNT:
        var platform := _add_surface(Rect2(_key_x(key) - 18.0, _note_top(key), 36.0, 6.0), true)
        platform.collision_layer = Constants.GROUND if _has_note(key) else 0
        _platforms.append(platform)
        _rise.append(RISE_TIME if _has_note(key) else 0.0)
        _rings.append(0.0)
    if inverted:
        _restore_inversion()


static func migrate_progress(progress: Dictionary, section: String) -> void:
    var old_keys: Variant = progress.get(NOTES_FLAG)
    if old_keys is float or old_keys is int:
        var notes := 0
        for key in KEY_COUNT:
            var old_key := floori((key + 0.5) * OCTAVE_KEYS / KEY_COUNT)
            if (int(old_keys) & (1 << old_key)) != 0:
                notes |= 1 << key
        progress[NOTES_FLAG] = notes
    if section != "heaven":
        return
    var point: Variant = progress.get("position")
    if point is not Array or point.size() != 2 or (point[0] is not float and point[0] is not int):
        return
    var x := float(point[0])
    var old_door := Layout.TREASURY_START_X + Layout.ROOM_WIDTH
    var balcony_edge := Layout.TREASURY_START_X + 68.0
    if x >= old_door:
        point[0] = x + Layout.TREASURY_EXTRA_WIDTH
    elif x > balcony_edge:
        point[0] = remap(x, balcony_edge, old_door, balcony_edge, Layout.TREASURY_DOOR_X)


func contains(world_x: float) -> bool:
    return world_x >= position.x and world_x < position.x + WIDTH


func piano_switch_available() -> bool:
    if not enabled or inverted or _awake or _player.health <= 0 or not _player.is_on_floor():
        return false
    var at := _player.global_position - position
    var feet := at.y + _player.body_half_height()
    return absf(at.x - PIANO_SWITCH.x) < 36.0 and absf(feet - FLOOR) < 9.0


func gravity_switch_available() -> bool:
    if not enabled or inverted or not _awake or _stone_floor.visible or _player.health <= 0 or not _player.is_on_floor():
        return false
    var at := _player.global_position - position
    return absf(at.x - SWITCH.x) < 29.0 and absf(at.y + _player.body_half_height() - BALCONY.position.y) < 2.0


func press_switch() -> bool:
    if piano_switch_available():
        _awake = true
        var reveal := create_tween()
        reveal.tween_property(_stone_floor, "modulate:a", 0.0, FLOOR_CHANGE_TIME)
        reveal.tween_callback(_finish_piano_reveal)
        return true
    if not gravity_switch_available():
        return false
    inverted = true
    _progress[GRAVITY_FLAG] = true
    _player.velocity = Vector2.ZERO
    _player.set_gravity_inverted(true)
    _player.camera.enabled = false
    _switch.modulate = MINT
    var turn := create_tween()
    turn.tween_method(_set_view_y, 1.0, -1.0, 0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    gravity_flipped.emit()
    return true


func _finish_piano_reveal() -> void:
    _stone_floor.hide()
    _progress[PIANO_FLAG] = true
    _play_key(0)
    awakened.emit()


func retry_portal() -> void:
    portal_amount = 0.0


func _restore_inversion() -> void:
    _player.set_gravity_inverted(true)
    _player.camera.enabled = false
    _view_y = -1.0
    _switch.modulate = MINT
    if not contains(_player.position.x):
        _player.position.x = position.x + SWITCH.x
    _player.position.y = clampf(_player.position.y, CEILING + _player.body_half_height(), FLOOR - _player.body_half_height())
    _player.camera.reset_smoothing()


func _physics_process(delta: float) -> void:
    for key in KEY_COUNT:
        if _has_note(key) and _rise[key] < RISE_TIME:
            _rise[key] = minf(_rise[key] + delta, RISE_TIME)
            if _rise[key] >= RISE_TIME:
                _platforms[key].collision_layer = Constants.GROUND
        _rings[key] = maxf(0.0, _rings[key] - delta)
    if not enabled or _player.health <= 0 or not contains(_player.global_position.x):
        _pressed = -1
        return
    var at := _player.global_position - position
    if inverted:
        var touching := absf(at.x - ARTIFACT.x) <= 23.0 and absf(at.y - ARTIFACT.y) <= 26.0
        if not touching:
            _portal_started = false
        elif not _portal_started and _view_y <= -0.99:
            _portal_started = true
            _progress[KEY_FLAG] = true
            artifact_touched.emit(to_global(ARTIFACT))
        return
    var feet := at.y + _player.body_half_height()
    if (_awake and not _stone_floor.visible and _player.is_on_floor() and absf(feet - FLOOR) < 2.0
            and at.x >= KEYBED_BACK.position.x * ART_SCALE.x and at.x < KEYBED_BACK.end.x * ART_SCALE.x):
        var key := _painted_key_at(at.x / ART_SCALE.x)
        if key != _pressed:
            _pressed = key
            _play_key(key)
    else:
        _pressed = -1


func _process(delta: float) -> void:
    _clock += delta
    _key_glow = move_toward(_key_glow, 0.0, delta * 2.0)
    queue_redraw()
    if inverted:
        _update_view()


func _set_view_y(amount: float) -> void:
    _view_y = amount
    _update_view()


func _update_view() -> void:
    # Reflect the world around the screen center. CanvasLayer controls keep their normal orientation.
    var viewport := get_viewport()
    var center := viewport.get_visible_rect().size * 0.5
    var camera := _player.camera
    var scale_y := maxf(absf(_view_y), 0.04) * (-1.0 if _view_y < 0.0 else 1.0)
    var view := Transform2D(Vector2(camera.zoom.x, 0),
        Vector2(0, camera.zoom.y * scale_y), Vector2.ZERO)
    view.origin = center - view.basis_xform(camera.global_position)
    viewport.canvas_transform = view


func _exit_tree() -> void:
    if inverted and is_instance_valid(_player) and _player.camera.is_inside_tree():
        _player.camera.enabled = true
        _player.camera.force_update_scroll()


func _play_key(key: int) -> void:
    var note := clampi(roundi(remap(_painted_keys[key].x * ART_SCALE.x,
        FIRST_KEY_X, LAST_KEY_X, 0.0, KEY_COUNT - 1.0)), 0, KEY_COUNT - 1)
    _played |= 1 << note
    _progress[NOTES_FLAG] = _played
    _rings[note] = RISE_TIME
    _lit_key = key
    _key_glow = 1.0
    _voices[key].play()


func _has_note(key: int) -> bool:
    return (_played & (1 << key)) != 0


func _key_x(key: int) -> float:
    return roundf(lerpf(FIRST_KEY_X, LAST_KEY_X, float(key) / (KEY_COUNT - 1)))


func _note_top(key: int) -> float:
    return roundf(lerpf(137.0, FLOOR - 23.0, float(key) / (KEY_COUNT - 1)))


func _add_surface(rect: Rect2, one_way: bool) -> StaticBody2D:
    var body := StaticBody2D.new()
    body.position = rect.get_center()
    body.collision_layer = Constants.GROUND
    body.collision_mask = 0
    var collider := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = rect.size
    collider.shape = shape
    collider.one_way_collision = one_way
    body.add_child(collider)
    add_child(body)
    return body


func _add_prop(texture: Texture2D, region: Rect2, frame: Rect2) -> Sprite2D:
    var sprite := Sprite2D.new()
    sprite.texture = texture
    sprite.region_enabled = true
    sprite.region_rect = region
    sprite.region_filter_clip_enabled = true
    sprite.position = frame.get_center()
    sprite.scale = frame.size / region.size
    add_child(sprite)
    return sprite


func _art_point(point: Vector2) -> Vector2:
    return ART_ORIGIN + point * ART_SCALE


func _build_keys() -> void:
    # Store the two rows' centers at the rear edge so footsteps follow the painted keys.
    for x: int in WHITE_KEY_FRONT_X:
        var back_x := remap(x, KEYBED_FRONT.position.x, KEYBED_FRONT.end.x,
            KEYBED_BACK.position.x, KEYBED_BACK.end.x)
        _painted_keys.append(Vector2(back_x, 672))
    for x: int in BLACK_KEY_BACK_X:
        _painted_keys.append(Vector2(x, 620))
    _painted_keys.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
    for key in _painted_keys.size():
        var voice := AudioStreamPlayer.new()
        voice.stream = _piano_voice(key)
        voice.volume_db = -8.0
        add_child(voice)
        _voices.append(voice)


func _painted_key_at(back_x: float) -> int:
    for key in _painted_keys.size() - 1:
        if back_x < (_painted_keys[key].x + _painted_keys[key + 1].x) * 0.5:
            return key
    return _painted_keys.size() - 1


func _piano_voice(key: int) -> AudioStreamWAV:
    const RATE := 22050
    var frequency := 261.6256 * pow(2.0, float(key) / OCTAVE_KEYS)
    var data := PackedByteArray()
    data.resize(RATE * 2)
    for sample in RATE:
        var time := float(sample) / RATE
        var phase := TAU * frequency * time
        var strike := minf(time * 350.0, 1.0)
        var voice := 0.68 * sin(phase) * exp(-4.1 * time) \
            + 0.20 * sin(phase * 2.003) * exp(-8.7 * time) \
            + 0.09 * sin(phase * 3.012) * exp(-15.0 * time) \
            + 0.03 * sin(phase * 5.037) * exp(-32.0 * time)
        var tail := 1.0 - smoothstep(0.75, 1.0, time)
        data.encode_s16(sample * 2, roundi(voice * strike * tail * 26000.0))
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = RATE
    stream.data = data
    return stream


func _draw() -> void:
    var pulse := 0.55 + sin(_clock * 4.0) * 0.3
    if _awake:
        draw_rect(Rect2(_art_point(Vector2(238, 590)), Vector2(8, 7) * ART_SCALE), Color(MINT, pulse))
        if _lit_key >= 0 and (_key_glow > 0.0 or _pressed == _lit_key):
            _draw_key_light(_painted_keys[_lit_key], maxf(_key_glow, 0.22 if _pressed == _lit_key else 0.0))
    else:
        _draw_spark(_art_point(Vector2(185, 491)), Color(GOLD, pulse))
    for key in KEY_COUNT:
        if _has_note(key):
            _draw_note_step(key)
    if portal_amount > 0.0:
        _draw_portal()


func _draw_key_light(key: Vector2, energy: float) -> void:
    var front_x := remap(key.x, KEYBED_BACK.position.x, KEYBED_BACK.end.x,
        KEYBED_FRONT.position.x, KEYBED_FRONT.end.x)
    var y := key.y
    var rear_y := KEYBED_BACK.position.y
    var depth := KEYBED_FRONT.position.y - rear_y
    var top_x := lerpf(key.x, front_x, (y - 21.0 - rear_y) / depth)
    var bottom_x := lerpf(key.x, front_x, (y - rear_y) / depth)
    var glow := PackedVector2Array([
        _art_point(Vector2(top_x - 15, y - 21)), _art_point(Vector2(top_x + 15, y - 21)),
        _art_point(Vector2(bottom_x + 17, y)), _art_point(Vector2(bottom_x - 17, y)),
    ])
    draw_colored_polygon(glow, Color(MINT, energy * 0.64))
    draw_line(glow[2], glow[3], Color(MINT, energy), 2.0)


func _draw_note_step(key: int) -> void:
    var x := _key_x(key)
    var life := _rise[key] / RISE_TIME
    var at := Vector2(x, roundf(lerpf(FLOOR - 11, _note_top(key), ease(life, 0.48))))
    var tint := MINT if key % OCTAVE_KEYS in BLACK_KEYS else GOLD
    if life >= 1.0:
        draw_rect(Rect2(at + Vector2(-18, 0), Vector2(36, 6)), DARK)
        draw_rect(Rect2(at + Vector2(-18, 0), Vector2(36, 2)), tint)
        draw_rect(Rect2(at + Vector2(-14, 6), Vector2(28, 2)), tint.darkened(0.45))
        var echo := 1.0 - _rings[key] / RISE_TIME
        if echo < 1.0:
            var trail_y := lerpf(FLOOR - 11, at.y, ease(echo, 0.65))
            _draw_note(Vector2(x + 9, trail_y).round(), Color(tint, 1.0 - echo), 1)
    else:
        var trail := 1.0 - life
        _draw_spark(at + Vector2(-11, 10), Color(tint, trail))
        _draw_spark(at + Vector2(10, 18), Color(tint, trail * 0.65))
    _draw_note(at + Vector2(-2, -4), tint, 2)


func _draw_note(at: Vector2, tint: Color, pixel: int) -> void:
    var origin := at - Vector2(4, 5) * pixel
    for row in NOTE_PIXELS.size():
        for column in NOTE_PIXELS[row].length():
            if NOTE_PIXELS[row][column] == "#":
                var point := origin + Vector2(column, row) * pixel
                draw_rect(Rect2(point + Vector2.ONE, Vector2.ONE * pixel), Color(DARK, tint.a))
                draw_rect(Rect2(point, Vector2.ONE * pixel), tint)


func _draw_spark(at: Vector2, color: Color) -> void:
    draw_rect(Rect2(at + Vector2(-3, 0), Vector2(7, 1)), color)
    draw_rect(Rect2(at + Vector2(0, -3), Vector2(1, 7)), color)


func _draw_portal() -> void:
    var strength := smoothstep(0.0, 0.45, portal_amount)
    var center := Vector2(ARTIFACT.x, CEILING + 1)
    var radius := 58.0 * strength
    var loop := PackedVector2Array()
    for index in 41:
        var angle := TAU * index / 40.0
        loop.append(center + Vector2(cos(angle) * radius, sin(angle) * radius * 0.23))
    draw_colored_polygon(loop, Color(MINT, strength * 0.22))
    draw_polyline(loop, Color(MINT, strength), 2)
    for glyph in 8:
        var angle := TAU * glyph / 8.0 + _clock * 1.8
        _draw_spark(center + Vector2(cos(angle) * radius * 0.8, sin(angle) * radius * 0.17), Color(GOLD, strength))
    var key := center + Vector2(0, 45 + 18 * portal_amount)
    draw_arc(key + Vector2(0, 8), 7, 0.0, TAU, 24, Color(GOLD, strength), 2)
    draw_rect(Rect2(key + Vector2(-1, -12), Vector2(3, 15)), Color(GOLD, strength))
    draw_rect(Rect2(key + Vector2(2, -12), Vector2(5, 2)), Color(GOLD, strength))
    draw_rect(Rect2(key + Vector2(2, -7), Vector2(4, 2)), Color(GOLD, strength))
