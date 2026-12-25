"""Original LUNA dialogue blips, synthesized without external recordings.
A single one-shot sample per character; separate previews simulate dialogue.
Requires numpy only. Runtime has no external dependency."""
import argparse, wave, json
from pathlib import Path
import numpy as np
SR=48000
PROFILES=[
dict(id="03",name="Bup-Luna",key="luna",status="approved",dur=.092,f0=385,contour=[1.01,1.09,1.00,.88],formants=[[420,1250,2900],[520,1730,3000]],widths=[260,420,720],warmth=.95,buzz=.14,breath=.025,vibrato=.012,nose=.21),
dict(id="11",name="Yuki",key="yuki",status="candidate",dur=.075,f0=325,contour=[.83,1.32,.93,.76],formants=[[690,1730,2990],[450,2450,3360]],widths=[270,380,640],warmth=.61,buzz=.55,breath=.018,vibrato=.065,nose=.21),
dict(id="12",name="Miya",key="miya",status="candidate",dur=.084,f0=337,contour=[.96,1.035,1.015,.93],formants=[[450,1540,2820],[480,1660,2920]],widths=[290,420,720],warmth=.94,buzz=.12,breath=.027,vibrato=.008,nose=.12),
dict(id="13",name="Ori",key="ori",status="candidate",dur=.078,f0=271,contour=[.96,1.075,1.025,.91],formants=[[490,1400,2670],[480,1750,2800]],widths=[250,410,680],warmth=.82,buzz=.24,breath=.022,vibrato=.009,nose=.13),
dict(id="14",name="Toffi",key="toffi",status="candidate",dur=.103,f0=216,contour=[.96,1.07,.98,.85],formants=[[390,870,2450],[435,1160,2570]],widths=[250,400,700],warmth=1.0,buzz=.08,breath=.035,vibrato=.012,nose=.13),
dict(id="15",name="Leia",key="leia",status="candidate",dur=.063,f0=600,contour=[.91,1.16,1.065,.90],formants=[[560,2500,3620],[390,2920,3850]],widths=[290,500,700],warmth=.78,buzz=.11,breath=.034,vibrato=.018,nose=.16),
dict(id="16",name="Oni",key="oni",status="candidate",dur=.082,f0=346,contour=[.98,1.025,.995,.94],formants=[[355,1910,3070],[340,2110,3230]],widths=[230,370,570],warmth=.67,buzz=.29,breath=.012,vibrato=.006,nose=.16,android=.10),
]
def save(path,y):
    y=np.clip(y,-.999,.999)
    with wave.open(str(path),"wb") as w:
        w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR)
        w.writeframes(np.round(y*32767).astype("<i2").tobytes())
def synth(p):
    n=round(SR*p["dur"]);t=np.arange(n)/SR;u=np.linspace(0,1,n)
    f=p["f0"]*np.interp(u,[0,.22,.68,1],p["contour"])
    f*=1+p["vibrato"]*np.sin(2*np.pi*21*t)
    phi=2*np.pi*np.cumsum(f)/SR
    morph=.5-.5*np.cos(np.pi*u)
    res=np.array(p["formants"][0])[:,None]*(1-morph)+np.array(p["formants"][1])[:,None]*morph
    y=np.zeros(n)
    for h in range(1,19):
        hz=h*f
        fw=np.exp(-.5*((hz-res)/np.array(p["widths"])[:,None])**2)
        vowel=fw[0]*.95+fw[1]*.67+fw[2]*.27
        nas=np.exp(-.5*((hz-900)/230)**2)*p["nose"]
        amp=(p["warmth"]*(h==1)+.42*vowel+nas+p["buzz"]*(h%2==1)*.28)/h**.62
        amp*=np.exp(-((hz/7800)**4))
        y+=amp*np.sin(h*phi+(.09*h))
    rng=np.random.default_rng(2200+int(p["id"]))
    noise=np.convolve(rng.normal(0,1,n),np.array([-.24,.0,.48,0.,-.24]),mode="same")
    y+=p["breath"]*noise
    env=np.minimum(1,t/.005)**1.5*np.minimum(1,(p["dur"]-t)/.012)**1.5
    env*=np.exp(-2.15*u)*(1+.40*np.exp(-((u-.28)/.19)**2))
    y*=env
    if p.get("android"):
        y*=1-p["android"]+p["android"]*np.cos(2*np.pi*74*t)
    y[0]=y[-1]=0;y/=np.max(np.abs(y))
    return .33*y
def audition(s):
    seq="Привет! А ты тоже это видишь? Хи-хи... Подожди!"
    rng=np.random.default_rng(922)
    y=np.zeros(SR*7);cursor=.20
    y[round(cursor*SR):round(cursor*SR)+len(s)]+=s
    cursor=.75
    for c in seq:
        if c.isspace():cursor+=.09;continue
        if c in "!?.":cursor+=.18;continue
        if c=="-":cursor+=.05;continue
        ratio=2**(rng.uniform(-.55,.55)/12)
        v=np.interp(np.arange(round(len(s)/ratio))*ratio,np.arange(len(s)),s,left=0,right=0)
        v[-1]=0;v*=rng.uniform(.86,1.0)
        i=round(cursor*SR);y[i:i+len(v)]+=v
        cursor+=.077+rng.uniform(-.009,.009)
    return y[:round((cursor+.35)*SR)]
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--include-candidates",action="store_true")
    parser.add_argument("--preview",action="store_true")
    args=parser.parse_args();args.out.mkdir(parents=True,exist_ok=True)
    for p in PROFILES:
        if p["status"]!="approved" and not args.include_candidates:continue
        s=synth(p);save(args.out/(p["key"]+".wav"),s)
        if args.preview:
            y=audition(s);save(args.out/(p["id"]+"-"+p["name"]+".wav"),y)
            assert max(abs(y))<.75
            print(p["id"],p["name"],"duration",len(s)/SR,"pitch",p["f0"],"peak",round(20*np.log10(max(abs(y))),1),"RMS",round(20*np.log10(np.sqrt(np.mean(s*s))),1))
        assert s[0]==0 and s[-1]==0 and np.all(np.isfinite(s))
if __name__=="__main__":main()
