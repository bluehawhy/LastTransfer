"""Scores and synthesis for LastTransfer. No samples or external MIDI.

Usage: python tools/audio/compose.py (NumPy, FFmpeg/libmp3lame)
"""
from dataclasses import dataclass
from pathlib import Path
import json
import math
import subprocess

import numpy as np

SR = 44_100
TAU = math.tau
ROOT = Path(__file__).resolve().parents[2] / 'web' / 'audio'

@dataclass(frozen=True)
class Score:
    title: str
    bpm: int
    beats: int
    root: int
    mode: tuple
    chords: tuple
    chime: str
    phrase: tuple
    pulse: tuple
    drum: tuple

MINOR = (0, 2, 3, 5, 7, 8, 10)
DORIAN = (0, 2, 3, 5, 7, 9, 10)
PHRYGIAN = (0, 1, 3, 5, 7, 8, 10)
HARMONIC = (0, 2, 3, 5, 7, 8, 11)
SCORES = {
    'gwangju': Score('무등, 마지막 새벽', 76, 4, 39, DORIAN,
                    (0, 3, 5, 2), 'wood', ((0,.00),(4,1.50),(2,2.75),(1,3.50)),
                    (0,2.50), (0,3.5)),
    'daejeon': Score('엑스포 제어선', 102, 4, 38, MINOR,
                    (0, 0, 5, 6), 'pulse', ((0,.50),(3,1.25),(7,2.00),(5,2.75),(4,3.50)),
                    (0,.75,1.75,2.50,3.50), (0,2.50)),
    'busan-city': Score('광안 방벽', 110, 4, 36, PHRYGIAN,
                      (0, 1, 6, 1), 'horn', ((-2,.75),(-1,1.50),(2,2.50),(0,3.25)),
                      (0,1.50,3), (0,1.50,2.50,3.50)),
    'daegu': Score('달구벌 철제 터널', 89, 4, 35, HARMONIC,
                   (0, 2, 5, 4), 'iron', ((0,.00),(2,2),(6,3.25)),
                   (0,1.75,2.50), (0,2,3.25)),
    'incheon': Score('송도 수로의 안개', 72, 3, 42, PHRYGIAN,
                     (0, 5, 1, 0), 'glass', ((0,.00),(7,1.33),(1,2.33)),
                     (0,1.66), (0,2.50)),
    'seoul-city': Score('남산 아래, 환승', 116, 4, 45, MINOR,
                        (0, 5, 3, 6), 'pulse', ((0,.25),(2,.75),(0,1.75),(5,2.50),(4,3.25)),
                        (0,1.50,2.25,3.50), (0,.75,2,3)),
    'busan': Score('김해 야적장', 84, 4, 43, DORIAN,
                   (0, 2, 3, 6), 'iron', ((-2,.00),(0,1.25),(5,1.75),(6,3.00)),
                   (0,1,2.75), (0,1.66,3)),
    'capital': Score('마지막 광역 배차', 94, 5, 37, HARMONIC,
                     (0, 5, 3, 4), 'glass', ((0,.00),(2,1.25),(7,2.50),(4,3.50),(6,4.33)),
                     (0,1.50,2.50,4), (0,2.25,3.50,4.50)),
}


def timeline(seconds):
    return np.arange(max(1, round(seconds * SR)), dtype=np.float32) / SR


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def smooth(t, start, end):
    x = np.clip((t - start) / max(end - start, .0001), 0, 1)
    return x*x*(3-2*x)


