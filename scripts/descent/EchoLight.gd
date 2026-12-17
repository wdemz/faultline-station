extends Node2D
## World-space light and motion below the player. Never changes collision or input.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const Shoal = preload("res://scripts/levels/BelfryShoal.gd")
const Details = preload("res://scripts/descent/RealmDetails.gd")
const Vista = preload("res://scripts/descent/ThresholdVista.gd")
var vista: Vista
const GOLD := Color("#ffdb87")
const AQUA := Color("#68ffe4")
const INK := Color("#0b1326")
var level
var clock := 0.0
var glow := GradientTexture2D.new()
var focus := Vector2.ZERO
var last_step := -1
var struck := PackedFloat32Array()
var echo_count := 0
var tide_fish := 0
var combat := 0.0
var lens: ShaderMaterial
var details: Details

func setup(scene, grade: ShaderMaterial) -> void:
    level = scene
    lens = grade
    name = "EchoLight"
    z_index = 2
    texture_filter = TEXTURE_FILTER_LINEAR
    glow.width = 96
    glow.height = 96
    glow.fill = GradientTexture2D.FILL_RADIAL
    glow.fill_from = Vector2(.5,.5)
    glow.fill_to = Vector2(1,.5)
    glow.gradient = Gradient.new()
    glow.gradient.offsets = PackedFloat32Array([0,.22,.57,1])
    glow.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.56),Color(1,1,1,.15),Color(1,1,1,0)])
    struck.resize(10)
    struck.fill(-10)
    for key in Shoal.KEYS:
        if level.progress.get(key) == true:
            tide_fish += 1
    lens.set_shader_parameter("descent",true)
    lens.set_shader_parameter("depths",level.data.realm == "abyss" or level.section == "S2")
    if level.data.realm in ["heaven","mortal","abyss","shaft"] and level.section not in ["E1","E2","E3"]:
        details = Details.new()
        add_child(details)
        details.setup(self)
    if level.section in ["heaven","S1","S4","mortal","clinic","S2","abyss"]:
        vista = Vista.new()
        add_child(vista)
        vista.setup(self)

func _process(delta: float) -> void:
    clock += delta
    var camera: Camera2D = level.player.camera
    focus = camera.get_screen_center_position()
    echo_count = level.journey.book.records.size()
    combat = move_toward(combat,1.0 if level.journey.foe else 0.0,delta*3.2)
    lens.set_shader_parameter("duel",combat)
    if details: details.advance(delta)
    if vista: vista.advance(delta)
    if level.section in ["S3","return"]:
        var actor = level.player
        var index := floori((actor.position.x-Layout.SHORT_STAIR_START.x)/32.0)
        if actor.is_grounded() and index != last_step:
            last_step = index
            if index >= 0 and index < struck.size():
                if clock - struck[index] > .65:
                    const NOTES := [0,2,4,7,9,12,14,16,19,21]
                    Soundscape.cue("cloud_step",-21,.65*pow(2.0,NOTES[index]/12.0))
                struck[index] = clock
    if floori(clock*30) != floori((clock-delta)*30):
        queue_redraw()

func _pool(at: Vector2, radius: Vector2, tint: Color, opacity: float) -> void:
    draw_texture_rect(glow,Rect2(at-radius,radius*2),false,Color(tint,opacity))

func _shaft(a: Vector2, b: Vector2, top: float, bottom: float, tint: Color, opacity: float) -> void:
    var near := Color(tint,opacity)
    var far := Color(tint,opacity*.08)
    draw_polygon(PackedVector2Array([a-Vector2(top,0),a+Vector2(top,0),
        b+Vector2(bottom,0),b-Vector2(bottom,0)]), PackedColorArray([near,near,far,far]))

func _draw() -> void:
    if not level or not level.journey: return
    # The guiding flight clears the stone balustrade, below the knight.
    if vista: vista.draw_flight(self)
    match level.section:
        "S3", "return": _stair()
        "01": _hall()
        "heaven":
            if absf(focus.x-1408)<710: _rose()
        "mortal": _port()
        "06_07":
            for x in [489,592,674]:
                var a := Vector2(x,80)
                var b := a+Vector2(-81+16*sin(clock*.48),200)
                _shaft(a,b,6,38,AQUA,.17)
                _pool(b,Vector2(76,15),AQUA,.16)
        "workshop": _workshop()
        "clinic": _clinic()
        "abyss": _underworld()
        "bridge_gate": _bridge()
        "B2": _doors()
        "E1","E2","E3": _ending()
        "S1","S2","S4": _shaft_lights()

