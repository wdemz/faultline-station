extends Node2D

const Score = preload("res://scripts/descent/TreasuryCanonScore.gd")
const Player = preload("res://scripts/player/PlayerController.gd")
const Pilgrim = preload("res://scripts/descent/Pilgrim.gd")
const Ballerina = preload("res://scripts/descent/TreasuryBallerina.gd")
const DANCER_SCALE := 1.2
const Pose = Ballerina.Pose
const GOLD := Color("#ffd485")
const WHITE := Color("#fff3d6")
const CORE_FLASH_TIME := 0.2
const BEAT := Score.TICKS_PER_BEAT
const HALF := BEAT / 2
const PHRASE := 8 * BEAT
const INTRO_EXPOSURE := 5 * BEAT  # Beat six, counted from zero.
const HALF_SECONDS := Score.BEAT_SECONDS * 0.5
const SPOTLIGHT := 4 * BEAT
const SPOTLIGHT_SECONDS := SPOTLIGHT * Score.TICK_SECONDS
const VARIATION_START := 24 * BEAT
const DUET_PHRASES := 4
const FULL_SCORE := Score.BAR_COUNT * Score.BEATS_PER_BAR * BEAT
const CODA_START := FULL_SCORE - DUET_PHRASES * PHRASE
const PIXELS_PER_METER := 32.0
const KEY_DIP := 0.5 * preload("res://scripts/descent/DescentLayout.gd").TILE
const INTRO_CORE := 3
const VARIATION_CORE := 6
const TOTAL_CORE := INTRO_CORE + VARIATION_CORE
const TALK_REACH := 112.0
const YIELDED_FLAG := "treasury_dancer_yielded"
const DIALOGUE_STEP := "treasury_dancer_line"
const LINES := [
    "舞者　停一停。方才那一拍……是你接住的？",
    "骑士　你一直在等谁接这一拍？",
    "舞者　弦歌之神曾答应，曲终时要陪一个孩子跳舞。",
    "舞者　神已陨落。只剩这份执念，借我的发条一遍遍重来。",
    "骑士　那就把最后一拍留给我吧。",
    "舞者　好。把手给我。这一次，我们跳到曲终。",
]
const ROSE := Color("#ff8878")
const ANSWER_NOTES := [14, 22, 21, 19, 14, 7]
const NOTE_SPEED := 238.0
# Black-key offsets from the central landing, one step per eighth note.
# Bars 7–15 answer the first crossing from the right, then weave both lines.
const VARIATION_PATHS := [
    [-3, -2,  0,  1,  0, -2, -1,  0,  2,  3,  2,  1, -1, -2, -1,  0],
    [ 2,  3,  2,  0, -1, -3, -2,  0,  1,  2,  0, -1, -2, -1,  1,  0],
    [-2,  0,  1, -1, -3, -2,  0,  2,  3,  1, -1, -2,  0,  2,  1,  0],
]
const SWEEP_DAMAGE := 0.06
const REMINDER_DAMAGE := 0.05
const NOTE_DAMAGE := 0.04
const AUDIO_VOICES := 24
const HAND_REACH := 0.5 * PIXELS_PER_METER
const CLEARED_FLAG := "treasury_canon_completed"
const CROWN_FLAG := "treasury_canon_crown"
const NOTE_MARKS := [
    Rect2(0, -8, 2, 12), Rect2(2, -8, 4, 2), Rect2(5, -6, 2, 3), Rect2(-5, 1, 6, 4),
]

enum Phase {INACTIVE, INTRO, VARIATION, YIELDED, DIALOGUE, INVITE, DUET, BOW, REWARD, CLEARED}

signal crown_collected

class Note:
    var at: Vector2
    var velocity: Vector2
    var born: float
    var life := 1.9

var phase := Phase.INACTIVE
var key_glows: Dictionary[int, float] = {}
var safe_keys: Array[int] = []
var goal_key := -1
var dipped_key := -1
var dip := 0.0

var _player: Player
var _progress: Dictionary
var _keys: PackedVector2Array
var _black: Array[int]
var _white: Array[int]
var _sounds: Array[AudioStream]
var _pedestal: Vector2
var _floor: float
var _score: Dictionary[int, int] = {}
var _voices: Array[AudioStreamPlayer] = []
var _figure := Ballerina.new()
var _foot_shadow := Node2D.new()
var _feedback_tone: AudioStreamWAV
var _note_projectiles: Array[Note] = []

var _running := false
var _elapsed := 0.0
var _next_tick := 0
var _section_start := 0
var _pose := Pose.REST
var _pose_started := 0.0
var _pose_duration := 1.0
var _facing := 1.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _motion_started := 0.0
var _motion_duration := 0.0
var _hop_height := 0.0
var _core_until := -1.0
var _core_flash_left := 0.0
var _core_flash_at := Vector2.ZERO
var _feedback_left := 0.0
var _player_key := -1
var _previous_player := Vector2.ZERO

var _core_damage := 0
var _wrong_white_time := 0.0
var _wrong_black_count := 0
var _last_key := -1
var _correct_white := -1
var _approach: Array[int] = []
var _guiding := false
var _guide_from := 0.0
var _guide_start := -1
var _reminder_key := -1
var _exchange := false
var _parried := false
var _sweep_hit := false
var _sweep_target := Vector2.ZERO
var _edge := Vector2.ZERO
var _line := 0
var _glints := PackedVector2Array()
var _glint_left := 0.0
var _ribbon_color := GOLD
var _last_graze := -1.0
var _guide_figure_from := 0.0

var _melody_steps: Array[int] = []
var _wave_hit := false
var _avoided_waves := 0
var _invite_accepted := false
var _invite_needs_approach := false
var _duet_exit_x := 0.0
var _duet_count := 0
var _duet_length := DUET_PHRASES
var _duet_keys: Array[int] = []
var _duet_step := false
var _turn_queued := false
var _duet_turning := false
var _duet_cancelled := false
var _return_route: Array[Vector2] = []

var _reward_from := Vector2.ZERO
var _reward_key := -1
var _reward_released := false
var _player_performing := false


func configure(keys: PackedVector2Array, black: Array[int], white: Array[int],
        sounds: Array[AudioStream], pedestal: Vector2, floor_y: float,
        player: Player, progress: Dictionary) -> void:
    _keys = keys
    _black = black
    _white = white
    _sounds = sounds
    _pedestal = pedestal
    _floor = floor_y
    _player = player
    _progress = progress
    for note in Score.lead_notes():
        _score[note.x] = note.y
    _plan_variation(0)
    _correct_white = _nearest_key(_white, _pedestal.x)
    for _index in AUDIO_VOICES:
        var voice := AudioStreamPlayer.new()
        add_child(voice)
        _voices.append(voice)
    _feedback_tone = _make_gear_click()
    _figure.position = _pedestal
    _figure.scale = Vector2.ONE * DANCER_SCALE
    _foot_shadow.z_index = -4
    _foot_shadow.scale.y = 0.19
    _foot_shadow.draw.connect(_draw_foot_shadow)
    add_child(_foot_shadow)
    add_child(_figure)
    _figure.animate(Pose.REST, 1.0, 0.0, false, 0.0)
    _player.attack_hit_frame.connect(_on_player_attack)
    add_to_group(&"weapon_projectile_targets")
    if _progress.get(CLEARED_FLAG) == true:
        _restore_reward()
    hide()


