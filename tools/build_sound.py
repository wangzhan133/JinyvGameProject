"""Rebuild Whale Realm's original sound bank offline. Requires Python and NumPy.
Footsteps use the included CC0 layers. All other sounds are synthesized.
"""
import argparse
from io import BytesIO
from pathlib import Path
from zipfile import ZipFile
from zlib import crc32
import wave
import numpy as np

RATE = 44100
DEST = Path(__file__).resolve().parents[1] / 'assets' / 'sound'
TAU = 2 * np.pi
STRIKES = 'lance sword bow fist'.split()


class Mix:
    def __init__(self, key, seconds):
        self.key = key
        self.rng = np.random.default_rng(crc32(key.encode()) ^ 108007)
        self.out = np.zeros(round(seconds * RATE))
        self.t = np.arange(len(self.out)) / RATE

    def add(self, at, signal):
        first = round(at * RATE)
        length = min(len(signal), len(self.out) - first)
        if length > 0:
            self.out[first:first + length] += signal[:length]

    def noise(self, lo, hi, size, slope=1.):
        freq = np.fft.rfftfreq(size, 1 / RATE)
        shape = (1 - np.exp(-(freq / lo) ** 2)) * np.exp(-(freq / hi) ** 2)
        x = np.fft.irfft(np.fft.rfft(self.rng.standard_normal(size)) * shape ** slope, n=size)
        return x / max(x.std(), 1.e-8)

    def burst(self, at, lo, hi, gain, decay, attack=.001):
        t = self.t[:max(8, int(RATE * decay * 7))]
        env = (1 - np.exp(-t / attack)) * np.exp(-t / decay)
        self.add(at, gain * env * self.noise(lo, hi, len(t)))

    def chime(self, at, hz, gain, decay, bend=0., attack=.0006, phase=0.):
        t = self.t[:max(8, int(RATE * decay * 7))]
        # Exponential pitch settlement models a struck surface or vibrating string.
        sweep = decay * .32
        cycles = hz * (t + bend * sweep * (1 - np.exp(-t / sweep)))
        env = (1 - np.exp(-t / attack)) * np.exp(-t / decay)
        self.add(at, gain * np.sin(TAU * cycles + phase) * env)

    def dust(self, at, count, length, lo, hi, gain, water=False):
        rand = self.rng.uniform
        for _ in range(count):
            u = self.rng.random() ** 1.7
            hz = np.exp(rand(np.log(lo), np.log(hi)))
            amount = gain * rand(.3, 1.) * (1. - u * .84)
            self.chime(at + u * length, hz, amount, rand(3., 9.) / hz,
                       rand(-.5, -.18) if water else rand(-.04, .08), .00023)

    def bell(self, at, hz, gain, decay):
        for harmonic, weight in [(1., 1.), (2.006, .36), (2.998, .16), (4.18, .085)]:
            self.chime(at, hz * harmonic, gain * weight, decay / harmonic ** .36, .009, .002)
        self.burst(at, 1800, 4700, gain * .06, .012)

    def air(self, at, span, gain, pitch=1.):
        # Moving centre frequency and a staggered low drag follow a swing.
        for i in range(11):
            u = i / 10.
            freq = (275. + 1960. * (1. - u) ** 2) * pitch
            self.burst(at + u * span, freq * .7, freq * 1.63,
                       gain * (.08 + .92 * np.sin(np.pi * u) ** 2), span * .14, span * .045)
        self.burst(at + .41 * span, 92., 332., gain * .67, .076, .019)

    def room(self):
        impulse = self.out.copy()
        for delay, power in [(.023, .13), (.043, -.075), (.066, .068), (.097, -.041), (.153, .032)]:
            self.add(delay, impulse * power)

    def save(self, peak=.35, loop=False):
        x = self.out - self.out.mean()
        if not loop:
            x *= np.clip(self.t * 2500, 0, 1) * np.clip((self.t[-1] - self.t) / .035, 0, 1)
        x = np.tanh(1.45 * x / max(abs(x).max(), 1.e-6)) / np.tanh(1.45) * peak
        with wave.open(str(DEST / (self.key + '.wav')), 'wb') as f:
            f.setparams((1, 2, RATE, 0, 'NONE', ''))
            f.writeframes(np.rint(32767 * x).astype('<i2').tobytes())


