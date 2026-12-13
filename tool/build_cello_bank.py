"""Build offline cello PCM from Karoryfer x bigcat cello v1.001 (CC0).
Usage: python tool/build_cello_bank.py path/to/Karoryfer_Bigcat_cello.v1.001.zip
Requires numpy and scipy. Only the 68 chosen WAV takes are used.
"""
import hashlib
import io
import struct
import sys
import warnings
import zipfile
from pathlib import Path

import numpy as np
from scipy import ndimage, signal
from scipy.io import wavfile

RATE = 22050
SHA256 = "f340e2afc161de70b0484cda964f2e17e5b0c1e271fc18ade6a21bd0cc3c5e22"
DEST = Path(__file__).resolve().parents[1] / "assets/audio/cello.bank"


def pitch_curve(x, hz):
    """Track the local period around the written pitch, including weak fundamentals."""
    hop, width = 551, 2206
    times, cents = [], []
    # Several periods per lag improve resolution for high notes.
    period = RATE / hz
    lag = max(1, min(6, round(.01 * hz))) * period
    lo, hi = int(lag * .95), int(lag * 1.05) + 1
    for start in range(0, len(x) - width, hop):
        frame = x[start:start + width]
        # Compare equal-length samples so increasing dynamics don't bias the lag.
        ref = frame[:width - hi]
        corr = signal.correlate(frame, ref, mode='valid', method='fft')
        cs = np.r_[0, np.cumsum(frame ** 2)]
        energy = cs[len(ref):] - cs[:-len(ref)]
        corr /= np.sqrt(energy * energy[0] + 1e-18)
        i = lo + np.argmax(corr[lo:hi])
        if corr[i] < .58 or i == lo or i == hi - 1:
            continue
        a, b, c = corr[i-1:i+2]
        offset = .5 * (a - c) / (a - 2*b + c)
        times.append(start + width // 2)
        cents.append(1200 * np.log2(lag / (i + offset)))
    if not times:
        raise ValueError(f"Cannot establish pitch at {hz} Hz")
    return np.asarray(times), np.asarray(cents)


def tune(x, hz, short):
    times, cents = pitch_curve(x, hz)
    # Retain bow noise and micro-variation, remove slow intonation wander.
    drift = ndimage.median_filter(cents, size=3, mode='nearest')
    drift = ndimage.gaussian_filter1d(drift, .65 if short else 1.1)
    drift = np.interp(np.arange(len(x)), times, drift)
    # Map source time to the duration of the same cycles at concert pitch.
    positions = np.cumsum(np.broadcast_to(2 ** (drift / 1200), x.shape))
    positions -= positions[0]
    indices = np.interp(np.arange(int(positions[-1])), positions, np.arange(len(x)))
    return ndimage.map_coordinates(x, [indices], order=3)


def sustain_loop(x):
    """Choose two similar bow segments, then bake a phase-aligned overlap."""
    width = int(.100 * RATE)
    fade = .5 - .5 * np.cos(np.linspace(0, np.pi, width))
    search_start = int(1.95 * RATE)
    search = x[search_start:]
    energy = np.r_[0, np.cumsum(search ** 2)]
    energy = energy[width:] - energy[:-width]
    best = None
    for a in range(int(.38 * RATE), int(1.03 * RATE), 830):
        ref = x[a:a+width]
        corr = signal.correlate(search, ref, mode='valid', method='fft')
        corr = 2 * corr / (energy + np.dot(ref, ref))
        i = np.argmax(corr)
        if best is None or corr[i] > best[0]:
            best = corr[i], a, search_start + i
    quality, a, b = best
    x[b:b+width] = x[b:b+width] * (1 - fade) + x[a:a+width] * fade
    return x[:b+width], a + width, quality


def process(data, midi, short):
    sr, pcm = wavfile.read(io.BytesIO(data))
    assert sr == 44100 and pcm.ndim == 1
    x = pcm[:int(sr * (.52 if short else 2.8))].astype(float) / 2**(8*pcm.itemsize - 1)
    x = signal.resample_poly(x, 1, 2)
    x = signal.sosfilt(signal.butter(2, 38, 'highpass', fs=RATE, output='sos'), x)
    hz = 440 * 2 ** ((midi - 69) / 12)
    if short:
        # Staccato attacks need to speak even in a 60 ms tremolo stroke.
        # Skip low-level lead-in but keep the bow's transient.
        window = int(RATE * .010)
        energy = ndimage.uniform_filter1d(x*x, window)
        onset = np.argmax(energy > .125 * np.max(energy[:int(.15 * RATE)]))
        x = x[max(0, min(int(.038 * RATE), onset - window)):]
    x = tune(x, hz, short)
    if short:
        x = x[:int(.45 * RATE)]
        x[-500:] *= np.linspace(1, 0, 500)
        loop, quality = 0, 1
    else:
        # Gentle levelling for quiet attacks and samples with a long crescendo.
        rms = np.sqrt(np.maximum(ndimage.uniform_filter1d(x*x, int(.16 * RATE)), 1e-10))
        x *= np.clip((np.median(rms) / rms) ** .73, .48, 3)
        x, loop, quality = sustain_loop(x)
    body = x[:int(.14 * RATE)] if short else x[2205:]
    x *= min(.16 / np.std(body), .91 / np.max(abs(x)))
    x[:50] *= np.linspace(0, 1, 50)
    return np.rint(x * 32767).astype('<i2'), loop, quality


def build(path):
    if hashlib.sha256(path.read_bytes()).hexdigest() != SHA256:
        raise ValueError("Expected the unmodified Karoryfer bigcat v1.001 release ZIP")
    bank = bytearray(struct.pack('<4sHH', b'KBC1', RATE, 68))
    with zipfile.ZipFile(path) as archive:
        for index in range(17):
            # The original filenames label concert C2 as C1.
            name = ('C', 'Eb', 'Gb', 'A')[index % 4] + str(index // 4 + 1)
            midi = 36 + index * 3
            for slot, take in enumerate(('d', 'g', '1', '2')):
                short = slot >= 2
                kind = 'staccato' if short else 'sus'
                # Alternate attacks with cleaner pitch on the first 100 ms.
                chosen = {(39, 2): 'mf_3', (60, 2): 'mf_4', (57, 3): 'mf_4',
                          (57, 1): 'f_g'}.get((midi, slot), f'mf_{take}')
                file = f'{kind}/{name}_{chosen}.wav'
                data = archive.read('Karoryfer_Bigcat_cello/Samples/' + file)
                pcm, loop, quality = process(data, midi, short)
                print(f'{file:24} {midi:2}  {len(pcm)/RATE:.2f}s  seam {quality:.3f}')
                bank.extend(struct.pack('<BBHII', midi, slot, 0, loop, len(pcm)))
                bank.extend(pcm.tobytes())
    DEST.parent.mkdir(exist_ok=True, parents=True)
    DEST.write_bytes(bank)
    print(DEST.name, len(bank), hashlib.sha256(bank).hexdigest())


if __name__ == '__main__':
    warnings.filterwarnings('ignore', category=wavfile.WavFileWarning)
    build(Path(sys.argv[1]))
