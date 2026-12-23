"""Original score for 逐神终焉. Run from the repository root with numpy and soundfile.

The six slots of a melody cell are eighth notes. A dot holds the previous
note, a dash breathes. All audio, including the hall impulse, is synthesized.
"""
from functools import lru_cache
from pathlib import Path
import sys

import numpy as np
import soundfile as sf

OUT = Path("assets/descent/score")
SR = 36000
TAU = 2 * np.pi


def noise(t, seed, low, high):
    rng = np.random.default_rng(seed)
    freq = np.fft.rfftfreq(len(t), 1/SR)
    spectrum = np.fft.rfft(rng.standard_normal(len(t)))
    y = np.fft.irfft(spectrum * (1-np.exp(-(freq/low)**4)) * np.exp(-(freq/high)**2), len(t))
    return y / np.std(y)


@lru_cache(maxsize=260)
def sample(kind, note, seconds):
    hz = 440 * 2**((note-69)/12)
    t = np.arange(round(seconds*SR)) / SR
    p = TAU * hz * t
    y = np.zeros_like(t)
    if kind in ('felt', 'glass', 'harp'):
        # Two slightly mistuned strings, a short hammer transient, and
        # partials which damp at different rates as the key is released.
        amps, stretch, decay, gap = {
            'felt': ([1,.46,.29,.13,.07,.065,.03,.014], .00008, .91, .0016),
            'harp': ([1,.29,.44,.12,.03,.09,.055,.02], .000035, 1.85, .0008),
            'glass': ([1,.33,.12,.076,.044], .0014, 1.11, .0022),
        }[kind]
        for k, a in enumerate(amps,1):
            phase = p*k*(1+stretch*(k*k-1))
            env = np.exp(-decay*t*(.55+.39*k)*(hz/350)**.28)
            y += a*env*(.62*np.sin(phase)+.38*np.sin(phase*(1+gap)))
        if kind == 'glass':
            y += .28*np.sin(2.713*p)*np.exp(-t*5) + .10*np.sin(5.407*p)*np.exp(-t*11)
        else:
            n = min(len(t), round(.06*SR))
            y[:n] += .055*noise(t[:n],note,280,2800)*np.exp(-90*t[:n])
        attack = .003 if kind == 'harp' else .008
        release = min(.32, seconds*.36)
    elif kind in ('bow', 'alto', 'choir', 'spicc', 'horn'):
        short = kind == 'spicc'
        attack, release, bright = {
            'bow': (.36,.41,.50), 'alto': (.124,.23,.75), 'choir': (.48,.52,.18),
            'spicc': (.028,.09,.98), 'horn': (.084,.19,.77)
        }[kind]
        attack, release = min(attack,seconds*.37), min(release,seconds*.43)
        # Individual bow speeds and delayed vibrato keep the chord moving.
        for v, cents in enumerate((-.0046, .0002, .0041)):
            rate = 4.7 + .29*v + .14*(note%3)
            drift = .0036 * np.sin(TAU*rate*t+v) * (1-np.exp(-4*t))
            drift += .0015*np.sin(t*(3.6+v)+note) - .009*np.exp(-t*29)
            phase = TAU*hz*(t*(1+cents)+np.cumsum(drift)/SR) + v*.79
            for h in range(1, min(15, int(9000/hz)+1)):
                f = hz*h
                body = .67 + .65*np.exp(-((f-460)/175)**2) + .25*np.exp(-((f-1700)/500)**2)
                a = body/h**1.14 * (1 if h == 1 else bright)
                if kind == 'choir':
                    a = (.48*(h==1)+.49*np.exp(-((f-560)/150)**2)+.17*np.exp(-((f-1090)/185)**2))/h**.43
                elif kind == 'horn':
                    a = (1 if h == 1 else 1.42*np.exp(-h*.45)) * np.exp(-f/2600)
                y += a*np.sin(h*phase+.23*h*h)/2.15
        if short:
            y *= np.exp(-3.3*t)
        else:
            y *= .85+.15*np.sin(np.pi*t/seconds)**2
    elif kind in ('drum', 'skin', 'iron', 'brush'):
        attack, release = .002, .08
        if kind in ('drum','skin'):
            q = p+TAU*(1.19*(1-np.exp(-35*t))+.52*(1-np.exp(-160*t)))
            for ratio, a, fade in [(1,1,4),(1.52,.48,7),(2.14,.25,11),(2.61,.37,19),(3.51,.22,32)]:
                y += a*np.sin(ratio*q)*np.exp(-fade*t)
            y += .47*noise(t,note,90,1050)*np.exp(-t*29)
            y += .12*noise(t,note,1600,6100)*np.exp(-t*77)
        elif kind == 'iron':
            for i, r in enumerate([1,1.49,2.37,3.85,5.31,7.46,8.47]):
                y += np.sin(p*r)*np.exp(-t*(4+i*1.4))/(1+i*.37)
            y += .34*noise(t,note,750,6300)*np.exp(-42*t)
        else:
            y = noise(t,note,3200,8900)*np.exp(-t*9)
    else:
        raise ValueError(kind)
    y *= np.sin(np.minimum(1,t/attack)*np.pi/2)**2
    y *= np.sin(np.minimum(1,(seconds-t)/release)*np.pi/2)**2
    return y.astype('f')