def note(key, seconds, voice, seed=0):
    t = timeline(seconds)
    f = hz(key)
    p = TAU*f*t
    tail = 1-smooth(t, max(.02, seconds*.72), seconds)
    if voice == 'pad':
        signal = (.76*np.sin(p+.54*np.sin(t*2.0+seed))
                  + .15*np.sin(p*2.01+.6*np.sin(t))
                  + .08*np.sin(p*3.005))
        return signal*smooth(t,0,.32)*tail
    if voice == 'bass':
        return (.78*np.sin(p)+.19*np.sin(p*2)+.055*np.sin(p*4))*smooth(t,0,.05)*tail
    if voice == 'pulse':
        return np.sin(p+.84*np.exp(-t*8)*np.sin(2*p))*smooth(t,0,.012)*np.exp(-t*4.8)*tail
    if voice == 'wood':
        return (np.sin(p)+.27*np.sin(2.008*p)*np.exp(-t*12)+
                .17*np.sin(3.75*p)*np.exp(-t*21))*np.exp(-t*4.9)*smooth(t,0,.008)*tail
    if voice == 'horn':
        return (.73*np.sin(p)+.24*np.sin(p*2.003)+.12*np.sin(p*3.008))*(
                .9+.1*np.sin(t*24))*smooth(t,0,.14)*np.exp(-t*1.15)*tail
    if voice == 'iron':
        return (.72*np.sin(p)+.27*np.sin(2.76*p)*np.exp(-t*6.3)+
                .18*np.sin(5.439*p)*np.exp(-t*21))*np.exp(-t*3.3)*smooth(t,0,.004)*tail
    if voice == 'glass':
        return (np.sin(p+.42*np.sin(p*2.01))+ .13*np.sin(p*3.93))*np.exp(-t*2.8)*smooth(t,0,.03)*tail
    raise ValueError(voice)


def noise(seconds, seed, colors):
    t = timeline(seconds)
    rng = np.random.default_rng(seed)
    f=np.fft.rfftfreq(len(t),1/SR)
    spec=np.fft.rfft(rng.uniform(-1,1,len(t)))
    shaping=np.zeros(len(f))
    for center,width,volume in colors:
        shaping += volume*np.exp(-.5*((f-center)/width)**2)
    draw=np.fft.irfft(spec*shaping,n=len(t)).astype(np.float32)
    return draw / max(.00001, (np.mean(draw**2)**.5)*2.65)


def sweep(seconds, a,b, power=1, bite=0):
    t=timeline(seconds)
    f=b+(a-b)*(1-t/seconds)**power
    p=TAU*np.cumsum(f)/SR
    return (np.sin(p)+bite*np.sin(2.003*p))*(smooth(t,0,.016))*(1-smooth(t,seconds*.6,seconds))


