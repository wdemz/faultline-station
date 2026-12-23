"""Render original mono combat Foley. Run with Python, NumPy and SciPy."""
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, fftconvolve

OUT = Path(__file__).resolve().parents[1] / "assets/descent/combat"
RATE = 44100
rng = np.random.default_rng(3721)
tau = 2 * np.pi


def band(n, low, high):
    sos = butter(2, [low, high], btype="bandpass", fs=RATE, output="sos")
    x = sosfilt(sos, rng.normal(size=n))
    return x / x.std()


# Short stone-room reflections. Leave the initial transient dry.
rt = np.arange(round(.38 * RATE)) / RATE
room = band(len(rt), 170, 4900) * np.exp(-rt * 14) * (rt > .021)
room /= np.linalg.norm(room)


class Cue:
    def __init__(self, seconds):
        self.x = np.zeros(round(seconds * RATE))

    def start(self, at):
        dst = self.x[round(at * RATE):]
        return dst, np.arange(len(dst)) / RATE

    def note(self, at, hz, gain, decay, end=None, bend=.036, attack=.001):
        dst, t = self.start(at)
        phase = hz * t
        if end is not None:
            phase = end*t + (hz-end)*bend*(1-np.exp(-t/bend))
        dst += gain * np.sin(tau*phase) * (-np.expm1(-t/attack)) * np.exp(-t/decay)

    def ring(self, at, hz, gain, decay, ratios=(1, 1.48, 2.32, 3.96, 5.13)):
        for i, ratio in enumerate(ratios):
            if hz*ratio < 14500:
                self.note(at, hz*ratio, gain/(1+i*.65), decay/(1+i*.28))

    def dust(self, at, low, high, gain, decay, attack=.0006):
        dst, t = self.start(at)
        dst += gain * band(len(t), low, high) * (-np.expm1(-t/attack)) * np.exp(-t/decay)

    def rush(self, peak, width, hz, end, gain):
        # Crossfade moving noise bands through the arc, with a narrow whistling edge.
        t = np.arange(len(self.x)) / RATE
        u = (t-peak)/width
        speed = np.clip(.5+.45*u, 0, 1)
        env = np.exp(-u*u) * np.minimum(1, t/.014)
        for i, f in enumerate(np.geomspace(hz, end, 5)):
            w = np.maximum(0, 1-abs(speed*4-i))**.5
            self.x += gain*env*w*band(len(t), f*.55, f*1.7)
        phase = tau/RATE * np.cumsum(hz*(end/hz)**speed)
        self.x += .45*gain*env*np.sin(phase + .6*np.sin(94*t))

    def strike(self, hz=100, gain=1., at=0):
        self.note(at, hz*2.6, .81*gain, .053, hz, .011)
        self.dust(at, 95, 560, .41*gain, .036)
        self.dust(at, 1100, 8000, .43*gain, .009)

    def save(self, name, wet=.12):
        x = sosfilt(butter(2, 43, "highpass", fs=RATE, output="sos"), self.x)
        x = np.tanh(x * 1.8 / max(abs(x)))
        x += wet * fftconvolve(x, room)[:len(x)]
        x[-882:] *= np.linspace(1, 0, 882)**2
        x[:12] *= np.linspace(0, 1, 12)
        wavfile.write(OUT / (name+".wav"), RATE, np.rint(x * (26000/max(abs(x)))).astype("<i2"))


def blades():
    # Peak just before collision. The five rapid links have shorter tails.
    for name, start, end, width, steel in [
        ("attack", 1050, 270, .054, 886), ("rising_cut", 240, 1700, .065, 1175),
        ("thrust", 2900, 850, .030, 1760), ("cleave", 640, 125, .074, 524),
        ("finisher", 1450, 110, .076, 440), ("air_attack", 2050, 380, .069, 1320),
        ("bell", 330, 1050, .056, 587), ("hammer", 480, 118, .070, 350),
        ("chain_1", 900, 290, .045, 740), ("chain_2", 390, 1540, .039, 882),
        ("chain_3", 1810, 415, .036, 1175), ("chain_4", 170, 1420, .062, 1470),
        ("chain_5", 1240, 95, .078, 368),
    ]:
        heavy = end <= 125
        c = Cue(.52 if heavy else .33)
        c.rush(.078, width, start, end, .46)
        c.rush(.071, width*.82, 4200, 1580, .13)
        c.ring(.059, steel, .14, .093 if heavy else .059)
        if heavy:
            c.rush(.108, .077, 230, 85, .34)
        if name in ("chain_3", "air_attack", "chain_5"):
            c.rush(.038, .025, 260, 950, .22)
        if name == "thrust":
            c.note(.042, 1510, .36, .062, 2750, .021, .011)
        c.save(name)
    for i in range(4):
        c = Cue(.48+i*.09)
        c.rush(.081, .067, 965+310*i, 195-31*i, .49)
        c.rush(.104, .069+.012*i, 280, 76, .21+i*.13)
        c.note(.065, 224, .21+.14*i, .07+.01*i, 69, .022, .013)
        for j in range(i):
            c.ring(.072+j*.032, [587, 880, 1175][j], .22, .14)
        c.save(f"charged_{i}", .18)
    for i, hz in enumerate([587, 880, 1175], 1):
        c = Cue(.48)
        c.ring(0, hz, .47, .098)
        c.note(.012, hz/4, .62, .091, hz/2, .042)
        c.dust(0, 500, 5800, .13, .061)
        if i == 3:
            c.note(.058, 1760, .28, .086)
        c.save(f"tier_{i}", .22)