func _stair() -> void:
    var home: bool = level.section == "return"
    var light := GOLD if home else AQUA
    # A tide clock in the first arch. Each collected relic lights one hour on the return.
    var dial := Vector2(181,122)
    _pool(dial,Vector2(55,90),light,.22)
    Style.dial(self,dial,43,Color(light,.45),0)
    for i in 12:
        var ray := Vector2.from_angle((i-3)*TAU/12)
        var p := (dial+ray*37).round()
        Style.gem(self,p,3,INK,1.4)
        Style.gem(self,p,2,GOLD if i<echo_count else Color(light,.56),1.4)
    var angle := sin(clock*1.65)*.26
    var pendulum := dial+Vector2(sin(angle),cos(angle))*80
    draw_line(dial,pendulum,INK,3)
    draw_line(dial,pendulum,GOLD)
    draw_arc(pendulum,8,0,TAU,24,GOLD)
    Style.gem(self,pendulum,4,light,1.6)
    var hand := Vector2.from_angle(-PI*.5+clock*.105)
    draw_line(dial-hand*8,dial+hand*28,GOLD,2)
    Style.gem(self,dial,5,INK,1.5)
    Style.gem(self,dial,3,GOLD,1.5)
    # Fish seen through the arches, occluded by the pier and by the stair.
    for i in 9:
        var x := fposmod(clock*24+37*i,310)+112
        var y := 120+42*sin(i*4.3+clock*.85)-.16*(x-220)
        if (x>141 and x<220) or (x>324 and x<393 and y>56):
            _fish(Vector2(x,y),i,i<tide_fish)
    for i in 10:
        var at := Vector2(176+i*32,274-i*16)
        var beat := clampf(1-(clock-struck[i])/.86,0,1)
        var lead := pow(maxf(0,cos(i*.58-clock*2.6)),8)
        var strength := maxf(beat,lead*.63)
        _pool(at,Vector2(32,18),light,.42*strength)
        draw_rect(Rect2(at-Vector2(15,0),Vector2(29,1)),Color(light,.36+.62*strength))
        Style.gem(self,at+Vector2(0,12),5,INK)
        Style.gem(self,at+Vector2(0,12),4,Color(GOLD,.6+.4*strength))
        Style.gem(self,at+Vector2(0,12),2,light if strength>.5 else INK)
        if beat > 0:
            for j in 5:
                var drift := Vector2(sin(i+4*j)*21,-18-j*6)
                Style.gem(self,(at+drift*(1-beat)).round(),1.5,Color(light,beat),1.7)
    _portal(light)
    for lamp in [Vector2(45,80),Vector2(512,37)]:
        _pool(lamp,Vector2(60,74),Color("#ff9832"),.34+.07*sin(clock*5+lamp.x))
    # Hanging links in the dark recess under the last flight.
    for i in 4:
        var x := 428+i*34
        var y := 219+absf(1.5-i)*12
        for j in range(0,134,7):
            draw_rect(Rect2(x,y+j,5,9),INK,false,2)
            draw_rect(Rect2(x+1,y+j,3,1),Color("#a66342"))
        Style.gem(self,Vector2(x+2,y+33+i*7),3,Color(light,.66),1.7)

func _portal(light: Color) -> void:
    var arch := Vector2(567,57)
    _pool(arch+Vector2(0,18),Vector2(56,90),light,.42)
    for y in range(-28,65):
        var span := roundf(sqrt(784.0-pow(mini(y,0),2)))
        var p := arch+Vector2(0,y)
        var bright := .23+.075*sin(y*.27-clock*2)+.006*(y+28)
        draw_rect(Rect2(p-Vector2(span,0),Vector2(2*span,1)),Color(Color("#083250").lerp(light,bright),.92))
        for d in [-1,1]:
            draw_rect(Rect2(p+Vector2(d*span,0),Vector2(1,1)),GOLD)
    for i in 19:
        var t := fposmod(i*.619+clock*.23,1.0)
        var p := arch+Vector2(sin(i*14+t*3)*22,63-t*84)
        Style.gem(self,p.round(),1.5,Color(Color.WHITE,sin(t*PI)),2)
    _pool(Vector2(551,124),Vector2(83,12),light,.5)

