extends RefCounted

## 《未落的终音》 · original piano score for the treasury dancer, G minor, 80 bpm.
## The right hand reaches up a minor sixth from D to B♭, then folds back through A to G.
## The left hand sounds two octaves below the listed key at 0.25× playback speed.

const DURATION := 120.0
const BAR_COUNT := 40
const BEATS_PER_BAR := 4
const TICKS_PER_BEAT := 8
const BEAT_SECONDS := DURATION / (BAR_COUNT * BEATS_PER_BAR)
const TICK_SECONDS := BEAT_SECONDS / TICKS_PER_BEAT
const FIRST_KEY := 2

# One bass attack per beat at most. A sweep in the choreography has its own
# sound, so the first two bars leave both sweeps and their preparations free.
const BASS := [
    -1,  7, -1, -1,    -1,  7, -1,  2,       # 1–2
     3, -1, 10, -1,     0,  7,  2, -1,       # 3–4
    10, -1,  5, -1,     3, -1,  2, -1,       # 5–6
     7, -1, 10, -1,     3, -1,  5, -1,       # 7–8
     7, -1, 14, -1,     0, -1,  7, -1,       # 9–10
     3, -1, 10, -1,     0, -1,  2, -1,       # 11–12
     7, -1,  5, -1,     3, -1,  2, -1,       # 13–14
     7, -1,  2, -1,    10, -1,  5, -1,       # 15–16
     3, -1, 10, -1,     0, -1,  7, -1,       # 17–18
     2, -1,  9, -1,     3, -1, 10, -1,       # 19–20
     5, -1, 12, -1,    10, -1, 17, -1,       # 21–22
     2, -1,  9, -1,     7, -1, 14, 10,       # 23–24
     5, -1, 12,  9,     3, -1, 10,  7,       # 25–26
     0, -1,  7,  3,     2, -1,  9, -1,       # 27–28
     3, -1, 10, -1,     7, -1,  2, -1,       # 29–30
     0, -1,  7, -1,     2, -1, -1, -1,       # 31–32
     7, -1, 14, -1,     3, -1, 10, -1,       # 33–34
     0, -1,  7, -1,     2, -1,  9, -1,       # 35–36
     3, -1, 10, -1,     5, -1, 12, -1,       # 37–38
     2, -1,  9, -1,                          # 39
]
const FINAL_BASS := [7, -1, -1, -1]

