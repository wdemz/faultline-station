extends RefCounted
## Material ramp 1–3, glass highlight *, brass b/g, deep recess -. Outline follows the silhouette.
const SHAPES := {
    "satchel": [
        ".....ggggg.....",
        "....gb---bg....",
        "....b.....b....",
        "..33333333332..",
        ".3322222222221.",
        ".3222222222221.",
        ".3222222222221.",
        ".131222g222121.",
        "12-111g*g111-21",
        "12-222bgb222-21",
        "12-222222222-21",
        "11-233333332-11",
        ".1-222222221-1.",
        "..11111111111..",
        "...bb.....bb..."],
    "herb": [
        "..........33...",
        "........3323...",
        ".......33221...",
        "..33...3221....",
        "..323..221...33",
        "..3221.21..3322",
        "...221.1..32221",
        "....2112.22211.",
        "33....12.211...",
        ".3322.121...33.",
        "..22211..3322..",
        "....11gg2211...",
        ".....gbb.......",
        "....21.1.......",
        "...31.........."],
    "ore": [
        "......3333.....",
        "....33**322....",
        "...3**332221...",
        "..3332221221...",
        "..32222111221..",
        ".32.22111-1111.",
        ".233211--333211",
        "33*32--33*32211",
        "332221332222111",
        "22221122221111-",
        ".1111-11111---.",
        "...---------..."],
    "wood": [
        ".........gggg..",
        ".......gg3322b.",
        ".....gg3321122b",
        "...gg332211112b",
        "..g33321112211b",
        ".gggg21122211b.",
        "g3333g12111bb..",
        "g3bb33g11bb1...",
        "g3b2b3g1b121...",
        "b33bb3b1211....",
        ".b333b111......",
        "..bbb11........"],
    "tonic": [
        ".....ggggg.....",
        ".....gbbbb.....",
        "....3****32....",
        ".....*1-13.....",
        ".....gggbb.....",
        "....31--.3b....",
        "...*1----13b...",
        "..*3--113333b..",
        "..*13**332221..",
        "..*3222222211..",
        "..33222222113..",
        "..31222221113..",
        "...311111113...",
        "....3333322....",
        "..............."],
    "mage_mark": [
        ".......g.......",
        "......g*g......",
        ".....gg3gb.....",
        "....g1-3-1b....",
        "...g12-*-21b...",
        "..g1223*3221b..",
        ".gb--3***3--bb.",
        "gg33*******33gb",
        ".gb--3***3--bb.",
        "..b1223*3221b..",
        "...b12-*-21b...",
        "....b1-3-1b....",
        ".....bg3gb.....",
        "......bgb......",
        ".......b......."],
    "ranger_mark": [
        ".............gg",
        "........ggggggb",
        "......gg3322gb.",
        ".....g33222g1b.",
        "....g33221g21b.",
        "...g33221g221b.",
        "..g33221g2211b.",
        "..g3221g2211b..",
        "..g221g2111b...",
        "..g11g11bbb....",
        "...ggbbb..b....",
        ".g.g....bb.....",
        ".gg...bb.......",
        "ggbbbb.........",
        "g.............."]
}

static func icon(c: CanvasItem, center: Vector2, id: String, icons: Dictionary, pixel := 1) -> void:
    var spec: Dictionary = icons.get(id, {})
    var shape: String = spec.get("shape", id)
    var rows: Array = SHAPES[shape] if SHAPES.has(shape) else _seal(id, int(spec.get("seed", 0)))
    var base := Color.from_string(spec.get("tint", "#7aa6ae"), Color("#7aa6ae"))
    var colors := {"1":base.darkened(.40), "2":base, "3":base.lightened(.43),
        "*":Color("#f2fff5"), "b":Color("#99663f"), "g":Color("#efc581"), "-":Color("#203147")}
    var origin := (center - Vector2(7, rows.size() / 2)*pixel).round()
    for y in rows.size():
        for x in rows[y].length():
            var mark: String = rows[y][x]
            if mark != ".":
                var at := origin + Vector2(x,y)*pixel
                c.draw_rect(Rect2(at,Vector2.ONE*pixel),colors[mark])
                for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
                    var nx: int = x + d.x
                    var ny: int = y + d.y
                    if ny < 0 or ny >= rows.size() or nx < 0 or nx >= rows[ny].length() or rows[ny][nx] == ".":
                        c.draw_rect(Rect2(at+d*pixel,Vector2.ONE*pixel),Color("#070e19"))

## New IDs receive a stable, symmetric cut-gem motif without using the gameplay RNG.
static func _seal(id: String, seed_value: int) -> Array:
    var rng := RandomNumberGenerator.new()
    rng.seed = id.hash() + seed_value
    var rows := []
    for y in 15:
        var row := ""
        var edge := maxi(1, absi(y-7)-2)
        for x in 8:
            if x < edge: row += "."
            elif x == edge: row += "g" if y < 8 else "b"
            elif x == 7: row += "*" if y in [5,6,7] else "3"
            else: row += "11223"[rng.randi_range(0,4)]
        rows.append(row + row.left(7).reverse())
    return rows
