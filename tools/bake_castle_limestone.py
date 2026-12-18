"""Bake a periodic limestone PBR set from a seeded height field (NumPy, SciPy, Pillow)."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom

OUT = Path(__file__).resolve().parents[1] / "godot/assets/environment/castle"
SIZE = 2048
rng = np.random.default_rng(7802)


def noise(cells, rows=None):
    grid = rng.standard_normal((rows or cells, cells), dtype=np.float32)
    # Centered samples across the wrapping boundary keep every octave periodic.
    factors = [SIZE / n for n in grid.shape]
    return zoom(grid, factors, order=3, mode="grid-wrap", grid_mode=True)


def smooth(value):
    t = np.clip(value, 0, 1)
    return t * t * (3 - 2 * t)


def blocks():
    y, x = np.indices((SIZE, SIZE), dtype=np.float32)
    x += 2.8 * noise(36) + 1.2 * noise(112) + 0.6 * noise(430)
    y += 2.1 * noise(30) + noise(95) + 0.55 * noise(390)
    # Vary the course heights and stone lengths without breaking the tile edges.
    courses = np.linspace(0, SIZE, 17)
    courses[1:-1] += rng.uniform(-13, 13, 15)
    y %= SIZE
    row = np.searchsorted(courses, y, side="right") - 1
    dy = np.minimum(y - courses[row], courses[row + 1] - y).astype("f")
    dx = np.empty_like(x)
    stone = np.empty_like(row)
    for i in range(16):
        mask = row == i
        joints = np.linspace(0, SIZE, 9)
        joints[1:-1] += rng.uniform(-62, 62, 7)
        u = (x[mask] + 128 * (i % 2) + rng.uniform(-34, 34)) % SIZE
        idx = np.searchsorted(joints, u, side="right") - 1
        dx[mask] = np.minimum(u - joints[idx], joints[idx + 1] - u)
        stone[mask] = 8 * i + idx
    radius = rng.uniform(5, 19, 128).astype("f")[stone]
    edge = np.minimum(dx, dy) - np.maximum(radius - abs(dx - dy), 0) ** 2 / (4 * radius)
    return edge, stone


def save(name, channels):
    data = np.stack(channels, axis=2)
    Image.fromarray(np.clip(data, 0, 255).astype("uint8")).save(OUT / f"limestone_{name}.png")


def bake():
    OUT.mkdir(exist_ok=True, parents=True)
    edge, stone = blocks()
    cloudy = noise(14) * 0.55 + noise(41) * 0.4 + noise(95) * 0.24
    facets = abs(noise(59) + 0.38 * noise(135) + 0.18 * noise(310))
    grain = noise(240) * 0.5 + noise(535) * 0.54 + noise(1190) * 0.47
    chips = np.maximum(0, noise(71) + 0.53 * grain - 0.72)
    pores = smooth((-grain - 1.1) * 1.22)
    d = edge - chips * 5 - grain * 0.85
    face = smooth((d - 1.2) / 4.8)
    bevel = smooth((d - 1) / 13)
    tone = rng.normal(0, 1, 128).astype("f")[stone]
    hue = rng.uniform(-1, 1, 128).astype("f")[stone]
    height = (3.8 * face + 3.1 * bevel + 1.4 * smooth(d / 42)
              + (1.3 * cloudy + 0.88 * tone - facets * 0.94) * face
              + grain * 0.38 - pores * 1.23)
    h = gaussian_filter(height, 0.92, mode="wrap")
    du = (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * 0.5
    dv = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    scale = 127.5 / np.sqrt(1 + du * du + dv * dv)
    save("normal", [127.5 + du * scale, 127.5 + dv * scale, 127.5 + scale])
    light = 10 * tone + 10 * cloudy - 5 * facets + 8 * grain - 22 * pores
    light -= 14 * (1 - smooth(d / 24))
    mortar = 83 + 14 * grain + 10 * cloudy
    save("albedo", [mortar * (1 - face) + (base + light + shift * hue) * face
                    for base, shift in [(145, 6), (137, 1), (118, -8)]])
    rough = 186 - 9 * tone - 11 * cloudy + 14 * grain + 21 * pores + 34 * (1 - bevel)
    weather = 125 + 42 * noise(7) + 31 * noise(22) + 20 * noise(74) + 11 * grain
    cavity = 255 - 58 * (1 - face) - 24 * (1 - bevel) - 35 * pores
    save("roughness", [rough, weather, cavity])


if __name__ == "__main__":
    bake()

