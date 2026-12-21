extends Node2D
## All decoration is anchored in world space except the distant whale and
## the dust crossing the camera. No new collision surfaces.
const Whale = preload("res://scripts/levels/SkyWhale.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const SUN := Color("#ffdd89")
const FOAM := Color("#95fff1")
const INK := Color("#10172f")
const LEDGES := [Vector3i(40,870,980), Vector3i(88,680,247), Vector3i(590,680,247),
    Vector3i(309,465,433), Vector3i(186,816,76), Vector3i(750,626,76)]
const FLAGS := [Vector3i(110,707,62), Vector3i(267,708,68), Vector3i(784,710,94),
    Vector3i(408,499,86), Vector3i(550,504,65), Vector3i(718,497,69),
    Vector3i(286,908,80), Vector3i(639,908,65), Vector3i(903,908,85)]
var level
var sky := ShaderMaterial.new()
var whale := Whale.new()
var time := 0.0
var tide := 0.0
var ring_age := 20.0
var sea_time := 0.0
var steps: Array[Vector3] = []
var dust := Node2D.new()
var gate := Node2D.new()
var garden := Node2D.new()
var glow := GradientTexture2D.new()

func setup(scene) -> void:
    level = scene
    name = "Tide"
    z_index = -1
    sky.shader = preload("res://scripts/levels/TideSky.gdshader")
    level.backdrop.material = sky
    if level.progress.get(level.BELL_RUNG) == true:
        tide = 1.0
    sky.set_shader_parameter("tide",tide)
    level.get_node("Backdrop").add_child(whale)
    glow.width = 128
    glow.height = 128
    glow.fill = GradientTexture2D.FILL_RADIAL
    glow.fill_from = Vector2(.5,.5)
    glow.fill_to = Vector2(1,.5)
    glow.gradient = Gradient.new()
    glow.gradient.offsets = PackedFloat32Array([0,.24,.62,1])
    glow.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.55),Color(1,1,1,.13),Color(1,1,1,0)])
    for layer in [garden,gate,dust]:
        add_child(layer)
    garden.z_index = 2
    garden.draw.connect(_garden)
    gate.z_index = 2
    gate.draw.connect(_gate)
    dust.z_index = 6
    dust.draw.connect(_dust)
    level.get_node("Architecture").modulate = Color("#c7b2bd")
    level.get_node("Platforms").modulate = Color("#e8afb1")
    level.get_node("ClimbingVines").modulate = Color("#c2ffef")
    level.get_node("SwingRope").modulate = Color.WHITE
    level.bell.self_modulate = Color(1.6,1.48,1.16)
    for lamp in ["WestLamp","EastLamp","GalleryLamp"]:
        var node = level.get_node("Architecture/"+lamp)
        node.self_modulate = Color(1.45,1.48,1.12)
        node.get_node("Halo").scale = Vector2(1.45,1.45)

func ring() -> void:
    ring_age = 0.0

func step(foot: Vector2) -> void:
    if not steps.is_empty() and time-steps.back().z < .09:
        return
    steps.append(Vector3(foot.x,foot.y,time))
    Soundscape.cue("cloud_step",-18,1.0+.12*(steps.size()-1))

func _process(delta: float) -> void:
    time += delta
    while not steps.is_empty() and time-steps.front().z >= .42:
        steps.pop_front()
    ring_age += delta
    if level.progress.get(level.BELL_RUNG) == true and tide < 1:
        tide = minf(1,tide+delta*.68)
        sky.set_shader_parameter("tide",tide)
    sky.set_shader_parameter("phase",time)
    sky.set_shader_parameter("source",get_canvas_transform() * (level.bell.position + Vector2(0,21)))
    var center: Vector2 = level.player.camera.get_screen_center_position()
    if tide > 0:
        # A second strike can replay the chime without teleporting the pod.
        sea_time += delta
    # Fade the distant silhouette into the wave, then let the pod emerge.
    if tide < .33:
        var distant := Vector2(716-fposmod(time*12+410,910),117+sin(time*.67)*7)
        whale.position = (distant+(Vector2(331,792)-center)*.13).round()
        whale.scale = Vector2.ONE*.8
        whale.modulate = Color("#a3819a",.54*(1-smoothstep(.04,.33,tide)))
        whale.swim(time)
    else:
        whale.position = Vector2(690-fposmod(sea_time*22+252,960),91+sin(time*.7)*10).round()
        whale.scale = Vector2.ONE*1.35
        whale.modulate = Color("#b4faff",.93*smoothstep(.33,.72,tide))
        whale.swim(time,level.guide.shoal.count_found())
    # Banner animation uses two-pixel rows. Cache the drawing between poses.
    if floori(time*24) != floori((time-delta)*24):
        queue_redraw()
    gate.queue_redraw()
    dust.queue_redraw()

