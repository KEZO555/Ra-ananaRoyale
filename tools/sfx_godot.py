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