func _restore_reward() -> void:
    phase = Phase.CLEARED
    _pose = Pose.REST
    _figure.position = _pedestal
    _figure.wear_crown(true)
    _reward_released = true
    if _progress.get(CROWN_FLAG) != true:
        phase = Phase.REWARD
        _reward_key = _nearest_key(_white, _pedestal.x)
        goal_key = _reward_key
        _section_start = -BEAT - 1


func update_encounter(delta: float, in_room: bool, player_key: int) -> void:
    visible = in_room
    if not in_room:
        if _running:
            _stop()
        return
    _player_key = player_key
    if phase == Phase.INACTIVE:
        _start(false)
    match phase:
        Phase.INTRO:
            _track_intro_keys(delta)
        Phase.DIALOGUE:
            if not _in_reach():
                phase = Phase.YIELDED
        Phase.INVITE:
            _track_invitation()
        Phase.DUET:
            _track_duet_keys()
    if _running:
        # Anchor pose, launch and window times to the score even when a tick
        # falls between physics frames (an eighth note lasts 22.5 frames).
        var now := _elapsed + delta
        var clock_tick := floori((now + 0.000001) / Score.TICK_SECONDS)
        while _next_tick <= clock_tick:
            var tick := _next_tick
            _next_tick += 1
            _elapsed = tick * Score.TICK_SECONDS
            _update_figure_position()
            _on_tick(tick)
            if not _running:
                break
        _elapsed = now
    _update_motion(delta)
    _update_ribbon(delta)
    if _pose == Pose.SWEEP:
        _update_sweep()
    _update_notes(delta)
    _update_lights(delta)
    _collect_crown()
    _previous_player = _room_player()
    queue_redraw()


func _start(replay: bool) -> void:
    _elapsed = 0.0
    _next_tick = 0
    _section_start = 0
    _core_damage = 0
    _core_until = -1.0
    _feedback_left = 0.0
    _motion_duration = 0.0
    _last_graze = -1.0
    _line = 0
    _correct_white = _nearest_key(_white, _pedestal.x)
    _clear_hazards()
    _wrong_white_time = 0.0
    _wrong_black_count = 0
    _last_key = -1
    _reminder_key = -1
    _guiding = false
    _approach.clear()
    _wave_hit = false
    _avoided_waves = 0
    _duet_count = 0
    _duet_length = FULL_SCORE / PHRASE if replay else DUET_PHRASES
    _duet_keys.clear()
    _return_route.clear()
    _duet_cancelled = false
    _reward_key = -1
    _running = true
    _previous_player = _room_player()
    _figure.wear_crown(false)
    if replay:
        _figure.position = _keys[_correct_white]
        _enter_invite(0)
    elif _progress.get(YIELDED_FLAG) == true:
        _figure.position = _keys[_melody_steps.back()]
        _line = clampi(int(_progress.get(DIALOGUE_STEP, 0)), 0, LINES.size())
        if _line == LINES.size():
            _enter_invite(0)
        else:
            _yield_stage()
    else:
        # Join the live score on its first playable window, already on the keyboard.
        phase = Phase.INTRO
        _section_start = -INTRO_EXPOSURE
        goal_key = _correct_white
        _figure.position = _keys[_nearest_key(_white, _pedestal.x + PIXELS_PER_METER)]
    _on_tick(0)
    _next_tick = 1
    _update_motion(0.0)


func _stop() -> void:
    _stop_audio()
    _clear_hazards()
    _clear_player_pose()
    _motion_duration = 0.0
    _core_until = -1.0
    _feedback_left = 0.0
    _guiding = false
    _pose = Pose.REST
    _figure.position = _pedestal
    _figure.animate(_pose, _facing, 0.0, false, 0.0)
    if _progress.get(CLEARED_FLAG) == true:
        _restore_reward()
    else:
        phase = Phase.INACTIVE


func _on_tick(tick: int) -> void:
    if tick % BEAT == 0:
        if phase == Phase.INTRO and _core_damage >= INTRO_CORE and not _core_open():
            _enter_variation(tick)
        elif phase == Phase.INVITE and _invite_accepted:
            _enter_duet(tick)
        elif phase == Phase.DUET and _duet_cancelled:
            _enter_invite(tick, true)
    var local := tick - _section_start
    match phase:
        Phase.INTRO:
            _intro_tick(local % PHRASE)
            _play_score(local % PHRASE)
        Phase.VARIATION:
            _variation_tick(local)
            if phase == Phase.VARIATION:
                _play_score(VARIATION_START + local % (VARIATION_PATHS.size() * (PHRASE + SPOTLIGHT)))
        Phase.YIELDED, Phase.DIALOGUE:
            if local % BEAT == 0 and absf(_room_player().x - _figure.position.x) > 24.0:
                _face_player()
            if local >= 0 and local < PHRASE:
                _play_score(CODA_START + local, -21.0)
        Phase.INVITE:
            if local % SPOTLIGHT == 0:
                _face_player()
                _set_pose(Pose.INVITE, SPOTLIGHT_SECONDS)
            _play_score(CODA_START + local % SPOTLIGHT)
        Phase.DUET:
            _duet_tick(tick, local)
        Phase.BOW:
            _bow_tick(tick, local)
        Phase.REWARD:
            if local >= BEAT:
                _stop_audio()


func _idle_on_beat(local: int) -> void:
    if local % BEAT == 0:
        _face_player()
        _set_pose(Pose.REST, Score.BEAT_SECONDS)


func _track_intro_keys(delta: float) -> void:
    var wrong_white := _player_key in _white and _player_key != _correct_white
    var close := _room_player().distance_to(
        Vector2(_figure.position.x, _floor - _player.body_half_height())) <= 1.5 * PIXELS_PER_METER
    if _player_key != _last_key:
        _wrong_white_time = 0.0
    _wrong_white_time = _wrong_white_time + delta if wrong_white and close else 0.0
    if _player_key == _last_key:
        return
    _last_key = _player_key
    if _player_key in _black:
        _wrong_black_count += 1
    elif _player_key in _white:
        _wrong_black_count = 0