func _fish(at: Vector2, i: int, gold: bool, size := 1.) -> void:
    var col := GOLD if gold else Color("#8affed")
    var shadow := Color("#a74038" if gold else "#17547b")
    var stripe := Color("#ff7837" if gold else "#25adb8")
    var beat := clock*6+i
    var flick := roundf(2*sin(beat))
    draw_set_transform(at.round(),0,Vector2.ONE*size)
    # A forked ribbon tail and fins, with a slower wave at the tips.
    for s in [-1,1]:
        var tip := Vector2(-12+roundi(sin(beat+s)),s*4+flick)
        var join := Vector2(-8,s+flick*.5)
        draw_line(Vector2(-3,0),join,shadow,3)
        draw_line(join,tip,Color(stripe,.91),2)
        draw_line(join,tip+Vector2(-2,s),Color(col,.88))
        draw_line(Vector2(1,s),Vector2(-4,s*5+flick*.5),stripe,2)
    draw_rect(Rect2(-5,-2,11,5),shadow)
    draw_rect(Rect2(-3,-3,7,7),shadow)
    draw_rect(Rect2(-4,-1,9,3),stripe)
    draw_rect(Rect2(-3,-2,7,2),col)
    draw_rect(Rect2(-2,1,6,2),col)
    draw_rect(Rect2(-3,-2,2,3),stripe)
    draw_rect(Rect2(0,-2,3,1),Color.WHITE)
    draw_rect(Rect2(3,-1,1,2),INK)
    draw_rect(Rect2(-4-roundf(sin(beat)*2),1,4,1),Color.WHITE)
    draw_set_transform(Vector2.ZERO)

func _hall() -> void:
    for side in 2:
        var x := 133+side*353
        _shaft(Vector2(x+24,-8),Vector2(x-40,304),13,48,GOLD,.22)
        _shaft(Vector2(x+42,-8),Vector2(x-16,304),3,9,Color.WHITE,.2)
        for i in 7:
            var t := fposmod(clock*.086+i*.127+side*.44,1)
            var at := Vector2(lerpf(x-62,x+67,t),118+26*sin(i*2.3+clock*.84)-34*t+side*42)
            var startle := 1.-smoothstep(35.,176.,at.distance_to(level.player.position))
            at += Vector2(18+i*3,-42+i*2)*startle
            var fade := smoothstep(0.,.12,minf(t,1.-t))
            if fade<=0.: continue
            _fish(at,i,side==1 and i<tide_fish,fade)
    for x in [66,231,404,573]:
        _vine(x,0,59 if x==404 else 43)
    for i in 28:
        var t := fposmod(i*.371+clock*.23,1)
        var at := Vector2(100+fposmod(i*109,460),246+sin(i*5)*4-t*t*74)
        draw_circle(at.round(),1+i%3,Color(AQUA,.63*(1-t)),false,1)
    _pool(Vector2(319,284),Vector2(213,23),AQUA,.22)

func _vine(x: int, y: int, length: int) -> void:
    for branch in 5:
        var base := Vector2(x+branch*6-12,y)
        var h := length+roundi(sin(x+branch*2)*19)
        for j in range(0,h,4):
            var side := 1 if j%8==0 else -1
            var t := j/float(h)
            var leaf := (base+Vector2(sin(j*.13+branch)*3+sin(clock*1.7+branch)*4*t,j)).round()
            draw_rect(Rect2(leaf,Vector2(1,5)),INK)
            var tip := leaf+Vector2(5*side,5)
            draw_line(leaf,tip,Color("#102639"),4)
            draw_line(leaf,tip,Color("#186067") if branch%2==0 else Color("#144357"),2)
            draw_rect(Rect2(tip,Vector2(2,1)),Color("#7fbb8e"))
            if (branch+j)%13==1:
                Style.gem(self,tip+Vector2(0,3),2,GOLD,1.8)

