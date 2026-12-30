import subprocess, json, os, sys, numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, resample_poly, fftconvolve
from tts import *; from guion import L
OUT = "/home/claude/nexolab/audio/voz/"; SR = 44100; rg = np.random.default_rng(47)
bp = lambda x, lo, hi, o=4: sosfilt(butter(o, [lo, hi], "bandpass", fs=SR, output="sos"), x)
def comp(x, th=.12, r=4.0):
    e = np.sqrt(sosfilt(butter(1, 18, "lowpass", fs=SR, output="sos"), x * x).clip(1e-9)); g = np.where(e > th, (e / th) ** (1 / r - 1), 1); return x * g
def verb(x, t=.35, wet=.16, lo=250, hi=4200):
    n = int(SR * t * 2.2); h = rg.normal(size=n) * np.exp(-np.arange(n) / (SR * t / 3)); h = bp(h, lo, hi, 2); h /= np.sqrt((h ** 2).sum()); y = fftconvolve(np.r_[x, np.zeros(int(SR * t))], h)[:len(x) + int(SR * t)]; return np.r_[x, np.zeros(int(SR * t))] + wet * y
def norm(x, db): r = np.sqrt((x[np.abs(x) > .01] ** 2).mean()); x = x * 10 ** (db / 20) / r; return np.tanh(x * 1.05) if np.abs(x).max() > .92 else x
def close(x): y = x + .35 * sosfilt(butter(2, [90, 260], "bandpass", fs=SR, output="sos"), x) + .22 * sosfilt(butter(2, [2500, 6500], "bandpass", fs=SR, output="sos"), x); return norm(verb(comp(y), .22, .07), -17)
def room(x): return norm(verb(comp(x), .3, .13), -18)
def phone(x): return norm(comp(bp(x, 300, 3400), .08, 6), -18)
def radio(x): # señal que apenas llega: banda angosta, saturación, desvanecimientos, siseo y portadora
    x = np.r_[np.zeros(int(.55 * SR)), x, np.zeros(int(.75 * SR))]; n = len(x); t = np.arange(n) / SR; y = np.tanh(2.3 * norm(bp(x, 360, 3100), -16)) * .5; y = verb(y, .5, .22, 500, 2600)[:n]
    fade = .78 + .22 * np.sin(2 * np.pi * (.43 * t + .2 * np.sin(1.1 * t))); drop = np.ones(n)
    for c in rg.uniform(.7, max(.8, n / SR - .6), max(1, int(n / SR / 2.6))): drop[int(c * SR):int((c + rg.uniform(.03, .07)) * SR)] = .15
    his = bp(rg.normal(size=n), 900, 5200, 2); his /= his.std(); hiss = his * (.020 + .012 * np.sin(2 * np.pi * .7 * t + 1) + .05 * np.exp(-t / .12) + .05 * np.exp(-(t[-1] - t) / .1)) * (1 + .8 * (1 - drop)); beep = .018 * np.sin(2 * np.pi * 1180 * t) * ((t % 2.35 < .07) | ((t + .16) % 2.35 < .07)); y = norm(y * fade * drop, -18) + hiss + beep; e = np.minimum(1, np.minimum(t / .04, (t[-1] - t) / .05)); return y * e
P = {"julia": (28, .95, radio), "juliad": (28, .95, close), "op": (29, .93, close), "abril": (28, 1.05, phone), "guardia": (29, .86, room), "vecina": (28, 1.0, room), "conductor": (29, 1.04, room), "tendero": (29, .98, room), "policia": (29, .9, room), "bombera": (28, .97, phone), "hernando": (29, .84, room), "wilson": (29, 1.08, room), "gladys": (28, .92, room), "coordinador": (29, .95, room), "elvira": (28, .88, room)}
if __name__ == "__main__":
    k = kokoro(); only = sys.argv[1:]; idx = {}
    for i, (who, tx, subt, sp) in L.items():
        s, f, fx = P[who]; o = OUT + i + ".ogg"
        if not only or i in only or not os.path.exists(o):
            a = k.generate(tx, sid=s, speed=sp / f); x = np.array(a.samples); m = round(a.sample_rate * f); g = np.gcd(m, SR); x = resample_poly(x, SR // g, m // g); w = np.where(np.abs(x) > .006)[0]; x = x[max(0, w[0] - 900):w[-1] + 2600]; x[:200] *= np.linspace(0, 1, 200); x[-900:] *= np.linspace(1, 0, 900); y = np.clip(fx(x), -.98, .98); sf.write("/tmp/r.wav", y, SR); subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", "/tmp/r.wav", "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", o], check=True)
        idx[i] = dict(who=who, text=(subt or tx).replace("...", "…"), dur=round(sf.info(o).duration, 2))
    json.dump(idx, open("/home/claude/nexolab/data/voz.json", "w"), ensure_ascii=False, indent=1); print(len(idx), "líneas", round(sum(v["dur"] for v in idx.values())), "s"); print({k: v["dur"] for k, v in idx.items()})
