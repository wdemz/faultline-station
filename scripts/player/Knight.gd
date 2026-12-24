extends "res://scripts/descent/Pilgrim.gd"
## All poses share a sole pivot, including the reflected knight and inverted gravity.
## Row order and hand positions are authored in art_pipeline/build_knight.mjs.

const IDLE_SHEET := preload("res://assets/descent/player/knight.png")
const STRIKE_SHEET := preload("res://assets/descent/player/knight_strikes.png")
const STANCE_SHEET := preload("res://assets/descent/player/knight_stances.png")
const ARSENAL := preload("res://assets/descent/player/knight_arsenal_held.png")
const Moves = preload("res://scripts/weapon/WeaponMoves.gd")
const ROWS := [
    &"idle", &"run", &"jump", &"fall", &"land", &"double_jump", &"dash", &"wall", &"climb",
    &"swing", &"hurt", &"death", &"interact", &"pickup", &"hammer",
    &"vault", &"dance", &"bow", &"traverse", &"lever", &"stairs", &"mantle",
    &"offer", &"glide", &"lead", &"twirl", &"sway", &"start_run", &"brake",
]
const STRIKES := [
    &"attack", &"air_attack", &"bell", &"rising_cut", &"thrust", &"ready_slash", &"cleave",
    &"finisher", &"chain_1", &"chain_2", &"chain_3", &"chain_4", &"chain_5", &"charged", &"draw_chain",
]
const STANCES := [&"charge", &"guard", &"block", &"parry", &"sheathe", &"charge_ready", &"guard_ready"]
const FRAMES := 24
const STRIKE_FRAMES := 27
const CONTACT_FRAME := 15
const SHEATHE_TIME := 0.36
const BRAKE_TIME := 4.0 / 60.0
const FOOT := Vector2(90, 104)
const STRIKE_FOOT := Vector2(110, 144)
const GRIP_HEIGHT := 61.0
const LAND_TIME := 8.0 / 60.0
const REACH_TIME := 3.0 / 60.0
const GRIP_SETTLE := 3.0 / 60.0
const CLIMB_START := 8
const HANDOFF_TIME := 3.0 / 60.0
const RUN_SHEATHE_TIME := 4.0 / 60.0
const VAULT_TIME := 0.56
const RUN_STRIDE := 97.6
const STAIR_STRIDE := 64.0
const CLIMB_STRIDE := 40.0
const CHARGE_COLORS := [Color("#65faff"), Color("#ffdb76"), Color("#ff6b42")]

var animation: StringName = &"idle"
var _cue: StringName = &""
var _cue_time := 0.0
var _cue_length := 0.0
var _land_left := 0.0
var _land_strength := 0.0
var _released := false
var _grip_y := 0.0
var _reaching_wall := false
var _handoff := Vector2i(-1, -1)
var _running_sheathe := -1
var _cycle := 0.0
var _brake_phase := 0
var _short_stop := -1
var _start_stride := false
var _finish_swing := false
var _from_guard := false
var _lower_guard := 0.0
var _charge_start := Vector2i.ZERO
var _show_sparks := false
var inbetweens := false
var half_pose := false
var _half_sheets := {}
var _base_sheet: Texture2D

func half_sheet(sheet: Texture2D) -> Texture2D:
    if not _half_sheets.has(sheet):
        _half_sheets[sheet] = load(sheet.resource_path.get_basename() + "_half.png")
    return _half_sheets[sheet]

# Round on the doubled timeline and keep integer coordinates for all gameplay
# consumers. Strike anticipation uses floor so a half step never advances a hit.
func _sample(time: float, down := false) -> int:
    var ticks := time * (2.0 if inbetweens else 1.0)
    var cell := floori(ticks) if down else roundi(ticks)
    half_pose = inbetweens and cell > 0 and cell % 2 == 1
    return cell >> 1 if inbetweens else cell


## The transverse climbing view positions this same atlas using the hands.
static func configure_sprite(sprite: Sprite2D, sheet: Texture2D = IDLE_SHEET) -> void:
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    sprite.texture = sheet
    # The longer combat clips run down the sheet, one column per move.
    sprite.hframes = FRAMES if sheet == IDLE_SHEET else (
        STRIKES.size() if sheet == STRIKE_SHEET else STANCES.size())
    if sheet == ARSENAL:
        sprite.hframes = Moves.CLIPS.size()
    sprite.vframes = ROWS.size() if sheet == IDLE_SHEET else STRIKE_FRAMES
    var half_frame := sprite.texture.get_size() / Vector2(sprite.hframes, sprite.vframes) * 0.5
    sprite.offset = half_frame - (FOOT if sheet == IDLE_SHEET else STRIKE_FOOT)