def hall(dry, size, seed):
    """Circular convolution. Both the previous phrase and reverb cross bar 1."""
    frame = 131072
    t = np.arange(round(size*SR))/SR
    ir = noise(t,seed,145,5100)*np.exp(-6*t/size)*np.minimum(1,t/.048)**3
    ir *= .56/np.linalg.norm(ir)
    for ms,amp in [(31,.26),(47,.23),(72,-.18),(113,.13),(157,-.085)]:
        ir[round((ms+seed%13)*SR/1000)] += amp
    impulse = np.fft.rfft(ir,frame*2)
    wet = np.zeros(len(dry)+frame*2,dtype='f')
    for start in range(0,len(dry),frame):
        wet[start:start+2*frame] += np.fft.irfft(impulse*np.fft.rfft(dry[start:start+frame],2*frame))
    wet[:2*frame] += wet[len(dry):]
    return wet[:len(dry)]


class Piece:
    def __init__(self, name, bars, step, meter=6):
        self.name, self.step, self.meter = name, step, meter
        self.rng = np.random.default_rng(sum(map(ord,name)))
        self.mix = np.zeros((round(bars*step*meter*SR),2),dtype='f')

    def play(self, kind, at, pitch, vel, length=1, pan=0):
        dur = {'felt':3.8,'glass':3.5,'harp':2.3,'drum':1.7,'skin':1.,
               'iron':1.6,'brush':.58}.get(kind,round(length*self.step,3))
        tone = sample(kind,pitch,dur)
        pos = round((at*self.step+self.rng.uniform(-.009,.009))*SR) % len(self.mix)
        gain = vel*self.rng.uniform(.95,1.05)
        n = min(len(tone), len(self.mix)-pos)
        for channel, side in enumerate((-1,1)):
            data = tone * (gain*np.sqrt(1+side*pan))
            self.mix[pos:pos+n,channel] += data[:n]
            if n < len(data):
                self.mix[:len(data)-n,channel] += data[n:]

    def line(self, at, cell, kind, vel, transpose=0, pan=.12):
        notes = cell.split()
        for i, token in enumerate(notes):
            if token in ('.','-'):
                continue
            hold = 1
            while i+hold < len(notes) and notes[i+hold] == '.':
                hold += 1
            self.play(kind,at+i,int(token)+transpose,vel*(1 if i%3==0 else .76),hold+.22,pan)

    def bed(self, at, chord, vel, kind='bow'):
        bass, fifth, third, top = chord
        for i, n in enumerate((bass, fifth+12, third)):
            self.play(kind,at-.55+i*.12,n,vel*[1,.51,.68][i],self.meter+1.15,[0,-.49,.44][i])

    def save(self, wet=.42, size=2.8, rms=.146):
        dry = self.mix.mean(axis=1)
        for channel in (0,1):
            self.mix[:,channel] += wet*hall(dry,size,34+11*channel)
        self.mix -= self.mix.mean(axis=0)
        self.mix = .89*np.tanh(self.mix*(rms/.89/self.mix.std()))
        with sf.SoundFile(OUT/(self.name+'.ogg'),'w',SR,2,subtype='VORBIS',compression_level=.34) as out:
            for i in range(0,len(self.mix),4096):
                out.write(self.mix[i:i+4096])
        print(self.name, round(len(self.mix)/SR,2), 's  rms', round(float(self.mix.std()),3),
              'peak', round(float(np.max(abs(self.mix))),3),flush=True)
        sample.cache_clear()


