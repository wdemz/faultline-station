"""Render three seamless variations of the bell motif and short action cues.
Run from the project root with Python, numpy and soundfile. No samples used.
"""
from pathlib import Path
import numpy as np
import soundfile as sf

OUT = Path("assets/descent/score")
OUT.mkdir(parents=True, exist_ok=True)
RATE = 32000
rng = np.random.default_rng(32)

def tone(note, duration, bowed=False):
    t = np.arange(round(duration*RATE))/RATE
    hz = 440*2**((note-69)/12)
    phase = 2*np.pi*t*hz
    if bowed:
        swell = np.sin(t*np.pi/duration)**1.55
        return swell*(np.sin(phase+0.32*np.sin(t*3)) + .43*np.sin(1.004*phase) + .19*np.sin(phase*2.001))
    return (1-np.exp(-t*190))*np.exp(-4.7*t/duration)*(1-t/duration)*(
        np.sin(phase) + .25*np.sin(phase*2.002)*np.exp(-t*1.7)
        + .12*np.sin(phase*3.005)*np.exp(-t*2.8) + .08*np.sin(phase*5.07)*np.exp(-t*6))

def render(name, chords, melody, beat):
    length = round(beat*8*len(chords)*RATE)
    track = np.zeros((length,2))
    def play(at, note, vol, duration=4, pan=0, bowed=False):
        a = tone(note,duration,bowed)*vol
        start = round(at*beat*RATE)%length
        data = a[:,None]*np.array([1-pan,1+pan])
        n = min(len(a),length-start)
        track[start:start+n] += data[:n]
        track[:len(a)-n] += data[n:]
    for bar, (root,third,fifth,ninth) in enumerate(chords):
        t = bar*8
        for i,note in enumerate([root,fifth,third+12]):
            play(t-1+i*.2,note,[.38,.18,.14][i],beat*10,[-.1,.35,-.35][i],True)
        for i,note in enumerate([root+12,fifth+12,ninth+12,third+12,fifth+12]):
            play(t+[0,1,1.5,4,5][i],note,[.58,.31,.18,.29,.2][i],4,.24*(-1)**i)
        for i,note in enumerate(melody[bar]):
            if note:
                play(t+[0,2,3.5,4,6,7][i],note,.78 if i%3==0 else .48,4.9,-.14)
    dry = track.copy()
    for i in range(15):
        track += (.115*np.exp(-i*.18))*np.roll(dry[:,::(-1 if i%2 else 1)], round(RATE*(.13+i*.137)),axis=0)
    track *= .78/np.max(abs(track))
    with sf.SoundFile(OUT/(name+'.ogg'), 'w', RATE, 2, subtype='VORBIS') as out:
        for i in range(0,len(track),2048):
            out.write(track[i:i+2048])

dm,bb,f,c,gm,am = (38,41,45,52),(34,38,41,48),(41,45,48,55),(36,40,43,50),(31,34,38,45),(33,36,40,47)
render("dawn",[dm,bb,f,c,gm,dm,bb,c],[
    [74,76,77,81,0,77],[76,74,0,69],[72,0,74,77,76],[67,0,0,0,69,72],
    [74,79,77,74,0,70],[69,0,72,74],[65,69,0,72,74],[76,0,0,67,0,69]],.8)
render("lanterns",[f,am,bb,c,dm,am,gm,c],[
    [69,72,74,77,0,76],[72,69,0,64,0,67],[65,70,0,74,72,69],[67,0,0,64,67],
    [69,74,76,77,0,72],[71,69,67,64],[62,65,69,70,0,74],[72,0,0,67,0,64]],.68)
render("depths",[dm,am,gm,(33,37,40,46),dm,bb,gm,am],[
    [62,0,0,69],[64,0,65,64],[58,0,0,62,0,57],[61,0,0,58],
    [62,64,0,65,0,69],[70,0,0,65],[67,0,0,62,60],[57,0,0,64]],.96)

def cue(name, data):
    sf.write(OUT/(name+'.wav'),data*.75/np.max(abs(data)),RATE)

cue('tick',tone(81,.19))
cue('accept',tone(74,.9)+np.roll(tone(81,.9),2400))
cue('relic',sum(np.roll(tone(n,2),i*3900) for i,n in enumerate([74,77,81,88])))
t = np.arange(16000)/RATE
noise = rng.normal(size=len(t))
def wind(n):
    return np.convolve(noise,np.ones(n)/n,'same')
cue('sweep',(wind(15)-wind(71))*t**2*np.exp(-t*28))
cue('land',(wind(66)+.14*np.sin(2*np.pi*(98-87*t)*t))*np.exp(-t*26))
cue('hurt',(wind(20)+.29*np.sin(2*np.pi*(135-121*t)*t))*np.exp(-t*10))
cue('guard',tone(92,.5)+tone(101,.5)*.64+noise*.33*np.exp(-t*70))