func _draw() -> void:
    if tide > 0:
        _draw_echoes()
    var center: Vector2 = level.player.camera.get_screen_center_position()
    for flag: Vector3i in FLAGS:
        if absf(flag.x-center.x)<370 and absf(flag.y+flag.z*.5-center.y)<248:
            _banner(flag)
    for link in [Vector3(145,291,709),Vector3(612,810,708),Vector3(327,533,501),Vector3(554,721,501)]:
        var last := Vector2(link.x,link.z)
        var count := roundi((link.y-link.x)/5)
        for i in range(1,count+1):
            var t := i/float(count)
            var p := Vector2(lerpf(link.x,link.y,t),link.z+sin(t*PI)*31).round()
            draw_line(last,p,INK,2)
            draw_rect(Rect2(p-Vector2(1,1),Vector2(3,1)),Color("#c38a57"))
            if i%8 == 4:
                draw_line(p,p+Vector2(0,8),INK)
                Style.gem(self,p+Vector2(0,10),3,INK,1.7)
                Style.gem(self,p+Vector2(0,10),2,SUN,1.7)
            last = p

func _draw_echoes() -> void:
    # Twelve pale fish leave the belfry in pairs. Keep collectible gold fish distinct.
    var fade := smoothstep(0.08, 0.52, tide)
    var origin: Vector2 = level.bell.position + Vector2(0, 22)
    for i in 12:
        var side := -1 if i % 2 == 0 else 1
        var t := fposmod(sea_time * 0.092 + (i >> 1) * 0.163 + side * 0.034, 1.0)
        var x := lerpf(54.0, 382.0, t) * fade
        var y := 24.0 - 109.0 * t + 20.0 * sin(t * TAU + side) + 12 * sin(i * 4 + time)
        var alpha := sin(PI * t) * fade * 0.87
        var tint := Color(FOAM, alpha)
        draw_set_transform((origin + Vector2(side * x, y)).round(), 0, Vector2(side, 1))
        draw_rect(Rect2(-4, -1, 8, 3), tint)
        draw_rect(Rect2(-2, -2, 4, 1), Color(Color.WHITE, alpha))
        draw_rect(Rect2(2, -1, 1, 1), Color(INK, alpha))
        var fin := sin(6.0 * time + i * 3.0)
        for k in 6:
            var tail := roundf(fin * k * 0.42)
            for d in [-1, 1]:
                draw_rect(Rect2(-5-k, tail + d * floorf(k * 0.5), 1, 1), tint)
        for k in 4:
            draw_rect(Rect2(-13 - k * 4, roundf(sin(i + k - time * 4) * 2), 2, 1),
                Color(tint, alpha * (4-k) * 0.16))
    draw_set_transform(Vector2.ZERO)


func _banner(flag: Vector3i) -> void:
    var clock := time*2.4+flag.x
    for y in range(0,flag.z,2):
        var v := y/float(flag.z)
        var sway := sin(clock-v*4)*v*5+v*v*9
        var x := flag.x+roundi(sway)
        var cut := maxi(0,y-flag.z+14)
        var at := Vector2(x-12,flag.y+y)
        var base := Color("#742641").lerp(Color("#d54745"),.48+.35*sin(clock-v*5))
        for side in [-1,1]:
            var a := at + Vector2(12,0)
            draw_rect(Rect2(a+Vector2(side*cut*.5,0),Vector2(side*(12-cut*.5),2)).abs(),INK)
            draw_rect(Rect2(a+Vector2(side*cut*.5,0),Vector2(side*(11-cut*.5),2)).abs(),base.darkened(.25 if side<0 else 0))
            draw_rect(Rect2(a+Vector2(side*9,0),Vector2(1,2)),Color("#e99154"))
            var mark := absi(y-32)
            if mark <= 12:
                draw_rect(Rect2(a+Vector2(side*(6-mark*.5),0),Vector2(2,2)),SUN)
            if mark < 5:
                draw_rect(Rect2(a,Vector2(2,2)),SUN)
        if y in [12,16,flag.z-16]:
            draw_rect(Rect2(at+Vector2(3,0),Vector2(19,1)),SUN)

func _garden() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 713
    for slab: Vector3i in LEDGES:
        var left := Vector2(slab.x,slab.y)
        var width := slab.z
        garden.draw_rect(Rect2(left,Vector2(width,1)),Color("#ffcf82"))
        garden.draw_rect(Rect2(left+Vector2(0,1),Vector2(width,2)),Color("#ff9e5744"))
        for i in range(0,width,6):
            if rng.randf() < .34:
                garden.draw_rect(Rect2(left+Vector2(i,0),Vector2(5,1)),Color("#fff4cf"))
        for side in 2:
            var edge := left+Vector2(width*side,0)
            var sign_x := 1-side*2
            for n in (6 if width < 100 else 15):
                var p := edge+Vector2(sign_x*rng.randi_range(-3,29),rng.randi_range(-3,3))
                var height := rng.randi_range(5,33) if n%4 == 0 else rng.randi_range(3,11)
                for j in range(0,height,2):
                    var a := p+Vector2(roundf(2*sin(j*.3+n)),j)
                    var color := Color("#194456") if j > 4 else Color("#31827b")
                    garden.draw_rect(Rect2(a-Vector2(2,1),Vector2(5,4)),INK)
                    garden.draw_rect(Rect2(a-Vector2(1,1),Vector2(3,3)),color)
                    if j%6 == 0:
                        garden.draw_rect(Rect2(a+Vector2(-2,-1),Vector2(3,1)),Color("#83cb96"))
                if n%3 == 1:
                    garden.draw_rect(Rect2(p-Vector2(0,6),Vector2(1,6)),Color("#367565"))
                    garden.draw_rect(Rect2(p-Vector2(1,8),Vector2(3,4)),Color("#d44c48"))
                    garden.draw_rect(Rect2(p-Vector2(1,8),Vector2(2,2)),SUN)

