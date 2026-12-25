#!/usr/bin/env python3
"""Original, deterministic small sound source bank for LUNA: Dev Mode.

All sounds use mathematical synthesis, no external recordings or music.
Requires NumPy/SciPy only during offline generation; the game uses WAVs.
"""
from pathlib import Path
import argparse
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

SR = 48000
TAU = 2*np.pi
SEED = 25122026

def time(d):
    return np.arange(round(SR*d), dtype=np.float64)/SR

def smooth(x):
    x=np.clip(x,0,1)
    return x*x*(3-2*x)

def env(t,a,decay,release=.025):
    return smooth(t/max(a,1/SR))*np.exp(-np.maximum(0,t-a)/decay)*smooth((t[-1]-t)/release)

def band(x, hz, high=None, order=2):
    f=(hz,high) if high is not None else hz
    typ='bandpass' if high is not None else 'lowpass'
    return sosfilt(butter(order,f,btype=typ,fs=SR,output='sos'),x)

def osc(f,t):
    return np.sin(TAU*np.cumsum(np.broadcast_to(f,t.shape))/SR)

def norm(x,peak=.6):
    x=np.asarray(x,dtype=np.float64)
    return x*min(12,peak/max(1e-9,np.max(np.abs(x))))

def gentle_echo(x, delay=.057, amount=.14):
    n=round(delay*SR); y=np.array(x,copy=True)
    if n<len(y): y[n:]+=amount*x[:-n]
    return y

def white(rng,t):
    return rng.normal(0,1,t.size)

def step(seed,surface='grass',heavy=False):
    r=np.random.default_rng(seed); t=time(.24 if not heavy else .42)
    f0=(109 if not heavy else 64)*np.exp(-t/.065)+(39 if not heavy else 30)
    thump=osc(f0,t)*env(t,.004,.035 if not heavy else .079)*(.25 if not heavy else .67)
    puff=band(white(r,t),130,1100)*env(t,.002,.025)*.37
    if surface=='grass':
        # Short leaf/grain scrapes, not broadband static.
        grain=np.zeros(t.size)
        for k in range(18):
            start=r.uniform(.003,.092); length=r.uniform(.010,.048)
            u=t-start; mask=(u>=0)&(u<length); e=np.zeros_like(t)
            e[mask]=np.sin(np.pi*np.clip(u[mask]/length,0,1))**1.6
            source=band(white(r,t),r.uniform(1300,2300),r.uniform(4300,7200))
            grain+=source*e*r.uniform(.06,.23)
        detail=band(white(r,t),350,1800)*env(t,.004,.048)*.28+grain
    elif surface=='stone':
        detail=band(white(r,t),1800,7300)*env(t,.001,.014)*.55
        detail+=sum(.041*osc(f,t)*env(t,.001,.021) for f in [570,1010,1950])
    else:
        detail=band(white(r,t),240,870)*env(t,.002,.055)*.37
    return norm(thump+puff+detail,.58 if not heavy else .74)

def splash(seed,huge=False):
    r=np.random.default_rng(seed); t=time(.64 if huge else .28)
    out=band(white(r,t),260,5300)*env(t,.007,.10 if huge else .053)*.55
    out+=band(white(r,t),120,650)*env(t,.006,.11)*.30
    for k in range(7 if huge else 4):
        start=r.uniform(.01,.30 if huge else .11); u=t-start
        f=r.uniform(440,1350); phase=TAU*(f*np.maximum(u,0)+300*np.maximum(u,0)**2)
        bubble=np.sin(phase)*np.exp(-np.maximum(u,0)/r.uniform(.020,.063))*smooth(u/.005)
        out+=bubble*r.uniform(.05,.20)
    return norm(out,.67)

