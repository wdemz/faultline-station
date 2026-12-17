extends Node2D
## The near edge of the walkable plane. Small cutouts scroll faster than the
## masonry and stay beneath the boots even when the camera zooms out.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const INK := Color("#080c1d")
const GOLD := Color("#ffd682")
const BANKS := {
    "01":[12,68,223,444,571,633],
    "heaven":[665,779,1015,1138,1292,1545,1716,1928,2177,3463,3707,3916,4224,4461],
    "mortal":[8,93,178,431,538,641,755,977,1097],
    "clinic":[20,165,469,610],
    "abyss":[124,384,619,778,993,1104,1690,1848,2022,2205,2302,2655,2790,3050,3301,3646,3963],
}
const FLAGS := {
    "01":[[47,104],[588,128]],
    "heaven":[[718,145],[1108,151],[1293,132],[1523,132],[1711,168],[2070,126]],
    "abyss":[[78,159],[560,133],[675,135],[1135,155],[1681,155],[2240,148],[2752,148],[3240,153]],
}
var host
var realm: String
var section: String
var time := 0.0
var eye := Vector2.ZERO
var deep := false
var leaf: Color
var rim: Color
var bloom: Color

func setup(owner_light) -> void:
    host = owner_light
    section = host.section
    realm = host.level.data.realm
    deep = realm=="abyss"
    leaf = Color("#23355a") if deep else Color("#135362")
    rim = Color("#975070") if deep else Color("#43ad9c")
    bloom = Color("#ff634a") if deep else Color("#ffb35c")
    if realm=="heaven": bloom=Color("#ff7c89")
    if realm=="mortal": leaf=Color("#193540")

func _draw() -> void:
    if host.level._treasury_view: return
    time = host.time
    eye = host.eye
    var base := 352 if deep else 0
    if deep and eye.y<350: return
    for item in FLAGS.get(section,[]):
        if absf(item[0]-eye.x)<533:
            _banner(item[0],base,item[1])
    var y := base+(359 if section=="01" else 350)
    for x in BANKS.get(section,[]):
        var shift: float = (x-eye.x)*.19
        if absf(x+shift-eye.x)>552: continue
        if section=="mortal" and host.actor.position.x>Layout.THEATRE_THRESHOLD_X: continue
        _clump(Vector2(roundf(x+shift),y),x)
    if deep:
        for origin in [-Layout.ABYSS_LOOP_PASSAGE_WIDTH,Layout.ABYSS_ROOM_END]:
            for x in [122,274,570,741]:
                var dx: float = origin+x-eye.x
                if absf(dx)<370: _clump(Vector2(roundf(eye.x+dx*1.19),y),x)

func _banner(x: int, y: int, height: int) -> void:
    var wind: float = sin(time*1.8+x)*.7+host.pulse*1.7
    var velvet := Color("#470f29") if deep else Color("#063143")
    var bright := Color("#dc374a") if deep else Color("#109492")
    var hem := 15 if deep else 13
    var top := -184 if section=="heaven" else 0
    var emblem := Vector2.ZERO
    var thread := Color("#d48b45")
    for j in range(top,height,2):
        var t := maxf(0,j/float(height))
        var phase := time*2.4+x+j*.048
        var offset := roundf((sin(phase)*5+wind*7)*t*t)
        var at := Vector2(x+offset,y+j)
        var start := maxi(0,roundi((j-height+21)*hem/21.))
        var crease := roundi(3+sin(phase)*2)
        for side in [-1,1]:
            var width := hem-start
            var shade := .47+.21*sin(phase+side)
            draw_rect(Rect2(at+Vector2(side*start,0),Vector2(side*width,2)).abs(),INK)
            if width<=1: continue
            draw_rect(Rect2(at+Vector2(side*start,0),Vector2(side*(width-1),2)).abs(),velvet.lerp(bright,shade))
            if width>6:
                draw_rect(Rect2(at+Vector2(side*start,0),Vector2(side*min(crease,width-6),2)).abs(),velvet.lerp(bright,shade*.37))
                draw_rect(Rect2(at+Vector2(side*(hem-6),0),Vector2(side*2,2)).abs(),velvet)
                if (height-j)%10<3:
                    draw_rect(Rect2(at+Vector2(side*(hem-5),0),Vector2(1,2)),thread)
            draw_rect(Rect2(at+Vector2(side*(hem-2),0),Vector2(1,2)),thread.lerp(GOLD,shade))
            if j>height-26:
                draw_rect(Rect2(at+Vector2(side*(start+2),0),Vector2(2,2)),thread)
        if abs(j-height+56)<=1: emblem = at
    # Thorned crescent embroidered in the same metal as the lamp frames.
    draw_set_transform(emblem)
    for side in [-1,1]:
        for i in 3:
            var p := Vector2(side*(8-i),-5+4*i)
            draw_line(p,p+Vector2(-5*side,8),thread,2)
            draw_line(p,p+Vector2(-4*side,6),GOLD)
        draw_line(Vector2(0,9*side),Vector2(0,21*side),thread)
        draw_rect(Rect2(-1,side*16,3,3),GOLD)
        draw_rect(Rect2(-1,side*25,2,2),thread)
    draw_circle(Vector2.ZERO,5,INK)
    draw_arc(Vector2.ZERO,4,0,TAU,18,thread)
    draw_circle(Vector2.ZERO,3,GOLD)
    draw_circle(Vector2(0,-2),2,velvet)
    draw_set_transform(Vector2.ZERO)

