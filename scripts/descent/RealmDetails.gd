extends Node2D
## A shared set of brass lights, surface responses and layered planting.
## The actor, gameplay prompts and combat telegraphs all draw above this pass.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Lamp = preload("res://scripts/descent/HangingLamp.gd")
const Border = preload("res://scripts/descent/RealmBorder.gd")
const SKY := Color("#5bffe4")
const HONEY := Color("#ff9e3d")
const FIRE := Color("#ff624c")
const GOLD := Color("#ffe499")
const INK := Color("#0c1024")
const RAIN_SHEEN := 0.22
var lights
var level
var actor
var lens: ShaderMaterial
var section: String
var lamps: Array[Lamp] = []
var bells: Array[Lamp] = []
var loop_lamps: Dictionary[Lamp, Lamp] = {}
var border := Border.new()
var last_foot := Vector2.ZERO
var stride := 0.0
var wakes: Array[Dictionary] = []
var time := 0.0
var eye := Vector2.ZERO
var tint: Color
var pulse := 0.0
var burst_origin := Vector2.ZERO
var last_echo := 0
var script_ready := false

func setup(parent) -> void:
    lights = parent
    level = lights.level
    actor = level.player
    lens = lights.lens
    section = level.section
    name = "RealmDetails"
    texture_filter = TEXTURE_FILTER_NEAREST
    lens.set_shader_parameter("water",section=="01")
    if section == "mortal":
        lens.set_shader_parameter("wet_paving", RAIN_SHEEN)
        lens.set_shader_parameter("shelter_edge", Vector2(
            Layout.THEATRE_PORCH_DRY_X,
            Layout.THEATRE_PORCH_DRY_X + Layout.THEATRE_PORCH_DRY_BLEND))
    tint = {"heaven":SKY,"abyss":FIRE}.get(level.data.realm,HONEY)
    # Anchor positions are in the same coordinates as the painted arches.
    match section:
        "S3","return":
            _hang(264,123,tint)
            _hang(425,62,tint)
        "01":
            _hang(82,113,HONEY)
            _hang(547,91,HONEY)
        "heaven":
            for x in [780,1052,1188,1628,1792,2115]:
                _hang(x,107 if x in [1188,1628] else 77,HONEY if x<1100 else SKY)
        "mortal":
            for x in [156,305,470]:
                var y := _wire_y(x)
                _hang(x,y+43,HONEY,43)
            _hang(693,93,HONEY)
            _hang(1196,114,HONEY)
            _hang(1608,114,HONEY)
        "06_07":
            for x in [85,358,727,1057]: _hang(x,111,HONEY,48)
        "workshop":
            _hang(498,75,HONEY)
            _hang(775,87,SKY)
        "clinic":
            _hang(72,99,SKY)
            _hang(222,99,SKY)
        "S1","S2":
            # One wind chime outside each hairpin, tuned down the stair.
            var start := float(Layout.SHAFT_ENTRY.position.y)
            var fall := Layout.SHAFT_FLOOR.position.y-start
            for i in range(1,Layout.SHAFT_TURNS*2):
                var y := start+fall*i/(Layout.SHAFT_TURNS*2.)-54
                var hue := SKY.lerp(HONEY,i/5.) if section=="S1" else SKY.lerp(FIRE,i/5.)
                _hang(535 if i%2 else 105,y,hue,83)
                var bell := lamps.back() as Lamp
                bell.chime = true
                bells.append(bell)
            _hang(105,137,SKY,93)
            if section=="S2": _hang(103,602,HONEY,108)
        "S4":
            _hang(113,533,SKY,106)
            _hang(529,492,HONEY,104)
        "abyss":
            for x in [151,496,802,924,1276,1540,1796,2115,2317,2675,2950,3149,3504,3891]:
                _hang(x,Layout.CELLAR_TOP+102+(x%41),SKY)
            for offset in [261, 574]:
                var left := _hang(-Layout.ABYSS_LOOP_PASSAGE_WIDTH + offset, 440, SKY)
                var right := _hang(Layout.ABYSS_ROOM_END + offset, 440, SKY)
                right.phase_origin = left.phase_origin
                loop_lamps[left] = right
                loop_lamps[right] = left
            _hang(3370,98,HONEY)
            _hang(3807,98,HONEY)
    add_child(border)
    border.setup(self)
    actor.floor_impact.connect(_land)
    actor.attack_hit_frame.connect(_gust)