func _intro_tick(local: int) -> void:
    if local == 7 * BEAT:
        if _wrong_black_count >= 2 and _player_key in _black and absf(_figure.position.x - _room_player().x) < 210.0:
            _prepare_reminder()
        elif _wrong_white_time <= 0.0:
            # Take a gliding step back before the two cuts. Keep the next jump
            # within reach even when the player has crossed behind the dancer.
            _face_player()
            var x := clampf(_room_player().x - _facing * 90.0, _pedestal.x - 205.0, _pedestal.x + 205.0)
            _move(Vector2(move_toward(_figure.position.x, x, 108.0), _floor), Score.BEAT_SECONDS, 13.0)
            _set_pose(Pose.PREPARE, Score.BEAT_SECONDS)
        return
    if local == 0:
        if _reminder_key >= 0:
            _reminder_kick()
            return
        # A player waiting beside her gets the original, harmless guided turn.
        _exchange = _wrong_white_time < 1.0
    if _exchange:
        _exchange_tick(local)
        if local < INTRO_EXPOSURE:
            return
    if local == BEAT and _wrong_white_time >= 1.0:
        _prepare_correction()
    if not _approach.is_empty():
        if local >= BEAT + HALF and local <= 3 * BEAT + HALF and local % HALF == 0:
            _step_toward_player((local - BEAT - HALF) / HALF)
        if local == 4 * BEAT:
            _guide_player()
    elif local == 4 * BEAT and not _parried:
        _face_player()
        _set_pose(Pose.TURN, Score.BEAT_SECONDS)
        return
    # An unassisted turn exposes the same gear. A missed key is never required.
    if local == INTRO_EXPOSURE:
        _exchange = false
        if not _parried:
            _finish_turn()
        _parried = false
    if _approach.is_empty() and _reminder_key < 0 and not _core_open() and _pose != Pose.POINT:
        _idle_on_beat(local)


func _exchange_tick(local: int) -> void:
    if _parried:
        return
    # G minor. The two-beat low G and one-beat high D announce the timing.
    # Both finish with the same bright pickup two ticks before impact.
    if local == 0 or local == 3 * BEAT:
        var slow := local == 0
        _figure.return_cut = not slow
        _face_player()
        var distance := absf(_room_player().x - _figure.position.x)
        var reach := clampf(distance + (76.0 if slow else 48.0), 68.0, 186.0)
        var end := clampf(_figure.position.x + _facing * reach, _keys[_white.front()].x, _keys[_white.back()].x)
        _sweep_target = Vector2(end, _floor)
        _set_pose(Pose.WINDUP, Score.BEAT_SECONDS * (2.0 if slow else 1.0))
        if slow:
            _play_voice(_sounds[7], -10.0, 0.25)
        else:
            _play_voice(_sounds[26], -13.0)
    elif local == 2 * BEAT - 2 or local == 4 * BEAT - 2:
        _play_voice(_sounds[31], -10.0)
    elif local == 2 * BEAT or local == 4 * BEAT:
        _sweep_hit = false
        _edge = _sweep_edge()
        _set_pose(Pose.SWEEP, HALF_SECONDS)
        _move(_sweep_target, HALF_SECONDS, 2.0)
        _play_voice(_sounds[14], -10.0, 0.5)
    elif local == 2 * BEAT + HALF:
        # Rebound in place to keep the second pickup and its line of aim fixed.
        _move(_sweep_target, HALF_SECONDS, 10.0)
        _set_pose(Pose.RECOVER, HALF_SECONDS)
    elif local == 4 * BEAT + HALF:
        _set_pose(Pose.TURN, HALF_SECONDS)


func _sweep_edge() -> Vector2:
    return Vector2(_figure.position.x + _facing * 16.0, _floor - 13.0)


func _update_ribbon(delta: float) -> void:
    _glint_left = maxf(0.0, _glint_left - delta)
    if _pose not in [Pose.SWEEP, Pose.TURN, Pose.DUET, Pose.HIGH, Pose.LOW, Pose.JETE, Pose.PIVOT]:
        return
    var color := ROSE if _pose == Pose.SWEEP else GOLD
    if _glint_left <= 0.0 or _ribbon_color != color:
        _glints.clear()
    _ribbon_color = color
    _glint_left = 0.18
    _glints.append(to_local(_figure.tip_point()))
    if _glints.size() > 10:
        _glints.remove_at(0)


func _update_sweep() -> void:
    var previous := _edge
    _edge = _sweep_edge()
    if _sweep_hit:
        return
    # Test relative motion over the whole step so a fast crossing cannot tunnel.
    var half_size := Vector2(_player.body_half_width() + 8.0, _player.body_half_height() + 8.0)
    var contact := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,
        previous - _previous_player, _edge - _room_player())
    if absf(contact.x) > half_size.x or absf(contact.y) > half_size.y:
        return
    _sweep_hit = true
    if _player.motion_action == &"dash" or _player.immunity_left > 0.0:
        return
    if _player.try_guard(_figure.global_position.x):
        if _player.perfect_guard:
            _lower_gear()
        else:
            _play_voice(_feedback_tone, -14.0, 1.25)
        return
    _player.take_reminder_damage(SWEEP_DAMAGE)
    _player.cue_action(&"hurt", 0.14, _figure.global_position.x)
    _play_voice(_feedback_tone, -14.0, 0.65)


func _try_counter(slash: Rect2) -> bool:
    var pickup := _pose == Pose.WINDUP and _elapsed >= _pose_started + _pose_duration - 2.0 * Score.TICK_SECONDS
    if not pickup and (_pose != Pose.SWEEP or _sweep_hit):
        return false
    if not slash.grow(7.0).has_point(to_global(_sweep_edge())):
        return false
    _lower_gear()
    return true


func _lower_gear() -> void:
    # Catch the ribbon on the contact frame. She gives up the return cut and
    # lowers the gear for a grounded riposte until the normal window closes.
    _parried = true
    _motion_duration = 0.0
    _core_flash_at = _sweep_edge()
    _core_flash_left = CORE_FLASH_TIME
    _move(Vector2(_figure.position.x - _facing * 12.0, _floor), 0.23, 4.0)
    var tick := _next_tick - 1
    var remaining := INTRO_EXPOSURE - (tick - _section_start) % PHRASE
    _core_until = (tick + remaining) * Score.TICK_SECONDS + 1.2
    _set_pose(Pose.SPOTLIGHT, _core_until - _elapsed)
    _play_voice(_sounds[22], -12.0)
    _play_voice(_sounds[26], -12.0)


func _prepare_correction() -> void:
    _face_player()
    _set_pose(Pose.PREPARE, HALF_SECONDS)
    _guide_start = _player_key
    _approach.clear()
    var start := _figure.position.x
    for step in range(1, 5):
        var x := lerpf(start, _keys[_guide_start].x, float(step) / 4.0)
        _approach.append(_nearest_any_key(x))


func _step_toward_player(step: int) -> void:
    if step > 0:
        _strike_key(_approach[step - 1])
    if step < _approach.size():
        _move(_keys[_approach[step]], HALF_SECONDS, 9.0)
        _set_pose(Pose.HOP, HALF_SECONDS)