func _clump(at: Vector2, seed_value: int) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    draw_set_transform(at)
    var wind: float = sin(time*1.43+seed_value)*2
    var disturbance: float = 1.-smoothstep(0,120,absf(host.actor.position.x-at.x))
    wind += disturbance*(clampf(host.actor.velocity.x*.021,-5.,5.) + host.pulse*8)
    # Irregular lip hides the bases even at the widest camera zoom.
    for x in range(-52,52,7):
        var y := roundi(absf(x)*.26)+rng.randi_range(-4,3)
        draw_rect(Rect2(x,y,8,125),INK)
        draw_rect(Rect2(x,y,7,2),leaf.darkened(.41))
    for i in 19:
        var origin := Vector2(rng.randi_range(-43,43),rng.randi_range(4,11))
        var length := rng.randi_range(24,52) if i<10 else rng.randi_range(16,29)
        var reach := rng.randi_range(-36,36)
        var w := rng.randf_range(4,9)
        var tint := leaf.darkened(rng.randf_range(.02,.37) if i<10 else .53)
        var tip := origin+Vector2(reach+wind,-length)
        var mid := (origin.lerp(tip,.57)+Vector2(-reach*.31,-6)).round()
        var high := mid-Vector2(w,0)
        var low := mid+Vector2(w,3)
        var bend := (mid.lerp(tip,.65)+Vector2(-reach*.1,0)).round()
        draw_colored_polygon(PackedVector2Array([origin,high,low]),tint)
        draw_colored_polygon(PackedVector2Array([high,low,tip]),tint)
        draw_colored_polygon(PackedVector2Array([origin,mid,low]),tint.darkened(.49))
        draw_colored_polygon(PackedVector2Array([mid,tip,low]),tint.darkened(.49))
        draw_line(high,high.lerp(tip,.77),Color(rim,.46))
        draw_line(mid,bend,Color(rim,.23))
        if i%4==0 and i<10:
            var stem := (origin+Vector2(reach*.5+wind,-rng.randi_range(41,54))).round()
            draw_line(origin,stem,leaf)
            _flower(stem,i+seed_value)
    draw_set_transform(Vector2.ZERO)

func _flower(at: Vector2, phase: int) -> void:
    for i in 5:
        var petal := (at+Vector2.from_angle(i*TAU/5+phase)*3).round()
        draw_rect(Rect2(petal-Vector2(2,2),Vector2(5,5)),INK)
        draw_rect(Rect2(petal-Vector2(1,1),Vector2(3,3)),bloom.darkened(i*.12))
        draw_rect(Rect2(petal-Vector2(1,1),Vector2(2,1)),GOLD)
    draw_rect(Rect2(at-Vector2(1,1),Vector2(3,3)),GOLD)
    var t := fposmod(time*.38+phase*.314,1.)
    var spark := at+Vector2(sin(time*2+phase)*12,-36*t)
    draw_rect(Rect2(spark.round(),Vector2(2,2)),Color(GOLD,sin(t*PI)))