func _wire_y(x: int) -> float:
    return roundf(9+45*sin((x-119)*PI/407.0))

func _hang(x: int, y: float, color: Color, chain := 0.0) -> Lamp:
    var lamp := Lamp.new()
    add_child(lamp)
    var drop := chain
    if drop == 0:
        drop = y+4
        if section=="heaven" and x in [1188,1628]:
            drop -= Layout.CHURCH_OVERVIEW_TOP
        if section=="abyss" and y>Layout.CELLAR_TOP:
            drop -= Layout.CELLAR_TOP
    lamp.setup(Vector2(x,y),drop,color,lights.glow)
    lamps.append(lamp)
    return lamp


func _excite_lamp(lamp: Lamp, force: float) -> void:
    lamp.excite(force)
    if loop_lamps.has(lamp):
        loop_lamps[lamp].excite(force)

func _gust(bounds: Rect2) -> void:
    if level.transferring: return
    for lamp in lamps:
        if lamp.visible and bounds.grow(89).has_point(lamp.reference):
            _excite_lamp(lamp, actor.facing * 0.96)
            if lamp.chime and bounds.grow(32).has_point(lamp.reference):
                _ring(lamp,true)

func _ring(bell: Lamp, struck: bool) -> void:
    if time-bell.rang<.47: return
    bell.rang = time
    var note: int = [12,9,7,4,0][bells.find(bell)]
    var root := .87 if section=="S1" else .58
    Soundscape.cue("cloud_step",-14 if struck else -20,root*pow(2.,note/12.)*(1.5 if struck else 1.))
    lights.vista.ring(bell.reference)
    bell.excite(signf(bell.reference.x-320.)*(1.24 if struck else .61))

func _land(_surface: Object, speed: float) -> void:
    if speed > 130 and script_ready and _active():
        _wake(_foot(),clampf(speed/380,.64,1.46))

func _foot() -> Vector2:
    return actor.position+Vector2(0,actor.body_half_height())

func _active() -> bool:
    return not level._treasury_view and not level.transferring and actor.health>0 and not level.finished

func _wet(at: Vector2) -> bool:
    var dry_edge := Layout.THEATRE_PORCH_DRY_X + Layout.THEATRE_PORCH_DRY_BLEND * 0.5
    return section == "01" or (section == "mortal" and at.x < dry_edge)

func _wake(p: Vector2, weight: float) -> void:
    if not wakes.is_empty() and time-wakes.back().birth<.07: return
    var damp := _wet(p)
    var color := SKY if damp else tint
    if section=="heaven": color = GOLD
    if section=="mortal" and not damp: color = Color("#ff6786")
    wakes.append({"at":p.round(),"birth":time,"weight":weight,"color":color,
        "wet":damp,"side":signf(actor.velocity.x)})
    for lamp in lamps:
        var dist := p.distance_to(lamp.reference)
        if lamp.visible and dist<227:
            _excite_lamp(lamp, signf(lamp.reference.x - p.x) * weight * 0.72 * (1.0 - dist / 227.0))

func advance(delta: float) -> void:
    time = lights.clock
    eye = lights.focus
    var canvas := get_canvas_transform().affine_inverse()
    var plane := float(Layout.HEAVEN_HALL_FLOOR if section=="01" else Layout.FLOOR)
    if section=="abyss" and eye.y>350: plane = Layout.CELLAR_FLOOR
    lens.set_shader_parameter("view_floor",Vector4(canvas.origin.x,canvas.origin.y,canvas.x.x,plane))
    lens.set_shader_parameter("clock",time)
    var foot := _foot()
    if not script_ready:
        script_ready = true
        last_echo = lights.echo_count
        last_foot = foot
    pulse = maxf(0,pulse-delta)
    if lights.echo_count>last_echo:
        burst_origin = foot
        pulse = 1.
        for lamp in lamps:
            if lamp.visible: _excite_lamp(lamp, 0.95 * signf(lamp.reference.x - foot.x))
    last_echo = lights.echo_count
    var half_view := get_viewport_rect().size*.5*canvas.x.x
    modulate.a = 1.-.34*lights.combat
    for lamp in lamps:
        var d := (lamp.reference-eye).abs()
        lamp.visible = d.x<half_view.x+100 and d.y<half_view.y+124 and not level._treasury_view
        if section == "mortal":
            var lamp_outside := lamp.reference.x < Layout.THEATRE_THRESHOLD_X
            var actor_outside := foot.x < Layout.THEATRE_THRESHOLD_X
            lamp.visible = lamp.visible and lamp_outside == actor_outside
        if lamp.chime:
            var distance := lamp.reference.distance_to(foot-Vector2(0,54))
            if distance>85.: lamp.armed = true
            if distance<64. and lamp.armed and _active():
                lamp.armed = false
                _ring(lamp,false)
        # Advance both copies during the wrap so a lit or swinging lantern
        # is already in the same state when its other copy comes into view.
        if lamp.visible or loop_lamps.has(lamp):
            lamp.step(delta, time)
    var travel := foot.distance_to(last_foot)
    if _active() and travel<32. and actor.is_grounded():
        stride += travel
        if stride>=42:
            stride = fmod(stride,42)
            _wake(foot,.46)
    else:
        stride = 0
    last_foot = foot
    while not wakes.is_empty() and time-wakes.front().birth>=.67:
        wakes.pop_front()
    if floori(time*30)!=floori((time-delta)*30):
        queue_redraw()
        border.queue_redraw()

