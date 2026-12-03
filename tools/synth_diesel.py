# Синтез сэмплов дизеля Ducato: python3 tools/synth_diesel.py (нужен numpy). Параметры LOW/HIGH — «грубость» звука.
# Грубый дизель Ducato (4 цилиндра, 4 такта): частота вспышек = rpm/30.
# Петля длиной ровно 1.2 c содержит целое число циклов, а синтез идёт «по кругу» —
# конец без щелчка переходит в начало (Godot зацикливает сэмпл целиком).
import numpy as np, wave, sys
SR = 44100
LOOP = 1.2
N = int(SR * LOOP)

def fft_band(x, lo, hi, order=2):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    h = np.ones_like(f)
    if lo: h *= 1.0 / np.sqrt(1.0 + (lo / np.maximum(f, 1e-9)) ** (2 * order))
    if hi: h *= 1.0 / np.sqrt(1.0 + (f / hi) ** (2 * order))
    return np.fft.irfft(X * h, len(x))

def burst(rng, n, lo, hi, tau, attack=0.0004):
    t = np.arange(n) / SR
    x = fft_band(rng.standard_normal(n), lo, hi)
    x /= (np.abs(x).max() + 1e-9)
    env = (1 - np.exp(-t / attack)) * np.exp(-t / tau)
    return x * env

def damped(freqs, tau, n, rng, amps=None):
    t = np.arange(n) / SR
    out = np.zeros(n)
    for i, f in enumerate(freqs):
        a = 1.0 if amps is None else amps[i]
        f2 = f * (1 + rng.uniform(-0.04, 0.04))
        out += a * np.sin(2 * np.pi * f2 * t + rng.uniform(0, 6.28)) * np.exp(-t / tau)
    return out * (1 - np.exp(-t / 0.0002))

def synth(rpm_ref, p, seed):
    rng = np.random.default_rng(seed)
    Tf = 30.0 / rpm_ref                       # период вспышек, с
    nev = int(round(LOOP / Tf))
    Lk = int(p["klen"] * SR)
    t = np.arange(Lk) / SR
    out = np.zeros(N)
    cyl_gain = p["cyl"]
    stumble = set(rng.choice(nev, size=p["stumbles"], replace=False)) if p["stumbles"] else set()

    def put(k, start, gain):
        idx = (start + np.arange(len(k))) % N
        out[idx] += gain * k

    for e in range(nev):
        g = cyl_gain[e % 4] * float(np.exp(rng.normal(0, p["amp_sigma"])))
        g *= 1.0 + p["lope"] * np.sin(2 * np.pi * p["lope_n"] * e / nev + 0.7)
        if e in stumble: g *= 0.55
        t0 = e * Tf + rng.uniform(-p["jit"], p["jit"])
        s0 = int(round(t0 * SR))
        # 1) удар сгорания: низкий «бум» с падающим тоном
        f = p["f0"] * (1 - 0.28 * (1 - np.exp(-t / 0.010)))
        ph = 2 * np.pi * np.cumsum(f) / SR
        thump = np.sin(ph) * np.exp(-t / p["tau_thump"]) * (1 - np.exp(-t / 0.0008))
        thump += 0.5 * np.sin(2 * ph) * np.exp(-t / (p["tau_thump"] * 0.6))
        put(thump, s0, g * p["a_thump"])
        # 2) жёсткий стук (knock) — широкая полоса, короткий
        put(burst(rng, Lk, p["kn_lo"], p["kn_hi"], p["tau_knock"]), s0, g * p["a_knock"])
        # 3) дребезг/«трактор»: звон корпуса блока + шумовой щелчок
        put(damped(p["ring"], p["tau_ring"], Lk, rng), s0 + int(0.0003 * SR), g * p["a_ring"] * rng.uniform(0.6, 1.2))
        put(burst(rng, Lk, 1500, 6500, p["tau_click"], 0.0002), s0 + int(0.0004 * SR), g * p["a_click"] * rng.uniform(0.5, 1.3))
        # 4) вторичный стук форсунки (после основного)
        put(burst(rng, Lk, 1200, 5000, p["tau_click"] * 0.8, 0.0002), s0 + int(p["pilot"] * SR), g * p["a_click"] * 0.35)
        # 5) клапанный/ГРМ-тик между вспышками
        put(burst(rng, Lk, 2500, 8000, 0.0012, 0.0002), int(round((t0 + Tf * 0.5) * SR)), p["a_tick"] * rng.uniform(0.6, 1.2))

    # постоянная «шумовая подушка» механики и выхлопа
    bed = fft_band(rng.standard_normal(N), p["bed_lo"], p["bed_hi"])
    bed /= np.abs(bed).max()
    # огибающая подушки следует за вспышками
    pulse = np.zeros(N)
    for e in range(nev):
        pulse[(int(e * Tf * SR) + np.arange(int(Tf * SR * 0.6))) % N] += np.exp(-np.arange(int(Tf * SR * 0.6)) / (Tf * SR * 0.25))
    out += p["a_bed"] * bed * (0.4 + 0.6 * pulse / pulse.max())
    if p.get("whine"):
        tt = np.arange(N) / SR
        # целое число периодов в петле, чтобы не было шва
        fw = round(p["whine"] * LOOP) / LOOP
        out += p["a_whine"] * np.sin(2 * np.pi * fw * tt + 1.7 * np.sin(2 * np.pi * (3 / LOOP) * tt))

    out -= out.mean()
    out = fft_band(out, 32, 9500, 2)
    # грубость: мягкое асимметричное насыщение по пику (не по RMS), чтобы не «квадратило» волну
    d = p["drive"]
    bias = 0.08
    out = out / np.percentile(np.abs(out), 99.8)
    out = np.tanh(d * (out + bias)) - np.tanh(d * bias)
    out -= out.mean()
    out = fft_band(out, 30, 9500, 2)
    out *= p["rms"] / np.sqrt((out ** 2).mean())
    peak = np.abs(out).max()
    if peak > 0.92:                      # мягкий лимитер, чтобы не клиппило
        out = np.tanh(out / 0.92 * 1.0) * 0.92
    return out