func _ready() -> void:
    super._ready()
    actor.attack_in_sprite = true
    actor.ground_combo_size = Player.GROUND_COMBO.size()
    var lighting := ShaderMaterial.new()
    lighting.shader = preload("res://scripts/player/KnightLight.gdshader")
    if dust_tint.a > 0.0 and dust_tint != Color.BLACK:
        lighting.set_shader_parameter("bounce", dust_tint)
    material = lighting
    configure_sprite(self)
    position.y = _feet_y
    actor.action_cued.connect(_play_cue)
    _process(0.0)


func _shot_origin(magic: bool) -> Vector2:
    # 从接触帧计算出生点，不使用上一渲染帧的武器位置。物理更新早于渲染。
    return to_global(Vector2(77, -51) if magic else Vector2(48, -65))


func _play_cue(action: StringName, duration: float) -> void:
    if action != &"" and action not in ROWS and action not in STRIKES:
        return
    if action == &"":
        _finish_swing = false
        _lower_guard = 0.0
        _handoff.x = -1
        _running_sheathe = -1
        _released = false
        _land_left = 0.0
        _fall_speed = 0.0
    _cue = action
    _cue_time = 0.0
    _cue_length = duration


func finish_vault() -> void:
    _play_cue(&"vault", VAULT_TIME)
    _cue_time = VAULT_TIME * 0.70


func _physics_process(delta: float) -> void:
    _land_left = maxf(0.0, _land_left - delta)
    if is_zero_approx(_land_left):
        _land_left = 0.0
    if actor.state == State.DEATH or actor.motion_action in [&"climb", &"swing", &"wall"]:
        # A scripted grip can retain the previous slide's floor flag.
        _shadow.hide()
        _released = actor.state != State.DEATH
        _fall_speed = maxf(0.0, actor.velocity.y * actor.gravity_sign()) if _released else 0.0
        _land_left = 0.0
        _compression = 0.0
        return
    if not actor.is_grounded():
        _land_left = 0.0
    elif actor.is_physics_processing():
        if (_released or _fall_speed > 170.0) and actor.state in [State.IDLE, State.RUN]:
            _land_left = LAND_TIME
            _land_strength = lerpf(0.42, 1.0, smoothstep(80.0, 500.0, _fall_speed))
        _released = false
    super._physics_process(delta)


func _select_animation() -> StringName:
    if actor.state == State.DEATH:
        return &"death"
    if actor.state == State.HURT or (_cue == &"hurt" and actor.attack_left <= 0.0):
        return &"hurt"
    if actor.motion_action == &"climb" and actor.motion_progress >= 0.0:
        return &"mantle"
    if actor.motion_action in [&"swing", &"climb"]:
        return actor.motion_action
    if actor.attack_left > 0.0:
        return actor.attack_clip
    if actor.guard_flash > 0.0:
        return &"parry" if actor.perfect_guard else &"block"
    if actor.guarding:
        return &"guard"
    if actor.charging:
        return &"charge"
    if actor.motion_action != &"":
        return actor.motion_action
    if actor.wall_approach:
        return &"wall"
    if _cue != &"" and _cue != &"bell":
        return _cue
    if not actor.is_physics_processing():
        return &"idle"
    if _land_left > 0.0 and actor.is_grounded():
        return &"land"
    match actor.state:
        State.JUMP:
            return &"jump" if actor.velocity.y * actor.gravity_sign() < 0.0 else &"fall"
        State.RUN:
            return &"stairs" if actor.following_ground_path else &"run"
    return &"idle"


