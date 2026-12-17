"""Synthesize the ratchet, locking pin and gate landing without external samples."""
import math
from pathlib import Path
import random
import wave
import struct

rng = random.Random(37)
rate = 32000
out = Path("assets/descent/score")


def clang(duration, events, crash=False):
    track = [0.0]*round(duration*rate)
    for start, hz, strength, decay in events:
        offset = round(start*rate)
        for i in range(len(track)-offset):
            t = i/rate
            phase = math.tau*hz*t
            ring = sum(a*math.sin(phase*k) for k,a in
                       [(1,1), (1.43,.5), (2.73,.35), (4.06,.29), (6.1,.2)])
            strike = rng.uniform(-1,1)*math.exp(-t*93)
            track[i+offset] += (ring+strike)*strength*math.exp(-t*decay)*min(i/12,1)
    if crash:
        grit = 0
        for i in range(len(track)):
            t = i/rate
            grit = grit*.86 + .14*rng.uniform(-1,1)
            bass = math.sin(math.tau*57*t+6*(1-math.exp(-t*39)))
            track[i] += (1.6*bass + 3*grit)*math.exp(-t*8)
    return track


def write(name, data):
    scale = 27000/max(map(abs,data))
    with wave.open(str(out/(name+".wav")), "wb") as f:
        f.setparams((1,2,rate,0,'NONE','NONE'))
        f.writeframes(b''.join(struct.pack('<h',round(s*scale)) for s in data))


write("ratchet", clang(1.1,[(i*.172+j*.035, (320+43*i)*(1+j*.55), 1-j*.35, 24)
                            for i in range(6) for j in range(2)]))
write("lock", clang(.85,[(0,233,1,18),(.048,932,.75,8),(.061,1398,.37,10)]))
write("gate", clang(1.4,[(0,73,1,7),(.025,194,.64,6),(.085,481,.23,5),(.17,735,.14,8)],True))
