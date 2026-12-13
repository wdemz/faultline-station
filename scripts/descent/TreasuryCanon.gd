extends Node2D

const Score = preload("res://scripts/descent/TreasuryCanonScore.gd")
const Player = preload("res://scripts/player/PlayerController.gd")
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
const TOTAL_CORE := 10
# Each section counts its own contribution against the same ten-unit core.
const INTRO_CORE := TOTAL_CORE * 30 / 100
const VARIATION_CORE := TOTAL_CORE * 60 / 100
const NOTE_SPEED := 238.0
const AUDIO_VOICES := 24
const HAND_REACH := 0.5 * PIXELS_PER_METER
const CLEARED_FLAG := "treasury_canon_completed"
const CROWN_FLAG := "treasury_canon_crown"
const NOTE_MARKS := [
    Rect2(0, -8, 2, 12), Rect2(2, -8, 4, 2), Rect2(5, -6, 2, 3), Rect2(-5, 1, 6, 4),
]

enum Phase {INACTIVE, INTRO, VARIATION, INVITE, DUET, BOW, REWARD, CLEARED}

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
    var center := _black.find(_nearest_key(_black, _pedestal.x))
    for offset in [-3, -2, 0, 1, 0, -2, -1, 0, 2, 3, 2, 1, -1, -2, -1, 0]:
        _melody_steps.append(_black[clampi(center + int(offset), 0, _black.size() - 1)])
    _correct_white = _nearest_key(_white, _pedestal.x)
    for _index in AUDIO_VOICES:
        var voice := AudioStreamPlayer.new()
        add_child(voice)
        _voices.append(voice)
    _feedback_tone = _make_gear_click()
    _figure.position = _pedestal
    _figure.scale = Vector2.ONE * DANCER_SCALE
    add_child(_figure)
    _figure.animate(Pose.REST, 1.0, 0.0, false, 0.0)
    _player.attack_hit_frame.connect(_on_player_attack)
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
    else:
        # Join the live score on its first playable window, already on the keyboard.
        phase = Phase.INTRO
        _section_start = -INTRO_EXPOSURE
        goal_key = _correct_white
        _figure.position = _keys[_nearest_key(_white, _pedestal.x + PIXELS_PER_METER)]
    _on_tick(0)
    _next_tick = 1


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
        elif phase == Phase.VARIATION and _core_damage >= VARIATION_CORE and not _core_open():
            _enter_invite(tick)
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
                _play_score(VARIATION_START + local % (3 * (PHRASE + SPOTLIGHT)))
            else:
                _play_score(CODA_START)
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
    if local == 0 and _reminder_key >= 0:
        _reminder_kick()
    if local == BEAT and _wrong_white_time >= 1.0:
        _prepare_correction()
    if not _approach.is_empty():
        if local >= BEAT + HALF and local <= 3 * BEAT + HALF and local % HALF == 0:
            _step_toward_player((local - BEAT - HALF) / HALF)
        if local == 4 * BEAT:
            _guide_player()
    elif local == 4 * BEAT:
        _face_player()
        _set_pose(Pose.TURN, Score.BEAT_SECONDS)
        return
    # An unassisted turn exposes the same gear. A missed key is never required.
    if local == INTRO_EXPOSURE:
        _finish_turn()
    if local == 7 * BEAT and _wrong_black_count >= 2 and _player_key in _black:
        _prepare_reminder()
    if _approach.is_empty() and _reminder_key < 0 and not _core_open() and _pose != Pose.POINT:
        _idle_on_beat(local)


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
    _player.take_reminder_damage(0.04)
    _player.cue_action(&"hurt", 0.14)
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


func _variation_tick(local: int) -> void:
    var cycle := PHRASE + SPOTLIGHT
    var step_tick := local % cycle
    if step_tick == 0:
        if local > 0 and not _wave_hit:
            _avoided_waves += 1
            if _avoided_waves >= 3:
                _enter_invite(_section_start + local)
                return
        _wave_hit = false
        _core_until = -1.0
        safe_keys.clear()
        _set_pose(Pose.HOP, HALF_SECONDS)
        _move(_keys[_melody_steps[0]], HALF_SECONDS, 9.0)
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
    _note_projectiles.append(note)
    if step + 1 < _melody_steps.size():
        var next := _keys[_melody_steps[step + 1]]
        _facing = 1.0 if next.x >= _keys[key].x else -1.0
        _set_pose(Pose.HIGH if high else Pose.LOW, HALF_SECONDS)
        _move(next, HALF_SECONDS, 4.0)


func _enter_invite(tick: int, after_cancel := false) -> void:
    phase = Phase.INVITE
    _section_start = tick
    _invite_accepted = false
    _invite_needs_approach = after_cancel
    _feedback_left = 0.0
    _duet_turning = false
    _turn_queued = false
    _core_until = -1.0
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
    var closest := hand.clamp(player_at - body, player_at + body)
    if hand.distance_to(closest) <= HAND_REACH:
        if not _invite_accepted:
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
    var anchor := _figure.position.x
    var target := _keys[goal_key].x if goal_key >= 0 else anchor
    if _duet_step:
        target = _keys[_duet_keys.back()].x
    var x := _room_player().x
    var off_path := x < minf(anchor, target) - 72.0 or x > maxf(anchor, target) + 72.0
    if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("dash") or off_path:
        if _duet_step:
            _duet_keys.pop_back()
        _duet_step = false
        _duet_cancelled = true
        _duet_turning = false
        _duet_exit_x = _player.global_position.x
        _motion_duration = 0.0
        goal_key = -1
        _player.cue_action(&"", 0.0)
        _clear_player_pose()
        _figure.position.y = _floor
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
    # A late landing gets its whole turn, even across a phrase boundary.
    if _turn_queued and local % HALF == 0:
        _turn_queued = false
        _duet_turning = true
        var key: int = _duet_keys.back()
        _return_route.push_front(_figure.position)
        _face_player()
        var target := _keys[key] - Vector2(_facing * 20.0, 0)
        _move(target, Score.BEAT_SECONDS, 3.0)
        _set_pose(Pose.DUET, Score.BEAT_SECONDS)
        _player.cue_action(&"dance", Score.BEAT_SECONDS)
    if local >= PHRASE:
        if _duet_step:
            if _duet_count + 1 == _duet_length and _duet_turning and _elapsed < _pose_started + _pose_duration:
                return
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
    _set_pose(Pose.BOW, Score.BEAT_SECONDS)
    _player.cue_action(&"bow", Score.BEAT_SECONDS)


