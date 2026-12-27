# The sounds that only the Godot version needs, made from noise and tones -> godot/assets/sfx. Loops: motor, wind
import os, numpy as np, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wave
SR = 48000; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'assets', 'sfx'); rng = np.random.default_rng(9)
def band(x, lo, hi, soft=.35):
    f = np.fft.rfftfreq(len(x), 1 / SR); g = 1 / (1 + (np.maximum(lo, 1) / np.maximum(f, 1)) ** (2 / soft)) / (1 + (f / hi) ** (2 / soft)); return np.fft.irfft(np.fft.rfft(x) * g, len(x))
def save(n, x, peak=.9, fade=True):
    x = x / np.abs(x).max()
    if fade: x[-400:] *= np.linspace(1, 0, 400)
    w = wave.open(f'{OUT}/{n}.wav', 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * peak * 32767).astype('<i2').tobytes()); w.close(); print(n, len(x) / SR)
T = np.arange(SR) / SR   # whole periods in one second, so that the loops have no seam
save('motor', sum(np.sin(2 * np.pi * 90 * k * T + k * k) / k ** 1.15 * (1.5 if k in (2, 4) else 1) for k in range(1, 14)) + .5 * np.sin(2 * np.pi * 361 * T) + .12 * band(rng.standard_normal(SR), 300, 1800), .6, False)
save('wind', band(rng.standard_normal(SR * 4), 60, 520), .8, False)
L = np.arange(int(SR * 1.5)) / SR; a = np.zeros_like(L)
for i in range(3):
    u = L - i * .45; on = (u >= 0) & (u < .38); f = 620 - 380 * np.clip(u, 0, .4); a += on * np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.minimum(1, np.minimum(u, .38 - u) / .02).clip(0)
save('alarm', band(a, 200, 2400), .6)
u = np.arange(int(SR * .16)) / SR; save('whiz', band(rng.standard_normal(len(u)), 2400, 5200) * np.exp(-((u - .06) / .03) ** 2), .8)
u = np.arange(int(SR * .5)) / SR; save('chute', band(rng.standard_normal(len(u)), 120, 1400) * np.minimum(u / .03, 1) * np.exp(-u / .14), .9)
save('land', band(rng.standard_normal(len(u)), 50, 500) * np.exp(-u / .05), .9)
u = np.arange(int(SR * 1.4)) / SR; save('win', sum((u >= i * .16) * np.sin(2 * np.pi * 440 * r * u) * np.exp(-np.maximum(u - i * .16, 0) / .3) for i, r in enumerate((1, 1.25, 1.5, 2))), .7)
save('tick', np.sin(2 * np.pi * 1500 * u[:3000]) * np.exp(-u[:3000] / .008) + .5 * band(rng.standard_normal(3000), 1500, 6000) * np.exp(-u[:3000] / .006), .5)
# engine of a car (loop), rain (loop), the cable slide (loop), the knife, smoke and flash grenades
save('engine', sum(np.sin(2 * np.pi * 44 * k * T + k * k * .7) / k ** .85 * (1.6 if k in (2, 3, 6) else 1) for k in range(1, 22)) + .5 * band(rng.standard_normal(SR), 60, 500) * (1 + .6 * np.sin(2 * np.pi * 22 * T)), .7, False)
R4 = np.arange(SR * 4) / SR; dr = np.zeros(SR * 4)
for i in range(900): j = rng.integers(0, SR * 4 - 400); dr[j:j + 400] += rng.random() * np.exp(-np.arange(400) / 60) * np.sin(np.arange(400) * (.15 + .25 * rng.random()))
save('rain', band(rng.standard_normal(SR * 4), 700, 9000) + .35 * band(rng.standard_normal(SR * 4), 120, 700) + 1.2 * band(dr, 500, 7000), .5, False)
save('zip', band(rng.standard_normal(SR), 1400, 4200) * (1 + .35 * np.sin(2 * np.pi * 37 * T)) + .25 * np.sin(2 * np.pi * 620 * T) * (1 + .5 * np.sin(2 * np.pi * 11 * T)), .5, False)
u = np.arange(int(SR * .28)) / SR; save('knife', band(rng.standard_normal(len(u)), 1200, 6500) * np.exp(-((u - .07) / .035) ** 2), .7)
u = np.arange(int(SR * 2.2)) / SR; save('hiss', band(rng.standard_normal(len(u)), 1800, 7500) * np.minimum(u / .04, 1) * np.exp(-u / .8), .7)
u = np.arange(int(SR * 1.6)) / SR; save('bang', band(rng.standard_normal(len(u)), 300, 9000) * np.exp(-u / .045) * 2 + .18 * np.sin(2 * np.pi * 3100 * u) * np.exp(-u / .6), .9)