func _gate() -> void:
    var at: Vector2 = level.bell.position+Vector2(0,18)
    var open := smoothstep(.0,.39,tide)
    var idle := .5+.5*sin(time*2)
    gate.draw_texture_rect(glow,Rect2(at-Vector2(41,41),Vector2(82,82)),false,Color(SUN,.18+idle*.17))
    if open > 0:
        var arch := Vector2(at.x,407)
        var r := 28*open
        gate.draw_circle(arch,r,Color("#0c2639"))
        gate.draw_rect(Rect2(arch-Vector2(r,0),Vector2(r*2,58)),Color("#0c2639"))
        for y in range(-int(r),58):
            var w := sqrt(maxf(0,r*r-mini(0,y)*mini(0,y)))
            var p := arch+Vector2(0,y)
            var surface := sin(time*3+y*.19)+cos(time-y*.44)
            var col := Color("#196485").lerp(FOAM,.39+.1*surface+y*.005)
            gate.draw_rect(Rect2(p-Vector2(w,0),Vector2(w*2,1)),col)
            for d in [-1,1]:
                gate.draw_rect(Rect2(p+Vector2(d*w,0),Vector2(2,1)),SUN)
                gate.draw_rect(Rect2(p+Vector2(d*(w-3),0),Vector2(1,1)),FOAM)
        gate.draw_texture_rect(glow,Rect2(arch-Vector2(73,54),Vector2(146,161)),false,Color(FOAM,.48))
        gate.draw_line(Vector2(547,464),Vector2(625,464),FOAM,2)
    if ring_age < 2.4:
        var a := 1.0-ring_age/2.4
        Style.dial(gate,at,73+39*(1-a),Color(SUN,a*.9),ring_age*.19)
        for i in 12:
            var ray := Vector2.from_angle(i*TAU/12)
            gate.draw_line(at+ray*38,at+ray*(45+ring_age*97),Color(SUN,a*.45),1)

func _dust() -> void:
    for step_at in steps:
        var t := (time-step_at.z)/.42
        var foot := Vector2(step_at.x,step_at.y)
        var radius := 10+42*(1-pow(1-t,3))
        dust.draw_set_transform(foot,0,Vector2(1,.21))
        dust.draw_arc(Vector2.ZERO,radius,0,TAU,40,Color(FOAM,1-t),2)
        dust.draw_arc(Vector2.ZERO,radius*.61,0,TAU,32,Color(SUN,1-t),2)
        dust.draw_set_transform(Vector2.ZERO)
        for i in 12:
            var ray := Vector2.from_angle(i*2.4)
            var pos := foot+ray*Vector2(radius,radius*.23)+Vector2(0,62*t*t-(i%3)*t*22)
            Style.gem(dust,pos.round(),1.5,Color(FOAM if i%3 else SUN,1-t),2)
    var center: Vector2 = level.player.camera.get_screen_center_position()
    var corner := center-Vector2(320,180)
    for i in 59:
        var speed := 9+i%5*5
        var x := fposmod(i*131.7+time*speed-center.x*1.19,660)-10
        var y := fposmod(i*53.8-time*speed*.54+6*sin(i+time)-center.y*1.15,374)-7
        var at := (corner+Vector2(x,y)).round()
        var col := Color(SUN.lerp(FOAM,tide),.45+.36*sin(time*2+i))
        dust.draw_rect(Rect2(at,Vector2(1+i%2,1)),col)
        if i%7 == 0:
            dust.draw_rect(Rect2(at-Vector2(0,1),Vector2(1,3)),col)
            dust.draw_rect(Rect2(at-Vector2(1,0),Vector2(3,1)),col)
    for vine in level.vines:
        for k in 6:
            var t := fposmod(k/6.0+time*.24,1)
            var p: Vector2 = vine.position+Vector2(sin(t*13)*10,vine.height*(1-t))
            Style.gem(dust,p.round(),2,Color(FOAM,sin(t*PI)),1.55)
    if ring_age < 1.1:
        var p: Vector2 = level.bell.position+Vector2(0,22)
        dust.draw_texture_rect(glow,Rect2(p-Vector2(116,116),Vector2(232,232)),false,Color(SUN,.62*pow(1-ring_age/1.1,2)))