LOW = dict(klen=0.10, cyl=[1.0, 0.78, 1.12, 0.88], amp_sigma=0.30, jit=0.0009, stumbles=3, lope=0.14, lope_n=3,
           f0=64.0, tau_thump=0.017, a_thump=0.75,
           kn_lo=160, kn_hi=1100, tau_knock=0.009, a_knock=1.15,
           ring=[1650, 2550, 3800], tau_ring=0.0032, a_ring=0.85, tau_click=0.0026, a_click=0.65, pilot=0.0035,
           a_tick=0.10, bed_lo=70, bed_hi=700, a_bed=0.22, drive=1.35, rms=0.215)
HIGH = dict(klen=0.04, cyl=[1.0, 0.9, 1.08, 0.94], amp_sigma=0.15, jit=0.00028, stumbles=0, lope=0.06, lope_n=5,
            f0=118.0, tau_thump=0.0060, a_thump=0.8,
            kn_lo=350, kn_hi=2400, tau_knock=0.0036, a_knock=1.0,
            ring=[2100, 3100, 4400], tau_ring=0.0017, a_ring=0.7, tau_click=0.0016, a_click=0.55, pilot=0.0016,
            a_tick=0.09, bed_lo=200, bed_hi=2800, a_bed=0.30, whine=2900, a_whine=0.035, drive=1.30, rms=0.27)

def save(path, x):
    pcm = np.clip(x, -1, 1)
    pcm = (pcm * 32767).astype("<i2")
    w = wave.open(path, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes()); w.close()

if __name__ == "__main__":
    import os
    outdir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    lo = synth(1400, LOW, 7)
    hi = synth(3600, HIGH, 11)
    save(outdir + "/engine_diesel_low.wav", lo)
    save(outdir + "/engine_diesel_high.wav", hi)
    for nm, x in (("low", lo), ("high", hi)):
        print(nm, "peak %.3f rms %.3f crest %.1f seam jump %.4f (rms-step %.4f)" % (np.abs(x).max(), np.sqrt((x ** 2).mean()),
              np.abs(x).max() / np.sqrt((x ** 2).mean()), abs(x[0] - x[-1]), np.abs(np.diff(x)).mean()))
