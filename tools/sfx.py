# Makes the game's sounds from noise and tones (nothing recorded or downloaded) -> source-assets/sfx/*.wav, 48 kHz mono
import os, wave, numpy as np
SR = 48000; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'source-assets', 'sfx'); os.makedirs(OUT, exist_ok=True); rng = np.random.default_rng(4)
t = lambda s: np.arange(int(s * SR)) / SR; noise = lambda s: rng.standard_normal(int(s * SR))
def band(x, lo, hi, soft=.35):   # smooth band-pass
    f = np.fft.rfftfreq(len(x), 1 / SR); g = 1 / (1 + (np.maximum(lo, 1) / np.maximum(f, 1)) ** (2 / soft)) / (1 + (f / hi) ** (2 / soft)); return np.fft.irfft(np.fft.rfft(x) * g, len(x))
def save(n, x, peak=.9):
    x = x / np.abs(x).max(); x[-400:] *= np.linspace(1, 0, 400); w = wave.open(f'{OUT}/{n}.wav', 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * peak * 32767).astype('<i2').tobytes()); w.close(); print(n, '%.2f s' % (len(x) / SR))
def shot(n, L, crack, body, thump, f0, tail, k):   # sharp crack, body of the blast, low thump, echo off the houses
    T = t(L); e = lambda d: np.exp(-T / d); x = crack * band(noise(L), 1800, 14000) * e(.006 * k) * 3 + body * band(noise(L), 180, 3200) * e(.035 * k) * 3
    x += thump * np.sin(2 * np.pi * f0 * np.cumsum(1 + 2.2 * e(.018)) / SR) * e(.06 * k); x = np.tanh(2.6 * x / np.abs(x).max()); wet = np.zeros_like(x)
    for d, g in ((.043, .3), (.071, .24), (.118, .2), (.19, .14), (.31, .1)): i = int(d * SR); wet[i:] += g * x[:-i]
    save(n, x + tail * (band(wet, 120, 2200) + .22 * band(noise(L), 120, 1400) * np.exp(-T / (.22 * k)) * np.minimum(T / .02, 1)))
shot('shot_rifle', .9, 1.0, 1.0, .9, 62, .9, 1.0); shot('shot_pistol', .7, 1.0, .8, .6, 85, .7, .8); shot('shot_sniper', 1.7, 1.2, 1.2, 1.3, 46, 1.3, 1.9); shot('shot_launcher', .9, .15, .8, 1.4, 48, .5, 1.6)
def click(at, f, d, g, L):   # a metal part closing
    T = t(L) - at; on = T >= 0; r = sum(a * np.sin(2 * np.pi * f * m * T + m) for m, a in ((1, 1), (2.76, .6), (5.4, .35))); return on * g * np.exp(-np.maximum(T, 0) / d) * (r * .5 + 1.2 * band(noise(L), 1500, 9000))
L = 1.9; save('reload', click(.12, 900, .012, .5, L) + click(.17, 520, .02, .7, L) + click(1.02, 430, .025, .9, L) + click(1.07, 1100, .012, .7, L) + click(1.55, 700, .018, .8, L) + click(1.68, 1250, .014, 1.0, L) + .05 * band(noise(L), 400, 3000) * np.exp(-((t(L) - .75) / .2) ** 2), .55)
save('empty', click(.0, 1300, .008, 1, .12), .4)
save('hit', click(.0, 2100, .012, 1, .1) + click(.012, 3000, .01, .7, .1), .5)
L = .35; save('kill', sum(np.sin(2 * np.pi * f * t(L)) * np.exp(-t(L) / .09) * np.roll(np.r_[np.ones(int(L * SR) - i), np.zeros(i)], i) for f, i in ((880, 0), (1320, int(.07 * SR)))), .5)
for i in range(4): L = .28; save('step%d' % i, band(noise(L), 90, 700 + 90 * i) * np.exp(-t(L) / .03) + .5 * band(noise(L), 1200, 5200) * np.exp(-((t(L) - .05 - .006 * i) / .022) ** 2), .5)
L = .3; save('hurt', band(noise(L), 70, 900) * np.exp(-t(L) / .05) + np.sin(2 * np.pi * 95 * t(L)) * np.exp(-t(L) / .07), .7)
L = .5; save('pick', click(.0, 600, .02, .7, L) + click(.11, 850, .02, 1, L), .5)
L = 2.6; save('heal', sum(.6 * band(noise(L), 700, 6000) * np.exp(-((t(L) - c) / .13) ** 2) for c in (.25, .7, 1.2, 1.65, 2.1)) + click(2.35, 700, .02, .5, L), .4)

# second set: more weapons, grenades, chests, sliding
shot('shot_smg', .55, 1.1, .75, .5, 88, .6, .7); shot('shot_shotgun', 1.3, .9, 1.5, 1.3, 52, 1.1, 1.5)
L = 2.4; T = t(L); x = band(noise(L), 40, 900) * np.exp(-T / .28) * 3 + 1.6 * np.sin(2 * np.pi * 38 * np.cumsum(1 + 2 * np.exp(-T / .04)) / SR) * np.exp(-T / .3) + .8 * band(noise(L), 900, 8000) * np.exp(-T / .05); save('boom', np.tanh(2.2 * x / np.abs(x).max()))
L = 1.1; T = t(L); save('chest', click(.0, 320, .03, .8, L) + .7 * band(noise(L), 250, 1600) * np.exp(-((T - .22) / .1) ** 2) + sum(.5 * (T > a) * np.sin(2 * np.pi * f * T) * np.exp(-np.maximum(T - a, 0) / .22) for a, f in ((.3, 660), (.4, 880), (.5, 1320))), .6)
L = .8; T = t(L); save('slide', band(noise(L), 300, 3800) * np.minimum(T / .05, 1) * np.exp(-T / .28), .5)
L = .35; save('throw', band(noise(L), 500, 3500) * np.exp(-((t(L) - .1) / .06) ** 2), .4)
L = .3; T = t(L); save('ping', np.sin(2 * np.pi * 1180 * T) * np.exp(-T / .07) + .4 * np.sin(2 * np.pi * 1770 * T) * np.exp(-T / .05), .4)

# third set: the two newer weapons, the suppressor, the upgrade bench
shot('shot_lmg', .95, .9, 1.2, 1.0, 58, .9, 1.05); shot('shot_dmr', 1.3, 1.2, 1.1, 1.1, 54, 1.1, 1.4); shot('shot_quiet', .35, .12, .5, .35, 110, .12, .45)
L = .7; save('buy', click(.0, 700, .02, .7, L) + click(.12, 1100, .02, .8, L) + click(.3, 1500, .05, .8, L), .5); L = .25; save('no', np.sign(np.sin(2 * np.pi * 150 * t(L))) * np.exp(-t(L) / .09) * .4 + click(.0, 300, .02, .3, L), .3)