func _process(delta: float) -> void:
    # Tween-driven interactions can pause the player controller, so their poses
    # run on the render clock. A scene pause still freezes this node normally.
    half_pose = false
    if _cue_time >= _cue_length or actor.state in [State.DEATH, State.HURT]:
        _cue = &""
    var next := _select_animation()
    if next == &"guard":
        _lower_guard = clampf(actor.guard_time / Player.PARRY_WINDOW, 0.0, 1.0)
    elif next in [&"block", &"parry"]:
        _lower_guard = 1.0
    elif next != &"idle":
        _lower_guard = 0.0
    # Settle only while free to stand still. Every input or interaction can
    # interrupt the recovery immediately, without changing the attack clock.
    if next == &"idle" and actor.is_physics_processing():
        if _lower_guard > 0.0:
            _lower_guard = move_toward(_lower_guard, 0.0, delta / 0.20)
            next = &"guard"
        elif _finish_swing and (animation != &"sheathe" or _elapsed < Player.COMBO_WINDOW + SHEATHE_TIME):
            next = &"sheathe"
        elif animation == &"run" or (animation == &"brake" and _elapsed < BRAKE_TIME):
            next = &"brake"
    if animation != next:
        _handoff.x = -1
        _running_sheathe = -1
        if next in [&"run", &"stairs"] and _finish_swing:
            _running_sheathe = frame_coords.y if animation == &"sheathe" else 0
        if next in [&"climb", &"wall"]:
            _grip_y = actor.global_position.y
            _reaching_wall = actor.wall_approach
        if next in [&"guard", &"charge"] and _base_sheet == STRIKE_SHEET and frame_coords.y >= CONTACT_FRAME:
            _handoff = frame_coords
        if next == &"charged":
            _charge_start = frame_coords if animation == &"charge" and _base_sheet == STANCE_SHEET else Vector2i.ZERO
            if _base_sheet == STRIKE_SHEET:
                _charge_start.x = STANCES.find(&"charge_ready")
        _from_guard = animation in STRIKES or animation in [&"guard", &"parry", &"block"] or (
            animation == &"sheathe" and _elapsed < Player.COMBO_WINDOW + 0.06)
        if next == &"brake":
            _brake_phase = roundi(_cycle * 6.0) % 6
            _short_stop = roundi(_cycle * FRAMES) if _start_stride else -1
        _start_stride = next == &"run" and (animation in [&"idle", &"brake", &"land", &"sheathe",
            &"hurt", &"guard", &"interact", &"hammer"] or animation in STRIKES)
        _finish_swing = (next in STRIKES and next != &"air_attack" and actor.weapon_motion() == &"") or next == &"sheathe"
        animation = next
        _elapsed = 0.0
        _cycle = 0.0
    var pose := _pose(delta)
    var move: StringName = actor.weapon_motion() if animation in STRIKES or animation == &"charge" else &""
    var sheet := STRIKE_SHEET if animation in STRIKES else (
        STANCE_SHEET if animation in STANCES else IDLE_SHEET)
    # A tap can release the charge while the sword is still on the back.
    # Finish that draw during anticipation, without delaying the hit.
    var quick_draw := animation == &"charged" and _charge_start.y < 10 and pose < 6
    if quick_draw:
        sheet = STANCE_SHEET
    var recover := _handoff.x >= 0 and _elapsed < HANDOFF_TIME
    var tuck := _running_sheathe >= 0 and _elapsed < RUN_SHEATHE_TIME
    if recover:
        sheet = STRIKE_SHEET
    elif tuck:
        sheet = STANCE_SHEET
    if move != &"":
        sheet = ARSENAL
        recover = false
        tuck = false
        quick_draw = false
        if animation == &"charge":
            pose = _sample(minf(10.0, actor.charge_progress * 44.0), true)
        elif animation == &"charged" and pose < CONTACT_FRAME:
            pose = 10 + floori(pose / 3.0)
            half_pose = false
    if _base_sheet != sheet:
        configure_sprite(self, sheet)
        _base_sheet = sheet
    if sheet == ARSENAL:
        frame_coords = Vector2i(Moves.CLIPS.find(move), clampi(pose, 0, STRIKE_FRAMES - 1))
    elif recover:
        var settle := smoothstep(0.0, HANDOFF_TIME, _elapsed + 1.0 / 60.0)
        frame_coords = Vector2i(_handoff.x, roundi(lerpf(_handoff.y, STRIKE_FRAMES - 1, settle)))
    elif tuck:
        # Finish the draw-back over four poses while the first stride starts.
        var amount := clampf((_elapsed + 1.0 / 60.0) / RUN_SHEATHE_TIME, 0.0, 1.0)
        var tuck_frame := roundi(lerpf(_running_sheathe, STRIKE_FRAMES - 1, amount))
        frame_coords = Vector2i(STANCES.find(&"sheathe"), tuck_frame)
    elif quick_draw:
        frame_coords = Vector2i(_charge_start.x, roundi(lerpf(_charge_start.y, 10.0, pose / 6.0)))
    elif sheet != IDLE_SHEET:
        var clip := animation
        if animation == &"attack" and _from_guard:
            clip = &"ready_slash"
        elif animation == &"chain_1" and not _from_guard:
            clip = &"draw_chain"
        elif _from_guard and (animation == &"charge" or (animation == &"guard" and actor.guarding)):
            clip = &"guard_ready" if animation == &"guard" else &"charge_ready"
        var clips := STRIKES if sheet == STRIKE_SHEET else STANCES
        frame_coords = Vector2i(clips.find(clip), clampi(pose, 0, STRIKE_FRAMES - 1))
    else:
        var clip := &"start_run" if _start_stride or (animation == &"brake" and _short_stop >= 0) else animation
        frame_coords = Vector2i(clampi(pose, 0, FRAMES - 1), ROWS.find(clip))
    if recover or tuck or quick_draw:
        half_pose = false
    if weapon_hand:
        var combat := sheet != IDLE_SHEET
        var clips: Array = (STRIKES if sheet == STRIKE_SHEET else STANCES) if combat else ROWS
        if sheet == ARSENAL:
            clips = Moves.CLIPS
        var shown: StringName = clips[frame_coords.x if combat else frame_coords.y]
        weapon_hand.follow_knight(self, sheet, shown, frame_coords, half_pose, combat,
            STRIKE_FOOT if combat else FOOT)
    if not weapon_hand or not weapon_hand.visible:
        texture = half_sheet(sheet) if half_pose else sheet
    if animation in [&"climb", &"swing", &"wall", &"mantle", &"offer", &"glide", &"lead", &"twirl", &"sway"]:
        scale = Vector2.ONE
    else:
        scale = Vector2(1.0 + _compression * 0.35, 1.0 - _compression) * perspective_scale
    if animation == &"hurt" and actor.hurt_direction * actor.facing > 0.0:
        scale.x *= -1.0
    scale *= room_scale
    # Keep the simulated rope grip fixed. Grounded poses pivot on the soles.
    position.y = _feet_y + (room_scale - 1.0) * GRIP_HEIGHT if animation == &"swing" else _feet_y
    _elapsed += delta
    _cue_time += delta
    var sparks := animation == &"charge" or actor.riposte_left > 0.0
    if sparks or _show_sparks:
        _show_sparks = sparks
        queue_redraw()