func _bow_tick(tick: int, local: int) -> void:
    if local < BEAT or (local - BEAT) % HALF != 0:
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
    if pose_progress >= 1.0 and _pose in [Pose.SIDE, Pose.POINT, Pose.DUET]:
        if _pose == Pose.DUET:
            _facing *= -1.0
            if _player.attack_left == 0.0:
                _player.facing *= -1.0
                _player.visual.scale.x = _player.facing
        _pose = Pose.REST
        _duet_turning = false
    _figure.animate(_pose, _facing, pose_progress, _core_open(), _feedback_left / 0.2)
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
    _figure.position.x = _room_player().x - _facing * lerpf(9.0, 21.0, progress)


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
        if _player_key not in _black:
            continue
        var half_size := Vector2(_player.body_half_width(), _player.body_half_height()) + Vector2(5, 5)
        var previous_body := player_at.lerp(_previous_player, flight / delta) if delta > 0.0 else player_at
        var contact := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,
            previous - previous_body, note.at - player_at)
        if absf(contact.x) <= half_size.x and absf(contact.y) <= half_size.y:
            _note_projectiles.remove_at(index)
            _wave_hit = true
            _player.take_reminder_damage(0.03)
            _player.cue_action(&"hurt", 0.14)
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
    _figure.position = _from.lerp(_to, progress) - Vector2(0, sin(PI * progress) * _hop_height)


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


func _on_player_attack(slash: Rect2) -> void:
    if not visible or phase not in [Phase.INTRO, Phase.VARIATION]:
        return
    if _core_open() and slash.grow(12.0).has_point(_figure.core_point()):
        _core_damage = mini(_core_damage + int(_player.tuning["attack_damage"]),
            INTRO_CORE if phase == Phase.INTRO else VARIATION_CORE)
        _core_flash_at = to_local(_figure.core_point())
        _core_flash_left = CORE_FLASH_TIME
        _play_voice(_feedback_tone, -16.0)
    elif phase == Phase.INTRO and _figure.body_intersects(slash):
        _feedback_left = 0.2
        _play_voice(_feedback_tone, -22.0)


func _strike_key(key: int) -> void:
    key_glows[key] = 1.0
    _play_voice(_sounds[key], -15.0)


func _play_score(tick: int, melody_volume := -11.0) -> void:
    if tick % BEAT == 0:
        var bass := Score.bass_key(tick / BEAT)
        if bass >= 0:
            _play_voice(_sounds[bass], -20.0, 0.25)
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
            if _core_open():
                return "跳起按 J · 发条核心  %d/%d" % [_core_damage, INTRO_CORE]
            if _reminder_key >= 0 or _pose == Pose.POINT:
                return "错音  ·  落回白键"
            if not _approach.is_empty():
                return "跟随转身  ·  移动或跳跃可脱离"
            if _wrong_white_time >= 1.0:
                return "保持站位  ·  等她引你转身"
            if _wrong_white_time > 0.0:
                return "在这里停留一秒"
            return "转身后跳起按 J  ·  核心 %d/%d" % [_core_damage, INTRO_CORE]
        Phase.VARIATION:
            if _core_open():
                return "按 J · 发条核心  %d/%d" % [_core_damage, VARIATION_CORE]
            return "踏白键避开音符  ·  完整躲避 %d/3" % _avoided_waves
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
                return "E  再弹一遍卡农     S  离开琴厅"
    return ""


func status_point() -> Vector2:
    # Keep the caption off the moving hands, the platforms and the core.
    return _pedestal - Vector2(0, 110)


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


func _draw() -> void:
    if not visible:
        return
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
    if phase in [Phase.INTRO, Phase.VARIATION] and _core_open():
        # Leave the jumping knight and the arc across the crown unobstructed.
        var at := Vector2(_figure.position.x - 24.0, to_local(_figure.crown_point()).y - 72.0)
        var remaining := TOTAL_CORE - _core_damage - (INTRO_CORE if phase == Phase.VARIATION else 0)
        draw_rect(Rect2(at, Vector2(48, 4)), Color("#352b28"))
        draw_rect(Rect2(at, Vector2(48.0 * remaining / TOTAL_CORE, 3)), GOLD)
    if phase == Phase.REWARD and _reward_key >= 0:
        var target := _keys[_reward_key] - Vector2(0, 10)
        var travel := clampf((_elapsed - _section_start * Score.TICK_SECONDS) / Score.BEAT_SECONDS, 0.0, 1.0)
        var at := target if has_choices() else _reward_from.lerp(target, travel) \
            - Vector2(0, sin(PI * travel) * 28)
        Ballerina.draw_crown(self, at)