func _draw() -> void:
    if not script_ready or level._treasury_view: return
    if section=="mortal" and actor.position.x<Layout.THEATRE_THRESHOLD_X:
        _harbor()
    elif section=="heaven":
        _chapel()
    elif section=="abyss":
        _crypt()
    elif section=="06_07":
        _backstage()
    elif section=="workshop":
        _clock()
    if section in ["06_07","mortal"] and (section=="06_07" or actor.position.x>Layout.THEATRE_THRESHOLD_X):
        _petals()
    for w in wakes: _draw_wake(w)
    if pulse>0: _awaken()

func _draw_wake(w: Dictionary) -> void:
    var t: float = (time-w.birth)/.67
    var col: Color = w.color
    var at: Vector2 = w.at
    var weight: float = w.weight
    if w.wet:
        draw_set_transform(at,0,Vector2(1,.24))
        for i in 2:
            var r := (7+(1-pow(1-t,2))*weight*54)*(1.-i*.39)
            draw_arc(Vector2.ZERO,r,.15,2.85,26,Color(col,.84*(1-t)),2)
            draw_arc(Vector2.ZERO,r,3.32,5.9,26,Color(Color.WHITE,.66*(1-t)),2)
        draw_set_transform(Vector2.ZERO)
    for i in roundi(15*weight):
        var a := sin(4.34*i+at.x)
        var v := fposmod(i*.618+.23,1.)
        var life := t*(1.1+v*.86)
        if life>1: continue
        var height := (10+v*31)*weight*4*life*(1-life)
        var x: float = (a*51-w.side*14)*weight*life
        var p := (at+Vector2(x,-height)).round()
        var dust := Color(col,1-life)
        draw_rect(Rect2(p,Vector2(2,2)),dust)
        draw_rect(Rect2(p+Vector2(0,-1),Vector2(1,1)),Color(Color.WHITE,1-life))
        if w.wet and life<.45:
            draw_line(p,p+Vector2(-a*2,5*weight),Color(col,.62*(1-life)))

func _awaken() -> void:
    for i in 26:
        var t := 1.-pulse
        var side := -1 if i%2==0 else 1
        var p := burst_origin + Vector2(side*t*(240+8*i),-22-t*(67+7*i)+sin(i+t*6)*t*24)
        var col := Color(GOLD if i%3==0 else SKY,pulse)
        draw_line(p,p+Vector2(-side*11,5),Color(col,pulse*.4),1)
        draw_rect(Rect2(p.round()-Vector2(1,2),Vector2(2,5)),col)
        draw_rect(Rect2(p.round()-Vector2(2,0),Vector2(5,1)),col)

