"""Offline RGBA passes for the 256x70 FlexDMD. No in-game rasterization."""
from functools import lru_cache
from io import BytesIO
from math import cos, pi, sin
from pathlib import Path
import tomllib

# Each landmark is a track and a zero-based knot from the actual CinemaGI cue.
MODES = {
    "Trio": ("mode-trio", "power1 power3 power5", "brass"),
    "Enemy": ("enemy_multiball", "gain1 room3", "venom"),
    "Owls": ("mode-owls", "power1 flare2", "moon"),
    "WorldCup": ("mode-worldcup", "power1 flare2", "stadium"),
    "Explore": ("mode-explore", "power1 flare2", "lantern"),
    "Battle": ("mode-battle", "flare1 flare3", "ember"),
    "Hallows": ("mode-hallows", "flare1 flare3", "veil"),
    "Finale": ("finale", "room1 flare2", "phoenix"),
}
# Edge pigment, light, motion. Pair passes use one 24-frame time domain.
PAIRS = {
    "Catch": ("593085", "ffd356", "flight"),
    "Cup": ("194594", "ffe89a", "halo"),
    "Prize": ("302694", "ffac43", "shower"),
    "Brew": ("652480", "9bfde5", "spiral"),
    "Gold": ("512472", "ffd98f", "wave"),
}
PULSES = {
    "brass": ("692a32", "ffca59", "triple"),
    "venom": ("34205d", "78f893", "spiral"),
    "moon": ("283476", "c3ecff", "halo"),
    "stadium": ("104a9a", "ffda56", "flight"),
    "lantern": ("8b431c", "ffe991", "wave"),
    "ember": ("932322", "ff9b43", "shower"),
    "veil": ("461878", "d8a5ff", "spiral"),
    "phoenix": ("a20a37", "ffcf53", "triple"),
}


def schedule(root):
    for mode, (file, landmarks, effect) in MODES.items():
        source = tomllib.loads((Path(root)/"cinema"/(file+".toml")).read_text())
        assert source["cue"]["name"] == "Mode"+mode
        peaks = [int(source["tracks"][k[:-1]].split(",")[int(k[-1])].split(":")[0])
                 for k in landmarks.split()]
        assert peaks[0] >= 200 and all(b-a >= 400 for a,b in zip(peaks, peaks[1:]))
        yield mode, effect, peaks


def script(root):
    names = [name+side for name in PAIRS for side in ("Out", "In")] + list(PULSES)
    lines = ["Function FxNames()", '    FxNames=Array("'+'","'.join(names)+'")', "End Function",
             "Sub FxMode(ByVal id)", "    Select Case id"]
    for mode, effect, peaks in schedule(root):
        times = ",".join(str(p-200) for p in peaks)
        lines.append(f'        Case "Mode_{mode}": FxPlan "{effect}", "Mode{mode}", Array({times})')
    lines += ["    End Select", "End Sub", Path(__file__).with_suffix(".vbs").read_text(encoding="ascii")]
    return "\n".join(lines)


