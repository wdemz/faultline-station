extends Node2D
## The treasury's physical floor, rising notes and inverted ceiling share room coordinates.
const Player = preload("res://scripts/player/PlayerController.gd")
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Constants = preload("res://scripts/utils/Constants.gd")
const Canon = preload("res://scripts/descent/TreasuryCanon.gd")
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
const CROWN_PEDESTAL := ART_ORIGIN + Vector2(934, 460) * ART_SCALE
const PEDESTAL_CROWN_ART := Rect2(908, 407, 55, 55)
const CANON_CHOICE_REACH := 64.0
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
# The two rows have different vanishing points. Mark the walking line separately
# from the front inlays, so no black key shares a landing with a white one.
const WHITE_KEY_BACK_X := [278, 301, 358, 428, 469, 545, 620, 659, 734, 809, 867,
    924, 986, 1030, 1108, 1181, 1222, 1306, 1384, 1426, 1506, 1575]
const BLACK_KEY_BACK_X := [326, 391, 512, 579, 701, 768, 892, 956, 1075, 1142,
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
signal crown_collected
signal exit_requested

var inverted := false
var portal_amount := 0.0
var enabled := true
var _player: Player
var _progress: Dictionary
var _switch: Sprite2D
var _stone_floor: Sprite2D
var _canon: Canon
var _painted_keys: Array[Vector2] = []
var _platforms: Array[StaticBody2D] = []
var _voices: Array[AudioStreamPlayer] = []
var _keys_audible := false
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
var _focus := 0.0


func dance_focus() -> float:
    return smoothstep(0.0, 1.0, _focus)


func build(player: Player, progress: Dictionary) -> void:
    _player = player
    _progress = progress
    position.x = Layout.TREASURY_START_X
    z_index = 2
    process_physics_priority = 100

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
    return not _awake and _at_piano_switch()


func _at_piano_switch() -> bool:
    if not enabled or inverted or _player.health <= 0 or not _player.is_on_floor():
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
        _reveal_piano()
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


func _reveal_piano() -> void:
    _awake = true
    var reveal := create_tween()
    reveal.tween_property(_stone_floor, "modulate:a", 0.0, FLOOR_CHANGE_TIME)
    reveal.tween_callback(_finish_piano_reveal)


func _finish_piano_reveal() -> void:
    _stone_floor.hide()
    _progress[PIANO_FLAG] = true
    _play_key(0)
    if _canon.phase == Canon.Phase.DORMANT:
        awakened.emit()


func canon_hint() -> String:
    if _awake and not _stone_floor.visible and _canon.visible:
        if _canon.has_choices() and not _at_canon_choices():
            return "靠近皇冠台座"
        return _canon.status_text()
    return ""


func canon_hint_point() -> Vector2:
    return to_global(_canon.status_point())


func handle_canon_choice(event: InputEvent) -> bool:
    if not enabled or inverted or not _canon.has_choices() or not _at_canon_choices():
        return false
    if event.is_action_pressed("interact"):
        _canon.replay()
        return true
    if event.is_action_pressed("move_down"):
        exit_requested.emit()
        return true
    return false


func _at_canon_choices() -> bool:
    var at := to_local(_player.global_position)
    var below_pedestal := Vector2(CROWN_PEDESTAL.x, FLOOR - _player.body_half_height())
    return at.distance_squared_to(below_pedestal) <= CANON_CHOICE_REACH * CANON_CHOICE_REACH


func retry_portal() -> void:
    portal_amount = 0.0


func stop_audio_for_quit() -> void:
    enabled = false
    _stop_key_voices()
    _canon.update_encounter(0.0, false, false, -1)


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
    var in_room := enabled and _player.health > 0 and contains(_player.global_position.x)
    var keys_audible := in_room and not inverted
    if _keys_audible and not keys_audible:
        _stop_key_voices()
    _keys_audible = keys_audible
    if not in_room or inverted:
        _canon.update_encounter(delta, false, false, -1)
        _pressed = -1
    if not in_room:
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
    if not _awake and _canon.near_pedestal():
        _reveal_piano()
    var feet := at.y + _player.body_half_height()
    if (_awake and not _stone_floor.visible and _player.is_on_floor() and absf(feet - FLOOR) < 2.0
            and at.x >= KEYBED_BACK.position.x * ART_SCALE.x and at.x < KEYBED_BACK.end.x * ART_SCALE.x):
        var key := _painted_key_at(at.x / ART_SCALE.x)
        if key != _pressed:
            _pressed = key
            _play_key(key)
    else:
        _pressed = -1
    _canon.update_encounter(delta, true, _awake, _pressed)


func _process(delta: float) -> void:
    _clock += delta
    var on_stage := _canon.visible and _canon.phase in [Canon.Phase.PRELUDE, Canon.Phase.INTRO,
        Canon.Phase.VARIATION, Canon.Phase.INVITE, Canon.Phase.DUET, Canon.Phase.BOW]
    var target := 0.0
    if on_stage:
        var distance := absf(to_local(_player.global_position).x - CROWN_PEDESTAL.x)
        target = 1.0 - smoothstep(190.0, 420.0, distance)
    _focus = move_toward(_focus, target, delta / (2.0 * Canon.Score.BEAT_SECONDS))
    if not _canon.visible:
        _focus = 0.0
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
    _stop_key_voices()
    for voice in _voices:
        voice.stream = null
    if inverted and is_instance_valid(_player) and _player.camera.is_inside_tree():
        _player.camera.enabled = true
        _player.camera.force_update_scroll()


func _stop_key_voices() -> void:
    for voice in _voices:
        voice.stop()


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
    for x: int in WHITE_KEY_BACK_X:
        _painted_keys.append(Vector2(x, 672))
    for x: int in BLACK_KEY_BACK_X:
        _painted_keys.append(Vector2(x, 620))
    _painted_keys.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
    var landing_points := PackedVector2Array()
    var sounds: Array[AudioStream] = []
    var black: Array[int] = []
    var white: Array[int] = []
    for key in _painted_keys.size():
        var voice := AudioStreamPlayer.new()
        voice.stream = _piano_voice(key)
        voice.volume_db = -8.0
        add_child(voice)
        _voices.append(voice)
        var painted_key := _painted_keys[key]
        landing_points.append(Vector2(painted_key.x * ART_SCALE.x, FLOOR))
        if painted_key.y == 620.0:
            black.append(key)
        else:
            white.append(key)
        sounds.append(voice.stream)
    _canon = Canon.new()
    _canon.name = "CanonBoss"
    # Keep the hand cue and the exposed gear above the knight's full-height sprite.
    _canon.z_index = 3
    add_child(_canon)
    _canon.configure(landing_points, black, white, sounds, CROWN_PEDESTAL, FLOOR, _player, _progress)
    _canon.crown_collected.connect(crown_collected.emit)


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
    if _canon.pedestal_crown_hidden():
        var frame := Rect2(_art_point(PEDESTAL_CROWN_ART.position), PEDESTAL_CROWN_ART.size * ART_SCALE)
        var wall := Rect2(PEDESTAL_CROWN_ART.position - Vector2(0, 55), PEDESTAL_CROWN_ART.size)
        draw_texture_rect_region(PANORAMA, frame, wall)
    if _awake:
        draw_rect(Rect2(_art_point(Vector2(238, 590)), Vector2(8, 7) * ART_SCALE), Color(MINT, pulse))
        if _lit_key >= 0 and (_key_glow > 0.0 or _pressed == _lit_key):
            _draw_key_light(_painted_keys[_lit_key], MINT, maxf(_key_glow, 0.22 if _pressed == _lit_key else 0.0))
        if _canon.visible:
            for key in _canon.safe_keys:
                _draw_key_light(_painted_keys[key], Canon.WHITE, 0.46)
            for key: int in _canon.key_glows:
                var color := Canon.WHITE if _canon.phase == Canon.Phase.INTRO or _painted_keys[key].y > 620.0 else Canon.GOLD
                _draw_key_light(_painted_keys[key], color, _canon.key_glows[key])
            if _canon.goal_key >= 0:
                var target := _painted_keys[_canon.goal_key]
                _draw_key_light(target, Canon.WHITE, 0.78 + pulse * 0.22)
                var tip := _art_point(Vector2(target.x, 581 + pulse * 5.0)).round()
                var chevron := PackedVector2Array([tip - Vector2(6, 5), tip, tip + Vector2(6, -5)])
                draw_polyline(chevron, DARK, 5.0)
                draw_polyline(chevron, Canon.WHITE, 2.0)
                var cap := _key_point(target, 666.0).round()
                draw_line(cap - Vector2(14, 0), cap + Vector2(14, 0), DARK, 5.0)
                draw_line(cap - Vector2(13, 0), cap + Vector2(13, 0), Color.WHITE, 2.0)
                _draw_spark(cap, Color.WHITE)
            if _canon.dip > 0.0:
                _draw_dipped_key(_painted_keys[_canon.dipped_key])
    else:
        _draw_spark(_art_point(Vector2(185, 491)), Color(GOLD, pulse))
    for key in KEY_COUNT:
        if _has_note(key):
            _draw_note_step(key)
    if portal_amount > 0.0:
        _draw_portal()


func _key_point(key: Vector2, y: float) -> Vector2:
    var front_x := remap(key.x, KEYBED_BACK.position.x, KEYBED_BACK.end.x,
        KEYBED_FRONT.position.x, KEYBED_FRONT.end.x)
    if key.y == 672.0:
        front_x = WHITE_KEY_FRONT_X[WHITE_KEY_BACK_X.find(roundi(key.x))]
    var t := inverse_lerp(KEYBED_BACK.position.y, KEYBED_FRONT.position.y, y)
    return _art_point(Vector2(lerpf(key.x, front_x, t), y))


func _draw_key_light(key: Vector2, tint: Color, energy: float) -> void:
    var top := _key_point(key, key.y - 30.0)
    var bottom := _key_point(key, key.y + 6.0)
    var top_half_width := Vector2(15, 0) * ART_SCALE
    var bottom_half_width := Vector2(17, 0) * ART_SCALE
    var glow := PackedVector2Array([
        top - top_half_width, top + top_half_width,
        bottom + bottom_half_width, bottom - bottom_half_width,
    ])
    draw_colored_polygon(glow, Color(tint, energy * 0.64))
    draw_line(glow[2], glow[3], Color(tint, energy), 3.0)


func _draw_dipped_key(key: Vector2) -> void:
    var source := Rect2(key.x - 19.0, 587.0, 38.0, 50.0)
    var socket := Rect2(_art_point(source.position), source.size * ART_SCALE)
    draw_rect(socket, Color("#10252e"))
    var drop := Canon.KEY_DIP * _canon.dip
    var shown := maxf(1.0, socket.size.y - drop)
    var surface := Rect2(socket.position + Vector2(0, drop), Vector2(socket.size.x, shown))
    draw_texture_rect_region(PANORAMA, surface, Rect2(source.position, Vector2(source.size.x, shown / ART_SCALE.y)))


func _draw_note_step(key: int) -> void:
    var x := _key_x(key)
    var life := _rise[key] / RISE_TIME
    var at := Vector2(x, roundf(lerpf(FLOOR - 11, _note_top(key), ease(life, 0.48))))
    var tint := MINT if key % OCTAVE_KEYS in BLACK_KEYS else GOLD
    # Keep the staircase usable. Bring its full contrast back as the player climbs.
    var feet := _player.position.y + _player.body_half_height()
    var opacity := 1.0 - 0.72 * dance_focus() * smoothstep(FLOOR - 66.0, FLOOR, feet)
    tint.a = opacity
    if life >= 1.0:
        draw_rect(Rect2(at + Vector2(-18, 0), Vector2(36, 6)), Color(DARK, opacity))
        draw_rect(Rect2(at + Vector2(-18, 0), Vector2(36, 2)), tint)
        draw_rect(Rect2(at + Vector2(-14, 6), Vector2(28, 2)), tint.darkened(0.45))
        var echo := 1.0 - _rings[key] / RISE_TIME
        if echo < 1.0:
            var trail_y := lerpf(FLOOR - 11, at.y, ease(echo, 0.65))
            _draw_note(Vector2(x + 9, trail_y).round(), Color(tint, opacity * (1.0 - echo)), 1)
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