# Each pair gives a key relative to C4 (-1 for silence) and the number of
# 32nd-note ticks before the next attack. The piano samples decay naturally.
const MEASURES := [
    # 1–2 · Two turns. Rest on beats 1, 3, 4, 5. The gear opens on beat 6
    # (tick 40), which is also the first phrase heard at room entry.
    [-1, 4, 2, 4, 7, 4, 10, 4, -1, 4, 14, 2, 12, 2, -1, 4, 9, 4],
    [-1, 4, 9, 4, 14, 4, 22, 2, 21, 2, 19, 8, -1, 4, 14, 4],

    # 3–6 · The two hands answer in different registers on a full replay.
    [10, 6, 7, 2, 3, 4, 7, 4, 14, 8, 15, 4, 14, 4],
    [12, 4, 7, 4, 15, 6, 14, 2, 12, 4, 9, 4, 6, 8],
    [5, 4, 14, 4, 17, 4, 14, 2, 12, 2, 10, 8, 9, 4, 10, 4],
    [7, 6, 10, 2, 15, 4, 19, 4, 18, 8, 14, 4, -1, 4],

    # 7–15 · Three waves. Each pair of running bars sits below the sixteen
    # sounded footfalls, which enter an eighth late and land on G5 at the
    # spotlight. The spacious third bar gives the player time to answer.
    [7, 4, 9, 4, 10, 4, 14, 4, 17, 4, 14, 4, 10, 4, 12, 4],
    [15, 4, 7, 4, 10, 4, 15, 4, 14, 4, 12, 4, 9, 4, 5, 4],
    [14, 4, 22, 2, 21, 2, 19, 8, -1, 4, 14, 4, 10, 8],

    [0, 4, 7, 4, 5, 4, 3, 4, 2, 4, 7, 4, 10, 4, 9, 4],
    [7, 4, 3, 4, 7, 4, 10, 4, 15, 4, 12, 4, 10, 4, 9, 4],
    [12, 4, 19, 2, 17, 2, 15, 8, 14, 8, -1, 4, 6, 4],

    [14, 4, 9, 4, 10, 4, 7, 4, 5, 4, 9, 4, 12, 4, 9, 4],
    [10, 4, 15, 4, 19, 4, 15, 4, 14, 4, 9, 4, 6, 4, 9, 4],
    [14, 4, 22, 2, 21, 2, 19, 8, 14, 4, 9, 4, -1, 8],

    # 16–23 · Long steps over groups of three, three and two eighths.
    [10, 12, 17, 12, 14, 8],
    [15, 12, 10, 8, 7, 4, 14, 8],
    [12, 8, 15, 4, 19, 12, 17, 4, 15, 4],
    [14, 12, 9, 12, 6, 8],
    [7, 6, 10, 2, 15, 4, 19, 8, 22, 4, 19, 4, 15, 4],
    [9, 6, 12, 2, 17, 4, 21, 8, 24, 4, 21, 4, 17, 4],
    [14, 4, 22, 2, 21, 2, 19, 4, 17, 8, 14, 4, 10, 8],
    [9, 4, 14, 4, 18, 4, 21, 4, 26, 8, -1, 8],

    # 24–32 · A spiral of short turns, then the unfinished cadence.
    [19, 6, 14, 2, 10, 4, 7, 4, 10, 4, 14, 2, 19, 2, 22, 8],
    [17, 6, 12, 2, 9, 4, 5, 4, 9, 4, 12, 2, 17, 2, 21, 8],
    [15, 6, 10, 2, 7, 4, 3, 4, 7, 4, 10, 2, 15, 2, 19, 8],
    [12, 6, 7, 2, 3, 4, 0, 4, 3, 4, 7, 2, 12, 2, 15, 8],
    [14, 4, 18, 2, 21, 2, 26, 4, 21, 4, 18, 4, 14, 4, 9, 8],
    [10, 8, 15, 4, 14, 4, 10, 8, 7, 4, 3, 4],
    [2, 4, 10, 2, 9, 2, 7, 8, 14, 8, 10, 4, 9, 4],
    [7, 8, 3, 8, 12, 4, 15, 4, 14, 8],
    [9, 8, 6, 4, 9, 4, 14, 8, -1, 8],

    # 33–40 · Four partner turns. The invitation loops bar 33 alone.
    # The final answer returns an octave lower and lets the last G ring.
    [14, 4, 22, 2, 21, 2, 19, 8, -1, 4, 10, 4, 14, 8],
    [15, 6, 14, 2, 10, 8, 7, 4, 10, 4, 15, 8],
    [12, 4, 19, 4, 15, 4, 14, 4, 12, 8, 7, 8],
    [9, 6, 14, 2, 18, 4, 21, 4, 14, 12, -1, 4],
    [10, 4, 19, 2, 17, 2, 15, 8, 10, 8, 7, 8],
    [9, 4, 17, 2, 15, 2, 12, 8, 9, 8, 5, 8],
    [6, 8, 9, 4, 14, 4, 9, 8, -1, 8],
    [2, 8, 10, 4, 9, 4, 7, 16],
]


static func lead_notes() -> Array[Vector2i]:
    var notes: Array[Vector2i] = []
    var tick := 0
    for measure: Array in MEASURES:
        for index in range(0, measure.size(), 2):
            var key: int = measure[index]
            if key >= 0:
                notes.append(Vector2i(tick, key))
            tick += int(measure[index + 1])
    return notes


static func bass_key(beat: int) -> int:
    # A late partner step can carry the last half-turn past the final bar.
    if beat < 0 or beat >= BAR_COUNT * BEATS_PER_BAR:
        return -1
    if beat >= BASS.size():
        return FINAL_BASS[beat - BASS.size()]
    return BASS[beat]