func _draw() -> void:
    # The three lights follow the sole anchor, including when gravity flips.
    if animation == &"charge":
        var tier := actor.charge_level
        var glow: Color = CHARGE_COLORS[maxi(0, tier - 1)]
        for i in 3:
            var p := Vector2((i - 1) * 11, -107 + abs(i - 1) * 2)
            _diamond(p, Color("#160f25"), 4)
            _diamond(p, glow if i < tier else Color("#726474"), 3)
            _diamond(p, Color("#fffce7") if i < tier else Color("#302338"), 1)
        if tier > 0:
            # Keep the embers moving while the fully charged stance is held.
            for i in 6 + tier * 4:
                var phase := fposmod(_elapsed * (1.0 + tier * 0.26) + i * 0.39, 1.0)
                var x := -12 - (i * 23 % 81) + 6 * sin(i + phase * 4)
                var p := Vector2(x, -48 - 54 * phase + i % 6).round()
                draw_rect(Rect2(p, Vector2(1, 1 + i % 3)), Color(glow, sin(PI * phase)))
    elif actor.riposte_left > 0.0:
        var p := Vector2(0, -106)
        _diamond(p, Color("#58202a"), 5)
        _diamond(p, Color("#ffc663"), 4)
        _diamond(p, Color("#fffde5"), 2)


func _diamond(p: Vector2, color: Color, radius: int) -> void:
    for y in range(-radius, radius + 1):
        var dx := radius - absi(y)
        draw_rect(Rect2(p + Vector2(-dx, y), Vector2(dx * 2 + 1, 1)), color)


