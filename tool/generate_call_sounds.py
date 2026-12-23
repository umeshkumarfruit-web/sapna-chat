"""Makes the two call tones in assets/sounds. Needs only Python."""
import math
import struct
import wave
from pathlib import Path

RATE = 16000
OUT = Path(__file__).resolve().parent.parent / 'assets' / 'sounds'


def save(name, seconds, notes):
    """notes: (start, length, frequency, loudness)"""
    samples = [0.0] * int(RATE * seconds)
    for start, length, frequency, loudness in notes:
        for i in range(int(length * RATE)):
            t = i / RATE
            fade = min(1, t / 0.01, (length - t) / 0.05)
            tone = math.sin(2 * math.pi * frequency * t)
            tone += 0.3 * math.sin(4 * math.pi * frequency * t)
            samples[int(start * RATE) + i] += tone * loudness * max(fade, 0)
    with wave.open(str(OUT / name), 'wb') as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(b''.join(
            struct.pack('<h', int(max(-1, min(1, s)) * 32000)) for s in samples))


OUT.mkdir(exist_ok=True)
melody = [659.25, 783.99, 987.77, 783.99]
save('ringtone.wav', 3, [
    (repeat * 0.9 + n * 0.2, 0.24, note, 0.4)
    for repeat in range(2) for n, note in enumerate(melody)])
save('ringback.wav', 4, [(0, 1.2, 425, 0.14)])
