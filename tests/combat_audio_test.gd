extends "res://tests/journey_test.gd"
## godot --headless --fixed-fps 60 --script res://tests/combat_audio_test.gd
var sound

func last_sound() -> String:
    var voice: AudioStreamPlayer = sound.voices[sound._voice - 1]
    return voice.stream.resource_path.get_file().get_basename() if voice.stream else ""

func run() -> void:
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    sound = root.get_node("Soundscape")
    sound.music = 0
    await enter("01")
    var p = j.actor
    for id in sound.actions:
        var stream: AudioStreamWAV = sound.actions[id]
        check(stream != null and stream.get_length() > .1 and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED,
            "one-shot "+id)
    for clip in p.GROUND_COMBO + p.CHAIN + [&"air_attack", &"bell"]:
        sound.swing(clip, 0, true)
        check(last_sound() == clip, "blade "+str(clip))
    for tier in 4:
        sound.swing(&"charged", tier, true)
        check(last_sound() == "charged_%d" % tier, "release tier")
    Input.action_press("charge")
    for tier in range(1, 4):
        await frames(27)
        check(last_sound() == "tier_%d" % tier, "light and chime agree")
    Input.action_release("charge")
    await frames(18)
    check(last_sound() == "charged_3", "a miss has no impact layer")
    await frames(48)
    for room in j.Witness.FOES:
        var foe = j.Warden.new() if room == "10" else j.Witness.new()
        j.add_child(foe)
        foe.begin(current_scene, room, p.position, false)
        var cursor: int = sound._voice
        foe._blade(Rect2(-1000, -1000, 8, 8))
        check(cursor == sound._voice, "no contact "+room)
        foe._blade(foe._hurtbox())
        if room in ["07", "13"]:
            check(last_sound() == ("plate" if room == "07" else "seal"), "blocked "+room)
            foe.hit(2)
            check(sound.voices[sound._voice - 2].stream == sound.actions.break_armor, "break "+room)
        check(last_sound() == "hit_"+room, "contact "+room)
        foe.free()
    for role in 3:
        j.book.role = role
        j.book.cooldown[0] = 0.0
        var cursor: int = sound._voice
        j.cast(0)
        check(cursor == sound._voice, "no sound for invalid target")
        j.foe = j.Witness.new()
        j.add_child(j.foe)
        j.foe.begin(current_scene, "01", p.position, false)
        j.cast(0)
        check(sound.voices[sound._voice - 2].stream == sound.actions[sound.SKILL_SOUNDS[role][0]],
            "class attack %d" % role)
        check(last_sound() == "hit_01", "spell and enemy layers")
        j.foe.free()
        j.foe = null
    await enter("heaven", {"position":[j.Layout.TREASURY_START_X + 697, 272]})
    await tap(KEY_E)
    check(current_scene._treasury.canon_playing(), "piano running")
    var before: int = sound._voice
    sound.swing(&"attack", 0, true)
    sound.action("boot_l")
    check(before == sound._voice, "piano owns the beat")
    current_scene._treasury.stop_audio_for_quit()
    if not failed:
        print("PASS  blades, charge clock, misses, armor, nine enemies, class casts and piano")
    quit(int(failed))