# Relative energy, contact time, playback speed, low/high cuts and decay.
# Each pass is a separate real-world take. Low heel, shoe roll and surface
# noise are timed separately so that a step doesn't read as a drum or chime.
FOLEY = {
    "stone": (.248, .0265, [
        ("heel",   .66, .002, 1.07, 100, 1000, .067),
        ("slab",   .91, .000, .97, 230, 5550, .090),
        ("tread", .29, .051, 1.06, 145,  860, .050)]),
    "wood": (.275, .031, [
        ("board", .93, .000, .94, 105, 3100, .115),
        ("heel",  .48, .006, .92,  96, 1280, .077),
        ("slab",  .37, .019, .75, 480, 2980, .053)]),
    "grass": (.255, .020, [
        ("tread", .85, .012, .91,  94,  980, .094),
        ("blade", .54, .000, .76, 440, 4700, .102),
        ("bark",  .32, .042, .65, 510, 3850, .095)]),
    "leaves": (.295, .022, [
        ("tread", .73, .008, .94, 104, 1150, .105),
        ("bark",  .68, .000, .88, 645, 6700, .099),
        ("leaf",  .57, .030, .65, 950, 7400, .092)]),
    "dirt": (.246, .023, [
        ("heel",  .80, .002, .93,  86,  780, .070),
        ("soil",  .62, .000, .71, 240, 2980, .085),
        ("blade", .47, .035, .69, 310, 2450, .093)]),
    "sand": (.290, .021, [
        ("tread", .53, .009, .83,  80,  640, .090),
        ("grit",  .82, .000, .80, 360, 4980, .154),
        ("blade", .44, .043, .86, 675, 4600, .168)]),
    "snow": (.332, .026, [
        ("heel",   .33, .013, .83,  87,  550, .063),
        ("powder", .80, .008, 1.26, 117, 4100, .123),
        ("crush",  .67, .000, 1.19, 271, 3570, .126)]),
    "puddle": (.333, .027, [
        ("tread", .72, .004, .95, 102, 1030, .087),
        ("spray", .73, .000, .86, 495, 7700, .105),
        ("eddy",  .37, .032, 1.14, 878, 6000, .114)]),
    "wade": (.445, .032, [
        ("tread", .44, .006, .75,  80,  720, .085),
        ("wash",  .81, .000, .70, 210, 5200, .135),
        ("eddy",  .68, .013, .64, 190, 3700, .139),
        ("spray", .33, .095, .79, 550, 6950, .122)]),
}


def foot(material, n):
    seconds, level, layers = FOLEY[material]
    m = Mix(f'{material}_{n}', seconds)
    with ZipFile(Path(__file__).with_name('foley') / 'layers.zip') as bank:
        for key, weight, at, speed, lo, hi, decay in layers:
            with wave.open(BytesIO(bank.read(f'{key}_{n}.wav')), 'rb') as source:
                assert (source.getframerate(), source.getnchannels(), source.getsampwidth()) == (RATE, 1, 2)
                x = np.frombuffer(source.readframes(source.getnframes()), dtype='<i2').astype(float)
            # A few milliseconds of independent timing and gentle spectral variation.
            at = max(0., at + m.rng.uniform(-.003, .003))
            speed *= m.rng.uniform(.957, 1.046)
            x = np.interp(np.arange(0, len(x)-1, speed), np.arange(len(x)), x)
            pad = 1024
            f = np.fft.rfftfreq(len(x) + 2*pad, 1/RATE)
            band = (1. - np.exp(-(f/lo)**4)) * np.exp(-(f/hi)**4)
            x = np.fft.irfft(np.fft.rfft(np.pad(x, pad)) * band, n=len(x) + 2*pad)[pad:-pad]
            t = np.arange(len(x)) / RATE
            x *= np.minimum(1., t/.0012) * np.exp(-t/decay) * np.minimum(1., (t[-1]-t)/.018)
            m.add(at, x * (weight / max(1.e-8, np.linalg.norm(x))))
    # Match energy at the normal running pace. Keep the attack intact and
    # leave room for game cues, music, rain and overlapping splashes.
    x = m.out
    x *= np.minimum(1., (m.t[-1]-m.t)/.048)
    x *= level * np.sqrt(RATE*.3) / max(1.e-8, np.linalg.norm(x))
    x = .27 * np.tanh(x/.27)
    with wave.open(str(DEST / (m.key + '.wav')), 'wb') as f:
        f.setparams((1, 2, RATE, 0, 'NONE', ''))
        f.writeframes(np.rint(32767*x).astype('<i2').tobytes())