func _guide_player() -> void:
    # The four landings target the original key. Never catch a player who moved away.
    if _player_key != _guide_start:
        _approach.clear()
        _set_pose(Pose.REST)
        return
    _guiding = true
    _guide_from = _room_player().x
    _guide_figure_from = _figure.position.x
    _player.cue_action(&"dance", Score.BEAT_SECONDS)
    _facing = signf(_keys[_correct_white].x - _guide_from)
    _set_pose(Pose.TURN, Score.BEAT_SECONDS)


func _finish_turn() -> void:
    if _guiding:
        _update_guidance()
    _approach.clear()
    _guiding = false
    _face_player()
    _core_until = _elapsed + 1.2
    _set_pose(Pose.SIDE, 1.2)


func _prepare_reminder() -> void:
    _reminder_key = _player_key
    _wrong_black_count = 0
    _face_player()
    _set_pose(Pose.BOW, 0.3)
    var landing := _keys[_reminder_key] - Vector2(_facing * 12.0, 0)
    _move(landing, Score.BEAT_SECONDS - 0.3, 14.0, 0.3)


func _reminder_kick() -> void:
    dipped_key = _reminder_key
    _reminder_key = -1
    _motion_duration = 0.0
    dip = 1.0
    _strike_key(dipped_key)
    # Leave an adjacent unlit key in reach, even at either end of the keyboard.
    var aside := _figure.position - Vector2(12.0 * _facing, 0)
    var resting := aside if _player_key == dipped_key else _figure.position
    var closest := _nearest_key(_white, resting.x)
    var alternate := _nearest_key(_white, resting.x, [closest])
    _correct_white = _nearest_key(_white, _keys[dipped_key].x)
    if _correct_white == closest and absf(_keys[alternate].x - resting.x) > 1.5 * PIXELS_PER_METER:
        _correct_white = alternate
    goal_key = _correct_white
    var gravity := float(_player.tuning["gravity"])
    var height := 0.8 * PIXELS_PER_METER
    var lift_time := sqrt(2.0 * height / gravity)
    _set_pose(Pose.POINT, 2.0 * lift_time)
    if _player_key != dipped_key:
        return
    _player.take_reminder_damage(REMINDER_DAMAGE)
    _player.cue_action(&"hurt", 0.14, _figure.global_position.x)
    # PlayerController applies gravity before the first movement sample.
    _player.velocity.y = -gravity * (lift_time + 0.5 / Engine.physics_ticks_per_second)
    _move(aside, lift_time, 0.0, lift_time)


func _enter_variation(tick: int) -> void:
    phase = Phase.VARIATION
    _section_start = tick
    _core_damage = 0
    _core_until = -1.0
    _guiding = false
    _approach.clear()
    _reminder_key = -1
    _clear_hazards()


func _plan_variation(index: int) -> void:
    var center := _black.find(_nearest_key(_black, _pedestal.x))
    _melody_steps.clear()
    for offset: int in VARIATION_PATHS[index % VARIATION_PATHS.size()]:
        _melody_steps.append(_black[clampi(center + offset, 0, _black.size() - 1)])


func _variation_tick(local: int) -> void:
    var cycle := PHRASE + SPOTLIGHT
    var step_tick := local % cycle
    if step_tick == 0:
        if local > 0 and not _wave_hit:
            _avoided_waves += 1
            # Each clean phrase unravels two turns of the same spring. A
            # combination of clean phrases and direct strikes also works.
            _core_damage = mini(VARIATION_CORE, _core_damage + 2)
            if _core_damage >= VARIATION_CORE:
                _yield_stage()
                return
        _wave_hit = false
        _core_until = -1.0
        safe_keys.clear()
        _plan_variation(local / cycle)
        _facing = 1.0 if _keys[_melody_steps[0]].x >= _figure.position.x else -1.0
        _set_pose(Pose.HOP, HALF_SECONDS)
        _move(_keys[_melody_steps[0]], HALF_SECONDS, 28.0)
    if step_tick > 0 and step_tick <= PHRASE and step_tick % HALF == 0:
        var step := step_tick / HALF - 1
        _melody_step(step)
    if step_tick == PHRASE:
        _spotlight()


func _spotlight() -> void:
    _motion_duration = 0.0
    _core_until = _elapsed + SPOTLIGHT_SECONDS
    _face_player()
    _set_pose(Pose.SPOTLIGHT, SPOTLIGHT_SECONDS)


func _melody_step(step: int) -> void:
    var key := _melody_steps[step]
    _strike_key(key)
    var start_x := _from.x
    var end_x := _keys[key].x
    for safe in _white:
        if _keys[safe].x >= minf(start_x, end_x) and _keys[safe].x <= maxf(start_x, end_x) and safe not in safe_keys:
            safe_keys.append(safe)
    var high := _keys[key].x >= _pedestal.x
    var note := Note.new()
    note.born = _elapsed
    note.at = _keys[key] - Vector2(0, 6.0)
    note.velocity = Vector2.from_angle(-PI / 6.0 if high else 0.0) * NOTE_SPEED
    if _room_player().x < note.at.x:
        note.velocity.x *= -1.0
    _note_projectiles.append(note)
    if step + 1 < _melody_steps.size():
        var next := _keys[_melody_steps[step + 1]]
        if step + 2 == _melody_steps.size():
            # Play the last note within a hand's span of the key. Commit to
            # the landing now so the whole opening stays still for the knight.
            var gap := next.x - _room_player().x
            if absf(gap) < 58.0:
                next.x += (1.0 if gap >= 0.0 else -1.0) * minf(38.0, 58.0 - absf(gap))
        _facing = 1.0 if next.x >= _keys[key].x else -1.0
        # Land each step on the score, regardless of the distance travelled.
        var reversing := (next.x - end_x) * (end_x - start_x) < 0.0
        if reversing:
            _set_pose(Pose.PIVOT, HALF_SECONDS)
            _move(next, HALF_SECONDS, 17.0)
        elif absf(next.x - end_x) > 105.0:
            _set_pose(Pose.JETE, HALF_SECONDS)
            _move(next, HALF_SECONDS, 34.0)
        else:
            _set_pose(Pose.HIGH if high else Pose.LOW, HALF_SECONDS)
            _move(next, HALF_SECONDS, 4.0)


func core_remaining() -> int:
    if phase == Phase.INTRO:
        return TOTAL_CORE - _core_damage
    if phase == Phase.VARIATION:
        return VARIATION_CORE - _core_damage
    return 0


func _yield_stage() -> void:
    # Record the peaceful state immediately, including saves before the duet.
    phase = Phase.YIELDED
    _progress[YIELDED_FLAG] = true
    _core_damage = VARIATION_CORE
    _core_until = -1.0
    _section_start = _next_tick
    _motion_duration = 0.0
    _clear_hazards()
    _give_partner_space()
    _set_pose(Pose.YIELD, 1.2)
    _play_voice(_sounds[7], -12.0, 0.5)