func _rose() -> void:
    var rose := Vector2(1408,37)
    var colors := [Color("#ff7f86"),GOLD, Color("#ab9fff"), AQUA]
    for i in 8:
        var tint: Color = colors[i%4]
        var ray := Vector2.from_angle(i*TAU/8)
        var light := rose+ray*36
        var end := rose+Vector2(ray.x*115+sin(clock*.48)*23,242+ray.y*16)
        _shaft(light,end,5,18,tint,.18)
        _pool(end,Vector2(42,12),tint,.4)
    _pool(rose,Vector2(121,120),GOLD,.35)
    for i in 34:
        var t := fposmod(i*.37+clock*.09,1.0)
        var p := rose+Vector2(224*sin(i*3.67)+22*sin(t*8+i),223*t)
        var col := Color(colors[i%4],sin(t*PI)*.88)
        draw_rect(Rect2(p.round(),Vector2(2+roundi(2*sin(clock*4+i)),2)),col)
        draw_rect(Rect2(p.round()+Vector2(1,-1),Vector2(2,1)),col.lightened(.38))

func _port() -> void:
    if focus.x < 900:
        # Lanterns carried out to sea beyond the market stalls.
        for i in 13:
            var t := fposmod(i*.37+clock*.042,1)
            var x := 146+fposmod(i*93+sin(clock*.64+i)*12,368)
            var p := Vector2(x,184-185*t).round()
            var alpha := sin(t*PI)
            var size := 2+i%3
            _pool(p,Vector2(6,8)*size,Color("#ff8033"),.52*alpha)
            draw_rect(Rect2(p-Vector2(size,size+2),Vector2(2*size,2*size+3)),Color("#fc6430",alpha))
            draw_rect(Rect2(p-Vector2(size-1,size),Vector2(2*size-2,2*size)),Color(GOLD,alpha))
            draw_rect(Rect2(p-Vector2(1,0),Vector2(2,size)),Color(Color.WHITE,alpha))
            draw_rect(Rect2(p+Vector2(0,size+1),Vector2(1,3)),Color(GOLD,alpha))
        for x in [71,583]:
            _pool(Vector2(x,112),Vector2(78,128),Color("#ff8818"),.27)
    if level.player.position.x > Layout.THEATRE_THRESHOLD_X:
        var stage := Vector2(Layout.THEATRE_MAIN_CURTAIN_X,0)
        for d in [-1,1]:
            var p := stage+Vector2(d*175,48)
            var end := stage+Vector2(d*(61+38*sin(clock*.69)),285)
            var tint := GOLD if d<0 else Color("#b397ff")
            _shaft(p,end,5,71,tint,.26)
            _shaft(p,end,2,14,tint,.13)
            _pool(end,Vector2(105,18),tint,.31)
        for i in 11:
            var lamp := stage+Vector2((i-5)*38,290)
            _pool(lamp,Vector2(20,14),GOLD,.45+.16*sin(clock*3+i))
            draw_rect(Rect2(lamp-Vector2(4,1),Vector2(8,3)),INK)
            draw_rect(Rect2(lamp-Vector2(3,2),Vector2(6,2)),GOLD)

func _workshop() -> void:
    _pool(Vector2(156,146),Vector2(106,104),Color("#ff8b1e"),.44)
    _pool(Vector2(348,179),Vector2(54,58),GOLD,.28)
    _shaft(Vector2(676,20),Vector2(430,295),31,74,AQUA,.21)
    for i in 16:
        var phase := fposmod(clock*.51+i*.31,1)
        var p := Vector2(154+sin(i*5+phase*6)*phase*28,144-phase*85)
        draw_rect(Rect2(p.round(),Vector2(1,3)),Color(GOLD,1-phase))

func _clinic() -> void:
    var saved: bool = "08" in level.journey.book.records
    var tint := AQUA if saved else GOLD
    _pool(Vector2(398,51),Vector2(108,109),tint,.4)
    _shaft(Vector2(398,57),Vector2(398,282),5,119,tint,.22)
    _pool(Vector2(152,245),Vector2(76,75),AQUA,.25)
    for i in 4:
        var t := clock*1.33+i*3.62
        var p := (Vector2(152,193)+Vector2(sin(t)*55,cos(1.6*t)*44)).round()
        var width := 1+roundi(3*absf(sin(clock*9+i)))
        for d in [-1,1]:
            Style.gem(self,p+Vector2(width*d,0),width,tint,1.23)
            Style.gem(self,p+Vector2((width-1)*d,3),2,Color("#599dba"))
        draw_rect(Rect2(p,Vector2(1,5)),INK)
        _pool(p,Vector2(13,13),tint,.29)

