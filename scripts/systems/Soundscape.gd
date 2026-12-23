extends Node
## Keep one playhead across doors. Only a major event interrupts the theme.
const THEME := "pilgrim"
const TRACKS := {
    THEME: preload("res://assets/descent/score/pilgrim.ogg"),
    "echoes": preload("res://assets/descent/score/echoes.ogg"),
    "curtain": preload("res://assets/descent/score/curtain.ogg"),
    "iron_gate": preload("res://assets/descent/score/iron_gate.ogg"),
    "empty_seat": preload("res://assets/descent/score/empty_seat.ogg"),
    "vigil": preload("res://assets/descent/score/vigil.ogg"),
    "throne": preload("res://assets/descent/score/throne.ogg"),
    "mirror": preload("res://assets/descent/score/mirror.ogg"),
    "sword": preload("res://assets/descent/score/sword.ogg"),
}
const BATTLES := {"06":"curtain", "10":"iron_gate", "13":"empty_seat"}
const ENDINGS := {"E1":"throne", "E2":"mirror", "E3":"sword"}
const CUES := {
    "cloud_song": preload("res://assets/sky_belfry/cloud_song.wav"),
    "cloud_step": preload("res://assets/sky_belfry/cloud_step.wav"),
    "tick": preload("res://assets/descent/score/tick.wav"),
    "accept": preload("res://assets/descent/score/accept.wav"),
    "relic": preload("res://assets/descent/score/relic.wav"),
    "sweep": preload("res://assets/descent/score/sweep.wav"),
    "land": preload("res://assets/descent/score/land.wav"),
    "hurt": preload("res://assets/descent/score/hurt.wav"),
    "guard": preload("res://assets/descent/score/guard.wav"),
    "ratchet": preload("res://assets/descent/score/ratchet.wav"),
    "lock": preload("res://assets/descent/score/lock.wav"),
    "gate": preload("res://assets/descent/score/gate.wav"),
}
const FILE := "user://preferences.cfg"
const ACTION_DIR := "res://assets/descent/combat/"
const SKILL_SOUNDS := [
    ["smite", "ward", "haste", "heal"],
    ["arcane", "ward", "haste", "frost"],
    ["arrow", "ward", "haste", "bind"],
]
var actions: Dictionary[String, AudioStream] = {}
var _variation := RandomNumberGenerator.new()
var prefs := ConfigFile.new()
var scores: Dictionary[String,AudioStreamPlayer] = {}
var voices: Array[AudioStreamPlayer] = []
var volume := 8
var music := 6
var fullscreen := false
var companion := true
var _next := ""
var _theme_position := 0.0
var _blend: Dictionary[String,float] = {}
var _gains: Dictionary[String,float] = {}
var _voice := 0

func _ready() -> void:
    process_mode = PROCESS_MODE_ALWAYS
    # Load once during boot, including the remapped resources in exported builds.
    for file in ResourceLoader.list_directory(ACTION_DIR):
        if file.ends_with(".wav"):
            actions[file.get_basename()] = load(ACTION_DIR + file)
    for name_id in TRACKS:
        var score := AudioStreamPlayer.new()
        score.stream = TRACKS[name_id]
        score.stream.loop = true
        add_child(score)
        scores[name_id] = score
        _blend[name_id] = 0.
        _gains[name_id] = 0.
    for i in 8:
        var voice := AudioStreamPlayer.new()
        add_child(voice)
        voices.append(voice)
    if prefs.load(FILE) == OK:
        volume = clampi(int(prefs.get_value("audio","volume",8)),0,10)
        music = clampi(int(prefs.get_value("audio","music",6)),0,10)
        companion = prefs.get_value("game","companion",true) == true
        fullscreen = prefs.get_value("game","fullscreen",false) == true
    apply()
    EventBus.checkpoint_reached.connect(func(_id): cue("accept"))
    EventBus.player_damaged.connect(_on_damage)
    EventBus.ability_unlocked.connect(func(_id): cue("relic"))

func apply() -> void:
    AudioServer.set_bus_volume_db(0,linear_to_db(maxf(volume/10.0,0.0001)))
    AudioServer.set_bus_mute(0,volume == 0)
    if DisplayServer.get_name() != "headless" and (get_window().mode == Window.MODE_FULLSCREEN) != fullscreen:
        get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED

func save_preferences() -> Error:
    prefs.set_value("audio","volume",volume)
    prefs.set_value("audio","music",music)
    prefs.set_value("game","fullscreen",fullscreen)
    prefs.set_value("game","companion",companion)
    return prefs.save(FILE)

func cue(id: String, db := -13.0, pitch := 1.0) -> void:
    _play(CUES[id], db, pitch)

func _play(stream: AudioStream, db: float, pitch: float) -> void:
    # Prefer an idle slot so a flurry of short contacts leaves longer tails intact.
    for offset in voices.size():
        var index := (_voice + offset) % voices.size()
        if not voices[index].playing:
            _voice = index
            break
    var voice := voices[_voice]
    _voice = (_voice + 1) % voices.size()
    voice.stream = stream
    voice.volume_db = db
    voice.pitch_scale = pitch
    voice.play()

func _in_canon() -> bool:
    var level = LevelManager.current_level
    return is_instance_valid(level) and level.get("_treasury") != null and level._treasury.canon_playing()

func _on_damage(_amount: float) -> void:
    if _in_canon():
        cue("hurt", -7)
    else:
        action("wound", -8)

func action(id: String, db := -12.0, pitch := 1.0, vary := true) -> void:
    if _in_canon():
        if id in ["parry", "block"]:
            cue("guard", -10, 1.25 if id == "parry" else .88)
        return
    var drift := _variation.randf_range(.965, 1.035) if vary else 1.0
    _play(actions[id], db, pitch * drift)

func swing(clip: StringName, tier: int, knight: bool) -> void:
    if not knight:
        action("walker", -11)
    elif clip == &"charged":
        action("charged_%d" % tier, -12.0 + tier, 1.0, false)
    elif clip == &"bell":
        action("bell", -16)
    else:
        action(clip, -10 if clip in [&"finisher", &"chain_5"] else -12)

func skill(role: int, slot: int) -> void:
    var id: String = "sun" if slot == 4 else SKILL_SOUNDS[role][slot]
    var pitch := 1.0
    if slot in [1, 2]:
        pitch = [.75, 1.0, 1.5][role]
    action(id, -12, pitch, false)

func enemy_hit(room: String, armor: bool, damage: int) -> void:
    if armor:
        if damage < 2:
            action("plate" if room == "07" else "seal", -9)
            return
        action("break_armor", -12)
    action("hit_" + room, -9 if damage > 1 else -11, .9 if damage > 1 else 1.0)

func enter(level) -> void:
    level.player.floor_impact.connect(func(_object,speed):
        if speed > 160:
            action("landing", lerpf(-19, -12, smoothstep(160, 640, speed))))
    level.player.action_cued.connect(func(id, _duration):
        if id == &"double_jump": action("double_jump", -16)
        if id == &"hammer": action("hammer", -11))

func _track_for(level) -> String:
    if not "journey" in level or not level.journey:
        return THEME
    if level._treasury and level._treasury.canon_playing():
        return ""
    var journey = level.journey
    if journey.foe and level.player.health > 0:
        return BATTLES.get(journey.foe.room, "echoes")
    if journey.rite >= 0:
        return "vigil"
    return ENDINGS.get(level.section, THEME)

func _process(delta: float) -> void:
    var level = LevelManager.current_level
    # A scene change can leave the level unset for a frame.
    if is_instance_valid(level):
        _next = _track_for(level)
    var fade := .72 if _next == THEME or _next in ENDINGS.values() else .34
    if _next.is_empty() or music == 0:
        fade = .14
    for id in scores:
        var score := scores[id]
        var target := 1.0 if id == _next and music > 0 else 0.0
        if target == 0.0 and _blend[id] == 0.0:
            continue
        _blend[id] = move_toward(_blend[id], target, delta/fade)
        # Equal-power crossfade. Keep preference changes independent of the fade.
        var gain := sin(_blend[id]*PI*.5) * music * .029
        _gains[id] = move_toward(_gains[id], gain, delta*4.0)
        score.volume_db = linear_to_db(maxf(_gains[id], .00001))
        if _blend[id] == 0.0:
            if id == THEME:
                _theme_position = score.get_playback_position()
            score.stop()
        elif not score.playing:
            score.play(_theme_position if id == THEME else 0.0)

func _exit_tree() -> void:
    # On shutdown the mixer must consume the last stop command before
    # the engine disposes of the streaming Vorbis decoder.
    for score in scores.values():
        score.stop()
    for voice in voices:
        voice.stop()
    OS.delay_msec(100)