def drop(seed,material):
    r=np.random.default_rng(seed); t=time(.34 if material=='wood' else .48)
    if material=='wand':
        # Core wooden contact and a restrained glass/moonstone resonance.
        y=osc(180*np.exp(-t/.04)+56,t)*env(t,.0015,.024)*.45
        y+=band(white(r,t),420,5000)*env(t,.001,.025)*.40
        for f,g,d in [(690,.16,.105),(1042,.10,.082),(1537,.073,.043),(2180,.050,.037)]:
            y+=osc(f*(1+.004*np.exp(-t/.03)),t)*env(t,.002,d)*g
        u=t-.082;y+=np.sin(TAU*310*np.maximum(u,0))*smooth(u/.003)*np.exp(-np.maximum(u,0)/.019)*.07
    elif material=='glass':
        y=band(white(r,t),400,4600)*env(t,.002,.020)*.25
        for f,g,d in [(505,.25,.105),(821,.14,.066),(1490,.10,.045),(2403,.06,.032)]:
            y+=osc(f,t)*env(t,.001,d)*g
    elif material=='food':
        y=osc(105*np.exp(-t/.035)+42,t)*env(t,.005,.032)*.46
        y+=band(white(r,t),200,1400)*env(t,.003,.026)*.32
    else:
        y=osc(105*np.exp(-t/.055)+70,t)*env(t,.001,.033)*.5+band(white(r,t),460,2200)*env(t,.002,.030)*.32
    return norm(y,.62)

def voice(seed,variant):
    r=np.random.default_rng(seed)
    # Distinct short original non-verbal expressions. Formants are simply
    # synthetic resonances; no human or character recordings are used.
    specs=[
        (.245,380,130,640,1650,.12), # airy, raised "huh"
        (.31,470,-110,900,2020,.07), # clear bell-like question
        (.235,285,215,710,1980,.15), # playful little squeak
        (.36,360,38,570,1450,.25), # warm rounded ooh
        (.29,510,-170,670,2350,.10), # pixie chirrup
    ]
    d,start,delta,f1,f2,breath=specs[variant]; t=time(d)
    glide=start+delta*np.sin(np.pi*np.clip(t/(d*.9),0,1)*.62)+6*np.sin(TAU*6*t)
    phase=TAU*np.cumsum(glide)/SR
    source=np.zeros_like(t)
    for n in range(1,12):
        f=glide*n
        shape=.075/n + .98*np.exp(-.5*((f-f1)/170)**2)/n + .54*np.exp(-.5*((f-f2)/290)**2)/n
        source+=shape*np.sin(n*phase+r.uniform(-.15,.15))
    envelope=env(t,.018,d*.45,.050)
    y=source*envelope+band(white(r,t),1150,5400)*envelope*breath*.28
    y=gentle_echo(y,.037,.07)
    return norm(y,.62)

def pop(seed,variant):
    r=np.random.default_rng(seed); t=time(.54)
    water=splash(seed+150,False); y=np.zeros_like(t); y[:len(water)] += water*.37
    v=voice(seed+200,variant); n=round(.045*SR); y[n:n+len(v)]+=v*.62
    # A tiny unique glass ping after the expression, not a score quotation.
    u=t-.105; f=(890+variant*63)
    y+=np.sin(TAU*(f*np.maximum(u,0)+68*np.maximum(u,0)**2))*smooth(u/.004)*np.exp(-np.maximum(u,0)/.048)*.10
    return norm(y,.69)

