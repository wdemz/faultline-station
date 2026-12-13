extends "res://scripts/descent/Pilgrim.gd"
## All poses share a sole pivot, including the reflected knight and inverted gravity.
## Row order and hand positions are authored in art_pipeline/build_knight.mjs.

const IDLE_SHEET := preload("res://assets/descent/player/knight.png")
const STRIKE_SHEET := preload("res://assets/descent/player/knight_strikes.png")
const ROWS := [
    &"idle", &"run", &"jump", &"fall", &"land", &"double_jump", &"dash", &"wall", &"climb",
    &"swing", &"hurt", &"death", &"interact", &"pickup", &"hammer",
    &"vault", &"dance", &"bow", &"traverse", &"lever", &"stairs", &"mantle",
]
const STRIKES := [&"attack", &"air_attack", &"bell"]
const FRAMES := 12
const FOOT := Vector2(68, 82)
const STRIKE_FOOT := Vector2(76, 104)
const GRIP_HEIGHT := 61.0
const LAND_TIME := 0.14
const RUN_STRIDE := 85.0
const CLIMB_STRIDE := 40.0

var animation: StringName = &"idle"
var _cue: StringName = &""
var _cue_time := 0.0
var _cue_length := 0.0
var _land_left := 0.0
var _cycle := 0.0


## The transverse climbing view positions this same atlas using the hands.
static func configure_sprite(sprite: Sprite2D, strike := false) -> void:
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    sprite.texture = STRIKE_SHEET if strike else IDLE_SHEET
    sprite.hframes = FRAMES
    sprite.vframes = STRIKES.size() if strike else ROWS.size()
    var half_frame := sprite.texture.get_size() / Vector2(FRAMES, sprite.vframes) * 0.5
    sprite.offset = half_frame - (STRIKE_FOOT if strike else FOOT)


func _ready() -> void:
    super._ready()
    actor.attack_in_sprite = true
    configure_sprite(self)
    position.y = _feet_y
    actor.action_cued.connect(_play_cue)
    _process(0.0)


func _play_cue(action: StringName, duration: float) -> void:
    if action != &"" and action not in ROWS and action not in STRIKES:
        return
    _cue = action
    _cue_time = 0.0
    _cue_length = duration


func _physics_process(delta: float) -> void:
    _land_left = maxf(0.0, _land_left - delta)
    if actor.state == State.DEATH or actor.motion_action in [&"climb", &"swing", &"wall"]:
        # A scripted grip can retain the previous slide's floor flag.
        _shadow.hide()
        _fall_speed = 0.0
        _land_left = 0.0
        _compression = 0.0
        return
    if actor.state != State.IDLE:
        _land_left = 0.0
    elif actor.is_grounded() and _fall_speed > 170.0:
        _land_left = LAND_TIME
    super._physics_process(delta)


func _select_animation() -> StringName:
    if actor.state == State.DEATH:
        return &"death"
    if actor.state == State.HURT:
        return &"hurt"
    if actor.motion_action == &"climb" and actor.motion_progress >= 0.0:
        return &"mantle"
    if actor.motion_action in [&"swing", &"climb"]:
        return actor.motion_action
    if actor.attack_left > 0.0:
        if _cue == &"bell" and actor.is_grounded():
            return &"bell"
        return &"attack" if actor.is_grounded() else &"air_attack"
    if actor.motion_action != &"":
        return actor.motion_action
    if _cue != &"" and _cue != &"bell":
        return _cue
    if not actor.is_physics_processing():
        return &"idle"
    match actor.state:
        State.JUMP:
            return &"jump" if actor.velocity.y * actor.gravity_sign() < 0.0 else &"fall"
        State.RUN:
            return &"stairs" if actor.following_ground_path else &"run"
    return &"land" if _land_left > 0.0 else &"idle"


func _process(delta: float) -> void:
    # Tween-driven interactions can pause the player controller, so their poses
    # run on the render clock. A scene pause still freezes this node normally.
    if _cue_time >= _cue_length or actor.state in [State.DEATH, State.HURT]:
        _cue = &""
    var next := _select_animation()
    if animation != next:
        animation = next
        var strike := animation in STRIKES
        if strike != (texture == STRIKE_SHEET):
            configure_sprite(self, strike)
        _elapsed = 0.0
        _cycle = 0.0
    var pose := _pose(delta)
    var row := STRIKES.find(animation) if texture == STRIKE_SHEET else ROWS.find(animation)
    frame_coords = Vector2i(clampi(pose, 0, FRAMES - 1), row)
    if animation in [&"climb", &"swing", &"wall", &"mantle"]:
        scale = Vector2.ONE
    else:
        scale = Vector2(1.0 + _compression * 0.35, 1.0 - _compression) * perspective_scale
    _elapsed += delta
    _cue_time += delta


func _pose(delta: float) -> int:
    match animation:
        &"attack", &"air_attack", &"bell":
            # Column 6 is the first contact frame regardless of wind-up length.
            var progress := actor.attack_progress()
            var contact := float(actor.tuning["attack_hit_at"])
            if progress < contact:
                return floori(6.0 * progress / contact)
            return 6 + floori(6.0 * (progress - contact) / maxf(0.001, 1.0 - contact))
        &"run", &"stairs":
            var steps := animation == &"stairs"
            var speed := actor.velocity.length() if steps else absf(actor.velocity.x)
            _cycle = fposmod(_cycle + speed * delta / (40.0 if steps else RUN_STRIDE), 1.0)
            return floori(_cycle * FRAMES)
        &"wall", &"climb":
            _cycle = fposmod(_cycle - actor.velocity.y * actor.gravity_sign() * delta / CLIMB_STRIDE, 1.0)
            return floori(_cycle * FRAMES)
        &"swing":
            return floori(_elapsed * 12.0) % FRAMES
        &"dash", &"mantle":
            return roundi(actor.motion_progress * (FRAMES - 1))
        &"jump", &"fall":
            var speed := absf(actor.velocity.y) / absf(float(actor.tuning["jump_force"]))
            return roundi((1.0 - speed if animation == &"jump" else speed) * (FRAMES - 1))
        &"land":
            return floori((1.0 - _land_left / LAND_TIME) * FRAMES)
        &"death":
            return floori(_elapsed / float(actor.tuning["death_delay"]) * FRAMES)
        &"hurt":
            if actor.hurt_left > 0.0:
                return floori((1.0 - actor.hurt_left / float(actor.tuning["hurt_time"])) * FRAMES)
        &"idle":
            return floori(_elapsed * 7.5) % FRAMES
    return floori(_cue_time / maxf(_cue_length, 0.001) * FRAMES)