class Mix:
    def __init__(self, seconds, loop=False, exact=True):
        count=round(seconds*SR)
        if loop and exact: count=round(count/1152)*1152
        self.data=np.zeros((count,2),dtype=np.float32)
        self.loop=loop
        self.seconds=count/SR

    def add(self, sound, seconds=0, gain=1, pan=0):
        count=len(self.data)
        start=round(seconds*SR)
        if self.loop:
            start%=count
        if start>=count:return
        end=min(count,start+len(sound))
        gain=np.array([gain*math.cos((pan+1)*TAU/8),gain*math.sin((pan+1)*TAU/8)],dtype=np.float32)
        self.data[start:end] += sound[:end-start,None]*gain
        remain=len(sound)-(end-start)
        if self.loop and remain>0:
            assert remain<count
            self.data[:remain] += sound[-remain:,None]*gain

    def space(self, reflections):
        original=self.data.copy()
        for dt,g,pan in reflections:
            n=round(dt*SR)
            echo=original[:,::-1]*np.array([g*(1-pan),g*(1+pan)])
            if self.loop:
                self.data += np.roll(echo,n,axis=0)
            elif n<len(echo):
                self.data[n:] += echo[:-n]

    def finish(self, rms, max_peak):
        amp=10**(rms/20)/max(1e-5,np.sqrt(np.mean(self.data**2)))
        peak=max(1e-5,np.max(np.abs(self.data)))
        self.data*=min(amp,max_peak/peak)
        if not self.loop:
            cut=min(1000,len(self.data)//2)
            self.data[-cut:]*=np.linspace(1,0,cut)[:,None]
        return self.data


def degree(score, index, octaves=0):
    return score.root+score.mode[index%7]+12*(index//7+octaves)


def music(score, seed):
    bars=12
    m=Mix(bars*score.beats*60/score.bpm,loop=True)
    beat=m.seconds/(bars*score.beats)
    thump=sweep(.38,104,37,3,.17)*np.exp(-timeline(.38)*10)
    brush=noise(.19,seed+10,[(3100,1700,.37),(800,410,1)])*np.exp(-timeline(.19)*17)
    rumble=noise(m.seconds,seed,[(64,38,1),(147,66,.11),(720,105,.018)])
    t=timeline(m.seconds)
    bed=(.71+.18*np.sin(t*TAU/m.seconds*3)+.09*np.cos(t*TAU/m.seconds*5))
    m.add(rumble*bed, gain=.057)
    for bar in range(bars):
        chord=score.chords[(bar//2)%4] if bar<8 else score.chords[(bar+1)%4]
        basis=bar*score.beats*beat
        if bar%2==0:
            for step,pan,amp in [(0,-.29,.145),(2,.49,.095),(4,-.54,.082),(8,.28,.04)]:
                m.add(note(degree(score,chord+step),beat*(score.beats*2+.43),'pad',bar+seed),
                      basis,gain=amp,pan=pan)
        for j,at in enumerate(score.pulse):
            bass=degree(score,chord+ (4 if j==len(score.pulse)-1 and bar%2 else 0),-1)
            m.add(note(bass, beat*(.73 if j else 1.12),'bass'),
                  basis+beat*at,gain=.21 if not j else .10,pan=.02)
        for j,at in enumerate(score.drum):
            m.add(thump,basis+at*beat,gain=.13 if j==0 else .058,pan=-.02)
        for j in range(1,score.beats):
            if (j+bar+seed)%3==0 or score.bpm>99:
                at=(j-.25 if seed%2 else j+.42)*beat
                m.add(brush,basis+at,gain=.025 if score.bpm>100 else .018,pan=(-1)**j*.51)
        for j,(step,at) in enumerate(score.phrase):
            if bar==0 and j>1:continue  # leave room for the initial PA notes
            if bar%4==3 and j%2==0:continue
            lift=chord if bar in (4,5,8,9) else 0
            key=degree(score,step+lift,2 if score.chime not in ('horn','glass') else 1)
            m.add(note(key,beat*(1.31 if score.chime in ('glass','horn') else .72),score.chime),
                  basis+at*beat,gain=.086 if j==0 else .049,pan=(-1)**(j+bar)*.27)
        if bar in (0,6):
            # One shared, three-note station motif, transposed for each line.
            for j,offset in enumerate((0,5,4)):
                m.add(note(degree(score,offset,2),.73,'glass'),basis+j*beat*.38,
                      gain=.083 if j==0 else .048,pan=-.26+.28*j)
        if bar in (3,7,11):
            at=basis+beat*(score.beats-.8)
            drag=noise(.84,seed+bar,[(260,140,1),(1870,405,.45)])
            m.add(drag*smooth(timeline(.84),0,.45)*(1-smooth(timeline(.84),.54,.84)),at,.042,.42)
    echoes = [(.065,.09,-.33),(.148,.066,.42),(.25,.047,-.48),(.42,.035,.50)]
    if score.chime in ('glass','horn'): echoes += [(beat*.49,.075,.48),(beat*.78,.045,-.25)]
    m.space(echoes)
    m.finish(-22.2,.34)
    # Short equal-power-like transition between the encoded edges. The
    # artwork's individual voices already wrap across the exact same bar.
    fade=192
    edge=(m.data[:fade][::-1]+m.data[-fade:])/2
    w=np.linspace(0,1,fade)[:,None]
    m.data[-fade:]=m.data[-fade:]*(1-w)+edge*w
    m.data[:fade]=m.data[:fade]*w+edge[::-1]*(1-w)
    return m


FX = {
    'dispatch': 1.42, 'build': .69, 'upgrade': .86, 'unlock': 1.02,
    'hit': .27, 'breach': .83, 'tower-lost': .96, 'boss-arrival': 1.68,
    'boss-down': 1.34, 'reward': .94, 'clear': 2.55, 'failed': 2.18,
}


def effect(key, seconds):
    m=Mix(seconds)
    def chime(pitches, gap, start, voice='iron', volume=.33, length=.61):
        for i,p in enumerate(pitches):
            m.add(note(p,length,voice),start+gap*i,volume*(.90**i),-.24 if i%2 else .23)
    def crash(start, length, a,b, gain):
        t=timeline(length)
        scrap=noise(length,712+round(start*200),[(118,86,1),(1040,500,.5),(3740,1130,.3)])
        m.add(scrap*np.exp(-t*5.3)*smooth(t,0,.01),start,gain*.62,-.19)
        m.add(sweep(length,a,b,2.4,.28)*np.exp(-t*4),start,gain,.08)
    if key=='dispatch':
        chime([61,68,66],.18,.02,'glass',.36,.84)
    elif key=='build':
        crash(.02,.47,168,70,.36)
        chime([52,66,72],.074,.055,'iron',.28,.36)
    elif key=='upgrade':
        chime([56,61,68,73],.126,.008,'pulse',.35,.43)
        m.add(sweep(.70,89,181,1.3,.37),.018,.15,-.09)
    elif key=='unlock':
        chime([60,67,72,76],.132,.02,'glass',.32,.54)
    elif key=='hit':
        crash(.008,.15,113,44,.27)
    elif key=='breach':
        chime([71,65,53],.126,.02,'pulse',.31,.42)
        m.add(sweep(.62,213,77,1.3,.65),.03,.20)
    elif key=='tower-lost':
        crash(.018,.71,144,41,.48)
        crash(.26,.58,103,37,.28)
        chime([50,43],.18,.12,'iron',.23,.52)
    elif key=='boss-arrival':
        for at in (.05,.53):
            m.add(sweep(.61,107,74,2.3,.65),at,.40)
            m.add(sweep(.74,384,135,.95,.27),at,.18,.21)
        chime([42,49,46],.32,.32,'horn',.29,.64)
    elif key=='boss-down':
        crash(.01,.80,142,35,.64)
        chime([40,47,52,55],.113,.24,'iron',.35,.78)
    elif key=='reward':
        chime([68,73,77],.118,.01,'glass',.30,.54)
    elif key=='clear':
        chime([61,64,68,73,76,80],.143,.058,'glass',.42,1.30)
        for p in (37,49,56,68):
            m.add(note(p,1.45,'pad'),.56,.18,.07)
    elif key=='failed':
        chime([65,60,53,48],.31,.04,'horn',.39,1.03)
        m.add(sweep(1.31,101,43,1.5,.15),.64,.22,-.09)
    else:
        raise ValueError(key)
    m.space([(.055,.105,.14),(.135,.077,.33),(.31,.062,-.45)])
    m.finish(-22 if key=='hit' else -16.4,.72)
    return m


def write(mix, file, rate):
    pcm=(np.clip(mix.data,-1,1)*32767).astype('<i2')
    subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-f','s16le',
                    '-ar',str(SR),'-ac','2','-i','pipe:0','-map_metadata','-1',
                    '-c:a','libmp3lame','-b:a',rate,'-id3v2_version','0',str(ROOT/file)],
                   input=pcm.tobytes(),check=True)


def main():
    ROOT.mkdir(exist_ok=True)
    manifest = {'score': {}, 'fx': {}}
    for i,(key,score) in enumerate(SCORES.items()):
        m=music(score,739+19*i)
        filename=key+'.mp3'
        write(m,filename,'80k')
        manifest['score'][key]={'file': filename, 'title': score.title, 'bpm': score.bpm,
           'beats': score.beats, 'samples': len(m.data), 'rate': SR}
    for key,seconds in FX.items():
        m=effect(key,seconds)
        filename='fx-'+key+'.mp3'
        write(m,filename,'64k')
        manifest['fx'][key]=filename
    (ROOT/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
    print('Tracks and effects, bytes:',sum(p.stat().st_size for p in ROOT.glob('*.mp3')))


if __name__=='__main__':
    main()
