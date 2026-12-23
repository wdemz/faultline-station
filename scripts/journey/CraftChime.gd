extends RefCounted
## Two glass strikes, a fifth apart. Cache by MIDI note for repeated crafts.
const RATE := 24000
static var cache := {}

static func stream(note: int) -> AudioStreamWAV:
    if cache.has(note):
        return cache[note]
    var hz := 440.0 * pow(2.0, (note - 69) / 12.0)
    var data := PackedByteArray()
    var frames := int(RATE * 0.48)
    data.resize(frames * 2)
    for i in frames:
        var t := float(i) / RATE
        var value := 0.48 * _strike(t, hz) + 0.60 * _strike(t - 0.066, hz * 1.5)
        data.encode_s16(i * 2, roundi(32767.0 * value * minf(1.0, (frames - i) / 360.0)))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = RATE
    wav.data = data
    cache[note] = wav
    return wav

static func _strike(t: float, hz: float) -> float:
    if t < 0.0:
        return 0.0
    var phase := t * TAU * hz
    var body := 0.76 * sin(phase) * exp(-10.8 * t)
    var rim := 0.22 * sin(phase * 2.72) * exp(-38.0 * t)
    var click := 0.12 * sin(phase * 4.16) * exp(-116.0 * t)
    return (body + rim + click) * minf(1.0, t * 1300.0)
