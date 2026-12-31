"""Bake a bank of octave-spaced hammer-struck string tones for the playable grand."""
from pathlib import Path
import sys
import wave
import numpy as np

folder = Path(sys.argv[-1])
folder.mkdir(exist_ok=True)
rate = 32000
for root in range(21, 109, 12):
    frequency = 440 * 2 ** ((root - 69) / 12)
    t = np.arange(int(rate * 2.7)) / rate
    signal = np.zeros_like(t)
    for partial in range(1, 13):
        f = frequency * partial * (1 + .00009 * partial ** 2)
        if f > rate / 4:
            break
        gain = (1.0 if partial == 1 else .9 / partial ** 1.36)
        envelope = np.exp(-t * (1.5 + .43 * partial + .0023 * frequency))
        for detune, level in [(1.0, .72), (1.0008, .28)]:
            signal += gain * level * envelope * np.sin(2*np.pi*f*detune*t)
    signal *= (1-np.exp(-t*520)) * np.clip((t[-1]-t)*15,0,1)
    pcm = (signal * (25000 / np.max(np.abs(signal)))).astype("<i2")
    with wave.open(str(folder / f"note_{root}.wav"),"wb") as file:
        file.setparams((1,2,rate,0,"NONE","not compressed"))
        file.writeframes(pcm.tobytes())