def armor():
    for name, hz, length in [("block", 392, .09), ("parry", 1175, .19),
                             ("plate", 628, .12), ("seal", 880, .15),
                             ("sentinel", 292, .063)]:
        c = Cue(.32+length*2)
        c.strike(137)
        c.ring(.002, hz, .81, length)
        c.ring(.009, hz*1.013, .32, length*.75)
        if name == "parry":
            c.note(.055, 1760, .45, .14)
            c.rush(.084, .052, 710, 2900, .22)
        if name == "seal":
            c.note(.027, 443, .51, .14, 218, .09)
        c.save(name, .17)
    for name, hz in [("shatter", 1980), ("break_armor", 623)]:
        c = Cue(.68)
        c.strike(98, 1.4)
        c.dust(.007, 650, 8500, .41, .083)
        for at in sorted(rng.uniform(.006, .43, 24)):
            c.ring(at, hz*rng.uniform(.53, 2.72), .36*np.exp(-at*4), .047)
        c.save(name)


def enemies():
    # Signature materials of the nine encounters in Witness.FOES.
    c = Cue(.54)
    c.strike(117)
    c.dust(.013, 630, 4150, .31, .084)
    for at in rng.uniform(.007, .22, 19):  # water bubbles
        hz = rng.uniform(320, 1480)
        c.note(at, hz, .27*np.exp(-at*4), .029, hz*2.34, .029)
    c.save("hit_01")
    c = Cue(.54)
    c.strike(133)
    c.ring(.004, 440, .68, .126, (1, 2.01, 2.41, 3.04, 4.52))  # bronze bell
    c.dust(.019, 870, 1750, .22, .048)
    c.save("hit_05")
    c = Cue(.49)
    for at, hz, g in [(0, 238, 1), (.067, 312, .74), (.136, 176, .29)]:  # clapper
        c.strike(hz, g, at)
        c.ring(at, hz*2.14, g*.84, .027)
    c.save("hit_06", .28)
    c = Cue(.44)
    c.strike(109)
    c.ring(.009, 344, .75, .076)
    for i in range(5):  # ratchet teeth
        at = .035+i*.028
        c.ring(at, 1190-i*120, .45, .014)
        c.dust(at, 1600, 7300, .22, .009)
    c.save("hit_07")
    c = Cue(.47)
    c.strike(176)
    for i in range(6):  # chips skipping across a table
        at = .009+i*.021+i**2*.003
        c.ring(at, [1670, 2210, 1470][i%3], .62-i*.066, .039)
        c.dust(at, 2100, 6200, .24, .006)
    c.save("hit_09")
    c = Cue(.59)
    c.strike(74, 1.42)
    c.ring(.003, 145, .85, .119, (1, 1.31, 2.83, 5.11, 9.65))
    for i in range(6):  # heavy loose chain
        at = .019 + i*.023
        c.ring(at, rng.uniform(480, 1030), .55-i*.061, .042)
        c.dust(at, 1350, 7500, .22, .016)
    c.save("hit_10", .2)
    c = Cue(.58)
    c.strike(99)
    for hz in [234, 245, 348, 481]:
        c.note(.014, hz, .35, .131, hz*.42, .082, .013)
    c.rush(.127, .089, 1250, 143, .25)
    c.save("hit_11", .28)
    c = Cue(.59)
    c.strike(182)
    for at, g in [(.002, .62), (.11, .31), (.22, .16)]:  # glass reflection
        c.ring(at, 1320, g, .079, (1, 1.97, 2.71, 4.35))
        c.dust(at, 3200, 9600, g*.47, .027)
    c.save("hit_12")
    c = Cue(.73)
    c.strike(82)
    for i, hz in enumerate([294, 220, 147]):
        c.ring(.041*i, hz, .66, .19)
    c.rush(.146, .11, 174, 1050, .19)
    c.save("hit_13", .25)
    c = Cue(.39)
    c.strike(165)
    c.note(.008, 1070, .47, .082, 415, .045)
    c.rush(.084, .058, 1200, 390, .26)
    c.save("spar")


