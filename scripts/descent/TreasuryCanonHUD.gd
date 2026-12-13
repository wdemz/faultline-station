extends Control
## Keep the score and the teaching cue above the stage, clear of the moving hands and keys.
const Canon = preload("res://scripts/descent/TreasuryCanon.gd")
const NAME := "卡农舞者 · 弦歌之神的执念"
const INK := Color("#0d1b26")
const BRASS := Color("#b7894d")
const GOLD := Color("#ffd485")
const IVORY := Color("#fff3d6")
const MINT := Color("#aef1d8")

var _room: Node
var _phase := Canon.Phase.INACTIVE
var _hint := ""
var _remaining := Canon.TOTAL_CORE
var _trail := float(Canon.TOTAL_CORE)
var _hold := 0.0


func configure(room: Node) -> void:
    _room = room
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _process(0.0)


func _process(delta: float) -> void:
    var boss: Canon = _room._canon
    if not boss.visible:
        hide()
        return
    var hint: String = _room.canon_hint()
    var remaining := boss.core_remaining()
    if not visible or remaining > _remaining:
        _trail = remaining
        _hold = 0.0
    elif remaining < _remaining:
        _hold = 0.10
    elif _trail == remaining and _phase == boss.phase and _hint == hint:
        return
    show()
    _hold = maxf(0.0, _hold - delta)
    if _hold == 0.0:
        _trail = move_toward(_trail, remaining, delta * maxf(5.0, (_trail - remaining) * 10.0))
    _remaining = remaining
    _phase = boss.phase
    _hint = hint
    queue_redraw()


func _draw() -> void:
    var combat := _phase in [Canon.Phase.INTRO, Canon.Phase.VARIATION, Canon.Phase.YIELDED]
    var center := floorf(size.x * 0.5)
    if combat:
        _draw_health(center)
    if _hint.is_empty():
        return
    var dialogue := _phase == Canon.Phase.DIALOGUE
    var lines := _hint.split("\n", true, 1)
    var y := 68.0 if combat else 40.0
    var font_size := 14 if dialogue else 12
    var text_width := get_theme_default_font().get_string_size(lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
    var half := minf(center - 8.0, maxf(166.0 if dialogue else 76.0, ceilf(text_width / 2.0) + 14.0))
    var card := Rect2(center - half, y, half * 2.0, 49.0 if dialogue else 23.0)
    draw_rect(card, Color(INK, 0.92))
    draw_line(Vector2(card.position.x, card.end.y), card.end, BRASS)
    if dialogue:
        draw_line(card.position, Vector2(card.end.x, card.position.y), BRASS)
    _caption(lines[0], y + (20.0 if dialogue else 16.0), font_size, IVORY)
    if dialogue and lines.size() > 1:
        _caption(lines[1], y + 39.0, 12, MINT)


func _caption(text: String, baseline: float, font_size: int, color: Color) -> void:
    var font := get_theme_default_font()
    var at := Vector2(8, baseline)
    draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16, font_size, 4, INK)
    draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16, font_size, color)


func _draw_health(center: float) -> void:
    _caption(NAME, 48, 13, GOLD)
    var unit := minf(30.0, floorf((size.x - 56.0) / Canon.TOTAL_CORE))
    var width := unit * Canon.TOTAL_CORE
    var bar := Rect2(floorf(center - width * 0.5), 55, width, 5)
    draw_rect(bar.grow(3.0), INK)
    draw_rect(bar.grow(2.0), BRASS, false)
    draw_rect(Rect2(bar.position, Vector2(_trail * unit, 5)), Color("#d47453"))
    draw_rect(Rect2(bar.position, Vector2(_remaining * unit, 5)), GOLD)
    draw_rect(Rect2(bar.position, Vector2(_remaining * unit, 1)), IVORY)
    for i in range(1, Canon.TOTAL_CORE):
        draw_rect(Rect2(bar.position + Vector2(i * unit, 0), Vector2(1, 5)), INK)
    for x in [bar.position.x - 7.0, bar.end.x + 7.0]:
        draw_set_transform(Vector2(x, 57.5), PI / 4.0)
        draw_rect(Rect2(-4, -4, 8, 8), INK)
        draw_rect(Rect2(-3, -3, 6, 6), GOLD)
        draw_rect(Rect2(-2, -2, 4, 4), MINT if _remaining > 0 else INK)
    draw_set_transform(Vector2.ZERO)