def render(style, frames, seed):
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter
    ink, light, move = style
    scale = 3
    size = (256*scale, 70*scale)
    def color(c):
        return tuple(bytes.fromhex(c))
    rng = np.random.default_rng(seed)
    motes = rng.random((110, 5))
    y, x = np.mgrid[:size[1], :size[0]].astype("float32") / scale
    u, v = (x-128)/128, (y-35)/35
    rim = np.clip(.77*u*u + .69*v*v, 0, 1)
    pair = frames == 24
    for frame in range(frames):
        t = frame/(frames-1)
        power = sin(pi*t)**1.4 * (.64 if pair else .8)
        # Two advected curls, with independent velocities at each octave.
        a = x*.042 - t*4 + 1.5*np.sin(y*.086 + 4*t)
        b = y*.105 + 3*t + 1.4*np.cos(x*.048 - 3*t)
        curl = np.sin(a+b) + .6*np.cos(2*b-a) + .28*np.sin(3*a+2*b+t)
        wisp = np.exp(-2.8*abs(curl + .19*np.cos(7*b+4*a)))
        fog = np.clip(.49+.24*curl+.46*wisp,0,1)
        opacity = (.22+.78*rim) if pair else .52*rim
        rgba = np.empty((*x.shape,4), dtype="uint8")
        for i,(base,hi) in enumerate(zip(color(ink),color(light))):
            rgba[:,:,i] = base + (hi-base)*(.13*fog+.44*wisp)
        rgba[:,:,3] = 255*power*opacity*(.33+.64*fog)
        smoke = Image.fromarray(rgba)
        sparks = Image.new("RGBA", size)
        draw = ImageDraw.Draw(sparks)
        def path(s, j):
            sign = 1 if j%2 else -1
            if move=="flight":
                return -9+274*s, 36+sign*24*sin(2*pi*s+.65)
            if move=="halo":
                return 128+sign*118*cos(pi*s), 37+sign*28*sin(pi*s)
            if move=="spiral":
                return 128+sign*(104-42*s)*cos(s*6.8), 68-s*62+sign*13*sin(s*6.8)
            if move=="triple":
                return 128+sign*(130-107*s), 66-(j%3+1)*23*s
            if move=="shower":
                return 128+sign*(8+121*s), 63-183*s*(1-s)+10*sin(6*s+j)
            return 128+sign*136*(1-s), 40+23*sin(pi*(2*s+.34*j))
        def glint(px,py,r,alpha,star):
            cx,cy = int(px*scale),int(py*scale)
            r=max(1,int(r*scale))
            if star:
                draw.line((cx-4*r,cy,cx+4*r,cy),color(light)+(alpha//2,),scale)
                draw.line((cx,cy-3*r,cx,cy+3*r),color(light)+(alpha//2,),scale)
            draw.ellipse((cx-r,cy-r,cx+r,cy+r), (255,247,201,alpha) if star else color(light)+(alpha,))
        n = 6 if move=="triple" else 2
        for j in range(n):
            for k in range(38,-1,-1):
                s = t-.0055*k
                if s>=0:
                    glint(*path(s,j),1.6*(1-k/40),int(249*(1-k/40)**2),k==0)
        for i,(delay,dx,dy,amp,phase) in enumerate(motes):
            age = (t-delay*.77)/.37
            if not 0<=age<1:
                continue
            px,py = path(delay*.77,i%n)
            px += (dx-.5)*(14+54*age)
            py += (dy-.5)*32 - 14*age+9*age**2
            twinkle = sin(pi*age)*(.68+.32*cos(phase*6+age*5))
            glint(px,py,.48+amp*twinkle*1.4,int(twinkle*250),amp>.85 and twinkle>.65)
        aura = sparks.getchannel("A").filter(ImageFilter.GaussianBlur(2.4*scale))
        glow = Image.new("RGBA",size,color(light))
        glow.putalpha(aura.point(lambda q:min(230,q*3)))
        glow.alpha_composite(sparks)
        # Protect both the 14px caption and live score in the middle.
        mask = np.clip((y-9)/8,.09,1) * ((.46+.54*rim) if pair else (.13+.87*rim))
        glow.putalpha(Image.fromarray((np.asarray(glow.getchannel("A"))*power*mask).astype("uint8")))
        smoke.putalpha(Image.fromarray((rgba[:,:,3]*np.clip((y-9)/8,.09,1)).astype("uint8")))
        smoke.alpha_composite(glow)
        out = BytesIO()
        final = smoke.resize((256,70),Image.Resampling.LANCZOS)
        if pair:
            from award_art import exposure
            final.alpha_composite(Image.fromarray(exposure("transfer",24,70)[frame]))
        final.save(out,format="PNG",compress_level=3)
        yield out.getvalue()


@lru_cache(maxsize=1)
def clips():
    result = {}
    for seed, (name, style) in enumerate({**PAIRS, **PULSES}.items()):
        pair = name in PAIRS
        for i, png in enumerate(render(style,24 if pair else 12,880+seed)):
            side = ("Out" if i<12 else "In") if pair else ""
            result[f"FX{name}{side}{i%12:02}.png"] = png
    return result