# Bass, fifth, inner voice, colour tone.
D = (38,45,53,64)
B = (34,41,50,57)
F = (41,48,57,67)
C = (36,43,52,62)
G = (31,38,46,57)
A = (33,40,49,58)
Am = (33,40,48,55)
E = (39,46,55,62)
Ds = (38,45,54,64)
H = (35,42,50,57)
Gs = (31,38,47,57)
As = (33,40,49,59)
MOTIF = [
    '74 . 76 77 . 81','79 . 77 74 . .','72 . . 69 . 72','67 . . - 69 72',
    '74 . 76 77 . 74','69 . . - 65 69','70 . 69 67 . 65','64 . . - - 69',
]
ANSWER = [
    '81 . . 79 77 76','77 . . 74 . 69','72 . 74 77 . 81','79 . . - 76 77',
    '79 . 77 74 . 70','69 . 72 74 . 77','76 . 74 73 . 76','74 . . - - -',
]


def theme():
    s = Piece('pilgrim',64,.375)
    verse = [D,B,F,C,G,D,B,Am]
    reply = [D,B,F,C,G,D,A,D]
    middle = [B,C,Am,D,G,B,E,A]
    air = ['65 . 69 72 . 74','76 . 79 76 . 72','69 . 71 72 . .','74 . . - 69 72',
           '70 . . 69 67 65','62 . 65 69 . 70','67 . 70 74 . 75','76 . . 73 . 69']
    high = ['81 . 79 77 . 81','82 . 81 77 76 74','72 . 77 81 . 84','83 84 86 84 . 79',
            '82 . . 79 . 77','81 . 77 76 . 74','73 . 69 76 . 73','74 . . - - -']
    for bar,ch in enumerate(verse+reply+middle+verse+middle+reply+verse+reply):
        arc, i = divmod(bar,8)
        t = bar*6
        b,f,m,c = ch
        strength = [.54,.78,.89,.74,1,1.12,.69,.42][arc]
        s.play('felt',t,b,.48,pan=-.14)
        if arc != 7 or i < 6:
            s.bed(t,ch,.33*strength)
        for k,n in enumerate([b+12,f+12,m+12,c,f+12,m+12]):
            if k in ([1,3] if arc in (0,7) else [1,2,3,5] if arc in (1,3,6) else range(6)):
                s.play('harp',t+k,n,[.23,.29,.17,.28,.21,.14][k],pan=-.36+.09*k)
        melody = [MOTIF,ANSWER,air,MOTIF,air,high,MOTIF,ANSWER][arc][i]
        if arc in (0,1,5,6,7):
            s.line(t,melody,'felt',.56 if arc != 7 else .45,-12 if arc==6 else 0)
        if arc in (2,3,4,5):
            s.line(t,melody,'alto',.40 if arc!=5 else .32,-12 if arc in (2,3) else 0,-.13)
        if arc in (1,3,4,5):
            s.play('choir',t-.4,m+12,.23*strength,7,.27)
        if arc in (0,1,3,5,6) and i in (0,2,5,7):
            s.play('glass',t+(.06 if i==0 else 3),[86,81,84,79,82,81,77,76][i],.16,pan=.42)
        if arc in (4,5):
            s.play('drum',t,b,.26)
            s.play('spicc',t+3,f,.34,1.74,-.24)
        if i in (3,7) and arc != 7:
            s.play('felt',t+4.53,f+24,.21,pan=-.57)
        if arc==7 and i==7:
            s.play('glass',t+3,69,.24,pan=-.2)
    s.save(.52,3.42)


