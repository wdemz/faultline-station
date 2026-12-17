extends Node2D
## A small spirit carp swims ahead of the player. The gold flowers are optional.
const MINT := Color("#77fff5")
const GOLD := Color("#ffda79")
const PALETTE := {
    "x": Color("#172841"), "o": Color("#31667c"), "t": Color("#20b5ba"),
    "a": Color("#6ff9ef"), "w": Color("#effff4"), "g": Color("#ffcc66"),
    "l": Color("#8fd250"), "v": Color("#277366"), "r": Color("#d75e3a"),
}
const CARP := [
    "           gg",
    "         gggtx",
    "       xxttaaxxx",
    "     xxwaaawwaatxx",
    "   xxwwwgaawaaaattxx",
    "  xwwxwwggaaaattttoox",
    " xawwxwwwaatttooooxx",
    " xgwwwwwwttaaaxx",
    "  xxaawwwwootttax",
    "    xxxxxxxoottgax",
    "            xxoggx",
]
const PLANT := [
    "          x",
    "       x xgx x",
    "      xgxgwgxgx",
    "      xgwwwwwgx",
    "       xrgggrx",
    "        xrrrx   xx",
    "   xxx   xvx  xxlx",
    "   xllxx xvx xllvx",
    "    xvllxxvxxlvvx",
    "     xxvvxvxvvxx",
    "  xxxx xxxvxxx",
    "  xlllxx xvx xxx",
    "   xvvllxxvxxllx",
    "    xxvvvxvxlvx",
    "      xxxvvvxx",
    "        xxxx",
]
var guide
var fish := Vector2(263, 749)
var direction := 1.0
var clock := 0.0
var flash := 0.0
var origin := Vector2.ZERO
var shine: Color
var trail: Array[Vector2] = []


func _ready() -> void:
    z_index = 6


func burst(at: Vector2, tint: Color) -> void:
    flash = 0.86
    origin = at
    shine = tint


func _physics_process(delta: float) -> void:
    clock += delta
    flash = maxf(0.0, flash - delta)
    if guide.target != Vector2.ZERO:
        var offset: Vector2 = guide.target - fish
        if absf(offset.x) > 6:
            direction = -signf(offset.x)
        fish = fish.move_toward(guide.target, minf(405, 40 + offset.length() * 4) * delta)
    trail.push_front(fish + Vector2(0, sin(clock * 3.7) * 4))
    if trail.size() > 26:
        trail.pop_back()
    queue_redraw()


func _pixels(rows: Array) -> void:
    for y in rows.size():
        for x in rows[y].length():
            var code: String = rows[y][x]
            if code != " ":
                draw_rect(Rect2(x, y, 1, 1), PALETTE[code])


func _spark(at: Vector2, color: Color, size: int) -> void:
    draw_line(at + Vector2.UP*size, at + Vector2.DOWN*size, color)
    draw_line(at + Vector2.LEFT*size, at + Vector2.RIGHT*size, color)


func _halo(at: Vector2, tint: Color) -> void:
    for radius in [26,19,13,9]:
        draw_circle(at, radius, Color(tint, 0.09))


func _leap_trail() -> void:
    # Trace foot positions from the west ledge using the player's launch speed.
    var tuning: Dictionary = guide.player.tuning
    var origin_px := Vector2(325, 680)
    var duration: float = (guide.level.rope.position.x - origin_px.x) / tuning.speed
    var pulse := fposmod(clock * 0.94, 1.0)
    for i in range(1, 13):
        var t := duration * i / 13.0
        var y := t * (float(tuning.jump_force) + 0.5 * float(tuning.gravity) * t)
        var dot := (origin_px + Vector2(t * tuning.speed, y)).round()
        var glint := 1.0 - smoothstep(0.0, 0.22, absf(pulse - i / 13.0))
        draw_rect(Rect2(dot - Vector2(2, 2), Vector2(4, 4)), Color(PALETTE.x, 0.6))
        draw_rect(Rect2(dot - Vector2.ONE, Vector2(2, 2)), MINT.lerp(Color.WHITE, glint))
        if glint > 0.5:
            _spark(dot, Color(MINT, glint), 3)


func _draw() -> void:
    if guide.level.section == "sky_belfry" and guide.show_leap:
        _leap_trail()
    for i in guide.shelves.size():
        var at: Vector2 = guide.shelves[i]
        if guide.level.progress.get(guide.HERBS[i]) == true:
            continue
        _halo(at - Vector2(0,23), GOLD)
        draw_set_transform(at - Vector2(18,32), 0, Vector2(2,2))
        _pixels(PLANT)
        draw_set_transform(Vector2.ZERO)
        for k in 4:
            var t := fposmod(clock * 0.45 + k * 0.25, 1.0)
            _spark((at + Vector2(sin(clock + k*4) * 19, -45 * t - 7)).round(), Color(GOLD,1-t),2)
    if flash > 0:
        var t := 1.0 - flash / 0.86
        for radius in [80,126]:
            draw_arc(origin, radius * (2*t-t*t), 0, TAU, 72, Color(shine, (1-t)*0.8), 1.5, true)
        for i in 16:
            var at := origin + Vector2.from_angle(i*TAU/16) * t * (72 + i%3 * 39)
            _spark(at.round(), Color(shine,1-t), 3)
    if trail.is_empty() or guide.player.health <= 0:
        return
    for i in range(2, trail.size(), 3):
        var p := trail[i] + Vector2(i * direction, sin(clock*5 + i) * i * 0.42)
        draw_circle(p.round(), 1.3, Color(MINT, 1.0 - i/27.0))
    _halo(trail[0], MINT)
    draw_set_transform(trail[0].round(), 0, Vector2(direction, 1))
    for i in 13:
        var y := roundf(sin(clock * 7 - i * 0.28) * i * 0.41)
        var width := maxf(1.0, (i - 4) * 0.64)
        for side in [-1,1]:
            draw_rect(Rect2(7+i, y+side*width-1, 1, 3), PALETTE["o"])
            draw_rect(Rect2(7+i, y+side*width-1, 1, 2), GOLD if i > 10 else MINT)
    draw_set_transform(trail[0].round() - Vector2(11 * direction,6), 0, Vector2(direction,1))
    _pixels(CARP)
    draw_set_transform(Vector2.ZERO)
    if guide.level.section == "sky_belfry" and guide.level.progress.get(guide.level.BELL_RUNG) == true:
        var gate := Vector2(586, 465)
        for i in 16:
            var t := fposmod(clock * 0.48 + i/16.0, 1.0)
            var p := gate + Vector2(sin(i * 24 + clock) * 32, -94 * t)
            _spark(p.round(),Color(GOLD, 1.0-t),2)
