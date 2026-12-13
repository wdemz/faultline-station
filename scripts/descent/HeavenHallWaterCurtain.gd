extends ColorRect

const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Pilgrim = preload("res://scripts/descent/Pilgrim.gd")
const STAIRS := preload("res://config/heaven_hall_stairs.json")
const WATER := preload("res://scripts/descent/HeavenHallWaterCurtain.gdshader")
const WATER_REACH := 330.0
const REFLECTION_SOLE_Y := 232.0
const REFLECTION_X_OFFSET := 9.0
const REFLECTION_WIDTH := 1.08

var lift_sole := Vector2.INF

var _pilgrim: Pilgrim
var _water := ShaderMaterial.new()
var _frame_size: Vector2
var _flow_time := 0.0


func setup(pilgrim: Pilgrim, front_pier: Sprite2D) -> void:
    _pilgrim = pilgrim
    _frame_size = pilgrim.texture.get_size() / Vector2(pilgrim.hframes, pilgrim.vframes)
    size = Vector2(Layout.ROOM_WIDTH, WATER_REACH)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    # Capture the stone piers as part of the backdrop. The actor draws at z 4.
    z_index = 3
    var backdrop := BackBufferCopy.new()
    backdrop.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
    backdrop.show_behind_parent = true
    add_child(backdrop)
    _water.shader = WATER
    _water.set_shader_parameter("curtain_size", size)
    _water.set_shader_parameter("pilgrim_sheet", pilgrim.texture)
    _water.set_shader_parameter("front_pier", front_pier.texture)
    _water.set_shader_parameter("front_pier_origin", front_pier.position)
    _water.set_shader_parameter("frame_size", _frame_size)
    var treads: Array = STAIRS.data["treads"]
    _water.set_shader_parameter("lower_tread", _tread_profile(treads[0]))
    _water.set_shader_parameter("upper_tread", _tread_profile(treads[1]))
    _water.set_shader_parameter("floor_y", float(Layout.FLOOR))
    material = _water


func _tread_profile(tread: Dictionary) -> Vector4:
    return Vector4(tread["left"], tread["right"], tread["lip_y"], tread["rise"])


func _ready() -> void:
    # Mirror the current animation frame after Pilgrim has updated it.
    process_priority = _pilgrim.process_priority + 1
    _process(0.0)


func reflection_sole() -> Vector2:
    if lift_sole.is_finite():
        return lift_sole
    var actor := _pilgrim.actor
    var feet_y := actor.position.y + actor.body_half_height()
    return Vector2(actor.position.x + REFLECTION_X_OFFSET,
        REFLECTION_SOLE_Y - (Layout.HEAVEN_HALL_FLOOR - feet_y) * 0.64)


func reflection_sword_hits(target: Vector2, radius: float) -> bool:
    var actor := _pilgrim.actor
    var distance := _sword_extent()
    var offset := target - _sword_origin()
    offset.x *= actor.facing
    var hitbox := Rect2(0.0, -distance.y, distance.x, distance.y * 2.0)
    return offset.x > 0.0 and hitbox.grow(radius).has_point(offset)


func _vertical_scale() -> float:
    var actor := _pilgrim.actor
    var feet_y := actor.position.y + actor.body_half_height()
    return lerpf(0.87, 0.75, smoothstep(0.0, 128.0, Layout.HEAVEN_HALL_FLOOR - feet_y))


func _sword_origin() -> Vector2:
    var actor := _pilgrim.actor
    var height := actor.body_half_height() - float(actor.tuning.get("attack_offset_y", 0.0))
    return reflection_sole() - Vector2(0.0, height * _vertical_scale())


func _sword_extent() -> Vector2:
    var tuning := _pilgrim.actor.tuning
    return Vector2(float(tuning["attack_reach"]) * REFLECTION_WIDTH,
        float(tuning["attack_height"]) * 0.5 * _vertical_scale())


func _process(delta: float) -> void:
    _flow_time += delta
    var actor := _pilgrim.actor
    var half_height := actor.body_half_height()
    if _water.get_shader_parameter("pilgrim_sheet") != _pilgrim.texture:
        _frame_size = _pilgrim.texture.get_size() / Vector2(_pilgrim.hframes, _pilgrim.vframes)
        _water.set_shader_parameter("pilgrim_sheet", _pilgrim.texture)
        _water.set_shader_parameter("frame_size", _frame_size)
    var feet := actor.position + Vector2(0.0, half_height)
    var elevation := Layout.HEAVEN_HALL_FLOOR - feet.y
    var distance := smoothstep(0.0, 128.0, elevation)
    var edge := smoothstep(0.0, 20.0, minf(feet.x, size.x - feet.x))
    var vertical_scale := _vertical_scale()
    var reflection_scale := Vector2(REFLECTION_WIDTH * actor.facing, vertical_scale) * _pilgrim.scale
    # Project the sole onto the sheet and keep the animation's squash anchored there.
    var sole_offset := half_height - _pilgrim.position.y
    var projected_sole := reflection_sole()
    var center := projected_sole - Vector2(0.0, sole_offset * vertical_scale)
    _water.set_shader_parameter("reflection_center", (center + _pilgrim.offset * reflection_scale).round())
    _water.set_shader_parameter("reflection_scale", reflection_scale)
    _water.set_shader_parameter("frame_origin", Vector2(_pilgrim.frame_coords) * _frame_size)
    _water.set_shader_parameter("reflection_tint", actor.visual.modulate)
    _water.set_shader_parameter("reflection_strength", edge * lerpf(0.79, 0.46, distance))
    _water.set_shader_parameter("sword_origin", _sword_origin().round())
    _water.set_shader_parameter("sword_extent", _sword_extent())
    _water.set_shader_parameter("sword_phase", 1.0 if actor.attack_in_sprite else actor.attack_progress())
    var grounded_in_hall := actor.is_grounded() and not actor.following_ground_path and not lift_sole.is_finite()
    var foot_contact := edge if grounded_in_hall else 0.0
    _water.set_shader_parameter("foot_contact", Vector3(roundf(feet.x), roundf(feet.y), foot_contact))
    _water.set_shader_parameter("flow_time", _flow_time)