def pursuit(name):
    # Eight-note accents in 3+3+2 against four, a lopsided 5/4 march for
    # the gatekeeper, and a compound-meter tutti at the thirteenth seat.
    meter, step, changes, accents = {
        'echoes': (8,.235,[D,B,G,A,D,F,C,Am,B,C,D,D,G,B,A,A],[0,3,6]),
        'iron_gate': (10,.282,[D,D,E,D,B,G,E,A,D,C,B,A,G,E,D,A],[0,4,6]),
        'empty_seat': (6,.202,[D,B,C,Am,D,B,G,A,F,C,G,D,B,E,A,A],[0,3]),
    }[name]
    gate = name == 'iron_gate'
    last = name == 'empty_seat'
    s = Piece(name,48 if last else 32,step,meter)
    fanfare = [74,77,79,76,81,77,74,73,77,79,82,81,79,77,76,73]
    for bar,ch in enumerate(changes*(3 if last else 2)):
        t = bar*meter
        arc, i = divmod(bar,16)
        b,f,m,c = ch
        lead = {D:74,B:77,F:81,C:79,G:70,E:75,A:73,Am:72}[ch]
        if last:
            lead = fanfare[i]
        if bar%8==0:
            s.play('iron',t,50,.46,pan=.23)
            s.play('glass',t,74,.42,pan=-.38)
        s.bed(t,ch,.32 if not gate else .39,'choir' if last else 'bow')
        for k in range(meter):
            accent = k in accents
            if gate and k in (2,3,8) and i%4!=3:
                continue
            if k in accents or (i%4==3 and k==meter-1):
                s.play('drum' if k==0 or gate else 'skin',t+k,34 if k==0 else 41,
                       .92 if k==0 else .55)
            bass = b if accent else [b+12,f,f+12,b+12][(k+i//4)%4]
            s.play('spicc',t+k,bass,.89 if accent else .53,1.56 if accent else 1.03,-.22)
            if not gate or arc:
                s.play('spicc',t+k+.05,[m,f+12,b+12,m+12][k%4],
                       .56 if accent else .34,1.27,.39)
            if not accent and k%2 and (not gate or arc):
                s.play('brush',t+k,60,.056,pan=.39)
            if gate and k in (4,9):
                s.play('iron',t+k,45 if k==4 else 57,.26 if k==4 else .14,pan=-.34)
            if (arc or i%8>=4) and k in (meter-2,meter-1):
                s.play('skin',t+k+.5,48 if k==meter-2 else 45,.24,pan=.34)
        if gate:
            # Low calls alternate with a high, almost stationary reply.
            for k,n in enumerate([b+12,m,f+12]):
                s.play('horn',t+k*.092,n,[.52,.31,.28][k],3.4 if i%2==0 else 1.8,.18)
            if i%2 or arc:
                s.line(t+4, '74 . 75 74 . 69' if ch==D else f'{lead} . . {lead-12} . .','alto',.38,-12,-.33)
            if i%4==2:
                s.play('glass',t+6,lead,.47,pan=.37)
        elif last:
            s.play('horn',t,lead-12,.39,4.8,.12)
            s.play('choir',t-.4,lead,.42,6.8,-.23)
            if arc!=1 or i>=8:
                s.line(t, ['74 . 76 77 . 81','82 . 81 77 . .','79 . 76 74 . 72','76 . . 72 . 69'][i]
                       if i<4 else f'{lead} . . {m+12} . {f+24}', 'alto',.37,0,.3)
            if arc==2 or i%8==7:
                s.play('iron',t+3,62,.19,pan=.48)
                s.play('felt',t,lead+12,.27,pan=-.36)
        else:
            line = ['74 . 76 77 . . 81 .','82 . 81 77 . 74 . .','79 . . 77 . 74 70 .','73 . . - 69 . 76 .',
                    '77 . 76 74 . . 69 .','72 . . 77 . 79 81 .','79 . 76 72 . . 74 .','76 . . - - 69 72 .']
            part = line[i] if i<8 else f'{lead} . . {m+12} . . {f+24} .'
            s.line(t,part,'alto',.47,-12 if arc==0 else 0)
            if arc or i%4==3:
                s.play('felt',t+3,lead,.37,pan=-.46)
                s.play('harp',t+6,c,.36,pan=.47)
    s.save(.33,2.1,.16)


def stage():
    # The director's waltz. A music box answers its own tune one bar later.
    s = Piece('curtain',32,.286)
    chords = [D,A,D,F,G,D,E,A,B,F,C,Am,G,D,A,D]
    steps = ['74 . 76 77 76 74','73 . 69 64 . -','65 69 74 77 . 81','84 . 81 77 . -',
             '82 . 81 79 77 76','77 . 74 69 . 65','67 70 75 79 . 82','81 . 76 73 . 69']
    for i,ch in enumerate(chords*2):
        t = i*6
        b,f,m,c = ch
        s.play('felt',t,b,.66,pan=-.12)
        s.play('spicc',t,b,.67,2.1)
        for off in [2,4]:
            for n in (m,f+12,c):
                s.play('spicc',t+off,n,.31 if off==2 else .22,1.2,.35)
            s.play('brush',t+off,70,.06,pan=-.28)
        s.line(t,(steps+ANSWER)[i%16],'glass',.37,pan=-.24)
        if i%16>0:
            s.line(t,(steps+ANSWER)[(i-1)%16],'harp',.16,-12,.47)
        if i>=16:
            s.line(t,(steps+ANSWER)[i%16],'alto',.36,-12,.19)
        if i%8==7:
            s.play('skin',t+4,51,.39)
            s.play('skin',t+5.5,47,.24)
    s.save(.4,2.36)


def ending(name):
    # The same question resolves in D major, turns upside down, or falls
    # silent before the last D. The rite cadences on both 8 and 12 seconds.
    changes, step, melody = {
        'throne': ([Ds,Gs,H,As,Gs,Ds,Gs,As,H,Gs,Ds,As,Gs,Ds,As,Ds],.42,[
            '74 . 76 78 . 81','83 . 81 79 . .','78 . 76 74 . 78','76 . . - - 69',
            '71 . 74 79 . 83','81 . . 78 . 74','76 . 74 71 . 74','73 . . . - -',
            '78 . 81 83 . 86','86 . 83 81 . 79','78 . . 76 . 74','76 . 81 85 . .',
            '83 . 81 79 . 76','78 . . 74 . 69','73 . 76 81 . .','74 . . . - -']),
        'mirror': ([D,E,G,A,D,C,B,Am,G,E,D,B,G,E,A,D],.465,[
            '74 . 72 70 . 69','67 . . 63 . 62','65 . 63 62 . 58','61 . . - - -',
            '62 . 64 65 . 69','67 . 64 60 . .','58 . 62 65 . 69','64 . . - - -',
            '70 . 69 67 . 65','63 . . 62 . 58','57 . 60 62 . 65','69 . . 70 . .',
            '67 . 65 62 . 58','63 . . - 62 60','61 . . 64 . .','62 . . - - -']),
        'sword': ([D,B,F,C,G,D,B,Am,F,C,B,D,G,B,A,Ds],.408,MOTIF+[
            '69 . 72 77 . 81','79 . 76 72 . .','74 . 77 81 . 82','81 . . - 77 76',
            '74 . 70 67 . 65','62 . . 65 . 69','73 . . - - -','74 . . . - -']),
        'vigil': ([D,B,G,D,B,Ds],1/3,[
            '62 . 64 65 . 69','70 . 74 77 . 81','79 . 77 74 . 70','69 . 74 81 . .',
            '82 . 81 77 . 74','78 . . 81 . 86'])
    }[name]
    s = Piece(name,len(changes),step)
    for i,ch in enumerate(changes):
        t = i*6
        b,f,m,c = ch
        if name=='throne':
            s.bed(t,ch,.43,'bow')
            s.play('choir',t-.42,m+12,.34,7,.44)
            s.line(t,melody[i],'alto',.4,-12,-.23)
            s.line(t,melody[i],'glass',.24)
            for k,n in enumerate([b+12,f+12,m+12,c,f+12,m]):
                s.play('harp',t+k,n,.24,pan=(k-3)*.15)
        elif name=='mirror':
            s.bed(t,ch,.38,'choir')
            s.play('bow',t-.8,b,.33,7.5)
            s.line(t,melody[i],'felt',.44,pan=-.32)
            s.line(t+1.5,melody[i],'glass',.13,12,.56)
            s.play('harp',t+3,f,.27,pan=.24)
        elif name=='sword':
            if 3<=i<14:
                s.bed(t,ch,.25+.14*np.sin((i-3)*np.pi/11))
                s.line(t,melody[i],'alto',.28,-12,-.33)
            s.line(t,melody[i],'felt',.52)
            s.play('felt',t,b,.43,pan=-.24)
            for k,n in enumerate([f,m,c]):
                s.play('felt',t+1+k,n,.24,pan=-.3)
            if i==15:
                s.play('glass',t+2,86,.16,pan=.27)
        else:
            s.bed(t,ch,.48,'choir')
            s.line(t,melody[i],'glass',.33)
            s.line(t+.5,melody[i],'harp',.32,-12,-.44)
            s.play('bow',t,b,.26,6)
    s.save(.61,3.6,.133)


if __name__ == '__main__':
    for key in sys.argv[1:] or ['pilgrim','echoes','curtain','iron_gate','empty_seat','vigil','throne','mirror','sword']:
        if key=='pilgrim':
            theme()
        elif key=='curtain':
            stage()
        elif key in ('echoes','iron_gate','empty_seat'):
            pursuit(key)
        else:
            ending(key)
