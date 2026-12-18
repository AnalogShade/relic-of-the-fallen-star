"""Bake the refuge's periodic material maps. Run with NumPy, SciPy and Pillow."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, zoom

OUT = Path(__file__).resolve().parents[1] / "godot/assets/environment/ogre_refuge"


def ramp(t):
    t = np.clip(t, 0, 1)
    return t*t*(3 - 2*t)


class Tile:
    def __init__(self, width, height, seed):
        self.rng = np.random.default_rng(seed)
        self.y, self.x = np.indices((height, width), dtype="f")

    def noise(self, cols, rows=None):
        grid = self.rng.standard_normal((rows or cols, cols), dtype="f")
        factors = [s/n for s, n in zip(self.x.shape, grid.shape)]
        return zoom(grid, factors, order=3, mode="grid-wrap", grid_mode=True)

    def bake(self, name, rgb, height, roughness):
        # OpenGL tangent space, with the image rows running downwards.
        h = gaussian_filter(height, .72, mode="wrap")
        dx = (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * .5
        dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5
        scale = 127.5 / np.sqrt(1 + dx*dx + dy*dy)
        normal = [127.5 + dx*scale, 127.5 + dy*scale, 127.5 + scale]
        self.save(name + "_albedo", np.stack(rgb, axis=2))
        self.save(name + "_normal", np.stack(normal, axis=2))
        self.save(name + "_roughness", np.clip(roughness, 160, 252))

    @staticmethod
    def save(name, pixels):
        Image.fromarray(np.clip(pixels, 0, 255).astype("uint8")).save(OUT / (name + ".png"))


def timber():
    # A 3.2 m by 1.6 m strip unfolded along the trunk. Bend fibres around
    # the branch scars before sampling the fine striations and long splits.
    t = Tile(2048, 1024, 8231)
    n = t.noise
    drift = 7*n(5, 6) + 2.8*n(14, 16) + .8*n(55, 61) + .32*n(230, 240)
    y = t.y + drift
    knot = np.zeros_like(y)
    for row in range(5):
        for col in range(2):
            x0 = (col + t.rng.uniform(.15, .85))*1024
            y0 = (row + t.rng.uniform(.23, .77))*205
            radius = t.rng.uniform(10, 27)
            dx = ((t.x - x0 + 1024) % 2048 - 1024) / radius
            dy = ((t.y + drift*.27 - y0 + 512) % 1024 - 512) / radius
            r = np.hypot(dx*t.rng.uniform(.57, .94), dy + .064*dx) + drift*.012
            y -= radius*dy*np.exp(-.048*dx*dx - .16*dy*dy)*.92
            knot += ramp((1.4-r)*2)*(.48 + .14*np.cos(17*r) + .7*ramp((.6-r)*3))
            knot += .6*np.exp(-((r-1.24)*10)**2)

    def strand(cols, rows):
        return map_coordinates(n(cols, rows), [y, t.x], order=1, mode="grid-wrap")

    fade = strand(9, 31)
    grain = strand(38, 430)*.6 + strand(155, 865)*.55 + strand(11, 156)*.36
    weather = n(23, 32)*.46 + n(120, 130)*.24 + n(362, 376)*.16
    dry = ramp(.36 + .4*fade + .24*weather)
    split = ramp((-strand(12, 190) - 1.21 + grain*.15)*2.4)
    split += .6*ramp((-strand(5, 63) - 1.68)*3)
    ridges = np.abs(strand(7, 37) + .24*strand(28, 83))
    fissure = ramp((.18 - ridges)*8) * ramp(.46 + .44*fade - .38*grain)
    bark = ramp(.36 + .82*strand(12, 42) + .57*weather + .25*grain)
    flakes = ramp((abs(strand(31, 95) + .34*weather) - .42)*1.25)
    fibre = 9*grain + 8*weather + 8*fade - 46*split - 55*knot
    relief = 1.3*fade + .68*grain + .48*weather - 3.7*split - 4*knot
    for name, amount in [("pine", 1), ("hewn", .16)]:
        shell = bark * amount
        line = fissure * amount
        value = fibre - 46*line - (33+21*flakes)*shell + 9*dry
        rgb = [156 + value, 99 + .86*value + 6*shell + 8*dry,
               60 + .68*value + 9*shell + 15*dry]
        height = relief + (4.1-2.1*flakes)*shell - 3.5*line + 1.1*ridges
        rough = 207 + 11*dry + 16*shell + 16*line + 10*grain + 13*split
        t.bake(name, rgb, height, rough)


def end_grain():
    t = Tile(512, 512, 815)
    n = t.noise
    x, y = t.x - 240, t.y - 272
    angle = np.arctan2(y, x)
    r = np.hypot(x, y)
    grit = n(220) + .45*n(502)
    radius = r + 3*n(5) + 1.4*n(14) + .55*n(51) + 3*np.sin(r*.064)
    ring = ramp((np.sin(radius*.58) - .24)*1.8)
    crack = np.zeros_like(x)
    for a in t.rng.uniform(-np.pi, np.pi, 10):
        d = np.abs(r*np.sin(angle-a) + 1.2*n(15) + .45*n(66))
        limit = t.rng.uniform(45, 226)
        crack += ramp((r*np.cos(angle-a) - limit)/45) * ramp((2.6-d)*.84)
    border = np.hypot(t.x-256, t.y-256) + 2*n(25)
    rind = ramp((border-207)/15)
    v = 9*n(7) + 9*grit - 29*ring - 102*crack - 78*rind + 14*ramp((r-128)/66)
    t.bake("rings", [193+v, 137+.84*v, 83+.56*v],
           .42*grit - .96*ring - 5*crack + 2*rind, 219 + 11*grit + 22*crack)


def granite():
    t = Tile(1024, 1024, 902)
    n = t.noise
    broad = n(5)*.75 + n(13)*.49 + n(36)*.28
    grit = n(186)*.5 + n(451)*.48 + n(941)*.42
    quartz = ramp((grit + .45*n(70) - 1.0)*1.3)
    pits = ramp((-grit + .35*n(114) - .84)*1.55)
    facets = abs(n(24) + .41*n(63) + .17*n(135))
    seams = ramp((.12-abs(n(8)+.21*n(29)+.055*n(112)))*11) * ramp(.48+.62*broad)
    rust = ramp(.1 + .46*n(6) - .28*grit)
    v = 18*broad + 13*grit + 40*quartz - 37*pits - 47*seams - 8*facets
    h = 4*broad + .53*grit + .57*quartz - 1.45*pits - 4*seams - 2.35*facets
    t.bake("granite", [131+v+20*rust, 130+v+5*rust, 128+v-11*rust],
           h, 214 + 9*grit - 32*quartz + 20*pits + 12*seams)


def charcoal():
    t = Tile(512, 512, 411)
    n = t.noise
    # Unequal cells, fractured across and along the carbonised fibres.
    x = (t.x + 5*n(7) + 1.4*n(26) + .46*n(125)) / 64
    y = (t.y + 3*n(9) + 1.2*n(27) + .56*n(159)) / 32
    centres = t.rng.uniform(.12, .88, (16, 8, 2)).astype("f")
    distances = []
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            u = np.floor(x).astype(int) + i
            v = np.floor(y).astype(int) + j
            cx, cy = centres[v % 16, u % 8].transpose(2, 0, 1)
            distances.append(np.hypot(x-u-cx, y-v-cy))
    a, b = np.partition(distances, 1, axis=0)[:2]
    split = ramp((.13 - (b-a))*9)
    grit = .72*n(24, 227) + .46*n(265)
    ash = ramp(.24 + .33*n(14) + .33*n(45) + .19*grit)
    v = 36 + 9*grit + 65*ash - 26*split
    t.bake("char", [v+8, v+3, v], .6*grit - 3*a - 3.4*split, 213+20*ash+10*grit)
    glow = split * ramp(.36+.42*n(6)+.24*n(31))
    t.save("char_emission", np.stack([246*glow, 89*glow**2, 16*glow**3], axis=2))


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    timber()
    end_grain()
    granite()
    charcoal()
