extends RefCounted
## The compass records destinations by section. The atlas records rooms and passages.
const L = preload("res://scripts/descent/DescentLayout.gd")
const ARRIVALS := {"heaven":L.HEAVEN_CLOISTER, "mortal":"05","workshop":"07","clinic":"08","abyss":"12"}
var rooms: Dictionary
var marks: Dictionary

func attach(progress: Dictionary, book) -> void:
    var legacy: bool = not progress.has("atlas_rooms") and progress.has("journey") and progress.get("scene_preview") != true
    rooms = progress.atlas_rooms if progress.get("atlas_rooms") is Dictionary else {}
    marks = progress.atlas_marks if progress.get("atlas_marks") is Dictionary else {}
    # First ignition autosaves at the outer lantern, before the court scene loads.
    for port: String in L.lit_ports(progress):
        visit(L.COURT)
        visit(L.PORT_ROOMS[port])
    if legacy:
        for key in book.visited:
            rooms[ARRIVALS.get(key,key)] = true
        for id in book.records:
            rooms[L.ANATOMY_CELLAR if id=="12" else id] = true
        if book.gallery_open():
            rooms[L.GALLERY] = true
            rooms["04"] = true
        if progress.get(L.LADDER_OPEN)==true:
            rooms[L.FLY_LOFT] = true
        if progress.get(L.CAGE_OPEN)==true:
            rooms[L.BED_SHAFT] = true
            rooms["10_11"] = true
        if progress.get("anatomy_floor_broken")==true:
            rooms[L.ANATOMY_CELLAR] = true
        if 1 in book.leaves:
            rooms["S4"] = true

func seen(id: String) -> bool:
    return rooms.get(id)==true

func visit(id: String) -> void:
    rooms[id] = true

func observe(level, room: String, route: Dictionary) -> void:
    visit(room)
    if level.section=="mortal" and absf(level.player.position.x-L.WEST_SPOTS.mortal.x)<65:
        marks[L.STARS] = true
    if level.section=="bridge_gate" and absf(level.player.position.x-L.WEST_SPOTS.bridge_gate.x)<65:
        marks[L.PORT] = true
    var dest: String = route.get("target","")
    if route.get("entry")==L.GALLERY_CHURCH and level.section=="heaven":
        marks[L.GALLERY_CHURCH] = true
    if route.get("entry")==L.GALLERY_WARD and level.section=="heaven":
        marks[L.GALLERY] = true
    if route.get("entry")==L.ROSE_HOIST:
        marks[L.ROSE_HOIST] = true
    if dest in L.GATE_ABILITIES and route.get("lock") == L.GATE_ABILITIES[dest]:
        marks[dest] = true
    if room == "S4" and level.player.position.x >= L.SHAFT_STEP.position.x:
        marks[L.HIDDEN_LEDGE] = true
    if room == L.GALLERY and absf(level.player.position.x-L.GALLERY_ALTAR.x) < 130:
        marks[L.GALLERY] = true

func unresolved(level, id: String) -> bool:
    if marks.get(id) != true: return false
    match id:
        L.GALLERY: return not level.journey.book.gallery_open()
        L.FLY_LOFT: return level.progress.get(L.LADDER_OPEN) != true
        L.BED_SHAFT: return level.progress.get(L.CAGE_OPEN) != true
        _: return level.progress.get("cache_"+id) != true

