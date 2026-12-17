extends RefCounted
## The two dancers share one score position. Only the first step can start
## off the beat. Later arrivals omit figures instead of rushing the spin.
const Config = preload("res://scripts/utils/ConfigLoader.gd")
const Score = preload("res://scripts/descent/TreasuryCanonScore.gd")
const GLOVES := "res://assets/descent/player/knight_gloves.json"

var clip: StringName
var amount := 0.0
var lift := 0.0
var rotation := 0.0
var hold := 0.0
var weight := 0.0
var sweep := 0.0
var glove := Vector2.ZERO
var _steps: Array[StringName] = []
var _direction := 1.0
var _beats := 0.0


func begin(seconds: float, phrase: int) -> void:
    _beats = seconds / Score.BEAT_SECONDS
    _direction = 1.0 if phrase % 2 == 0 else -1.0
    var count := ceili(_beats)
    _steps = [&"offer"]
    if count >= 5:
        var sway: Array[StringName] = [&"sway"]
        if count == 8:
            sway = [&"dip", &"rise"]
        if count >= 6:
            _steps.append(&"glide")
        if count >= 7 and _direction < 0.0:
            _steps.append_array(sway)
        _steps.append_array([&"lead", &"twirl", &"lower"])
        if count >= 7 and _direction > 0.0:
            _steps.append_array(sway)
    elif count >= 3:
        if count == 4:
            _steps.append(&"glide")
        _steps.append(&"sway")
    _steps.append(&"release")


func sample(progress: float) -> void:
    var beat := progress * _beats
    var opening := _beats - (_steps.size() - 1)
    if _beats < 2.0:
        # Even a last-eighth landing gets a complete courtesy and release.
        beat = progress * 2.0
        opening = 1.0
    var step := beat / opening if beat < opening else 1.0 + beat - opening
    var index := mini(floori(step), _steps.size() - 1)
    clip = _steps[index]
    amount = step - index
    if clip == &"dip" or clip == &"rise":
        amount = 0.5 * amount + (0.5 if clip == &"rise" else 0.0)
        clip = &"sway"
    elif clip == &"lower" or clip == &"release":
        clip = &"lead" if clip == &"lower" else &"offer"
        amount = 1.0 - amount
    weight = sin(PI * amount)
    sweep = sin(TAU * amount)
    hold = smoothstep(0.40, 0.92, amount) if clip == &"offer" else 1.0
    lift = smoothstep(0.0, 1.0, amount) if clip == &"lead" else 0.0
    rotation = 0.0
    if clip == &"twirl":
        lift = 1.0
        rotation = _direction * TAU * smoothstep(0.0, 1.0, amount)


func spacing() -> float:
    var gap := 58.0 - 17.0 * lift
    match clip:
        &"glide": gap += 9.0 * weight * weight
        &"sway": gap -= 24.0 * weight * weight
        &"twirl": gap += 4.0 * sweep
    return gap


func glove_offset() -> Vector2:
    var track: Array = Config.read(GLOVES)[clip]
    return Config.point(track[roundi(amount * (track.size() - 1))])