def ambience(seed,kind='lake',duration=8.0):
    r=np.random.default_rng(seed); t=time(duration)
    # Seamless periodic noise created in the frequency domain; all modulation
    # oscillators complete integer periods, so no loop-edge click.
    def periodic(low,high):
        n=t.size; f=np.fft.rfftfreq(n,1/SR)
        z=r.normal(size=f.size)+1j*r.normal(size=f.size)
        mask=np.exp(-.5*((np.log(np.maximum(f,1.,))/np.log(2)-np.log2(np.sqrt(low*high)))/(.5*np.log2(high/low)))**2)
        z[0]=0; z[-1]=z[-1].real
        y=np.fft.irfft(z*mask,n=n)
        return y/max(1e-9,y.std())
    low=periodic(85,440)
    middle=periodic(380,2450)
    high=periodic(1900,6200)
    sway=.75+.20*np.sin(TAU*t/duration)+.06*np.sin(TAU*3*t/duration+.6)
    if kind=='lake':
        mid=.046*middle*sway + .029*low + .012*high
        side=periodic(420,2600)*.012*(.9+.1*np.cos(TAU*t/duration))
        # gentle little circular ripples away from loop boundaries
        for at in [.83,2.25,4.58,6.90]:
            sound=splash(seed+int(at*100),False)*r.uniform(.024,.044)
            n=round(at*SR); mid[n:n+len(sound)]+=sound
    else:
        mid=.042*low*sway+.020*middle*sway+.009*high
        side=.012*periodic(350,2500)
    return np.stack([mid+side,mid-side],axis=1)

def write(path,x):
    path.parent.mkdir(parents=True,exist_ok=True)
    import wave
    a=np.asarray(x); pcm=np.round(np.clip(a,-1,1)*32767).astype('<i2')
    with wave.open(str(path),'wb') as w:
        w.setnchannels(1 if a.ndim==1 else a.shape[1]); w.setsampwidth(2);w.setframerate(SR);w.writeframes(pcm.tobytes())

def sequence(items,gap=.42):
    out=[]
    for i,x in enumerate(items):
        if i:out.append(np.zeros(round(gap*SR)))
        out.append(x)
    return np.concatenate(out)

def main():
    ap=argparse.ArgumentParser();ap.add_argument('--out',type=Path,required=True);a=ap.parse_args();out=a.out
    bank=out/'sources'
    samples={}
    for surface in ['grass','stone']:
        for i in range(3): samples[f'step_{surface}_{i+1}']=step(SEED+i*17,surface)
    samples['step_heavy']=step(SEED+79,'grass',True)
    for i in range(2): samples[f'splash_{i+1}']=splash(SEED+91+i)
    for mat in ['wand','glass','food','wood']: samples[f'drop_{mat}']=drop(SEED+123,mat)
    for i in range(5):
        samples[f'luna_voice_{i+1}']=voice(SEED+200+i,i)
        samples[f'clone_pop_{i+1}']=pop(SEED+400+i,i)
    samples['lake_ambience']=ambience(SEED+500,'lake')
    samples['meadows_ambience']=ambience(SEED+600,'meadows')
    for name,wav in samples.items(): write(bank/f'{name}.wav',wav)
    write(out/'01_luna_five_voices.wav',sequence([samples[f'luna_voice_{i+1}'] for i in range(5)],.55))
    write(out/'02_duplicate_five_reactions.wav',sequence([samples[f'clone_pop_{i+1}'] for i in range(5)],.63))
    write(out/'03_materials.wav',sequence([samples['step_grass_1'],samples['step_grass_2'],samples['step_grass_3'],samples['step_stone_1'],samples['step_stone_2'],samples['step_heavy'],samples['drop_wand'],samples['drop_glass'],samples['drop_food'],samples['splash_1']],.28))
    # The audition is intentionally background-only, with a small step and splash
    # sequence at the second half, so the user can hear the balance in context.
    water=samples['lake_ambience'].copy()
    for where,key,gain in [(3.7,'step_grass_1',.17),(4.12,'step_grass_2',.17),(4.55,'splash_1',.22),(5.2,'clone_pop_1',.26)]:
        x=samples[key]; n=round(where*SR); water[n:n+len(x)]+=x[:,None]*gain
    write(out/'04_lake_audition.wav',water)
    for name,wav in samples.items():
        assert np.isfinite(wav).all() and np.max(np.abs(wav))<.99, name
    print('original sources:',len(samples),'auditions:',4)

if __name__=='__main__': main()
