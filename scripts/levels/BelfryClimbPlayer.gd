extends "res://scripts/player/PlayerController.gd"

const CAMERA_LOOK_AHEAD := Vector2(0, -37)
const AIR_FRAME_MARGIN := Vector2(64, 62)
const HELMET_MARGIN := 105.0

enum Traversal { FREE, CLIMB, SWING, RELEASE }

signal cloud_step(foot: Vector2)

var traversal_motion: Callable
var _traversal := Traversal.FREE


func _physics_process(delta: float) -> void:
    var previous := _traversal
    _traversal = traversal_motion.call(delta) if health > 0 and traversal_motion.is_valid() else Traversal.FREE
    if _traversal == Traversal.FREE:
        super(delta)
    else:
        if previous != _traversal and _traversal != Traversal.RELEASE:
            cancel_actions()
        _tick_timers(delta)
        following_ground_path = false
        if _traversal == Traversal.CLIMB:
            motion_action = &"climb"
        elif _traversal == Traversal.SWING:
            motion_action = &"swing"
        _update_state()
    if health > 0:
        _update_camera(delta)


func is_grounded() -> bool:
    # Direct placement on a vine or rope leaves is_on_floor() at its last slide result.
    return _traversal not in [Traversal.CLIMB, Traversal.SWING] and super.is_grounded()


func _apply_jump() -> void:
    if not is_grounded():
        cloud_step.emit(global_position + Vector2(0,body_half_height()))
    velocity.y = tuning["jump_force"]


func _install(id: String) -> void:
    if id != "double_jump":
        super(id)


func respawn(at: Vector2) -> void:
    _traversal = Traversal.FREE
    super(at)
    var half_frame := get_viewport_rect().size / (2.0 * camera.zoom)
    camera.global_position = _clamp_camera(global_position + CAMERA_LOOK_AHEAD, half_frame)
    camera.reset_smoothing()
    reset_physics_interpolation()
    camera.force_update_scroll()


func _update_camera(delta: float) -> void:
    var half_frame := get_viewport_rect().size / (2.0 * camera.zoom)
    var center := camera.global_position
    if is_grounded():
        var target := _clamp_camera(global_position + CAMERA_LOOK_AHEAD, half_frame)
        center = center.lerp(target, 1.0 - exp(-camera.position_smoothing_speed * delta))
    else:
        # Hold the takeoff framing until the player approaches the edge of the view.
        var air_frame := (half_frame - AIR_FRAME_MARGIN).max(Vector2.ZERO)
        var top := Vector2(air_frame.x,maxf(0,half_frame.y-HELMET_MARGIN))
        center = center.clamp(global_position - air_frame, global_position + top)
    camera.global_position = _clamp_camera(center, half_frame)


func _clamp_camera(center: Vector2, half_frame: Vector2) -> Vector2:
    var minimum := Vector2(camera.limit_left, camera.limit_top) + half_frame
    var maximum := Vector2(camera.limit_right, camera.limit_bottom) - half_frame
    return center.clamp(minimum.min(maximum), maximum)