func _in_reach() -> bool:
    return _room_player().distance_to(_figure.position) <= TALK_REACH


func _give_partner_space() -> void:
    # The kneeling head is almost at helmet height. Step back before bowing
    # so the knight never obscures the speaker at the end of a close combo.
    _face_player()
    var gap := absf(_figure.position.x - _room_player().x)
    if gap < 68.0:
        _move(Vector2(_room_player().x - _facing * 68.0, _floor), 0.48, 3.0)


func talk() -> bool:
    if not visible or phase not in [Phase.YIELDED, Phase.DIALOGUE] or not _in_reach():
        return false
    if phase == Phase.YIELDED:
        if _elapsed - _pose_started < _pose_duration:
            return false
        phase = Phase.DIALOGUE
        _give_partner_space()
        _player.cue_action(&"interact", 0.34)
    else:
        _line += 1
        _progress[DIALOGUE_STEP] = _line
        if _line >= LINES.size():
            _enter_invite(_next_tick)
        elif _line == 1 or _line == 4:
            _player.cue_action(&"bow", 0.65)
        else:
            _play_voice(_sounds[19], -22.0, 0.5)
    return true


func _enter_invite(tick: int, after_cancel := false) -> void:
    phase = Phase.INVITE
    _section_start = tick
    _invite_accepted = false
    _invite_needs_approach = after_cancel
    _feedback_left = 0.0
    _duet_turning = false
    _turn_queued = false
    _core_until = -1.0
    # A cancelled turn may still be settling onto the keys on this downbeat.
    if not after_cancel:
        _motion_duration = 0.0
        _figure.position.y = _floor
    goal_key = -1
    _clear_hazards()
    _clear_player_pose()
    _face_player()
    _set_pose(Pose.INVITE, SPOTLIGHT_SECONDS)


func _track_invitation() -> void:
    var hand := _figure.hand_point()
    var player_at := _player.global_position
    var body := Vector2(_player.body_half_width(), _player.body_half_height())
    if _invite_needs_approach:
        var stepped_away := absf(player_at.x - _duet_exit_x) >= HAND_REACH
        var outside_reach := absf(player_at.x - hand.x) > body.x + HAND_REACH
        if stepped_away and outside_reach:
            _invite_needs_approach = false
        return
    if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("dash"):
        _invite_accepted = false
        return
    # The knight's open palm is well above the small platforming collider.
    var reach := body + Vector2(0, 26) if _player.attack_in_sprite else body
    var closest := hand.clamp(player_at - reach, player_at + body)
    if _player.is_on_floor() and hand.distance_to(closest) <= HAND_REACH:
        if not _invite_accepted:
            _face_partner()
            _player.cue_action(&"interact", HALF_SECONDS)
        _invite_accepted = true
    elif absf(hand.x - player_at.x) > 72.0:
        _invite_accepted = false


func _enter_duet(tick: int) -> void:
    phase = Phase.DUET
    _section_start = tick
    _duet_step = false
    _turn_queued = false
    _duet_cancelled = false


func _track_duet_keys() -> void:
    if _duet_cancelled:
        return
    # Once the pair moves together, measure a walk-away from the landing
    # key. The dancer follows the glove and cannot serve as a fixed boundary.
    var anchor := _keys[_duet_keys.back()].x if _duet_step else _figure.position.x
    var target := _keys[goal_key].x if goal_key >= 0 else anchor
    var x := _room_player().x
    var off_path := x < minf(anchor, target) - 72.0 or x > maxf(anchor, target) + 72.0
    if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("dash") or off_path:
        if _duet_step:
            _duet_keys.pop_back()
            if not _turn_queued:
                _return_route.pop_front()
        _duet_step = false
        _duet_cancelled = true
        _duet_turning = false
        _duet_exit_x = _player.global_position.x
        _motion_duration = 0.0
        goal_key = -1
        _player.cue_action(&"", 0.0)
        _clear_player_pose()
        if _figure.position.y < _floor:
            _move(Vector2(_figure.position.x, _floor), 0.19, 0.0)
        _face_player()
        _set_pose(Pose.INVITE, SPOTLIGHT_SECONDS)
        return
    if goal_key >= 0 and _player_key == goal_key:
        _duet_step = true
        _duet_keys.append(goal_key)
        _turn_queued = true
        goal_key = -1


func _duet_tick(tick: int, local: int) -> void:
    if _duet_cancelled:
        return
    # Join on an eighth note. The player retains control of the landing key.
    if _turn_queued and local % HALF == 0:
        _turn_queued = false
        _duet_turning = true
        _return_route.push_front(_figure.position)
        _face_player()
        _set_pose(Pose.DUET, maxi(BEAT, PHRASE - local) * Score.TICK_SECONDS)
        _figure.duet.begin(_pose_duration, _duet_count)
    if local >= PHRASE:
        if _duet_step:
            if _duet_turning and _elapsed < _pose_started + _pose_duration:
                return
            _duet_turning = false
            _duet_count += 1
            if _duet_count >= _duet_length:
                _start_bow(tick)
                return
        _section_start = tick
        local = 0
    if local == 0:
        _duet_step = false
        # On a full replay, allow a white key again after four phrases.
        var recent := _duet_keys.slice(maxi(0, _duet_keys.size() - DUET_PHRASES))
        goal_key = _nearest_key(_white, _room_player().x, [_player_key] + recent)
    if goal_key >= 0 and not _duet_turning and (local == 0 or _pose != Pose.INVITE):
        _point_to_goal()
    var score_start := FULL_SCORE - _duet_length * PHRASE
    _play_score(score_start + _duet_count * PHRASE + local, -14.0)


func _face_partner() -> void:
    if _player.attack_left == 0.0:
        _player.facing = -_facing
        _player.visual.scale.x = _player.facing


func _dance_together(progress: float) -> void:
    var dance := _figure.duet
    dance.sample(progress)
    var arrive := smoothstep(0.0, minf(_pose_duration * 0.45, HALF_SECONDS), _elapsed - _pose_started)
    var partner := _room_player()
    _figure.position.x = lerpf(_return_route.front().x, partner.x - _facing * dance.spacing(), arrive)
    _face_partner()
    if not _player.attack_in_sprite or _player.attack_left > 0.0:
        dance.hold = 0.0
        return
    _player.motion_action = dance.clip
    _player.motion_progress = dance.amount
    var knight := _player.visual.get_node_or_null("Knight") as Pilgrim
    var size_factor := knight.room_scale if knight else 1.0
    var offset := dance.glove_offset() * size_factor + Vector2.DOWN * _player.body_half_height()
    dance.glove = _player.visual.to_global(offset)


func _point_to_goal() -> void:
    _facing = 1.0 if _keys[goal_key].x >= _figure.position.x else -1.0
    _set_pose(Pose.INVITE, Score.BEAT_SECONDS)


