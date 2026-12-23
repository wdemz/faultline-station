extends Sprite2D

const IDLE_FRAMES := [0, 0, 0, 1, 1, 0, 0, 0, 2, 0, 0, 0, 0, 1, 0]
const FLIGHT_FRAMES := [3, 4, 5, 6, 4]
const IDLE_FRAME_TIME := 0.18
const FLIGHT_FRAME_TIME := 0.075
const RETURN_DELAY := 2.4

@export var flight_offset := Vector2(480, 0)
@export var flight_lift := 20.0
@export var flight_time := 3.0
@export var takeoff_delay := 0.0
@export var idle_phase := 0.0

@onready var _perch := position

var _trip: Tween
var _flying := false
var _animation_time := 0.0


func _ready() -> void:
    _land()


func _process(delta: float) -> void:
    _animation_time += delta
    if _flying:
        frame = FLIGHT_FRAMES[int(_animation_time / FLIGHT_FRAME_TIME) % FLIGHT_FRAMES.size()]
    else:
        frame = IDLE_FRAMES[int(_animation_time / IDLE_FRAME_TIME) % IDLE_FRAMES.size()]


func scatter() -> void:
    if _trip and _trip.is_running():
        return

    var far_side := _perch + flight_offset
    _trip = create_tween().set_trans(Tween.TRANS_SINE)
    _trip.tween_interval(takeoff_delay)
    _trip.tween_callback(_start_flight.bind(flight_offset.x < 0))
    _trip.tween_method(_fly_arc.bind(_perch, far_side), 0.0, 1.0, flight_time).set_ease(Tween.EASE_IN)
    _trip.tween_callback(hide)
    _trip.tween_interval(RETURN_DELAY)
    _trip.tween_callback(_start_flight.bind(flight_offset.x > 0))
    _trip.tween_method(_fly_arc.bind(far_side, _perch), 0.0, 1.0, flight_time + 0.3).set_ease(Tween.EASE_OUT)
    _trip.tween_callback(_land)


func _start_flight(face_left: bool) -> void:
    _flying = true
    _animation_time = 0.0
    frame = FLIGHT_FRAMES[0]
    flip_h = face_left
    show()


func _fly_arc(progress: float, start: Vector2, finish: Vector2) -> void:
    var point := start.lerp(finish, progress)
    point.y -= sin(progress * PI) * flight_lift
    position = point.round() + Vector2(get_meta(&"pcg_shift",Vector2.ZERO))


func _land() -> void:
    position = _perch + Vector2(get_meta(&"pcg_shift",Vector2.ZERO))
    _flying = false
    _animation_time = idle_phase
    flip_h = flight_offset.x < 0
    frame = IDLE_FRAMES[int(idle_phase / IDLE_FRAME_TIME) % IDLE_FRAMES.size()]