func _harbor() -> void:
    if eye.x > 930: return
    # Bowed copper wire along the existing upper edge of both houses.
    var previous := Vector2(119,9)
    for x in range(120,527,5):
        var p := Vector2(x,_wire_y(x))
        draw_line(previous,p,INK,2)
        if x%20==0:
            draw_rect(Rect2(p,Vector2(2,3)),GOLD)
        previous = p
    # A ferry travels behind the quayside stalls, fading in and out under the awnings.
    var u := fposmod(time*.042+.61,1.)
    var x := lerpf(454,252,u)
    var boat := Vector2(x,218+sin(time*1.8)).round()
    var fade := smoothstep(0,.13,u)*(1-smoothstep(.86,1,u))
    draw_set_transform(boat)
    var plank := Color("#552b36",fade)
    var dark := Color(INK,fade)
    for j in 6:
        var size := 28-j*2
        draw_rect(Rect2(-size,j,size*2,1),dark)
        if j==1: draw_rect(Rect2(-26,j,52,1),Color("#ce6934",fade))
    draw_rect(Rect2(-9,-13,28,13),plank)
    for i in 4:
        draw_rect(Rect2(-7+i*6,-10,4,8),Color(HONEY,fade))
        draw_rect(Rect2(-6+i*6,-10,2,6),Color(GOLD,fade))
    for i in 5:
        draw_rect(Rect2(-13+i,-12-i,36-2*i,1),dark)
    draw_rect(Rect2(-13,-13,36,1),Color("#337483",fade))
    draw_rect(Rect2(-20,-8,4,9),dark)
    draw_rect(Rect2(-20,-12,4,4),dark)
    draw_rect(Rect2(-22,-12,8,1),Color(HONEY,fade))
    draw_line(Vector2(-17,-7),Vector2(-29+5*sin(time*2),5),dark,1)
    for i in 8:
        var at := Vector2(roundf(sin(i+time*3)*4),6+i)
        draw_rect(Rect2(at,Vector2(3+i%5,1)),Color(HONEY,fade*.85*(1-i*.12)))
    draw_set_transform(Vector2.ZERO)
    _glow(boat+Vector2(4,-7),Vector2(33,27),HONEY,.34*fade)
    for edge: Vector2 in [Vector2(160,177),Vector2(230,190),Vector2(474,201),Vector2(548,184)]:
        var t := fposmod(time*1.2+edge.x*.071,1.)
        var drop := (edge+Vector2(1,(278-edge.y)*t*t)).round()
        draw_rect(Rect2(drop,Vector2(1,5)),Color("#97ecff98"))
        if t<.3:
            var radius := 2+t*24
            draw_arc(Vector2(edge.x,279),radius,0,PI,16,Color(SKY,.48-t),1)

func _glow(p: Vector2, r: Vector2, c: Color, amount: float) -> void:
    draw_texture_rect(lights.glow,Rect2(p-r,r*2),false,Color(c,amount))

func _chapel() -> void:
    if eye.x>Layout.TREASURY_DOOR_X:
        # Lights above the three beds wake as the player passes.
        for x in [119,322,524]:
            var p := Vector2(Layout.INFIRMARY_START+x,95)
            var near := 1.-smoothstep(14,175,absf(actor.position.x-p.x))
            var awake: bool = "04" in level.journey.book.records
            var power := .21+near*.64 if not awake else .82
            var light := GOLD if awake else SKY
            draw_rect(Rect2(p-Vector2(3,5),Vector2(6,10)),Color(light,power))
            _glow(p,Vector2(59,75),light,power*.72)
            _glow(p+Vector2(0,143),Vector2(91,38),light,power*.43)
            for j in 8:
                var age := fposmod(time*.28+j*.13,1)
                var q := p+Vector2(28*sin(time*1.8+j)*age,15+113*age)
                draw_rect(Rect2(q.round(),Vector2(1,2)),Color(light,power*sin(age*PI)))
        return
    for x in [874,1132,1856,2089]:
        var at := Vector2(x,157)
        _glow(at,Vector2(40,53),HONEY,.42+.06*sin(time*5+x))
    # Coloured panes projected onto the centre aisle in perspective.
    if absf(eye.x-1408)>650: return
    draw_set_transform(Vector2(1408,276),0,Vector2(1,.22))
    var colors := [Color("#ff6b68"),GOLD,SKY,Color("#b097ff")]
    for i in 12:
        var a := i*TAU/12+sin(time*.38)*.053
        var ray := Vector2.from_angle(a)
        var side := ray.orthogonal()
        var tint: Color = colors[i%4]
        var pts := PackedVector2Array([ray*15,ray*60+side*14,ray*93+side*8,
            ray*107,ray*93-side*8,ray*60-side*14])
        draw_colored_polygon(pts,Color(tint,.24+.05*sin(i+time)))
        draw_polyline(pts,Color(GOLD,.58),1.8)
    for r in [12,111,118]:
        draw_arc(Vector2.ZERO,r,0,TAU,96,Color(GOLD,.72),2)
    draw_set_transform(Vector2.ZERO)