func _start_bow(tick: int) -> void:
    phase = Phase.BOW
    _section_start = tick
    _progress[CLEARED_FLAG] = true
    _duet_turning = false
    _return_route.append(_pedestal)
    goal_key = -1
    _face_player()
    _face_partner()
    _set_pose(Pose.BOW, 2.0 * Score.BEAT_SECONDS)
    _player.cue_action(&"bow", _pose_duration)


func _bow_tick(tick: int, local: int) -> void:
    if local < 2 * BEAT or local % HALF != 0:
        return
    if not _return_route.is_empty():
        var next: Vector2 = _return_route.pop_front()
        _facing = 1.0 if next.x >= _figure.position.x else -1.0
        _move(next, HALF_SECONDS, 26.0 if _return_route.is_empty() else 9.0)
        _set_pose(Pose.HOP, HALF_SECONDS)
        return
    _figure.position = _pedestal
    _figure.wear_crown(true)
    _face_player()
    _set_pose(Pose.REST)
    _section_start = tick
    _reward_released = true
    if _progress.get(CROWN_FLAG) == true:
        phase = Phase.CLEARED
        _stop_audio()
    else:
        phase = Phase.REWARD
        _reward_key = _nearest_key(_white, _room_player().x)
        _reward_from = _pedestal - Vector2(0, 15)
        goal_key = _reward_key


func _collect_crown() -> void:
    if phase != Phase.REWARD or not has_choices() or _player_key != _reward_key:
        return
    _progress[CROWN_FLAG] = true
    phase = Phase.CLEARED
    goal_key = -1
    _stop_audio()
    _reward_key = -1
    crown_collected.emit()


func has_choices() -> bool:
    return visible and (phase == Phase.CLEARED or
        (phase == Phase.REWARD and _next_tick - _section_start > BEAT))


func pedestal_crown_hidden() -> bool:
    # The painted crown shares the dancer's pedestal after the bow.
    return _reward_released or (visible and _figure.position.distance_to(_pedestal) < 6.0)


func replay() -> void:
    if has_choices():
        _start(true)


func _update_motion(delta: float) -> void:
    if _motion_duration > 0.0:
        _update_figure_position()
        if _elapsed >= _motion_started + _motion_duration:
            _motion_duration = 0.0
    if _guiding:
        _update_guidance()
    _feedback_left = maxf(0.0, _feedback_left - delta)
    var pose_progress := clampf((_elapsed - _pose_started) / _pose_duration, 0.0, 1.0)
    if _pose == Pose.DUET:
        _dance_together(pose_progress)
    elif pose_progress >= 1.0 and _pose in [Pose.SIDE, Pose.POINT]:
        _pose = Pose.REST
    _figure.animate(_pose, _facing, pose_progress, _core_open(), _feedback_left / 0.2, delta)
    # The knight turns and bows in its own frames. Scaling the whole visual
    # through zero made it vanish at the half-beat and displaced its boots.
    if _player.attack_in_sprite:
        return
    if (phase == Phase.BOW and _pose == Pose.BOW) or (phase == Phase.DUET and _duet_turning):
        _player.visual.rotation = 0.26 * sin(PI * pose_progress) * _player.facing
        if _duet_turning:
            var turn := cos(PI * pose_progress)
            var width := maxf(absf(turn), 0.4) * (-1.0 if turn < 0.0 else 1.0)
            _player.visual.scale.x = _player.facing * width
        _player_performing = true
    else:
        _clear_player_pose()


func _update_guidance() -> void:
    if not _player.is_on_floor() or not is_zero_approx(Input.get_axis("move_left", "move_right")) \
            or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("dash"):
        _guiding = false
        _player.cue_action(&"", 0.0)
        return
    var progress := smoothstep(0.0, Score.BEAT_SECONDS, _elapsed - _pose_started)
    var target_x := lerpf(_guide_from, _keys[_correct_white].x, progress)
    var shift := target_x - _room_player().x
    if not is_zero_approx(shift):
        _player.move_and_collide(Vector2(shift, 0))
    _figure.position.x = lerpf(_guide_figure_from, _keys[_correct_white].x - _facing * 21.0, progress)


func _clear_player_pose() -> void:
    if _player_performing and is_instance_valid(_player):
        _player.visual.rotation = 0.0
        _player.visual.scale.x = _player.facing
    _player_performing = false


func _update_notes(delta: float) -> void:
    var player_at := _room_player()
    for index in range(_note_projectiles.size() - 1, -1, -1):
        var note := _note_projectiles[index]
        var previous := note.at
        var flight := clampf(_elapsed - note.born, 0.0, delta)
        note.at += note.velocity * flight
        note.life -= flight
        if note.life <= 0.0:
            _note_projectiles.remove_at(index)
            continue
        if _player_key not in _black or _player.motion_action == &"dash" or _player.immunity_left > 0.0:
            continue
        var half_size := Vector2(_player.body_half_width(), _player.body_half_height()) + Vector2(5, 5)
        var previous_body := player_at.lerp(_previous_player, flight / delta) if delta > 0.0 else player_at
        var contact := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,
            previous - previous_body, note.at - player_at)
        if absf(contact.x) <= half_size.x and absf(contact.y) <= half_size.y:
            _note_projectiles.remove_at(index)
            if _player.try_guard(to_global(previous).x):
                _play_voice(_sounds[26], -16.0)
                continue
            if _elapsed - _last_graze < HALF_SECONDS:
                continue
            _last_graze = _elapsed
            _wave_hit = true
            _player.take_reminder_damage(NOTE_DAMAGE)
            _player.cue_action(&"hurt", 0.14, to_global(previous).x)
            _feedback_left = 0.2
            _play_voice(_sounds.back(), -22.0)


func _update_lights(delta: float) -> void:
    _core_flash_left = maxf(0.0, _core_flash_left - delta)
    for key: int in key_glows.keys():
        key_glows[key] = maxf(0.0, key_glows[key] - delta * 3.0)
        if key_glows[key] == 0.0:
            key_glows.erase(key)
    dip = maxf(0.0, dip - delta * 4.0)


func _clear_hazards() -> void:
    _core_flash_left = 0.0
    _exchange = false
    _parried = false
    _sweep_hit = false
    _glints.clear()
    _glint_left = 0.0
    _note_projectiles.clear()
    safe_keys.clear()
    key_glows.clear()
    dip = 0.0
    goal_key = -1


func _move(target: Vector2, seconds: float, height: float, delay := 0.0) -> void:
    _update_figure_position()
    _from = _figure.position
    _to = target
    _motion_started = _elapsed + delay
    _motion_duration = seconds
    _hop_height = height


