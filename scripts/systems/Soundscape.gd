extends Node
## Keep a single score across doors. The piano encounter owns its own rhythm.
const TRACKS := {
    "dawn": preload("res://assets/descent/score/dawn.ogg"),
    "lanterns": preload("res://assets/descent/score/lanterns.ogg"),
    "depths": preload("res://assets/descent/score/depths.ogg"),
}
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
var prefs := ConfigFile.new()
var scores: Dictionary[String,AudioStreamPlayer] = {}
var voices: Array[AudioStreamPlayer] = []
var volume := 8
var music := 6
var fullscreen := false
var companion := true
var _next := ""
var _gains: Dictionary[String,float] = {}
var _voice := 0

func _ready() -> void:
    process_mode = PROCESS_MODE_ALWAYS
    for name_id in TRACKS:
        var score := AudioStreamPlayer.new()
        score.stream = TRACKS[name_id]
        score.stream.loop = true
        add_child(score)
        scores[name_id] = score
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
    EventBus.player_damaged.connect(func(_amount): cue("hurt",-7))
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
    var voice := voices[_voice]
    _voice = (_voice + 1) % voices.size()
    voice.stream = CUES[id]
    voice.volume_db = db
    voice.pitch_scale = pitch
    voice.play()

func enter(level) -> void:
    _next = {"abyss":"depths","mortal":"lanterns"}.get(level.data.realm,"dawn")
    if level.section in ["S3","return"]: _next = "dawn"
    if level.section == "S2": _next = "lanterns"
    level.player.attack_started.connect(func():
        if not level._treasury_view: cue("sweep",-8,1.0 + (level.player.attack_step%3)*0.08))
    level.player.floor_impact.connect(func(_object,speed):
        if speed > 160 and not level._treasury_view: cue("land",-14))

func _process(delta: float) -> void:
    if _next.is_empty(): return
    var level = LevelManager.current_level
    var quiet: bool = not is_instance_valid(level) or level._treasury_view
    var second := ""
    var mix_amount := 0.
    # Keep both themes running on the middle flight. Reversing the walk
    # reverses the blend without restarting either recording at the landing.
    if not quiet and level.section in ["S1","S2","S4"]:
        second = "depths" if level.section=="S2" else "lanterns"
        mix_amount = .5 if level.section=="S4" else smoothstep(192.,560.,level.player.position.y)
    for id in scores:
        var weight := 1.-mix_amount if id==_next else (mix_amount if id==second else 0.)
        var target := 0. if quiet else music*.027*weight
        var gain := move_toward(_gains[id],target,delta*(.56 if quiet else .21))
        _gains[id] = gain
        var score := scores[id]
        score.volume_db = linear_to_db(maxf(gain,.00001))
        if gain>0. and not score.playing:
            score.play()
        elif gain==0. and score.playing:
            score.stop()

func _exit_tree() -> void:
    # On shutdown the mixer must consume the last stop command before
    # the engine disposes of the streaming Vorbis decoder.
    for score in scores.values():
        score.stop()
    for voice in voices:
        voice.stop()
    OS.delay_msec(100)
