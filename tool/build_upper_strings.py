"""Build VSCO 2 CE violin/viola banks. python tool/build_upper_strings.py WAV_DIRECTORY
Use the original WAV filenames. See docs/upper-strings.md for source information.
"""
import hashlib
import struct
import sys
from pathlib import Path

import numpy as np
from scipy import ndimage, signal
from scipy.io import wavfile

from build_cello_bank import RATE, sustain_loop, tune

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent / "assets" / "audio"


def number(name):
    note = name.split('_')[2]
    octave = int(note[1]) + (1 if name.startswith('ViolaEns') else 0)
    return 12 * (octave + 1) + 'C D EF G A B'.index(note[0])


def render(path, key):
    sr, pcm = wavfile.read(path)
    assert sr == 44100 and pcm.ndim == 2
    x = pcm[:sr*5].mean(axis=1) / 2**(8*pcm.itemsize - 1)
    x = signal.resample_poly(x, 1, 2)
    x = signal.sosfilt(signal.butter(2, 70, 'highpass', fs=RATE, output='sos'), x)
    power = ndimage.uniform_filter1d(x*x, 220)
    start = max(0, np.argmax(power > .12*np.max(power[:RATE])) - 165)
    x = x[start:]
    midi = number(path.name)
    x = tune(x, 440 * 2 ** ((midi-69)/12), False)
    step = 2 ** ((key-midi)/12)
    x = ndimage.map_coordinates(x, [np.arange(0,len(x)-1,step)], order=3)
    x = x[:int(3.2*RATE)]
    rms = np.sqrt(np.maximum(ndimage.uniform_filter1d(x*x, 3000), 1e-10))
    x *= np.clip((np.median(rms)/rms)**.85, .3, 4)
    x, loop, quality = sustain_loop(x)
    x *= min(.16 / np.std(x[2000:]), .90 / np.max(abs(x)))
    x[:55] *= np.linspace(0, 1, 55)
    print(path.name, key, round(quality, 3))
    return x,loop


def build(directory):
    sources = {}
    for line in (HERE/'upper_sources.sha256').read_text(encoding='utf-8').splitlines():
        digest, name = line.split()
        path = directory / name
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError(name)
        sources[name]=path
    for instrument,prefix,base,last in [('violin','LLVln',54,90), ('viola','ViolaEns',48,87)]:
        keys = range(base,last+1,3)
        bank = bytearray(struct.pack('<4sHH', b'KBC1', RATE, len(keys)*4))
        candidates = [n for n in sources if n.startswith(prefix)]
        for key in keys:
            root = min((number(n) for n in candidates), key=lambda k:abs(k-key))
            pair = [render(sources[n], key) for n in candidates if number(n)==root]
            assert len(pair)==2
            for slot in range(4):
                x, loop = pair[slot%2]
                if slot >= 2:
                    x = x[:int(.48*RATE)].copy()
                    x[-600:] *= np.linspace(1,0,600)
                    loop = 0
                bank.extend(struct.pack('<BBHII',key,slot,0,loop,len(x)))
                bank.extend(np.rint(x*32767).astype('<i2').tobytes())
        (ROOT/(instrument+'.bank')).write_bytes(bank)
        print(instrument,len(bank),hashlib.sha256(bank).hexdigest())


if __name__ == '__main__':
    build(Path(sys.argv[1]))