def strike(kind, n):
    m = Mix(f'{kind}_{n}', .54)
    ratio = [.99, 1.12, .91, 1.04][n - 1]
    if kind == 'lance':
        m.air(.0, .13, .46, .71 * ratio)
        m.burst(.039, 480, 2400, .25, .014)
        for hz, gain in [(182, .51), (346, .32), (558, .17), (1657, .19), (2679, .098)]:
            m.chime(.039, hz * ratio, gain, .05 if hz < 700 else .091, .079)
        m.burst(.106, 390, 1660, .26, .038)
    if kind == 'sword':
        m.air(.0, .146, .39, 1.47 * ratio)
        for hz, gain in [(1048, .19), (1742, .15), (2833, .12), (4314, .057)]:
            m.chime(.036, hz * ratio, gain, .107, .069, .01)
        m.burst(.071, 2000, 5940, .16, .038, .006)
    if kind == 'bow':
        for k in range(1, 11):
            m.chime(.002, 172 * ratio * k * (1 + k * k * .00043), .41 / k ** .58,
                    .076 / k ** .35, .087)
        m.burst(.001, 780, 3930, .28, .008)
        m.chime(.013, 466, .29, .019, .18)
        m.chime(.022, 1523, .162, .029, .037)
        m.burst(.019, 383, 1820, .24, .013)
        m.air(.014, .179, .084, 2.1)
    if kind == 'fist':
        m.air(.0, .094, .49, .58)
        m.burst(.05, 70, 355, .51, .03)
    m.room()
    m.save(.29)


def effects():
    for key, freq, length in [('hit', 143, .24), ('hurt', 87, .46),
                                     ('slam', 69, .71), ('knock', 183, .21)]:
        m = Mix(key, length)
        m.chime(0., freq * .71, .75, length * .14, .67, .0009)
        m.burst(0, 69, 443, .66, length * .14)
        m.burst(.001, 900, 4100, .31, .012)
        m.burst(.016, 160, 610, .59, length * .19)
        m.dust(.003, 52, .112, 451, 3472, .126)
        if key == 'slam':
            m.dust(.067, 119, .43, 122, 1180, .314)
        if key == 'hurt':
            m.chime(.027, 138, .38, .082, .7)
        m.room()
        m.save(.26 if key in ['hit', 'knock'] else .38)
    for key, ratio in [('dash', .66), ('dodge', 1.47), ('throw', 1.22), ('rush', .54),
                       ('spin', 1.37), ('pierce', .85), ('volley', 1.8)]:
        m = Mix(key, .82)
        m.air(.0, .18, .43, ratio)
        if key in ('spin', 'pierce', 'volley'):
            for j in range(4):
                m.air(.04 * j, .145, .32, ratio * (1 + j * .32))
                m.chime(.043 * j, (1041. if key == 'spin' else 260.) * (1 + j * .25), .22, .11, .83)
            m.burst(.17, 60, 280, .5, .115, .009)
        if key == 'dodge':
            m.bell(.063, 1318.51, .37, .142)
            m.bell(.11, 1975.53, .25, .152)
        m.room()
        m.save(.29 if key in ('dash', 'throw', 'rush') else .38)
    for name, sequence in {
        'win': [329.63, 493.88, 659.25, 830.61, 987.77, 1318.51],
        'lose': [392., 329.63, 293.66, 196.],
        'boon': [659.25, 987.77, 1318.51],
        'caught': [493.88, 739.99, 987.77, 1479.98],
        'miss': [493.88, 369.99],
        'heal': [440., 659.25, 880.],
        'coins': [1396.9, 2093.],
        'equip': [587.33, 880.],
        'ui': [1193.],
        'open': [783.99, 987.77],
        'back': [987.77, 783.99],
        'forge': [440., 1100., 1320.],
        'plant': [293.66, 392.],
    }.items():
        soft = name in ('ui', 'open', 'back', 'coins', 'plant', 'equip')
        step = .047 if soft else .142 if name in ('win', 'lose') else .084
        decay = .034 if soft else .225 if name in ('win', 'lose') else .119
        m = Mix(name, step * len(sequence) + decay * 4.)
        for i, hz in enumerate(sequence):
            m.bell(i * step, hz, .62, decay)
            if not soft:
                m.chime(i * step, hz / 2., .29, decay)
        if name in ('equip', 'forge', 'plant'):
            m.burst(0., 465., 2800., .57, .018)
            m.burst(step, 340., 1370., .31, .026)
        m.room()
        m.save(.123 if soft else .285)
    for key, span in [('bolt', .27), ('sprout', .34), ('tide', 1.24), ('whale', 2.13)]:
        m = Mix(key, span)
        if key == 'whale':
            t = m.t
            f = 125 + 93 * np.sin(2.38 * t - .64) + 5 * np.sin(12 * t)
            phase = TAU * np.cumsum(f) / RATE
            m.out += np.sin(np.pi * t / span) ** 2 * (np.sin(phase) + .42 * np.sin(phase * 2.01) + .11 * np.sin(phase * 4))
            m.burst(.093, 47, 280, .21, .84, .41)
        elif key == 'tide':
            m.burst(0, 160, 1550, .38, .41, .143)
            m.dust(.018, 554, .84, 247, 2850, .19, True)
            for i, hz in enumerate([164.81, 246.94, 329.63, 493.88, 659.25]):
                m.chime(.08 * i, hz, .35, .229, -.16, .028)
        elif key == 'bolt':
            m.burst(0., 375, 1700, .18, .039)
            m.dust(.002, 55, .134, 560, 2579, .138, True)
            m.chime(.017, 583, .36, .032, -.71)
        else:
            m.burst(.0, 810, 3670, .12, .038)
            m.dust(.0, 47, .18, 463, 1930, .17)
            m.chime(.023, 247, .37, .026, .43)
        m.room()
        m.save(.205 if span < .5 else .345)