func _update_figure_position() -> void:
    if _motion_duration <= 0.0:
        return
    var progress := clampf((_elapsed - _motion_started) / _motion_duration, 0.0, 1.0)
    var glide := smoothstep(0.0, 1.0, progress)
    var arc := sin(PI * progress)
    _figure.position = _from.lerp(_to, glide) - Vector2(0, arc * arc * _hop_height)


func _set_pose(pose: Ballerina.Pose, seconds := 1.0) -> void:
    _pose = pose
    _pose_started = _elapsed
    _pose_duration = seconds


func _face_player() -> void:
    _facing = 1.0 if _room_player().x >= _figure.position.x else -1.0


func _room_player() -> Vector2:
    return to_local(_player.global_position)


func _nearest_any_key(x: float) -> int:
    var black := _nearest_key(_black, x)
    var white := _nearest_key(_white, x)
    return black if absf(_keys[black].x - x) < absf(_keys[white].x - x) else white


func _nearest_key(candidates: Array[int], x: float, omit: Array = []) -> int:
    var nearest := candidates[0]
    var best := INF
    for key in candidates:
        var distance := absf(_keys[key].x - x)
        if key not in omit and distance < best:
            nearest = key
            best = distance
    return nearest


func _core_open() -> bool:
    return _elapsed + 0.000001 < _core_until and phase in [Phase.INTRO, Phase.VARIATION]


func projectile_bounds(shooter: Node, airborne: bool) -> Rect2:
    if shooter != _player or not is_visible_in_tree() or not _core_open():
        return Rect2()
    if _pose != Pose.SPOTLIGHT and not airborne:
        return Rect2()
    return Rect2(_figure.core_point() - Vector2(12, 12), Vector2(24, 24))


func receive_projectile(damage: int) -> void:
    _damage_core(damage)


func _on_player_attack(slash: Rect2) -> void:
    if not visible or phase not in [Phase.INTRO, Phase.VARIATION]:
        return
    if phase == Phase.INTRO and _try_counter(slash):
        return
    var high_enough := _pose == Pose.SPOTLIGHT or _room_player().y + _player.body_half_height() < _floor - 4.0
    if _core_open() and high_enough and slash.grow(12.0).has_point(_figure.core_point()):
        _damage_core(_player.attack_damage())
    elif phase == Phase.VARIATION:
        # Resolve one note at the visible sword contact. Mute the matching
        # hazard instead of charging the player for a successful interception.
        for note in _note_projectiles:
            if slash.grow(5.0).has_point(to_global(note.at)):
                _core_flash_at = note.at
                _core_flash_left = CORE_FLASH_TIME
                _note_projectiles.erase(note)
                _play_voice(_sounds[26], -16.0)
                break
    elif phase == Phase.INTRO and _figure.body_intersects(slash):
        _feedback_left = 0.2
        _play_voice(_feedback_tone, -22.0)


func _damage_core(damage: int) -> void:
    _core_damage = mini(_core_damage + damage, INTRO_CORE if phase == Phase.INTRO else VARIATION_CORE)
    if phase == Phase.VARIATION and _core_damage == VARIATION_CORE:
        _yield_stage()
    else:
        _play_voice(_sounds[ANSWER_NOTES[_core_damage - 1]], -15.0)
    _core_flash_at = to_local(_figure.core_point())
    _core_flash_left = CORE_FLASH_TIME
    _play_voice(_feedback_tone, -16.0)
    _feedback_left = CORE_FLASH_TIME


func _strike_key(key: int) -> void:
    key_glows[key] = 1.0
    _play_voice(_sounds[key], -15.0)


func _play_score(tick: int, melody_volume := -11.0) -> void:
    if tick % BEAT == 0:
        var bass := Score.bass_key(tick / BEAT)
        if bass >= 0:
            _play_voice(_sounds[bass], minf(-20.0, melody_volume - 6.0), 0.25)
    if _score.has(tick):
        _play_voice(_sounds[_score[tick]], melody_volume)


func _play_voice(stream: AudioStream, volume: float, pitch_scale := 1.0) -> void:
    for voice in _voices:
        if voice.playing:
            continue
        voice.stream = stream
        voice.volume_db = volume
        voice.pitch_scale = pitch_scale
        voice.play()
        return


func _stop_audio() -> void:
    _running = false
    for voice in _voices:
        voice.stop()
        voice.stream = null


func _exit_tree() -> void:
    _stop_audio()


func _make_gear_click() -> AudioStreamWAV:
    const RATE := 22050
    var data := PackedByteArray()
    data.resize(2200)
    for sample in 1100:
        var time := float(sample) / RATE
        var click := sin(TAU * 810.0 * time) + sin(TAU * 1870.0 * time) * 0.5
        data.encode_s16(sample * 2, roundi(click * exp(-95.0 * time) * 19000.0))
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = RATE
    stream.data = data
    return stream


func status_text() -> String:
    match phase:
        Phase.INTRO:
            if absf(_room_player().x - _figure.position.x) > 220.0:
                return "A / D  走近舞者，留意她手中的光"
            if _core_open():
                if _core_damage >= INTRO_CORE:
                    return "发条松动了  ·  找一枚白键站稳"
                if _pose == Pose.SPOTLIGHT:
                    return "迎击成功  ·  面向她按 J 追击"
                if absf(_room_player().x - _figure.position.x) > float(_player.tuning["attack_reach"]):
                    return "A / D  靠近金色齿轮  ·  空格 + J  跳斩"
                if _player.tuning.get("attack_hit_at", 0.0) == 0.0:
                    return "空格跳起  ·  升到金色齿轮旁时按 J"
                return "面向金色齿轮  ·  同时按空格 + J 跳斩"
            if _pose == Pose.WINDUP:
                if _player.attack_in_sprite and _pose_duration > Score.BEAT_SECONDS:
                    return "慢刀  ·  红光收拢时跳起，或面向舞者按 L 格挡"
                if _pose_duration > Score.BEAT_SECONDS:
                    return "慢刀  ·  等红光收拢，再按空格跳"
                if AbilityManager.has_ability("dash"):
                    return "快刀  ·  空格跳起，或按 K 冲过"
                return "快刀  ·  红光一闪就跳"
            if _pose == Pose.SWEEP:
                if _player.attack_in_sprite:
                    return "空格跳过低扫  ·  临近时按 L 弹反"
                return "空格  跳过低扫"
            if _pose == Pose.RECOVER:
                return "还有一刀"
            if _reminder_key >= 0 or _pose == Pose.POINT:
                return "错音  ·  落回白键"
            if not _approach.is_empty():
                return "跟随转身  ·  移动或跳跃可脱离"
            if _wrong_white_time >= 1.0:
                return "保持站位  ·  等她引你转身"
            if _wrong_white_time > 0.0:
                return "在这里停留一秒"
            if _pose == Pose.TURN:
                return "转身后  ·  空格 + J 跳斩"
            return "红光收拢时起跳  ·  也可提前挥剑迎击"
        Phase.VARIATION:
            if _core_open():
                if _player.attack_in_sprite:
                    return "核心落下  ·  U 五连击  ·  按住 I 蓄力，松开重斩"
                return "核心落下  ·  靠近并面向她，按 J 连击"
            if _player_key in _black:
                return "A / D  离开黑键  ·  白键能避开音符"
            return "白键避音  ·  J 击散音符  ·  无伤一段扣两格"
        Phase.YIELDED:
            if _elapsed - _pose_started < _pose_duration:
                return "《未落的终音》"
            if not _in_reach():
                return "走近舞者，听她说话"
            return "E  与舞者交谈"
        Phase.DIALOGUE:
            var prompt := "E  起舞" if _line == LINES.size() - 1 else "E  继续"
            var line: String = LINES[_line]
            if not _player.attack_in_sprite:
                line = line.replace("骑士　", "你　")
            return line + "\n" + prompt
        Phase.INVITE:
            if _invite_needs_approach:
                return "先退开，再靠近她伸出的手"
            return "走近她伸出的手  ·  接受邀舞"
        Phase.DUET:
            if _duet_step:
                return "共舞  %d/%d  ·  跳跃可脱离" % [_duet_count + 1, _duet_length]
            return "踏上亮起的白键  ·  合奏 %d/%d" % [_duet_count, _duet_length]
        Phase.REWARD, Phase.CLEARED:
            if has_choices():
                return "E  重奏《未落的终音》     S  离开琴厅"
    return ""


