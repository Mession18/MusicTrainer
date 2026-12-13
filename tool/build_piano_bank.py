"""Build an offline Steinway B from the CC0 VCSL pedal-down samples."""
import concurrent.futures
import hashlib
import io
from pathlib import Path
import struct
import sys
import time
import urllib.parse
import urllib.request
import wave

import numpy as np
from scipy import ndimage, signal

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "assets/piano"
REVISION = "c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e"
URL = f"https://raw.githubusercontent.com/sgossner/VCSL/{REVISION}/"
FOLDER = "Chordophones/Zithers/Grand Piano, Steinway B/Sus/"
KEYS = [22, *range(24, 105, 4)]
LAYERS = [2, 4]
RATE = 22050
# Only the attack and first four seconds are needed, so avoid the full 5 GB library.
PREFIX = 1100000
MANIFEST = ROOT / "tool/piano_sources.sha256"


def filename(midi, layer):
    name = ("C", "D", "E", "F#", "G#", "A#")[(midi % 12) // 2]
    return f"JHPiano_Sus_Close_{name}{midi // 12 - 1}_vl{layer}_rr1.wav"


def fetch(cache, name, sha256):
    path = cache / name
    if path.exists() and hashlib.sha256(path.read_bytes()).hexdigest() == sha256:
        return
    url = URL + urllib.parse.quote(("" if name == "LICENSE" else FOLDER) + name)
    request = urllib.request.Request(url, headers={"Range": f"bytes=0-{PREFIX - 1}"})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=35) as response:
                data = response.read(PREFIX)
            if hashlib.sha256(data).hexdigest() != sha256:
                raise ValueError(f"Source checksum mismatch: {name}")
            path.write_bytes(data)
            print("Fetched", name, len(data), flush=True)
            return
        except OSError:
            if attempt == 3:
                raise
            time.sleep(2 ** attempt)


def extract(path):
    with wave.open(io.BytesIO(path.read_bytes()), "rb") as raw:
        if (raw.getframerate(), raw.getnchannels(), raw.getsampwidth()) != (44100, 2, 3):
            raise ValueError(f"Unexpected waveform: {path}")
        data = raw.readframes(raw.getframerate() * 4)
    # Sign-extend little-endian 24-bit samples before the mono fold-down.
    b = np.frombuffer(data, "u1").reshape(-1, 2, 3)
    x = (b[..., 0].astype(float) + 256 * b[..., 1].astype(float) +
         65536 * b[..., 2].view("i1").astype(float))
    return x.mean(axis=1) / 2 ** 23


def tuning(x, midi):
    """Estimate constant detuning without flattening the recorded string beats."""
    hz = 440 * 2 ** ((midi - 69) / 12)
    size = int(RATE * (1.5 if midi < 72 else .45 if midi < 92 else .20))
    frame = x[850:850 + size] * np.hanning(size)
    power = np.abs(np.fft.rfft(frame, 10 * RATE))
    cents, weights = [], []
    # In the bass the fundamental is sometimes much weaker than harmonics 2/3.
    for h in ([1, 2, 3] if midi < 48 else [1]):
        target = 10 * hz * h
        a, b = int(.972 * target), int(1.028 * target)
        peak = a + np.argmax(power[a:b + 1])
        p, q, r = np.log(power[peak - 1:peak + 2])
        centre = peak + .5 * (p - r) / (p - 2 * q + r)
        cents.append(1200 * np.log2(centre / target))
        weights.append(power[peak] ** 2)
    return float(np.average(cents, weights=weights))


def decay_loop(x, midi):
    """Splice similar late phases; apply the measured attenuation at each wrap."""
    width = round(.16 * RATE)
    high = midi >= 84
    first = round((.50 if high else 1.0) * RATE)
    search = round((1.16 if high else 2.08) * RATE)
    end = round((1.75 if high else 2.8) * RATE)
    y = x[search:end]
    energy = np.r_[0, np.cumsum(y ** 2)]
    energy = energy[width:] - energy[:-width]
    best = None
    for a in range(first, first + int(.28 * RATE), 877):
        ref = x[a:a + width]
        dot = signal.correlate(y, ref, mode="valid", method="fft")
        norm = np.dot(ref, ref)
        corr = dot / np.sqrt(energy * norm + 1e-18)
        idx = np.argmax(corr)
        if best is None or corr[idx] > best[0]:
            ratio = np.clip(np.sqrt(energy[idx] / norm), .06, .32 if high else .75)
            best = corr[idx], a, search + idx, ratio
    quality, a, b, ratio = best
    fade = .5 - .5 * np.cos(np.linspace(0, np.pi, width))
    x[b:b + width] = x[b:b + width] * (1 - fade) + x[a:a + width] * fade * ratio
    return x[:b + width], a + width, ratio, quality


def process(raw, midi):
    # Remove microphone rumble and leave headroom for upward transposition.
    cutoff = 8500 if midi < 104 else 7900
    filt = signal.butter(5, [min(105, max(19, midi - 20)), cutoff],
                         "bandpass", fs=44100, output="sos")
    x = signal.resample_poly(signal.sosfilt(filt, raw), 1, 2)
    cents = tuning(x, midi)
    indices = np.arange(RATE * 3) * 2 ** (-cents / 1200)
    x = ndimage.map_coordinates(x, [indices], order=3)
    x[:48] *= .5 - .5 * np.cos(np.linspace(0, np.pi, 48))
    x *= min(.15 / np.std(x[:int(.35 * RATE)]), .90 / np.max(np.abs(x)))
    x, loop, ratio, quality = decay_loop(x, midi)
    return np.rint(x * 32767).astype("<i2"), loop, ratio, cents, quality


def build(cache):
    cache.mkdir(parents=True, exist_ok=True)
    checksums = {name: sha for sha, name in
                 (line.split() for line in MANIFEST.read_text(encoding="utf8").splitlines())}
    names = ["LICENSE", *[filename(key, layer) for key in KEYS for layer in LAYERS]]
    with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool:
        list(pool.map(lambda name: fetch(cache, name, checksums[name]), names))
    # One interleaved header/PCM pair per key and velocity layer.
    bank = bytearray(struct.pack("<4sHH", b"VSP1", RATE, len(KEYS) * len(LAYERS)))
    for key in KEYS:
        for layer in LAYERS:
            raw = extract(cache / filename(key, layer))
            pcm, loop, ratio, cents, quality = process(raw, key)
            print(f"{key:3} v{layer} {len(pcm)/RATE:.2f}s {cents:+5.1f} cents "
                  f"overlap {quality:.3f} decay {ratio:.3f}")
            bank.extend(struct.pack("<BBHIIf", key, layer, 0, loop, len(pcm), ratio))
            bank.extend(pcm.tobytes())
    DEST.mkdir(exist_ok=True, parents=True)
    (DEST / "LICENSE").write_bytes((cache / "LICENSE").read_bytes())
    (DEST / "piano.bank").write_bytes(bank)
    print("piano.bank", len(bank), hashlib.sha256(bank).hexdigest())


if __name__ == "__main__":
    build(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build/vcsl-prefixes")