func _underworld() -> void:
    if focus.y < 350:
        _pool(Vector2(3588,43),Vector2(181,144),GOLD,.3)
        return
    var center := Vector2(2496,420)
    if absf(focus.x-center.x)<610:
        # An eclipse is cut into the altar's rose window.
        var freed: bool = "11" in level.journey.book.records
        var tint := AQUA if freed else Color("#ff6d43")
        _pool(center,Vector2(112,124),tint,.42)
        Style.dial(self,center,62,Color(tint,.58),-clock*.042)
        draw_circle(center,25,Color("#200f28"))
        draw_arc(center,26,0,TAU,96,GOLD,2)
        for i in 18:
            var ray := Vector2.from_angle(i*TAU/18+clock*.15)
            draw_line(center+ray*29,center+ray*(34+6*sin(clock*2+i*6)),tint,2)
        draw_circle(center+Vector2(-4,-3),24,INK)
        if freed: Style.gem(self,center,6,AQUA,2)
    if absf(focus.x-1408)<620:
        for x in [1130,1244,1317,1492,1564,1678]:
            _pool(Vector2(x,435),Vector2(51,87),Color("#ff5d26"),.38+.08*sin(clock*4+x))
    if focus.x<970:
        for x in [102,324]:
            _shaft(Vector2(x,417),Vector2(x,626),11,77,GOLD,.16)
            _pool(Vector2(x,411),Vector2(71,71),GOLD,.25)
    # Pale wisps follow the lower gallery. Their light recedes during a challenge.
    for i in 13:
        var phase := fposmod(i*.618+clock*.115,1)
        var p := Vector2(fposmod(i*167.7+clock*9-focus.x*.74,716)-38+focus.x-320,
            632-166*phase+5*sin(clock*3+i)).round()
        var amount := sin(PI*phase)*(.87-.63*combat)
        _pool(p,Vector2(18,24),AQUA,.47*amount)
        for k in 6:
            var q := Vector2(roundf(sin(clock*4+i-k*.41)*k*.4),k*2)
            draw_rect(Rect2(p+q-Vector2(1,1),Vector2(3,2)),Color(AQUA,amount*(1-k/6.0)))
        Style.gem(self,p,2,Color(Color.WHITE,amount),1.6)

func _shaft_lights() -> void:
    var lower: bool = level.section=="S2"
    var tint := Color("#ff8759") if lower else AQUA
    if level.section=="S4":
        _shaft(Vector2(408,353),Vector2(288,575),35,100,AQUA,.21)
        _pool(Vector2(304,574),Vector2(111,24),AQUA,.39)
    else:
        # Project the three rows of windows across successive stair turns.
        var cols := [85,239,395,549] if lower else [78,239,402,567]
        for row in 3:
            var y: int = [122,331,548][row]
            if absf(focus.y-y)>318: continue
            var cast := AQUA
            if row==0 and not lower: cast = Color("#ffe5a1")
            if row==2: cast = Color("#fa6e71") if lower else Color("#59bbff")
            for col in 4:
                if col==0 and row==0: continue
                var at := Vector2(cols[col],y)
                var end := at+Vector2((320-at.x)*.49+sin(clock*.43+row)*9,130)
                _shaft(at,end,16,57,cast,.093)
                _shaft(at+Vector2(14,-8),end+Vector2(25,0),3,9,cast,.095)
                _pool(end,Vector2(74,32),cast,.13)
        # A damp draft blows in from the quay at either end of the crossing.
        for i in 68:
            var t := fposmod(clock*(.71+.09*(i%4))+i*.231,1.)
            var p := Vector2(fposmod(i*109.4,620.)+18-24*t,(60 if lower else 491)+175*t)
            var push: Vector2 = p-(level.player.position-Vector2(0,29))
            var strength := 1.-smoothstep(12.,82.,push.length())
            p += push.normalized()*strength*18.
            draw_line(p.round(),p.round()+Vector2(-1,4+i%5),Color("#8ddaf4",.49*sin(t*PI)))
        if vista.pull>0.:
            _pool(vista.gate-Vector2(0,10),Vector2(73,41),tint,vista.pull*.48)
    for side in 2:
        for i in 9:
            var p := Vector2(62+side*512+sin(i*4+clock)*24, fposmod(i*85+clock*(-21 if lower else 18),720))
            if absf(focus.y-p.y)>200: continue
            _pool(p,Vector2(14,19),tint,.26)
            Style.gem(self,p.round(),2,tint,1.7)

