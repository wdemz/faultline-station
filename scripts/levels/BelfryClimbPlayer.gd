extends "res://scripts/player/PlayerController.gd"

const CAMERA_LOOK_AHEAD := Vector2(0, -37)
const AIR_FRAME_MARGIN := Vector2(64, 62)

var traversal_motion: Callable


func _physics_process(delta: float) -> void:
    if health > 0 and traversal_motion.is_valid() and traversal_motion.call(delta):
        following_ground_path = false
        state = State.JUMP
        slash.hide()
    else:
        super(delta)
    if health > 0:
        _update_camera(delta)


func _apply_jump() -> void:
    velocity.y = tuning["jump_force"]


func _install(id: String) -> void:
    if id != "double_jump":
        super(id)


func respawn(at: Vector2) -> void:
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
        center = center.clamp(global_position - air_frame, global_position + air_frame)
    camera.global_position = _clamp_camera(center, half_frame)


func _clamp_camera(center: Vector2, half_frame: Vector2) -> Vector2:
    var minimum := Vector2(camera.limit_left, camera.limit_top) + half_frame
    var maximum := Vector2(camera.limit_right, camera.limit_bottom) - half_frame
    return center.clamp(minimum.min(maximum), maximum)