func _draw_sweep() -> void:
    if _pose == Pose.WINDUP:
        var left := _pose_duration - (_elapsed - _pose_started)
        var charge := 1.0 - clampf(left / _pose_duration, 0.0, 1.0)
        var flash := left <= 2.0 * Score.TICK_SECONDS
        var tint := WHITE if flash else ROSE
        var start := _sweep_edge()
        var end := Vector2(_sweep_target.x + _facing * 16.0, start.y)
        var tip := to_local(_figure.tip_point())
        # The two lines converge on the actual path, visible without sound.
        var gap := 11.0 * (1.0 - smoothstep(0.0, 0.86, charge))
        draw_line(start, end, Color(ROSE, 0.19), 12.0)
        for sign_y in [-1.0, 1.0]:
            var offset := Vector2(0, sign_y * gap)
            draw_line(start + offset, end + offset, Color(tint, 0.82), 1.4)
        for i in 3:
            var arrow := start.lerp(end, fposmod(charge * 1.6 + i / 3.0, 1.0))
            draw_line(arrow - Vector2(_facing * 4, 3), arrow, tint, 1.5)
            draw_line(arrow - Vector2(_facing * 4, -3), arrow, tint, 1.5)
        draw_circle(tip, 7.0 + 4.0 * charge, Color(ROSE, 0.32))
        draw_arc(tip, 12.0 + gap, -PI / 2, -PI / 2 + TAU * charge, 36, tint, 1.6)
        draw_circle(tip, 4.0 if flash else 2.0, tint)
    if _glint_left > 0.0:
        for i in range(1, _glints.size()):
            var power := float(i) / _glints.size() * _glint_left / 0.18
            if _ribbon_color == GOLD:
                power *= 0.55
            draw_line(_glints[i - 1], _glints[i], Color(_ribbon_color, 0.48 * power), 9.0 * power)
            draw_line(_glints[i - 1], _glints[i], Color(WHITE, power), 2.5 * power)
    if _pose == Pose.SWEEP:
        var start_angle := 0.0 if _facing > 0 else PI
        draw_circle(_edge, 10.0, Color(ROSE, 0.5))
        draw_arc(_edge, 8.0, start_angle - 1.6, start_angle + 1.6, 16, WHITE, 2.5)
        draw_line(_edge, _edge - Vector2(_facing * 32.0, -3.0), ROSE, 3.0)


func _draw_core_flash() -> void:
    # Keep the sparks at the contact point even if the gear retracts.
    var strength := _core_flash_left / CORE_FLASH_TIME
    var travel := 1.0 - strength * strength
    draw_circle(_core_flash_at, 14.0 + 7.0 * travel, Color(GOLD, 0.5 * strength))
    for i in 8:
        var ray := Vector2.from_angle(TAU * i / 8.0 - 0.2)
        var radius := 12.0 + travel * (20.0 if i % 2 == 0 else 12.0)
        var tip := _core_flash_at + ray * radius
        draw_line(tip - ray * 10.0 * strength, tip, Color(WHITE, strength), 1.5)
        draw_circle(tip + ray * 3.0, 1.6, Color(GOLD, strength))


func _draw_foot_shadow() -> void:
    for radius in [13.0, 10.0, 7.0, 4.0]:
        _foot_shadow.draw_circle(Vector2.ZERO, radius, Color(0.04, 0.08, 0.12, 0.25))


func _draw() -> void:
    if not visible:
        return
    var height := maxf(_floor - _figure.position.y, 0.0)
    _foot_shadow.position = Vector2(_figure.position.x, _floor + 0.8)
    _foot_shadow.modulate.a = 1.0 - smoothstep(0.0, 54.0, height)
    _draw_sweep()
    if _core_flash_left > 0.0:
        _draw_core_flash()
    if phase == Phase.INVITE or (phase == Phase.DUET and goal_key >= 0):
        var hand := to_local(_figure.hand_point())
        var pulse := 0.5 + 0.5 * sin(TAU * _elapsed / Score.BEAT_SECONDS)
        draw_circle(hand, 5.0 + 2.0 * pulse, Color(GOLD, 0.22))
        draw_circle(hand, 1.7, WHITE)
        if phase == Phase.DUET:
            var goal := _keys[goal_key] - Vector2(0, 4)
            for i in range(1, 6):
                var t := float(i) / 6
                var dot := hand.lerp(goal, t) - Vector2(0, 5.0 * sin(PI * t))
                draw_circle(dot.round(), 1.0, Color(WHITE, 0.45 + 0.35 * pulse))
    for note in _note_projectiles:
        var alpha := clampf(note.life * 4.0, 0.0, 1.0)
        draw_circle(note.at, 8.0, Color(GOLD, alpha * 0.16))
        for mark: Rect2 in NOTE_MARKS:
            draw_rect(Rect2(note.at.round() + mark.position + Vector2.ONE, mark.size),
                Color("#413135", alpha))
            draw_rect(Rect2(note.at.round() + mark.position, mark.size), Color(GOLD, alpha))
    if phase == Phase.REWARD and _reward_key >= 0:
        var target := _keys[_reward_key] - Vector2(0, 10)
        var travel := clampf((_elapsed - _section_start * Score.TICK_SECONDS) / Score.BEAT_SECONDS, 0.0, 1.0)
        var at := target if has_choices() else _reward_from.lerp(target, travel) \
            - Vector2(0, sin(PI * travel) * 28)
        Ballerina.draw_crown(self, at)