func _bridge() -> void:
    _vine(25,0,86)
    _vine(59,0,42)
    _vine(653,0,62)
    for i in 16:
        var t := fposmod(clock*.05+i*.047,1)
        _fish(Vector2(217+t*333,140+sin(t*5+i)*18+30*t),i,i<tide_fish)
    _pool(Vector2(605,219),Vector2(67,127),GOLD,.35)

func _doors() -> void:
    var center := Vector2(420,213)
    Style.dial(self,center,181,Color(GOLD,.26))
    for i in 12:
        var ray := Vector2.from_angle((i-3)*TAU/12)
        var at := (center+ray*181).round()
        _pool(at,Vector2(21,21),GOLD,.45 if i<echo_count else .05)
        Style.gem(self,at,6,INK,1.45)
        Style.gem(self,at,4,GOLD if i<echo_count else Style.BRASS,1.45)
        Style.gem(self,at,2,Color.WHITE if i<echo_count else INK,1.45)
    for i in 3:
        var at := Vector2(334+86*i,280)
        var tint: Color = [GOLD,Color("#ff455f"),AQUA][i]
        var weight := 1-smoothstep(8,62,absf(level.player.position.x-at.x))
        _shaft(at-Vector2(0,167),at,24,48,tint,.08+.24*weight)
        _pool(at,Vector2(62,24),tint,.18+.38*weight)

func _ending() -> void:
    var near := 1.0-smoothstep(25,212,absf(level.player.position.x-420))
    if level.section=="E2":
        # Clip the current pose to the inside of the silver frame.
        var knight := level.player.visual.get_node_or_null("Knight") as Sprite2D
        var center := Vector2(396,194)
        _pool(center,Vector2(51,95),Color("#a37edf"),.16+.23*near)
        if not knight or near<=0: return
        var size := knight.texture.get_size()/Vector2(knight.hframes,knight.vframes)
        var source := Vector2(knight.frame_coords)*size
        var anchor := size*.5-knight.offset
        var offset := clampf((level.player.position.x-396)*.14,-15,15)
        var height: float = (level.player.position.y+level.player.body_half_height()-Layout.FLOOR)*.48
        var facing: float = -level.player.facing
        var at := Vector2(396+offset,249+height).round()
        var clip := Rect2(Vector2(369,140)-at,Vector2(54,110))
        clip.position.x = -clip.end.x if facing < 0 else clip.position.x
        var crop := Rect2(-anchor,size).intersection(clip)
        if not crop.has_area(): return
        draw_set_transform(at,0,Vector2(facing,1))
        draw_texture_rect_region(knight.texture,crop,Rect2(source+anchor+crop.position,crop.size),
            Color("#98dcff",near*.87))
        draw_set_transform(Vector2.ZERO)
        draw_line(Vector2(369,211),Vector2(422,158),Color("#e2fff92f"),3)
        return
    var throne: bool = level.section=="E1"
    var tint := GOLD if throne else Color("#ff914b")
    var focus_point := Vector2(420,133) if throne else Vector2(427,160)
    _pool(focus_point,Vector2(109,125),tint,.16+near*.23)
    for i in 12:
        var direction := Vector2.from_angle(clock*.08+i*TAU/12)
        var at := (focus_point+direction*(76+sin(clock*1.6+i)*4)).round()
        var lit := i<echo_count
        if not throne:
            at.y += roundf(29*sin(clock*1.3+i))
        _pool(at,Vector2(22,22),tint,.53 if lit else .08)
        Style.gem(self,at,4,Color(INK,.64),1.63)
        Style.gem(self,at,3,tint if lit else Style.BRASS,1.53)
        Style.gem(self,at,2,Color.WHITE if lit else INK,1.5)
