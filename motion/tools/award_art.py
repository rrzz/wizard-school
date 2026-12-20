"""Native FlexDMD award strips. All animation is produced at build time."""
from functools import lru_cache
from io import BytesIO
from math import cos, pi, sin
from random import Random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

PALETTES = {
    "Snitch": ((255, 198, 61), (105, 54, 8)),
    "Hall": ((168, 214, 255), (65, 38, 112)),
    "Travel": ((97, 242, 211), (6, 63, 72)),
    "Wand": ((255, 158, 94), (112, 28, 44)),
    "Potion": ((227, 161, 255), (81, 21, 101)),
    "Crest": ((255, 219, 122), (79, 32, 74)),
    "Bolt": ((255, 209, 69), (124, 30, 27)),
    "Book": ((191, 212, 255), (62, 39, 119)),
    "Knight": ((255, 173, 94), (116, 33, 25)),
}
S = 3


@lru_cache(maxsize=2)
def exposure(name, count, h):
    path = Path(__file__).resolve().parents[1]/"assets"/"clockwork"/(name+"-film.rgba")
    buf = np.frombuffer(path.read_bytes(), dtype=np.uint8)
    if buf.size != count*h*256*4:
        raise ValueError("Rebake with node dmd-studio/transition-lab/three/bake.mjs --clock")
    return buf.reshape(count,h,256,4)


def frame(kind, index, stars):
    phase = index / 40
    p = min(1, index / 8)
    t = p*p*(3-2*p)
    light, haze = PALETTES[kind]
    if kind == "Hall":
        blend = min(1, 1.6*phase)
        light, haze = [tuple(int(a+(b-a)*blend) for a,b in zip(old,new))
                       for old,new in zip(PALETTES["Snitch"], (light,haze))]
    u = np.arange(256*S)[None, :] / S
    y = np.arange(14*S)[:, None] / S
    w = 6 + 4*np.sin(.085*u-2*pi*t) + np.sin(.22*u+2*pi*t)
    v = 7 + 3*np.cos(.12*u+2*pi*t)
    glow = .29 + .51*(np.abs(u-128)/128)**4
    a = glow*(.16 + .7*np.exp(-((y-w)/2.1)**2) + .32*np.exp(-((y-v)/1.9)**2))
    pixels = (np.array([7,4,17]) + a[...,None]*np.array(haze)).astype(np.uint8)
    sheen = .24+.08*np.cos(2*pi*phase)
    pixels[13*S:,:,:] = sheen*np.array(light)
    art = Image.fromarray(pixels)
    d = ImageDraw.Draw(art)
    for x, offset, speed in stars:
        a = max(0, cos(2*pi*(offset+phase*speed)))**5
        if a < .08:
            continue
        y = 12.4-1.4*abs(sin(offset+pi*phase))
        color = tuple(int(c*a) for c in (255,227,145))
        d.line(((x-1.5*a)*S,y*S,(x+1.5*a)*S,y*S),fill=color,width=2)
        d.line((x*S,(y-1.5*a)*S,x*S,13*S),fill=color,width=2)
    for sign in (1,-1):
        def xy(x,y):
            return (round((x if sign==1 else 256-x)*S),round(y*S))
        def stroke(*points, color=light):
            d.line([xy(*p) for p in points],fill=color,width=S,joint="curve")
        flutter = 1.7*sin(2*pi*t)*(1-t)
        gold = (255,211,107)
        if kind=="Snitch":
            for i in range(3):
                stroke((10,7+i*.7),(6,6+i+flutter),(2+i,2+2*i+flutter))
            x,y=xy(12,7)
            d.ellipse((x-3*S,y-3*S,x+3*S,y+3*S),fill=gold)
            d.ellipse((x-S,y-2*S,x+S,y),fill="white")
        elif kind=="Bolt":
            stroke((11,1),(5,7),(10,6),(7,12),(15,4),(10,5),(11,1))
        elif kind=="Book":
            stroke((3,2),(9,4),(15,2),(15,10),(9,11),(3,10),(3,2))
            stroke((9,4),(9,11),(7+flutter,4),color=gold)
        elif kind=="Knight":
            stroke((3,11),(14,11),(12,9),(13,6),(10,2),(10,1),(6,3),(3,7),(7,7),(9,6),(6,11))
        elif kind=="Potion":
            stroke((6,2),(11,2),(10,2),(10,5),(14,10),(4,10),(7,5),(7,2))
            stroke((7,8),(11,8),color=gold)
        elif kind=="Wand":
            for i in range(3):
                stroke((3+4*i,10),(6+4*i,3+flutter*(i-1)))
        elif kind=="Travel":
            stroke((3,6),(9,1),(15,6),(9,11),(3,6))
            stroke((7,8),(11+flutter,4),(9,7),(7,8),color=gold)
        else:
            stroke((4,2),(9,3),(14,2),(13,8),(9,11),(5,8),(4,2))
            stroke((7,5),(9,7+flutter/2),(11,5),color=gold)
        x,y=xy(16,3)
        r=(1.3+sin(t*2*pi))*S
        d.line((x-r,y,x+r,y),fill="white",width=2)
        d.line((x,y-r,x,y+r),fill="white",width=2)
    art = art.resize((256,14), Image.Resampling.LANCZOS).convert("RGBA")
    art.alpha_composite(Image.fromarray(exposure("thread",40,14)[index]))
    return art.convert("RGB")


@lru_cache(maxsize=1)
def clips():
    rng=Random(704)
    stars=[(rng.randrange(2,254),rng.random(),rng.choice((1,2))) for _ in range(25)]
    result={}
    for name in PALETTES:
        frames=[frame(name,i,stars) for i in range(40)]
        palette=Image.fromarray(np.vstack([np.asarray(f) for f in frames])).quantize(colors=192)
        frames=[f.quantize(palette=palette,dither=Image.Dither.NONE) for f in frames]
        buf=BytesIO()
        frames[0].save(buf,format="GIF",save_all=True,append_images=frames[1:],
                       duration=40,loop=0,disposal=1,optimize=False,palette=palette.getpalette())
        result["Award"+name+".gif"]=buf.getvalue()
    return result