func _crypt() -> void:
    if eye.y<350:
        _glow(Vector2(3620,158),Vector2(49,31),SKY,.31+.1*sin(time*2))
        return
    for x in [755,979,1216,1601,1887,2030,2363,2628,2899,3186,3445,3758]:
        if absf(x-eye.x)>405: continue
        var point := Vector2(x,Layout.CELLAR_FLOOR-37)
        var response := 1-smoothstep(0.,165.,absf(actor.position.x-x))
        var power: float = 1.+response*.46+lights.combat*.22
        _brazier(point,power)
    # Distant wingbeats between the three arches over the chasm.
    for i in 12:
        var phase := fposmod(time*.086+i*.061,1.)
        var p := Vector2(1766+365*phase,464+33*sin(i*5.3+time)-38*phase)
        if absf(eye.x-p.x)>340: continue
        if absf(p.x-1887)<20 or absf(p.x-2026)<20: continue
        var beat := roundf(sin(time*9+i*3)*4)
        for side in [-1,1]:
            var tip := p+Vector2(side*5,beat)
            draw_line(p,tip,INK,2)
            draw_line(tip,tip+Vector2(side*3,2),INK)

func _brazier(at: Vector2, power: float) -> void:
    var color := GOLD if "11" in level.journey.book.records else Color("#21e2ce")
    var phase := time*5.4+at.x
    draw_set_transform(at)
    draw_rect(Rect2(-7,6,14,15),INK)
    draw_rect(Rect2(-3,6,5,15),Color("#723642"))
    for i in 7:
        var width := 15-i
        draw_rect(Rect2(-width,i,width*2,1),INK)
        draw_rect(Rect2(-width+1,i,width*.53,1),Color("#a04f3b"))
    for y in [0,6,15,19]:
        var r := 15 if y==0 else 9
        draw_rect(Rect2(-r,y,r*2,2),INK)
        draw_rect(Rect2(-r+1,y,r*2-4,1),Color("#cf8952"))
    for j in 5:
        var h := roundi((13+sin(phase+j*16)*5+(8 if j==2 else 0))*power)
        for y in range(1,h,2):
            var t := y/float(h)
            var x := (j-2)*4+roundi(5*sin(phase-y*.21+j)*t)
            var w := roundi(4-3*t)
            var col := color.lerp(Color.WHITE,(1-t)*.83)
            draw_rect(Rect2(x-w,-y,w*2,2),Color(col,1-.61*t))
    draw_set_transform(Vector2.ZERO)
    _glow(at-Vector2(0,12),Vector2(42,56)*power,color,.36)
    _glow(at+Vector2(0,23),Vector2(39,8),color,.3)

func _clock() -> void:
    # The brass regulator is suspended from the crossbeam over the workbench.
    var pin := Vector2(413,114)
    var end := (pin+Vector2(sin(time*3.14)*18,65-2*pow(sin(time*3.14),2))).round()
    draw_line(pin,end,INK,5)
    draw_line(pin,end,Color("#d38952"),2)
    for p in [pin,end]:
        var r := 5 if p==pin else 11
        draw_circle(p,r,INK)
        draw_circle(p,r-2,Color("#a45431"))
        draw_arc(p,r-3,0,TAU,28,GOLD,1)
        draw_circle(p,r*.37,GOLD)
    _glow(end,Vector2(24,24),HONEY,.3)

func _backstage() -> void:
    var mirror := Vector2(824,168)
    _glow(mirror,Vector2(111,110),HONEY,.22+.046*sin(time*4))

func _petals() -> void:
    var start := 1185 if section=="mortal" else 318
    var fall := 25 if section=="mortal" else 13
    for i in fall:
        var t := fposmod(time*.118+i*.324,1)
        var x := start+fposmod(i*159.2,397)+sin(i*4+time)*16
        var at := Vector2(x,65+210*t).round()
        var alpha: float = sin(t*PI)*(.87-.44*lights.combat)
        var w := roundi(2+sin(i+time*4)*1.6)
        draw_rect(Rect2(at,Vector2(w,2)),Color("#ee395d",alpha))
        draw_rect(Rect2(at+Vector2(1,-1),Vector2(2,1)),Color("#ffae88",alpha))
