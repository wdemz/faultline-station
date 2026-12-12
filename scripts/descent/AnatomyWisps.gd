extends Node2D
## A pixel flame anchored to a spectator's visible eye socket.

@export var glow: Texture2D

var _time := 0.0


func _ready() -> void:
    _time = global_position.x * 0.07


func _process(delta: float) -> void:
    _time += delta
    queue_redraw()


func _draw() -> void:
    var pulse := 0.5 + 0.5 * sin(_time * 8.0)
    var lean := roundf(sin(_time * 6.5))
    var tip_y := -3.0 - roundf(pulse)
    if glow:
        draw_texture_rect(glow, Rect2(-6, -8, 13, 13), false,
            Color(0.29, 0.77, 0.43, 0.18 + 0.12 * pulse))

    draw_rect(Rect2(-1, -1, 3, 2), Color("#347953"))
    draw_rect(Rect2(lean, tip_y, 1, 1), Color(0.36, 0.85, 0.49, 0.65 + 0.35 * pulse))
    draw_rect(Rect2(minf(lean, 0.0), tip_y + 1, 2, 1), Color("#65cb7c"))
    draw_rect(Rect2(0, -2, 2, 2), Color("#79de89"))
    draw_rect(Rect2(0, -1, 1, 2), Color("#d4ffad"))