func _pose(delta: float) -> int:
    if animation in STRIKES:
        # Keep the visual impact on the physics hit even during a slow frame.
        if actor.contact_tick == Engine.get_physics_frames():
            return CONTACT_FRAME
        var progress := actor.attack_progress()
        var contact := actor.attack_contact()
        if progress < contact:
            return _sample(CONTACT_FRAME * progress / contact,true)
        return CONTACT_FRAME + _sample((STRIKE_FRAMES - CONTACT_FRAME) *
            (progress - contact) / maxf(0.001, 1.0 - contact),true)
    match animation:
        &"guard":
            return _sample(_lower_guard * (STRIKE_FRAMES - 1))
        &"charge":
            return _sample(minf(actor.charge_progress * STRIKE_FRAMES + 0.0001, 8 + 9 * actor.charge_level),true)
        &"block", &"parry":
            return _sample((1.0 - actor.guard_flash / Player.GUARD_FLASH_TIME) * (STRIKE_FRAMES - 1))
        &"sheathe":
            var time := _elapsed - Player.COMBO_WINDOW
            if time < 0.0 and time + delta >= 0.0:
                Soundscape.action("sheathe", -21)
            return _sample(maxf(0.0, time) / SHEATHE_TIME * (STRIKE_FRAMES - 1))
        &"brake":
            if _short_stop >= 0:
                return _sample(_short_stop * maxf(0.0, 1.0 - (_elapsed + 1.0 / 60.0) / BRAKE_TIME))
            return _brake_phase * 4 + _sample(minf(3.0, _elapsed * 4.0 / BRAKE_TIME),true)
        &"run", &"stairs":
            var steps := animation == &"stairs"
            var speed := actor.velocity.length() if steps else absf(actor.velocity.x)
            # The heels plant at poses 10 and 22 in knight_run.mjs.
            var next_cycle := _cycle + speed * delta / (STAIR_STRIDE if steps else RUN_STRIDE)
            var foot := floori(next_cycle * 2.0 + 2.0 / 12.0)
            if foot != floori(_cycle * 2.0 + 2.0 / 12.0):
                Soundscape.action("boot_l" if foot % 2 else "boot_r", -23, 1.15 if steps else 1.0)
            _cycle = fposmod(next_cycle, 1.0)
            if _cycle >= 0.25:
                _start_stride = false
            return _sample(_cycle * FRAMES) % FRAMES
        &"wall", &"climb":
            if actor.wall_approach:
                return mini(2, floori(_elapsed * 60.0))
            if _reaching_wall:
                _elapsed = REACH_TIME
                _reaching_wall = false
            if _elapsed < REACH_TIME + GRIP_SETTLE:
                _grip_y = actor.global_position.y
                return floori(_elapsed * 60.0 + 0.0001)
            if is_zero_approx(actor.velocity.y):
                _grip_y = actor.global_position.y
                return 6 + floori(_elapsed * 2.5) % 2
            # Signed displacement works in reverse and across repeated renders
            # of one physics tick. The hand and opposite boot share a plant.
            var climb := (_grip_y - actor.global_position.y) * actor.gravity_sign()
            var next_cycle := _cycle + climb / CLIMB_STRIDE
            if floori(next_cycle * 2.0 + .5) != floori(_cycle * 2.0 + .5):
                Soundscape.action("grip", -25)
            _cycle = fposmod(next_cycle, 1.0)
            _grip_y = actor.global_position.y
            return CLIMB_START + _sample(_cycle * (FRAMES - CLIMB_START)) % (FRAMES - CLIMB_START)
        &"swing":
            return _sample(_elapsed * FRAMES,true) % FRAMES
        &"dash", &"mantle", &"offer", &"glide", &"lead", &"twirl", &"sway":
            return _sample(actor.motion_progress * (FRAMES - 1))
        &"jump", &"fall":
            var speed := absf(actor.velocity.y) / absf(float(actor.tuning["jump_force"]))
            return _sample((1.0 - speed if animation == &"jump" else speed) * (FRAMES - 1))
        &"land":
            # Remap the sampled depth, keeping both soles on the floor.
            var peak := 2.0 / 7.0
            var time := 1.0 - _land_left / LAND_TIME
            if _cue == &"land":
                return _sample(_cue_time / _cue_length * (FRAMES - 1))
            var depth := time / peak if time < peak else (1.0 - time) / (1.0 - peak)
            if _land_strength > 0.95:
                return _sample(time * (FRAMES - 1))
            return _sample((1.0 - depth * (0.33 + _land_strength * 0.37)) * (FRAMES - 1))
        &"death":
            return _sample(_elapsed / float(actor.tuning["death_delay"]) * FRAMES,true)
        &"vault":
            var progress := actor.motion_progress if actor.motion_action == &"vault" else _cue_time / _cue_length
            return _sample(progress * (FRAMES - 1))
        &"hurt":
            var duration := float(actor.tuning["hurt_time"]) if actor.hurt_left > 0.0 else _cue_length
            var left := actor.hurt_left if actor.hurt_left > 0.0 else duration - _cue_time
            var recovery := minf(5.0 / 60.0, duration * 0.46)
            if left < recovery:
                return _sample(lerpf(23.0, 13.0, left / recovery))
            return _sample(13.0 * (duration - left) / maxf(0.001, duration - recovery))
        &"idle":
            return _sample(_elapsed * FRAMES / 1.6,true) % FRAMES
    return _sample(_cue_time / maxf(_cue_length, 0.001) * FRAMES,true)