def ambience():
    # Every term (including the modulation) is periodic over the whole buffer.
    for name, secs in [('wind', 11), ('surf', 13), ('rain', 9), ('woods', 12)]:
        m = Mix('air_' + name, secs)
        t = m.t * TAU / secs
        slow = .7 + .18 * np.sin(2 * t) + .11 * np.cos(5 * t + .2)
        m.out += .24 * slow * m.noise(36., 185., len(t))
        if name == 'rain':
            m.out += .33 * m.noise(220, 2700, len(t)) + .089 * m.noise(3900, 8300, len(t))
            for _ in range(1360):
                m.burst(m.rng.uniform(.035, secs - .07), 650., m.rng.uniform(1400, 6600),
                        m.rng.uniform(.16, .68), .006)
        if name == 'wind':
            m.out += .22 * slow ** 3 * m.noise(138, 486, len(t)) + .05 * slow ** 2 * m.noise(660, 2200, len(t))
        if name == 'surf':
            tide = .54 + .33 * np.sin(3 * t) + .11 * np.sin(7 * t)
            m.out += .48 * tide * m.noise(100, 550, len(t)) + .24 * tide ** 2 * m.noise(660, 5400, len(t))
            m.out += .22 * (.59 + .4 * np.cos(3 * t)) * m.noise(66., 210., len(t))
        if name == 'woods':
            m.out += .10 * slow ** 1.8 * m.noise(675, 3080, len(t))
            for i in range(64):
                m.burst(m.rng.uniform(.3, secs - .8), 600, 4260, .064, .103, .047)
            for at in (1.3, 1.45, 7.34, 7.62, 7.84):
                m.chime(at, m.rng.uniform(1700, 2610), .36, .041, .29, .016)
        m.save(.113, loop=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--footsteps-only', action='store_true', help='Only rebuild the 27 walking sounds')
    args = parser.parse_args()
    DEST.mkdir(parents=True, exist_ok=True)
    for surface in FOLEY:
        for take in range(1, 4):
            foot(surface, take)
    if args.footsteps_only:
        print('Rebuilt footsteps at', DEST)
        raise SystemExit
    for weapon in STRIKES:
        for take in range(1, 5):
            strike(weapon, take)
    effects()
    ambience()
    print('Rebuilt sound bank at', DEST)