def foley():
    for name, hz, amp in [("boot_l", 138, .44), ("boot_r", 123, .51),
                          ("landing", 92, .99), ("jump", 148, .38)]:
        c = Cue(.29)
        c.note(0, hz*1.68, amp, .033, hz, .012)
        c.dust(0, 95, 450, .32, .031)
        c.dust(.006, 1200, 5900, .13, .019)
        c.ring(.026, 712, .12, .025)
        if name == "landing":
            c.strike(126, .47, .034)
            c.dust(.036, 440, 2950, .19, .053)
        if name == "jump":
            c.rush(.079, .056, 210, 960, .33)
        c.save(name, .074)
    for name, f, end in [("dash", 1810, 107), ("double_jump", 350, 1770),
                         ("grip", 1560, 420), ("walker", 490, 2150)]:
        c = Cue(.36)
        c.rush(.073, .066, f, end, .52)
        c.dust(.005, 160, 920, .36, .045)
        if name == "grip":
            c.dust(.036, 1250, 3800, .22, .035)
        elif name != "dash":
            c.ring(.028, 880, .29, .094)
        c.save(name)
    for name, at, hz in [("draw", .011, 810), ("sheathe", .115, 525)]:
        c = Cue(.28)
        c.rush(.059, .043, 1050, 2910, .19)
        c.ring(at, hz, .45, .048)
        c.dust(at, 310, 4700, .47, .016)
        c.save(name)
    c = Cue(.42)
    c.strike(82)
    c.ring(.014, 314, .51, .069)
    c.dust(.022, 230, 1130, .27, .072)
    c.note(.019, 294, .41, .091, 98, .038)
    c.save("wound")
    c = Cue(1.05)
    c.ring(.046, 293.66, .34, .23)
    c.ring(.19, 146.83, .37, .24)
    c.rush(.19, .156, 950, 96, .21)
    c.save("death", .34)


def skills():
    c = Cue(.48)
    c.rush(.046, .049, 1600, 193, .43)
    c.note(.022, 190, .56, .089, 64, .027)
    c.ring(.027, 493, .44, .102)
    c.save("smite")
    for name, shadow in [("arrow", False), ("bind", True)]:
        c = Cue(.62 if shadow else .39)
        for hz in (235, 470, 940):
            c.note(0, hz*1.5, .43, .052, hz, .008)
        c.dust(0, 1360, 8600, .45, .023)
        c.rush(.064, .041, 2610, 715, .31)
        if shadow:
            for i in range(4):
                c.note(.05+i*.048, 880, .34, .071, 179+i*66, .031)
            c.rush(.16, .103, 199, 1180, .22)
        c.save(name)
    for name, tones in {
        "arcane": [1175, 587, 294], "ward": [294, 440, 587],
        "frost": [1175, 1760, 2349, 1319], "heal": [440, 587, 698, 880],
        "sun": [147, 294, 440, 587, 880, 1175],
    }.items():
        c = Cue(.83 if name != "sun" else 1.12)
        for i, hz in enumerate(tones):
            at = .012+i*(.084 if name == "heal" else .039)
            c.ring(at, hz, .36, .18, (1, 2.005, 3.01))
            c.note(at, hz*.994, .34, .14, attack=.02)
        if name == "arcane":
            c.note(0, 890, .66, .084, 131, .043)
        if name == "frost":
            for at in rng.uniform(0, .32, 19):
                c.dust(at, 3200, 8700, .23, .014)
        if name == "sun":
            c.strike(68, 1.34)
            c.rush(.17, .158, 90, 2680, .39)
        c.rush(.105, .095, 224, 1860, .19)
        c.save(name, .25)
    c = Cue(.44)
    c.rush(.079, .061, 351, 2120, .39)
    c.rush(.172, .081, 188, 1180, .28)
    c.save("haste")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    blades()
    enemies()
    armor()
    foley()
    skills()
