# Makes the thruster sounds in scripts/yacht_sounds: an electric motor, its gears and churning water. Needs numpy.
import os, wave
import numpy as np
RATE, BODY, FADE, END = 22050, 12.0, .5, 1.2
out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "scripts", "yacht_sounds")
rng = np.random.default_rng(7)
def noise(n, lo, hi):
    f = np.fft.rfftfreq(n, 1 / RATE)
    s = np.fft.rfft(rng.standard_normal(n)) * np.exp(-((np.log(np.maximum(f, 1)) - np.log((lo * hi) ** .5)) / (np.log(hi / lo) / 2)) ** 2)
    x = np.fft.irfft(s, n)
    return x / x.std()
def sound(seconds):
    n = int(seconds * RATE); t = np.arange(n) / RATE
    p = 2 * np.pi * np.cumsum(1 + .006 * np.sin(2 * np.pi * .7 * t)) / RATE
    motor = sum(a * np.sin(f * p + k) for k, (f, a) in enumerate([(58, .5), (116, .8), (174, .5), (232, .35), (348, .25), (464, .15)]))
    gears = .10 * np.sin(812 * p) + .05 * np.sin(1624 * p)
    churn = noise(n, 150, 900) * (1 + .35 * np.sin(2 * np.pi * 7.3 * t)) * .38 + noise(n, 900, 4000) * .12
    return motor * .55 + gears + churn
def save(name, x):
    x = np.tanh(x * .55) * .8
    with wave.open(os.path.join(out, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes((x * 32767).astype("<i2").tobytes())
os.makedirs(out, exist_ok=True)
b = sound(BODY); k = int(FADE * RATE); r = np.sin(np.linspace(0, np.pi / 2, k)); b[:k] *= r; b[-k:] *= r[::-1]
save("thruster.wav", b)
e = sound(END); save("thruster_end.wav", e * np.linspace(1, 0, len(e)) ** 2)
